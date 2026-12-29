<#
.SYNOPSIS
    Create an instance of Meter.
.DESCRIPTION
    Create an instance of Meter. A Meter creates the instruments that record measurements.
.PARAMETER Name
    The Meter name. Pass the same name to New-MeterProviderBuilder or Add-MeterSource to collect its metrics.
.PARAMETER Version
    The version parameter is optional.
.EXAMPLE
    $meter = New-Meter -Name "MyModule"
.LINK
    New-MetricInstrument
.LINK
    Add-MeterSource
.LINK
    https://learn.microsoft.com/en-us/dotnet/core/diagnostics/metrics-instrumentation
#>
function New-Meter {
    [CmdletBinding()]
    [OutputType('System.Diagnostics.Metrics.Meter')]
    param (
        [Parameter(Mandatory, Position = 0)]
        [string]
        $Name,

        [Parameter(Position = 1)]
        [string]
        $Version = [string]::Empty
    )

    [System.Diagnostics.Metrics.Meter]::new($Name, $Version)
}
