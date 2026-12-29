<#
.SYNOPSIS
    Create a metric instrument.
.DESCRIPTION
    Create an instrument that records measurements for one metric. Create each instrument once and reuse it.
.PARAMETER Name
    The metric name, such as `jobs.completed`.
.PARAMETER Type
    The kind of instrument.
      - Counter: A total that only goes up, such as jobs completed. This is the default value.
      - UpDownCounter: A total that goes up and down, such as items in a queue.
      - Gauge: The latest value of something, such as a temperature.
      - Histogram: The distribution of values, such as durations.
.PARAMETER Unit
    The unit of the values, such as `s`, `By` or `{job}`.
.PARAMETER Description
    A description of the metric.
.PARAMETER Boundary
    The upper bounds of the Histogram buckets, in ascending order. The SDK defaults suit values in milliseconds.
.PARAMETER Meter
    The Meter that owns the instrument.
.EXAMPLE
    $jobs = $meter | New-MetricInstrument -Name "jobs.completed" -Unit "{job}"
.EXAMPLE
    $duration = $meter | New-MetricInstrument -Name "job.duration" -Type Histogram -Unit "s" -Boundary 0.1, 0.5, 1, 5, 10
.LINK
    New-Meter
.LINK
    Add-MetricMeasurement
#>
function New-MetricInstrument {
    [CmdletBinding()]
    [OutputType('System.Diagnostics.Metrics.Instrument')]
    param (
        [Parameter(Mandatory, Position = 0)]
        [string]
        $Name,

        [Parameter(Position = 1)]
        [ValidateSet('Counter', 'UpDownCounter', 'Gauge', 'Histogram')]
        [string]
        $Type = 'Counter',

        [Parameter()]
        [string]
        $Unit,

        [Parameter()]
        [string]
        $Description,

        [Parameter()]
        [double[]]
        $Boundary,

        [Parameter(Mandatory, ValueFromPipeline)]
        [System.Diagnostics.Metrics.Meter]
        $Meter
    )

    process {
        if ($Boundary -and $Type -ne 'Histogram') {
            Write-Warning "Boundary only applies to a Histogram and is ignored."
        }

        [Potel.Instruments]::Create($Meter, $Type, $Name, $Unit, $Description, $Boundary)
    }
}
