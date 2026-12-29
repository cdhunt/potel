<#
.SYNOPSIS
    Write collected telemetry to the pipeline.
.DESCRIPTION
    Write the telemetry collected by Add-ExporterPowerShell to the pipeline as objects, and remove it from memory.

    Activities are available once they have stopped. Metrics are read each time this command runs, and hold the totals since Start-Meter.
.PARAMETER Signal
    The kinds of telemetry to receive. Default is all of them. Other kinds stay in memory.
.PARAMETER Wait
    Keep writing new traces and events as they arrive, until the command is stopped. Metrics are read every IntervalSeconds.
.PARAMETER IntervalSeconds
    How often to read metrics with Wait. Default is `10`.
.OUTPUTS
    Potel.TraceData, Potel.MetricData, Potel.EventData
.EXAMPLE
    Receive-OtelData -Signal Trace | Where-Object Status -eq Error
.EXAMPLE
    Receive-OtelData -Signal Metric | Select-Object Name, Value, Unit | Export-Csv metrics.csv
.EXAMPLE
    Receive-OtelData -Wait | ForEach-Object { $_ | ConvertTo-Json -Depth 5 -Compress } | Add-Content telemetry.jsonl
.LINK
    Add-ExporterPowerShell
#>
function Receive-OtelData {
    [CmdletBinding()]
    [OutputType('Potel.TraceData', 'Potel.MetricData', 'Potel.EventData')]
    param (
        [Parameter(Position = 0)]
        [ValidateSet('Trace', 'Metric', 'Event')]
        [string[]]
        $Signal = @('Trace', 'Metric', 'Event'),

        [Parameter()]
        [switch]
        $Wait,

        [Parameter()]
        [ValidateRange(1, 86400)]
        [int]
        $IntervalSeconds = 10
    )

    $nextCollect = [datetime]::MinValue

    do {
        if ($Signal -contains 'Metric' -and [datetime]::UtcNow -ge $nextCollect) {
            [Potel.SharedBuffer]::Instance.CollectMetrics()
            $nextCollect = [datetime]::UtcNow.AddSeconds($IntervalSeconds)
        }

        $dropped = [Potel.SharedBuffer]::Instance.TakeDroppedCount()
        if ($dropped -gt 0) {
            Write-Warning "$dropped items were discarded because more than $([Potel.SharedBuffer]::Instance.Capacity) were waiting to be received."
        }

        [Potel.SharedBuffer]::Instance.Take($Signal)

        if ($Wait) { Start-Sleep -Milliseconds 100 }
    } while ($Wait)
}
