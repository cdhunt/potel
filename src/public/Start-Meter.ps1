<#
.SYNOPSIS
    Start the Meter
.DESCRIPTION
    Build the MeterProvider and start collecting metrics.
.PARAMETER MeterProviderBuilder
    A builder from New-MeterProviderBuilder
.PARAMETER PassThru
    Send the built MeterProvider to the pipeline
.EXAMPLE
    New-MeterProviderBuilder | Add-ExporterConsole | Start-Meter
.LINK
    New-MeterProviderBuilder
.LINK
    Stop-Meter
#>
function Start-Meter {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [OpenTelemetry.Metrics.MeterProviderBuilderBase]
        $MeterProviderBuilder,

        [Parameter()]
        [switch]$PassThru
    )

    $global:potel_meter_provider = [OpenTelemetry.Metrics.MeterProviderBuilderExtensions]::Build($MeterProviderBuilder)

    if ($PassThru) {
        Write-Output $global:potel_meter_provider
    }
}
