# Potel.Exporter.PowerShell

An OpenTelemetry exporter that keeps traces, metrics and events in memory as plain objects until you take them. It is made for binary PowerShell modules, but does not depend on PowerShell. The [potel](https://github.com/cdhunt/potel) module uses it for `Add-ExporterPowerShell`.

Requires .NET 10 or later.

```csharp
using OpenTelemetry;
using OpenTelemetry.Trace;
using Potel;

var buffer = new TelemetryBuffer();
using var provider = Sdk.CreateTracerProviderBuilder()
    .AddSource("MyModule")
    .AddPowerShellExporter(buffer)
    .Build();

// Later, on the pipeline thread, such as in ProcessRecord
foreach (var item in buffer.Take()) WriteObject(item);
```

`AddPowerShellExporter` is also available for `MeterProviderBuilder` and `LoggerProviderBuilder`.

- Exporters run on whichever thread ended the span, and only a running cmdlet may write to a pipeline. That is why the data waits in a buffer.
- Exporters can share a buffer or have one each. `Take("Trace")` leaves the other signals (`Metric`, `Event`) in it.
- Metrics are only read when you call `buffer.CollectMetrics()`, and when their provider shuts down.
- A full buffer discards its oldest items. `TakeDroppedCount()` tells you how many.

## Install

The package is attached to each [GitHub release](https://github.com/cdhunt/potel/releases), not published to nuget.org. Download the `.nupkg` file to a folder and add that folder as a source:

```powershell
dotnet nuget add source C:\path\to\folder --name potel-local
dotnet add package Potel.Exporter.PowerShell
```
