# Add-MeterSource

Adds a Meter to a MeterProviderBuilder. Only metrics from added Meters are collected.

## Parameters

### Parameter Set 1

- `[String[]]` **Name** _Names of the Meters. Wildcards are supported._ Mandatory
- `[MeterProviderBuilderBase]` **MeterBuilder** _A MeterProviderBuilderBase object_ Mandatory, ValueFromPipeline

### Parameter Set 2

- `[Meter]` **Meter** _A Meter object_ Mandatory
- `[MeterProviderBuilderBase]` **MeterBuilder** _A MeterProviderBuilderBase object_ Mandatory, ValueFromPipeline

## Examples

### Example 1



```powershell
New-MeterProviderBuilder | Add-MeterSource -Name "MyModule"
```

## Links

- [New-MeterProviderBuilder](New-MeterProviderBuilder.md)
- [New-Meter](New-Meter.md)

## Outputs

- `MeterProviderBuilderBase`
