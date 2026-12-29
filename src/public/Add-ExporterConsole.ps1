function Add-ExporterConsole {
    <#
	.SYNOPSIS
		Adds a Console Exporter
	.DESCRIPTION
		Adds OpenTelemetry.Exporter.Console
	.PARAMETER TracerProvider
		Instance of TracerProviderBuilderBase.
	.PARAMETER MeterBuilder
		Instance of MeterProviderBuilderBase.
	.PARAMETER LoggerBuilder
		Instance of EventLoggerBuilder from New-LoggerProviderBuilder.
	.INPUTS
		Instance of TracerProviderBuilderBase
	.OUTPUTS
		TracerProviderBuilderBase
	.EXAMPLE
		New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterConsole | Start-Tracer
    .LINK
        New-TracerProviderBuilder
    .LINK
        Add-HttpClientInstrumentation
    .LINK
        Start-Tracer
	#>
    [CmdletBinding()]
    param (
        # Parameter help description
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = "Trace" )]
        [OpenTelemetry.Trace.TracerProviderBuilderBase]
        $TracerProvider,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = "Meter" )]
        [OpenTelemetry.Metrics.MeterProviderBuilderBase]
        $MeterBuilder,

        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = "Logger")]
        [Potel.EventLoggerBuilder]
        $LoggerBuilder
    )

    switch ($PSBoundParameters) {
        { $_.ContainsKey('TracerProvider') } { [OpenTelemetry.Trace.ConsoleExporterHelperExtensions]::AddConsoleExporter($TracerProvider) }
        { $_.ContainsKey('MeterBuilder') } { [OpenTelemetry.Metrics.ConsoleExporterMetricsExtensions]::AddConsoleExporter($MeterBuilder) }
        { $_.ContainsKey('LoggerBuilder') } { $LoggerBuilder.AddConsoleExporter() }
    }

}