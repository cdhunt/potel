# New-Meter

Create an instance of Meter. A Meter creates the instruments that record measurements.

## Parameters

### Parameter Set 1

- `[String]` **Name** _The Meter name. Pass the same name to New-MeterProviderBuilder or Add-MeterSource to collect its metrics._ Mandatory
- `[String]` **Version** _The version parameter is optional._ 

## Examples

### Example 1



```powershell
$meter = New-Meter -Name "MyModule"
```

## Links

- [New-MetricInstrument](New-MetricInstrument.md)
- [Add-MeterSource](Add-MeterSource.md)
- [https://learn.microsoft.com/en-us/dotnet/core/diagnostics/metrics-instrumentation](https://learn.microsoft.com/en-us/dotnet/core/diagnostics/metrics-instrumentation)

## Outputs

- `System.Diagnostics.Metrics.Meter`
