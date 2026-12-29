# Receive-OtelData

Write the telemetry collected by Add-ExporterPowerShell to the pipeline as objects, and remove it from memory.

Activities are available once they have stopped. Metrics are read each time this command runs, and hold the totals since Start-Meter.

## Parameters

### Parameter Set 1

- `[String[]]` **Signal** _The kinds of telemetry to receive. Default is all of them. Other kinds stay in memory._ 
- `[Switch]` **Wait** _Keep writing new traces and events as they arrive, until the command is stopped. Metrics are read every IntervalSeconds._ 
- `[Int32]` **IntervalSeconds** _How often to read metrics with Wait. Default is `10`._ 

## Examples

### Example 1



```powershell
Receive-OtelData -Signal Trace | Where-Object Status -eq Error
```
### Example 2



```powershell
Receive-OtelData -Signal Metric | Select-Object Name, Value, Unit | Export-Csv metrics.csv
```
### Example 3



```powershell
Receive-OtelData -Wait | ForEach-Object { $_ | ConvertTo-Json -Depth 5 -Compress } | Add-Content telemetry.jsonl
```

## Links

- [Add-ExporterPowerShell](Add-ExporterPowerShell.md)

## Outputs

- `Potel.TraceData, Potel.MetricData, Potel.EventData`
