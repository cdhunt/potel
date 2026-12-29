<#
.SYNOPSIS
    Stop the Tracer
#>
function Stop-Tracer {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0, ValueFromPipeline)]
        [OpenTelemetry.Trace.TracerProvider]
        $TracerProvider = $global:potel_provider

    )

    if ($null -eq $TracerProvider) {
        Write-Warning "There is no running Tracer to stop."
        return
    }

    $result = [OpenTelemetry.Trace.TracerProviderExtensions]::Shutdown($TracerProvider) # For exporter
    $TracerProvider.Dispose() # For Instrumentation

    if ([object]::ReferenceEquals($TracerProvider, $global:potel_provider)) {
        $global:potel_provider = $null
    }

    if (!$result) {
        Write-Warning "Tracer Shutdown operation did not return True"
    }
}
