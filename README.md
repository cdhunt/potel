# potel
PowerShell module for collecting and sending Open Telemetry

## CI Status

[![PowerShell](https://github.com/cdhunt/potel/actions/workflows/powershell.yml/badge.svg)](https://github.com/cdhunt/potel/actions/workflows/powershell.yml)

## Install

[powershellgallery.com/packages/potel](https://www.powershellgallery.com/packages/potel)

`Install-Module -Name potel` or `Install-PSResource -Name potel`

## Docs

[Full Docs](docs)

### Getting Started

Requires PowerShell 7.7 or later.

Auto-instrument `HttpClient` calls within the current PowerShell session and send traces to [HoneyComb.io](https://honeycomb.io) and the console.

```powershell
New-TracerProviderBuilder |
    Add-TracerSource -Name "potel" |
    Add-ResourceConfiguration -ServiceName $ExecutionContext.Host.Name -Attribute @{"host.name" = $(hostname)} |
    Add-HttpClientInstrumentation |
    Add-ExporterOtlpTrace -Endpoint https://api.honeycomb.io:443 -Headers @{'x-honeycomb-team'='abc123'} |
    Add-ExporterConsole |
    Start-Tracer
```

### Trace functions with attributes

Mark the functions of your module instead of starting and stopping activities by hand. Load **potel** before your module, for example with `RequiredModules`.

```powershell
function Send-Mail {
    [CmdletBinding()]
    [Potel.TraceActivity()]
    param (
        [Potel.ActivityTag("queue.name")] # recorded as a tag of the activity
        [string]
        $Queue
    )
    "Sending to $Queue"
}

# At the end of the .psm1 file
Enable-ActivityAttribute -ActivitySource (New-ActivitySource -Name "MyModule")
```

The activity also ends when the function fails, and records the error. See [Enable-ActivityAttribute](docs/Enable-ActivityAttribute.md).

### Metrics

Send metrics to Prometheus. The server must be started with `--web.enable-otlp-receiver`.

```powershell
$meter = New-Meter -Name "MyModule"
New-MeterProviderBuilder -Meter $meter |
    Add-ResourceConfiguration -ServiceName "my-service" -Attribute @{"host.name" = $(hostname)} |
    Add-ExporterOtlpTrace -Endpoint http://localhost:9090/api/v1/otlp -Protocol 'http/protobuf' |
    Start-Meter

$jobs = $meter | New-MetricInstrument -Name "jobs.completed" -Type Counter
$jobs | Add-MetricMeasurement 1 -Tags @{ queue = 'mail' }

Stop-Meter # sends anything that is still waiting
```

### Events

OpenTelemetry events are log records with a name. An event written while an Activity is running is linked to it.

```powershell
New-LoggerProviderBuilder | Add-ExporterOtlpTrace -Endpoint http://localhost:4317 | Start-Logger
Write-OtelEvent -Name "job.finished" -Message "Sent 12 messages" -Tags @{ count = 12 }
```

### Telemetry as objects

`Add-ExporterPowerShell` works with traces, metrics and events. It keeps telemetry in memory until `Receive-OtelData` writes it to the pipeline.

```powershell
New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterPowerShell | Start-Tracer
Invoke-RestMethod https://example.com
Receive-OtelData | Sort-Object Duration -Descending | Select-Object Name, Duration, Status
```

See the [sample](samples/) module for a walkthrough of how to instrument your own module.

The [demo](samples/demo/) shows traces, metrics and events in Grafana:

![Grafana dashboard with orders per minute, order duration, events and declined orders](docs/images/grafana-dashboard.png)
