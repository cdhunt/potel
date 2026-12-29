# Add-MetricMeasurement

Add a value to a Counter or UpDownCounter, set the value of a Gauge, or record a value in a Histogram.

## Parameters

### Parameter Set 1

- `[Double]` **Value** _The value to record. A Counter does not accept negative values. Default is `1`._ 
- `[Hashtable]` **Tags** _A collection of key/value pairs. Every distinct combination is stored as its own series, so avoid unbounded values such as ids._ 
- `[Instrument]` **Instrument** _An instrument from New-MetricInstrument._ Mandatory, ValueFromPipeline

## Examples

### Example 1

Add one to a Counter.

```powershell
$jobs | Add-MetricMeasurement
```
### Example 2

Record a value with a tag.

```powershell
$duration | Add-MetricMeasurement 2.5 -Tags @{ queue = 'mail' }
```

## Links

- [New-MetricInstrument](New-MetricInstrument.md)
