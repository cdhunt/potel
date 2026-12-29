BeforeAll {
    Import-Module $PSScriptRoot/../publish/potel/potel.psd1 -Force
}

Describe 'Activities' -Tag @('unit', 'trace') {
    BeforeAll {
        $source = New-ActivitySource -Name 'pipeline-test'
        New-TracerProviderBuilder -ActivitySource $source |
            Add-ResourceConfiguration -ServiceName 'svc' -Attribute @{ 'host.name' = 'here' } |
            Add-ExporterPowerShell |
            Start-Tracer
    }
    AfterAll { Stop-Tracer }
    BeforeEach { $null = Receive-OtelData }

    It 'Returns stopped activities as objects' {
        $parent = $source | Start-Activity -Name 'parent' -Kind Server
        $child = $source | Start-Activity -Name 'child'
        $null = $child | Add-ActivityTag @{ a = 1; b = 'two' } | Add-ActivityEvent 'happened' | Set-ActivityStatus Error 'broken'
        $child.Stop()
        $parent.Stop()

        $spans = Receive-OtelData
        $spans.Name | Should -Be 'child', 'parent'
        $spans[0].Signal | Should -Be 'Trace'
        $spans[0].ParentSpanId | Should -Be $spans[1].SpanId
        $spans[0].TraceId | Should -Be $spans[1].TraceId
        $spans[0].Tags.a | Should -Be 1
        $spans[0].Tags.b | Should -Be 'two'
        $spans[0].Events.Name | Should -Be 'happened'
        $spans[0].Status | Should -Be 'Error'
        $spans[0].StatusDescription | Should -Be 'broken'
        $spans[0].Resource['service.name'] | Should -Be 'svc'
        $spans[0].Resource['host.name'] | Should -Be 'here'
        $spans[1].ParentSpanId | Should -BeNullOrEmpty
        $spans[1].Kind | Should -Be 'Server'
    }

    It 'Returns each activity once' {
        ($source | Start-Activity 'once').Stop()
        @(Receive-OtelData).Count | Should -Be 1
        @(Receive-OtelData).Count | Should -Be 0
    }

    It 'Leaves other signals in the buffer' {
        ($source | Start-Activity 'kept').Stop()
        Receive-OtelData -Signal Event | Should -BeNullOrEmpty
        (Receive-OtelData -Signal Trace).Name | Should -Be 'kept'
    }

    It 'Outputs the activity once for several tags' {
        $activity = $source | Start-Activity 'tags'
        @($activity | Add-ActivityTag @{ a = 1; b = 2; c = 3 }).Count | Should -Be 1
        $activity.Stop()
    }

    It 'Accepts the null activity that Start-Activity returns without a listener' {
        $activity = New-ActivitySource 'nobody-listens' | Start-Activity 'ignored'
        $activity | Should -BeNullOrEmpty
        { $activity | Add-ActivityTag @{ a = 1 } -ErrorAction Stop } | Should -Not -Throw
        { $activity | Add-ActivityEvent 'x' -ErrorAction Stop } | Should -Not -Throw
        { $activity | Set-ActivityStatus Ok -ErrorAction Stop } | Should -Not -Throw
    }

    It 'Streams with -Wait' {
        ($source | Start-Activity 'first').Stop()
        (Receive-OtelData -Wait | Select-Object -First 1).Name | Should -Be 'first'
    }

    It 'Discards the oldest items and warns when the buffer is full' {
        foreach ($i in 1..10003) { $source.StartActivity("n$i").Stop() }
        $items = Receive-OtelData -WarningVariable warning -WarningAction SilentlyContinue
        $items.Count | Should -Be 10000
        $items[0].Name | Should -Be 'n4'
        $warning | Should -BeLike '3 items were discarded*'
    }
}

