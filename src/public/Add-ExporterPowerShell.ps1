<#
.SYNOPSIS
    Adds an exporter that returns telemetry as PowerShell objects
.DESCRIPTION
    Adds an exporter that keeps telemetry in memory until Receive-OtelData writes it to the pipeline.
.PARAMETER TracerProvider
    Instance of TracerProviderBuilderBase.
.PARAMETER MeterBuilder
    Instance of MeterProviderBuilderBase.
.PARAMETER LoggerBuilder
    Instance of EventLoggerBuilder from New-LoggerProviderBuilder.
.NOTES
    Up to 10,000 items are kept, shared by all signals. The oldest are discarded first.
.EXAMPLE
    New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterPowerShell | Start-Tracer
    Invoke-RestMethod https://example.com
    Receive-OtelData | Sort-Object Duration

    Inspect the requests made by the session.
.LINK
    Receive-OtelData
#>
function Add-ExporterPowerShell {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = "Trace")]
        [OpenTelemetry.Trace.TracerProviderBuilderBase]
        $TracerProvider,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = "Meter")]
        [OpenTelemetry.Metrics.MeterProviderBuilderBase]
        $MeterBuilder,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = "Logger")]
        [Potel.EventLoggerBuilder]
        $LoggerBuilder
    )

    switch ($PSCmdlet.ParameterSetName) {
        'Trace' { [Potel.PowerShellExporterExtensions]::AddPowerShellExporter($TracerProvider, [Potel.SharedBuffer]::Instance) }
        'Meter' { [Potel.PowerShellExporterExtensions]::AddPowerShellExporter($MeterBuilder, [Potel.SharedBuffer]::Instance) }
        'Logger' { $LoggerBuilder.AddPowerShellExporter([Potel.SharedBuffer]::Instance) }
    }
}
