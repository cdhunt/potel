# Add-ExporterConsole

Adds OpenTelemetry.Exporter.Console

## Parameters

### Parameter Set 1

- `[TracerProviderBuilderBase]` **TracerProvider** _Instance of TracerProviderBuilderBase._ Mandatory, ValueFromPipeline

### Parameter Set 2

- `[MeterProviderBuilderBase]` **MeterBuilder** _Instance of MeterProviderBuilderBase._ Mandatory, ValueFromPipeline

### Parameter Set 3

- `[EventLoggerBuilder]` **LoggerBuilder** _Instance of EventLoggerBuilder from New-LoggerProviderBuilder._ Mandatory, ValueFromPipeline

## Examples

### Example 1



```powershell
New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterConsole | Start-Tracer
```

## Links

- [New-TracerProviderBuilder](New-TracerProviderBuilder.md)
- [Add-HttpClientInstrumentation](Add-HttpClientInstrumentation.md)
- [Start-Tracer](Start-Tracer.md)

## Outputs

- `TracerProviderBuilderBase`
