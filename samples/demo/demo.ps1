<#
.SYNOPSIS
    Processes made-up orders and sends traces, metrics and events to the Grafana stack in this folder.
.PARAMETER Seconds
    How long to run.
.PARAMETER Potel
    The potel module to load, by name or path.
.EXAMPLE
    docker compose up -d --wait
    ./demo.ps1
    docker compose down
#>
[CmdletBinding()]
param (
    [ValidateRange(5, 3600)]
    [int]
    $Seconds = 120,

    [string]
    $Potel = 'potel'
)

$ErrorActionPreference = 'Stop'
$grafana = 'http://127.0.0.1:13000'

Import-Module $Potel
Import-Module $PSScriptRoot/Orders.psm1 -Force

# Stands in for a payment service: any address that answers quickly
$env:POTEL_DEMO_PAYMENT_URL = "http://127.0.0.1:19090/-/ready"
$savedInterval = $env:OTEL_METRIC_EXPORT_INTERVAL
$env:OTEL_METRIC_EXPORT_INTERVAL = 5000 # the default is once a minute
$resource = @{ ServiceName = 'potel-demo'; Attribute = @{ 'deployment.environment.name' = 'demo' } }

# Each signal goes to its own store. Traces are also kept as objects, for the summary at the end.
New-TracerProviderBuilder 'potel-demo' |
    Add-ResourceConfiguration @resource |
    Add-HttpClientInstrumentation |
    Add-ExporterOtlpTrace http://127.0.0.1:14317 |
    Add-ExporterPowerShell |
    Start-Tracer

New-MeterProviderBuilder 'potel-demo' |
    Add-ResourceConfiguration @resource |
    Add-ExporterOtlpTrace http://127.0.0.1:19090/api/v1/otlp -Protocol 'http/protobuf' |
    Start-Meter

New-LoggerProviderBuilder |
    Add-ResourceConfiguration @resource |
    Add-ExporterOtlpTrace http://127.0.0.1:13100/otlp -Protocol 'http/protobuf' |
    Start-Logger

$catalog = 'keyboard', 'mouse', 'monitor', 'cable', 'headset'
$end = [datetime]::UtcNow.AddSeconds($Seconds)
$id = 1000

try {
    while ([datetime]::UtcNow -lt $end) {
        $id++
        $items = $catalog | Get-Random -Count (Get-Random -Minimum 1 -Maximum 4)
        try {
            # Card numbers that end in 0 are declined
            Submit-Order -Id $id -Item $items -CardNumber "411111111111111$($id % 6)"
        }
        catch { Write-Verbose "Order ${id}: $_" }
        Write-Progress -Activity 'Processing orders' -Status "Order $id" -SecondsRemaining ($end - [datetime]::UtcNow).TotalSeconds
        Start-Sleep -Milliseconds (Get-Random -Minimum 100 -Maximum 500)
    }
}
finally {
    Write-Progress -Activity 'Processing orders' -Completed
    Stop-Logger
    Stop-Meter
    Stop-Tracer
    $env:OTEL_METRIC_EXPORT_INTERVAL = $savedInterval
}

$spans = Receive-OtelData -Signal Trace
$spans | Group-Object Name | ForEach-Object {
    [pscustomobject]@{
        Span      = $_.Name
        Count     = $_.Count
        Errors    = @($_.Group | Where-Object Status -EQ Error).Count
        AverageMs = [math]::Round(($_.Group.Duration.TotalMilliseconds | Measure-Object -Average).Average)
    }
} | Sort-Object AverageMs -Descending | Format-Table

# Links to one order that completed and one that was declined
foreach ($status in 'Unset', 'Error') {
    $span = $spans | Where-Object { $_.Name -eq 'Submit-Order' -and $_.Status -eq $status } | Select-Object -Last 1
    if ($span) {
        $panes = @{ demo = @{
                datasource = 'tempo'
                queries    = @(@{ refId = 'A'; datasource = @{ type = 'tempo'; uid = 'tempo' }; queryType = 'traceql'; query = $span.TraceId })
                range      = @{ from = 'now-1h'; to = 'now' }
            }
        } | ConvertTo-Json -Depth 6 -Compress
        "$($status -eq 'Error' ? 'Declined order:  ' : 'Completed order: ') $grafana/explore?schemaVersion=1&orgId=1&panes=$([uri]::EscapeDataString($panes))"
    }
}
"Dashboard:        $grafana/d/potel-demo?from=now-5m&to=now"
