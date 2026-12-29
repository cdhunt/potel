# New-LoggerProviderBuilder

Creates a builder for the logger that Write-OtelEvent sends events to. OpenTelemetry events are log records that have a name.

## Parameters


## Examples

### Example 1



```powershell
New-LoggerProviderBuilder | Add-ExporterOtlpTrace http://localhost:4317 | Start-Logger
```

## Links

- [Start-Logger](Start-Logger.md)
- [Write-OtelEvent](Write-OtelEvent.md)
- [https://opentelemetry.io/docs/specs/otel/logs/data-model/#events](https://opentelemetry.io/docs/specs/otel/logs/data-model/#events)

## Outputs

- `Potel.EventLoggerBuilder`
