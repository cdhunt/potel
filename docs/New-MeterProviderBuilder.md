# New-MeterProviderBuilder

Creates instance of OpenTelemetry.Sdk MeterProviderBuilder

## Parameters

### Parameter Set 1

- `[String[]]` **MeterName** _The names of the Meters to collect. Wildcards are supported._ 

### Parameter Set 2

- `[Meter]` **Meter** _A Meter to collect._ Mandatory

## Examples

### Example 1



```powershell
$meter = New-Meter "MyModule"
New-MeterProviderBuilder -Meter $meter | Add-ExporterConsole | Start-Meter
```
### Example 2

Collect the metrics that are built in to .NET.

```powershell
New-MeterProviderBuilder "System.Net.Http", "System.Runtime" | Add-ExporterPowerShell | Start-Meter
```

## Links

- [Add-MeterSource](Add-MeterSource.md)
- [Start-Meter](Start-Meter.md)
- [https://learn.microsoft.com/en-us/dotnet/core/diagnostics/built-in-metrics](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/built-in-metrics)

## Outputs

- `MeterProviderBuilder`
