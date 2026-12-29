<#
.SYNOPSIS
    Start the Logger
.DESCRIPTION
    Build the logger that Write-OtelEvent sends events to.
.PARAMETER LoggerProviderBuilder
    A builder from New-LoggerProviderBuilder
.PARAMETER PassThru
    Send the built LoggerProvider to the pipeline
.EXAMPLE
    New-LoggerProviderBuilder | Add-ExporterConsole | Start-Logger
.LINK
    New-LoggerProviderBuilder
.LINK
    Stop-Logger
#>
function Start-Logger {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [Potel.EventLoggerBuilder]
        $LoggerProviderBuilder,

        [Parameter()]
        [switch]$PassThru
    )

    $global:potel_logger_provider = $LoggerProviderBuilder.Build()

    if ($PassThru) {
        Write-Output $global:potel_logger_provider
    }
}
