<#
.SYNOPSIS
    Stop the Meter
.DESCRIPTION
    Send any remaining data to the exporters and stop the Meter.
.PARAMETER MeterProvider
    The provider to stop. Defaults to the one most recently started by Start-Meter.
.EXAMPLE
    Stop-Meter
.LINK
    Start-Meter
#>
function Stop-Meter {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0, ValueFromPipeline)]
        [OpenTelemetry.Metrics.MeterProvider]
        $MeterProvider = $global:potel_meter_provider
    )

    if ($null -eq $MeterProvider) {
        Write-Warning "There is no running Meter to stop."
        return
    }

    $result = [OpenTelemetry.Metrics.MeterProviderExtensions]::Shutdown($MeterProvider)
    $MeterProvider.Dispose()

    if ([object]::ReferenceEquals($MeterProvider, $global:potel_meter_provider)) {
        $global:potel_meter_provider = $null
    }

    if (!$result) {
        Write-Warning "Meter Shutdown operation did not return True"
    }
}
