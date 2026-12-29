<#
.SYNOPSIS
    Stop the Logger
.DESCRIPTION
    Send any remaining data to the exporters and stop the Logger.
.PARAMETER LoggerProvider
    The provider to stop. Defaults to the one most recently started by Start-Logger.
.EXAMPLE
    Stop-Logger
.LINK
    Start-Logger
#>
function Stop-Logger {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0, ValueFromPipeline)]
        [Potel.EventLogger]
        $LoggerProvider = $global:potel_logger_provider
    )

    if ($null -eq $LoggerProvider) {
        Write-Warning "There is no running Logger to stop."
        return
    }

    $result = $LoggerProvider.Shutdown()
    $LoggerProvider.Dispose()

    if ([object]::ReferenceEquals($LoggerProvider, $global:potel_logger_provider)) {
        $global:potel_logger_provider = $null
    }

    if (!$result) {
        Write-Warning "Logger Shutdown operation did not return True"
    }
}