Describe 'Add-HttpClientInstrumentation' -Tag @('unit', 'trace') {
    BeforeAll {
        $null = Receive-OtelData

        # Nothing listens on port 1. A failed request is recorded as well.
        function Send-Request ($Path) {
            foreach ($item in $Path) {
                try { Invoke-WebRequest "http://127.0.0.1:1/$item" -TimeoutSec 5 } catch { $null = $_ }
            }
        }
    }

    It 'Records every request without a filter' {
        New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterPowerShell | Start-Tracer
        try { Send-Request 'one', 'two' } finally { Stop-Tracer }
        @(Receive-OtelData -Signal Trace).Count | Should -Be 2
    }

    It 'Passes the request to the filter as <_>, along with variables of the caller' -ForEach '$_', '$this', '$PSItem' {
        $wanted = '*two'
        $filter = [scriptblock]::Create("$_.RequestUri -like `$wanted")
        New-TracerProviderBuilder | Add-HttpClientInstrumentation $filter | Add-ExporterPowerShell | Start-Tracer
        try { Send-Request 'one', 'two' } finally { Stop-Tracer }
        (Receive-OtelData -Signal Trace).Tags['url.full'] | Should -Be 'http://127.0.0.1:1/two'
    }

    It 'Records only the requests that match the filter' {
        New-TracerProviderBuilder | Add-HttpClientInstrumentation { $_.RequestUri -like '*wanted*' } | Add-ExporterPowerShell | Start-Tracer
        try {
            Send-Request 'wanted', 'other'
        }
        finally { Stop-Tracer }

        $spans = @(Receive-OtelData -Signal Trace)
        $spans.Count | Should -Be 1
        $spans[0].Tags['url.full'] | Should -Be 'http://127.0.0.1:1/wanted'
        $spans[0].Kind | Should -Be 'Client'
        $spans[0].Status | Should -Be 'Error'
    }
}

Describe 'Metrics' -Tag @('unit', 'metric') {
    BeforeAll {
        $meter = New-Meter -Name 'pipeline-meter'
        New-MeterProviderBuilder -Meter $meter |
            Add-ResourceConfiguration -ServiceName 'svc' -Attribute @{} |
            Add-ExporterPowerShell |
            Start-Meter
        $null = Receive-OtelData
    }
    AfterAll { if ($global:potel_meter_provider) { Stop-Meter } }

    It 'Adds up a Counter for each set of tags' {
        $counter = $meter | New-MetricInstrument 'jobs' -Unit '{job}' -Description 'Jobs done'
        $counter | Add-MetricMeasurement -Tags @{ queue = 'a' }
        $counter | Add-MetricMeasurement 2 @{ queue = 'a' }
        $counter | Add-MetricMeasurement 5 @{ queue = 'b' }

        $points = Receive-OtelData -Signal Metric | Where-Object Name -EQ 'jobs' | Sort-Object Value
        $points.Value | Should -Be 3, 5
        $points.Tags.queue | Should -Be 'a', 'b'
        $points[0].Type | Should -Be 'Counter'
        $points[0].Unit | Should -Be '{job}'
        $points[0].Description | Should -Be 'Jobs done'
        $points[0].Resource['service.name'] | Should -Be 'svc'
    }

    It 'Rejects a negative Counter value' {
        $counter = $meter | New-MetricInstrument 'positive'
        { $counter | Add-MetricMeasurement -1 } | Should -Throw '*only increase*'
    }

    It 'Records an UpDownCounter and a Gauge' {
        $queue = $meter | New-MetricInstrument 'queue' UpDownCounter
        $temperature = $meter | New-MetricInstrument 'temperature' Gauge
        5, -2 | ForEach-Object { $queue | Add-MetricMeasurement $_ }
        20, -4.5 | ForEach-Object { $temperature | Add-MetricMeasurement $_ }

        $points = Receive-OtelData Metric
        ($points | Where-Object Name -EQ 'queue').Value | Should -Be 3
        ($points | Where-Object Name -EQ 'queue').Type | Should -Be 'UpDownCounter'
        ($points | Where-Object Name -EQ 'temperature').Value | Should -Be -4.5
        ($points | Where-Object Name -EQ 'temperature').Type | Should -Be 'Gauge'
    }

    It 'Records a Histogram with custom boundaries' {
        $histogram = $meter | New-MetricInstrument 'duration' Histogram -Unit s -Boundary 1, 2
        0.5, 1.5, 5 | ForEach-Object { $histogram | Add-MetricMeasurement $_ }

        $point = Receive-OtelData Metric | Where-Object Name -EQ 'duration'
        $point.Value | Should -Be 7
        $point.Count | Should -Be 3
        $point.Min | Should -Be 0.5
        $point.Max | Should -Be 5
        $point.Buckets | ForEach-Object Count | Should -Be 1, 1, 1
        $point.Buckets.UpperBound | Should -Be 1, 2, ([double]::PositiveInfinity)
    }

    It 'Collects the final values on Stop-Meter' {
        $last = $meter | New-MetricInstrument 'last'
        $last | Add-MetricMeasurement 9
        Stop-Meter
        (Receive-OtelData Metric | Where-Object Name -EQ 'last').Value | Should -Be 9
        $global:potel_meter_provider | Should -BeNullOrEmpty
    }

    It 'Collects the metrics built in to .NET' {
        New-MeterProviderBuilder 'System.Runtime' | Add-ExporterPowerShell | Start-Meter
        try { (Receive-OtelData Metric).Name | Should -Contain 'dotnet.process.cpu.count' }
        finally { Stop-Meter }
    }
}

