# Add-ExporterPowerShell

Adds an exporter that keeps telemetry in memory until Receive-OtelData writes it to the pipeline.

## Parameters

### Parameter Set 1

- `[TracerProviderBuilderBase]` **TracerProvider** _Instance of TracerProviderBuilderBase._ Mandatory, ValueFromPipeline

### Parameter Set 2

- `[MeterProviderBuilderBase]` **MeterBuilder** _Instance of MeterProviderBuilderBase._ Mandatory, ValueFromPipeline

### Parameter Set 3

- `[EventLoggerBuilder]` **LoggerBuilder** _Instance of EventLoggerBuilder from New-LoggerProviderBuilder._ Mandatory, ValueFromPipeline

## Examples

### Example 1

Inspect the requests made by the session.

```powershell
New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterPowerShell | Start-Tracer
Invoke-RestMethod https://example.com
Receive-OtelData | Sort-Object Duration
```

## Links

- [Receive-OtelData](Receive-OtelData.md)

## Notes

Up to 10,000 items are kept, shared by all signals. The oldest are discarded first.
