<#
These tests send data to real servers and read it back. Each one is skipped unless its variables are set:

  POTEL_TEST_TEMPO_OTLP    OTLP gRPC endpoint of Tempo, such as http://localhost:4317
  POTEL_TEST_TEMPO         Tempo API, such as http://localhost:3200
  POTEL_TEST_PROMETHEUS    Prometheus started with --web.enable-otlp-receiver, such as http://localhost:9090
#>
BeforeAll {
    Import-Module $PSScriptRoot/../publish/potel/potel.psd1 -Force

    function Wait-Result ([scriptblock]$Query) {
        $deadline = [datetime]::UtcNow.AddSeconds(30)
        do {
            try { $result = & $Query } catch { $result = $null }
            if ($result) { return $result }
            Start-Sleep -Milliseconds 500
        } while ([datetime]::UtcNow -lt $deadline)
    }
}

Describe 'Tempo' -Tag @('integration', 'trace') -Skip:(!$env:POTEL_TEST_TEMPO_OTLP -or !$env:POTEL_TEST_TEMPO) {
    It 'Stores nested activities' {
        $source = New-ActivitySource 'potel-integration'
        New-TracerProviderBuilder -ActivitySource $source |
            Add-ResourceConfiguration 'potel-integration' @{ 'host.name' = 'test' } |
            Add-ExporterOtlpTrace $env:POTEL_TEST_TEMPO_OTLP |
            Start-Tracer
        $parent = $source | Start-Activity 'parent'
        $child = $source | Start-Activity 'child'
        $null = $child | Add-ActivityTag @{ answer = 42 } | Add-ActivityEvent 'happened'
        $child.Stop(); $parent.Stop()
        Stop-Tracer

        $trace = Wait-Result { Invoke-RestMethod "$env:POTEL_TEST_TEMPO/api/traces/$($parent.TraceId)" }
        $json = $trace | ConvertTo-Json -Depth 20
        $spans = @($trace.batches.scopeSpans.spans)
        $spans.name | Sort-Object | Should -Be 'child', 'parent'
        ($spans | Where-Object name -EQ 'child').events.name | Should -Be 'happened'
        $json | Should -Match 'potel-integration'
        $json | Should -Match '"answer"'
    }
}

Describe 'Prometheus' -Tag @('integration', 'metric') -Skip:(!$env:POTEL_TEST_PROMETHEUS) {
    It 'Stores a counter and a histogram' {
        $run = [guid]::NewGuid().ToString('n')
        $meter = New-Meter 'potel-integration'
        New-MeterProviderBuilder -Meter $meter |
            Add-ResourceConfiguration 'potel-integration' @{} |
            Add-ExporterOtlpTrace "$env:POTEL_TEST_PROMETHEUS/api/v1/otlp" -Protocol 'http/protobuf' |
            Start-Meter
        $meter | New-MetricInstrument 'potel.jobs' | Add-MetricMeasurement 7 @{ run = $run }
        $histogram = $meter | New-MetricInstrument 'potel.duration' Histogram -Unit s -Boundary 1, 2
        0.5, 5 | ForEach-Object { $histogram | Add-MetricMeasurement $_ @{ run = $run } }
        Stop-Meter

        $series = Wait-Result {
            (Invoke-RestMethod "$env:POTEL_TEST_PROMETHEUS/api/v1/query" -Body @{ query = "{run=`"$run`"}" }).data.result
        }
        $value = @{}
        $series | ForEach-Object { $value["$($_.metric.__name__)$($_.metric.le)"] = $_.value[1] }
        $value['potel_jobs_total'] | Should -Be 7
        $value['potel_duration_seconds_count'] | Should -Be 2
        $value['potel_duration_seconds_sum'] | Should -Be 5.5
        $value['potel_duration_seconds_bucket1.0'] ?? $value['potel_duration_seconds_bucket1'] | Should -Be 1
    }
}

AfterAll {
    Remove-Module potel
}
