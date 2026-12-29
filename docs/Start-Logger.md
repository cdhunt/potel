# Start-Logger

Build the logger that Write-OtelEvent sends events to.

## Parameters

### Parameter Set 1

- `[EventLoggerBuilder]` **LoggerProviderBuilder** _A builder from New-LoggerProviderBuilder_ Mandatory, ValueFromPipeline
- `[Switch]` **PassThru** _Send the built LoggerProvider to the pipeline_ 

## Examples

### Example 1



```powershell
New-LoggerProviderBuilder | Add-ExporterConsole | Start-Logger
```

## Links

- [New-LoggerProviderBuilder](New-LoggerProviderBuilder.md)
- [Stop-Logger](Stop-Logger.md)
