# New-MetricInstrument

Create an instrument that records measurements for one metric. Create each instrument once and reuse it.

## Parameters

### Parameter Set 1

- `[String]` **Name** _The metric name, such as `jobs.completed`._ Mandatory
- `[String]` **Type** _The kind of instrument.
  - Counter: A total that only goes up, such as jobs completed. This is the default value.
  - UpDownCounter: A total that goes up and down, such as items in a queue.
  - Gauge: The latest value of something, such as a temperature.
  - Histogram: The distribution of values, such as durations._ 
- `[String]` **Unit** _The unit of the values, such as `s`, `By` or `{job}`._ 
- `[String]` **Description** _A description of the metric._ 
- `[Double[]]` **Boundary** _The upper bounds of the Histogram buckets, in ascending order. The SDK defaults suit values in milliseconds._ 
- `[Meter]` **Meter** _The Meter that owns the instrument._ Mandatory, ValueFromPipeline

## Examples

### Example 1



```powershell
$jobs = $meter | New-MetricInstrument -Name "jobs.completed" -Unit "{job}"
```
### Example 2



```powershell
$duration = $meter | New-MetricInstrument -Name "job.duration" -Type Histogram -Unit "s" -Boundary 0.1, 0.5, 1, 5, 10
```

## Links

- [New-Meter](New-Meter.md)
- [Add-MetricMeasurement](Add-MetricMeasurement.md)

## Outputs

- `System.Diagnostics.Metrics.Instrument`
