<#
.SYNOPSIS
    Record a measurement.
.DESCRIPTION
    Add a value to a Counter or UpDownCounter, set the value of a Gauge, or record a value in a Histogram.
.PARAMETER Value
    The value to record. A Counter does not accept negative values. Default is `1`.
.PARAMETER Tags
    A collection of key/value pairs. Every distinct combination is stored as its own series, so avoid unbounded values such as ids.
.PARAMETER Instrument
    An instrument from New-MetricInstrument.
.EXAMPLE
    $jobs | Add-MetricMeasurement

    Add one to a Counter.
.EXAMPLE
    $duration | Add-MetricMeasurement 2.5 -Tags @{ queue = 'mail' }

    Record a value with a tag.
.LINK
    New-MetricInstrument
#>
function Add-MetricMeasurement {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0)]
        [double]
        $Value = 1,

        [Parameter(Position = 1)]
        [hashtable]
        $Tags,

        [Parameter(Mandatory, ValueFromPipeline)]
        [System.Diagnostics.Metrics.Instrument]
        $Instrument
    )

    process {
        [Potel.Instruments]::Record($Instrument, $Value, $Tags)
    }
}