Describe 'Events' -Tag @('unit', 'event') {
    BeforeAll { $null = Receive-OtelData }

    It 'Does nothing without a running Logger' {
        { Write-OtelEvent 'nobody' -ErrorAction Stop } | Should -Not -Throw
        Receive-OtelData Event | Should -BeNullOrEmpty
    }

    It 'Returns events linked to the current activity' {
        $source = New-ActivitySource 'event-test'
        New-TracerProviderBuilder -ActivitySource $source | Start-Tracer
        New-LoggerProviderBuilder | Add-ResourceConfiguration 'svc' @{} | Add-ExporterPowerShell | Start-Logger
        try {
            $activity = $source | Start-Activity 'work'
            Write-OtelEvent 'job.finished' 'Sent {12} messages' @{ count = 12 } -Severity Warning -Source 'mailer'
            $activity.Stop()
            Write-OtelEvent 'plain'
        }
        finally { Stop-Logger; Stop-Tracer }

        $events = Receive-OtelData Event
        $events.Name | Should -Be 'job.finished', 'plain'
        $events[0].Message | Should -Be 'Sent {12} messages'
        $events[0].Tags.count | Should -Be 12
        $events[0].Severity | Should -Be 'Warning'
        $events[0].Source | Should -Be 'mailer'
        $events[0].TraceId | Should -Be $activity.TraceId.ToString()
        $events[0].SpanId | Should -Be $activity.SpanId.ToString()
        $events[0].Resource['service.name'] | Should -Be 'svc'
        $events[1].Message | Should -Be 'plain'
        $events[1].TraceId | Should -BeNullOrEmpty
    }
}

Describe 'Exporter library' -Tag @('unit', 'trace') {
    It 'Keeps the data of separate buffers apart' {
        $buffers = [Potel.TelemetryBuffer]::new(), [Potel.TelemetryBuffer]::new(2)
        $sources = 'library-a', 'library-b' | ForEach-Object { New-ActivitySource $_ }
        $providers = foreach ($i in 0, 1) {
            $builder = New-TracerProviderBuilder -ActivitySource $sources[$i]
            [OpenTelemetry.Trace.TracerProviderBuilderExtensions]::Build([Potel.PowerShellExporterExtensions]::AddPowerShellExporter($builder, $buffers[$i]))
        }
        try {
            ($sources[0] | Start-Activity 'a').Stop()
            1..3 | ForEach-Object { ($sources[1] | Start-Activity "b$_").Stop() }
        }
        finally { $providers.Dispose() }

        $buffers[0].Take().Name | Should -Be 'a'
        $buffers[1].Take().Name | Should -Be 'b2', 'b3'
        $buffers[1].TakeDroppedCount() | Should -Be 1
        Receive-OtelData -Signal Trace | Should -BeNullOrEmpty
    }
}

Describe 'Stop commands' -Tag 'unit' {
    It 'Warns when nothing is running' -ForEach 'Stop-Tracer', 'Stop-Meter', 'Stop-Logger' {
        & $_ -WarningVariable warning -WarningAction SilentlyContinue
        $warning | Should -BeLike 'There is no running*'
    }
}

Describe 'Logger exporters' -Tag @('unit', 'event') {
    It 'Accepts the Console and OTLP exporters' {
        $result = New-LoggerProviderBuilder | Add-ExporterConsole | Add-ExporterOtlpTrace http://logger/
        $result.GetType().FullName | Should -Be 'Potel.EventLoggerBuilder'
    }
}

AfterAll {
    Remove-Module potel
}
