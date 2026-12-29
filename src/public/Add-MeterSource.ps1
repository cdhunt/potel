<#
.SYNOPSIS
    Adds a Meter to a MeterProviderBuilder
.DESCRIPTION
    Adds a Meter to a MeterProviderBuilder. Only metrics from added Meters are collected.
.PARAMETER Name
    Names of the Meters. Wildcards are supported.
.PARAMETER Meter
    A Meter object
.PARAMETER MeterBuilder
    A MeterProviderBuilderBase object
.INPUTS
    Instance of MeterProviderBuilderBase
.OUTPUTS
    MeterProviderBuilderBase
.EXAMPLE
    New-MeterProviderBuilder | Add-MeterSource -Name "MyModule"
.LINK
    New-MeterProviderBuilder
.LINK
    New-Meter
#>
function Add-MeterSource {
    [CmdletBinding(DefaultParameterSetName = "byString")]
    param (
        [Parameter(Mandatory, Position = 0, ParameterSetName = "byString")]
        [string[]]
        $Name,

        [Parameter(Mandatory, Position = 0, ParameterSetName = "byMeter")]
        [System.Diagnostics.Metrics.Meter]
        $Meter,

        [Parameter(Mandatory, Position = 1, ValueFromPipeline)]
        [OpenTelemetry.Metrics.MeterProviderBuilderBase]
        $MeterBuilder
    )

    if ($Meter) { $Name = $Meter.Name }

    $MeterBuilder.AddMeter($Name)
}
