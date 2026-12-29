<#
These tests send data to real servers and read it back. Each one is skipped unless its variables are set:

  POTEL_TEST_TEMPO_OTLP    OTLP gRPC endpoint of Tempo, such as http://localhost:4317
  POTEL_TEST_TEMPO         Tempo API, such as http://localhost:3200
  POTEL_TEST_PROMETHEUS    Prometheus started with --web.enable-otlp-receiver, such as http://localhost:9090
  POTEL_TEST_LOKI          Loki, such as http://localhost:3100

The grafana/otel-lgtm image has all of them. CI runs it as a service container, and ./build.ps1 integration fails if a test is skipped:

  docker run --rm -p 3100:3100 -p 3200:3200 -p 4317:4317 -p 9090:9090 grafana/otel-lgtm:0.44.0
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

Describe 'Orders demo' -Tag @('integration', 'trace', 'metric', 'event') -Skip:(
    !$env:POTEL_TEST_TEMPO_OTLP -or !$env:POTEL_TEST_TEMPO -or !$env:POTEL_TEST_PROMETHEUS -or !$env:POTEL_TEST_LOKI
) {
    BeforeAll {
        # The module from samples/demo, which is traced with attributes. A unique name keeps runs apart.
        $service = "potel-demo-$([guid]::NewGuid().ToString('n'))"
        $savedUrl = $env:POTEL_DEMO_PAYMENT_URL
        $env:POTEL_DEMO_PAYMENT_URL = "$env:POTEL_TEST_PROMETHEUS/-/ready"
        Import-Module $PSScriptRoot/../samples/demo/Orders.psm1 -Force
        $null = Receive-OtelData

        New-TracerProviderBuilder 'potel-demo' | Add-ResourceConfiguration $service @{} | Add-HttpClientInstrumentation |
            Add-ExporterOtlpTrace $env:POTEL_TEST_TEMPO_OTLP | Add-ExporterPowerShell | Start-Tracer
        New-MeterProviderBuilder 'potel-demo' | Add-ResourceConfiguration $service @{} |
            Add-ExporterOtlpTrace "$env:POTEL_TEST_PROMETHEUS/api/v1/otlp" -Protocol 'http/protobuf' | Start-Meter
        New-LoggerProviderBuilder | Add-ResourceConfiguration $service @{} |
            Add-ExporterOtlpTrace "$env:POTEL_TEST_LOKI/otlp" -Protocol 'http/protobuf' | Start-Logger

        # Card numbers that end in 0 are declined
        $errors = foreach ($id in 1..4) {
            try { Submit-Order -Id $id -Item 'mouse', 'cable' -CardNumber "411111111111111$($id % 4)" } catch { "$_" }
        }
        Stop-Logger; Stop-Meter; Stop-Tracer

        $allSpans = Receive-OtelData -Signal Trace
        $orders = $allSpans | Where-Object Name -EQ 'Submit-Order'
        $completed = $orders | Where-Object Status -EQ 'Unset' | Select-Object -First 1
        $declined = $orders | Where-Object Status -EQ 'Error'

        function Get-Span ($TraceId, $Count) {
            Wait-Result {
                $spans = @((Invoke-RestMethod "$env:POTEL_TEST_TEMPO/api/traces/$TraceId").batches.scopeSpans.spans)
                if ($spans.Count -ge $Count) { $spans }
            }
        }
    }
    AfterAll {
        $env:POTEL_DEMO_PAYMENT_URL = $savedUrl
        Remove-Module Orders
    }

    It 'Declines one order and completes the others' {
        $errors | Should -Be 'The card was declined.'
        @($orders).Count | Should -Be 4
        @($declined).Count | Should -Be 1
    }

    It "Does not trace the requests of the exporters" {
        $allSpans.Name | Should -Not -Contain "POST"
    }

    It 'Stores the nested spans of a completed order in Tempo' {
        $spans = Get-Span $completed.TraceId 5
        $spans.name | Sort-Object | Should -Be 'check stock', 'GET', 'send confirmation', 'Submit-Order', 'take payment'
        $root = $spans | Where-Object name -EQ 'Submit-Order'
        $payment = $spans | Where-Object name -EQ 'take payment'
        ($spans | Where-Object name -In 'check stock', 'take payment', 'send confirmation').parentSpanId | Should -Be $root.spanId, $root.spanId, $root.spanId
        ($spans | Where-Object name -EQ 'GET').parentSpanId | Should -Be $payment.spanId
        ($root.attributes | Where-Object key -EQ 'order.items').value.arrayValue.values.stringValue | Should -Be 'mouse', 'cable'
    }

    It 'Stores the error of a declined order in Tempo, without the card number' {
        $spans = Get-Span $declined.TraceId 4
        foreach ($name in 'Submit-Order', 'take payment') {
            $span = $spans | Where-Object name -EQ $name
            $span.status.code | Should -Be 'STATUS_CODE_ERROR'
            $span.status.message | Should -Be 'The card was declined.'
            $span.events.name | Should -Be 'exception'
        }
        $spans | ConvertTo-Json -Depth 20 | Should -Not -Match '4111111'
    }

    It 'Stores the metrics in Prometheus' {
        $series = Wait-Result {
            (Invoke-RestMethod "$env:POTEL_TEST_PROMETHEUS/api/v1/query" -Body @{ query = "{job=`"$service`", __name__=~`"orders_processed_total|order_duration_seconds_count`"}" }).data.result
        }
        $value = @{}
        $series | ForEach-Object { $value["$($_.metric.__name__) $($_.metric.result)".Trim()] = $_.value[1] }
        $value['orders_processed_total completed'] | Should -Be 3
        $value['orders_processed_total declined'] | Should -Be 1
        $value['order_duration_seconds_count'] | Should -Be 4
    }

    It 'Stores the events in Loki, linked to their traces' {
        $streams = Wait-Result {
            $result = (Invoke-RestMethod "$env:POTEL_TEST_LOKI/loki/api/v1/query_range" -Body @{ query = "{service_name=`"$service`"}" }).data.result
            if (($result.values | Measure-Object).Count -ge 4) { $result }
        }
        $warning = $streams | Where-Object { $_.stream.severity_text -eq 'Warning' }
        @($warning).Count | Should -Be 1
        $warning.stream.trace_id | Should -Be $declined.TraceId
        $warning.values[0][1] | Should -Be 'Payment of 25 was declined'
        @($streams | Where-Object { $_.stream.severity_text -eq 'Information' }).Count | Should -Be 3
    }
}
AfterAll {
    Remove-Module potel
}
