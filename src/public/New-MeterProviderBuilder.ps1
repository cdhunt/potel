<#
.SYNOPSIS
    Creates new Meter Provider Builder
.DESCRIPTION
    Creates instance of OpenTelemetry.Sdk MeterProviderBuilder
.PARAMETER MeterName
    The names of the Meters to collect. Wildcards are supported.
.PARAMETER Meter
    A Meter to collect.
.INPUTS
    None. You cannot pipe objects to New-MeterProviderBuilder
.OUTPUTS
    MeterProviderBuilder
.EXAMPLE
    $meter = New-Meter "MyModule"
    New-MeterProviderBuilder -Meter $meter | Add-ExporterConsole | Start-Meter
.EXAMPLE
    New-MeterProviderBuilder "System.Net.Http", "System.Runtime" | Add-ExporterPowerShell | Start-Meter

    Collect the metrics that are built in to .NET.
.LINK
    Add-MeterSource
.LINK
    Start-Meter
.LINK
    https://learn.microsoft.com/en-us/dotnet/core/diagnostics/built-in-metrics
#>
function New-MeterProviderBuilder {
    [CmdletBinding(DefaultParameterSetName = "byString")]
    param (
        [Parameter(Position = 0, ParameterSetName = "byString")]
        [string[]]
        $MeterName,

        [Parameter(Mandatory, Position = 0, ParameterSetName = "byMeter")]
        [System.Diagnostics.Metrics.Meter]
        $Meter
    )

    $builder = [OpenTelemetry.Sdk]::CreateMeterProviderBuilder()

    if ($Meter) { $MeterName = $Meter.Name }

    if ($MeterName) {
        $builder | Add-MeterSource -Name $MeterName
    }
    else {
        $builder
    }
}
