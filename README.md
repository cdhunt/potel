# potel

A PowerShell module for collecting and sending OpenTelemetry traces, metrics and events.

[![Build](https://github.com/cdhunt/potel/actions/workflows/powershell.yml/badge.svg?branch=main)](https://github.com/cdhunt/potel/actions/workflows/powershell.yml)
[![PowerShell Gallery](https://img.shields.io/powershellgallery/v/potel)](https://www.powershellgallery.com/packages/potel)
[![Downloads](https://img.shields.io/powershellgallery/dt/potel)](https://www.powershellgallery.com/packages/potel)

## Install

```powershell
Install-PSResource potel
```

Needs PowerShell 7.7 or later.

## Documentation

The [documentation](docs/README.md) has a page for every command.

## Getting started

Auto-instrument `HttpClient` calls within the current PowerShell session and send traces to [Honeycomb](https://www.honeycomb.io) and the console.

```powershell
New-TracerProviderBuilder |
    Add-TracerSource -Name "potel" |
    Add-ResourceConfiguration -ServiceName $ExecutionContext.Host.Name -Attribute @{"host.name" = $(hostname)} |
    Add-HttpClientInstrumentation |
    Add-ExporterOtlpTrace -Endpoint https://api.honeycomb.io:443 -Headers @{'x-honeycomb-team'='abc123'} |
    Add-ExporterConsole |
    Start-Tracer
```

## Trace functions with attributes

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

## Metrics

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

## Events

OpenTelemetry events are log records with a name. An event written while an Activity is running is linked to it.

```powershell
New-LoggerProviderBuilder | Add-ExporterOtlpTrace -Endpoint http://localhost:4317 | Start-Logger
Write-OtelEvent -Name "job.finished" -Message "Sent 12 messages" -Tags @{ count = 12 }
```

## Telemetry as objects

`Add-ExporterPowerShell` works with traces, metrics and events. It keeps telemetry in memory until `Receive-OtelData` writes it to the pipeline.

```powershell
New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterPowerShell | Start-Tracer
Invoke-RestMethod https://example.com
Receive-OtelData | Sort-Object Duration -Descending | Select-Object Name, Duration, Status
```

## Samples

See the [sample](samples/) module for a walkthrough of how to instrument your own module.

The [demo](samples/demo/) shows traces, metrics and events in Grafana:

![Grafana dashboard with orders per minute, order duration, events and declined orders](docs/images/grafana-dashboard.png)

## Build

```powershell
./build.ps1 Build, Test
```

The module is in `publish/potel`. The build needs PowerShell 7.6 or later and the [.NET SDK](https://dotnet.microsoft.com/download) 10.0 or later. The tests need PowerShell 7.7. The build uses [bob.builder](https://github.com/cdhunt/bob/blob/main/builder/readme.md), and installs it if it is missing.

## Changelog and license

See the [changelog](Changelog.md) for the changes in each version. Licensed under the [Apache License 2.0](LICENSE).
