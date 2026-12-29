<#
.SYNOPSIS
    Creates new Logger Provider Builder
.DESCRIPTION
    Creates a builder for the logger that Write-OtelEvent sends events to. OpenTelemetry events are log records that have a name.
.INPUTS
    None. You cannot pipe objects to New-LoggerProviderBuilder
.OUTPUTS
    Potel.EventLoggerBuilder
.EXAMPLE
    New-LoggerProviderBuilder | Add-ExporterOtlpTrace http://localhost:4317 | Start-Logger
.LINK
    Start-Logger
.LINK
    Write-OtelEvent
.LINK
    https://opentelemetry.io/docs/specs/otel/logs/data-model/#events
#>
function New-LoggerProviderBuilder {
    [CmdletBinding()]
    [OutputType('Potel.EventLoggerBuilder')]
    param ()

    [Potel.EventLoggerBuilder]::new()
}
