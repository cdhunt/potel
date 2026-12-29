# Start-Meter

Build the MeterProvider and start collecting metrics.

## Parameters

### Parameter Set 1

- `[MeterProviderBuilderBase]` **MeterProviderBuilder** _A builder from New-MeterProviderBuilder_ Mandatory, ValueFromPipeline
- `[Switch]` **PassThru** _Send the built MeterProvider to the pipeline_ 

## Examples

### Example 1



```powershell
New-MeterProviderBuilder | Add-ExporterConsole | Start-Meter
```

## Links

- [New-MeterProviderBuilder](New-MeterProviderBuilder.md)
- [Stop-Meter](Stop-Meter.md)
