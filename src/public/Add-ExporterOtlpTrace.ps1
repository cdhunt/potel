function Add-ExporterOtlpTrace {
    <#
	.SYNOPSIS
		Adds an OTLP Exporter
	.DESCRIPTION
		Adds OpenTelemetry.Exporter.OpenTelemetryProtocol to a Tracer, Meter or Logger. Each exporter keeps its own settings, so every signal can be sent to a different destination.
	.PARAMETER TracerProvider
		Instance of TracerProviderBuilderBase.
	.PARAMETER MeterBuilder
		Instance of MeterProviderBuilderBase.
    .PARAMETER LoggerBuilder
        Instance of EventLoggerBuilder from New-LoggerProviderBuilder.
    .PARAMETER Endpoint
        OTLP endpoint address. With 'http/protobuf' the signal path, such as /v1/traces, is added if it is missing.
    .PARAMETER Headers
        Headers to send
    .PARAMETER Timeout
        Send timeout in ms
    .PARAMETER Protocol
        'grpc' or 'http/protobuf'. Defaults to $env:OTEL_EXPORTER_OTLP_PROTOCOL, or 'grpc' if that is not set.
	.INPUTS
		Instance of TracerProviderBuilderBase
	.OUTPUTS
		TracerProviderBuilderBase
	.EXAMPLE
		New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterOtlpTrace -Endpoint http://localhost:9999 | Start-Tracer
    .EXAMPLE
        Add-ExporterOtlpTrace  https://api.honeycomb.io:443 -Headers @{'x-honeycomb-team'='token'}

        Configure the Otlp Exporter for Honeycomb.
    .EXAMPLE
        Add-ExporterOtlpTrace -Endpoint https://{your-environment-id}.live.dynatrace.com/api/v2/otlp -Headers @{'Authorization'='Api-Token dt.....'} -Protocol 'http/protobuf'

        Configure the Otlp Exporter for Dynatrace.
    .EXAMPLE
        New-MeterProviderBuilder "potel" | Add-ExporterOtlpTrace http://localhost:9090/api/v1/otlp -Protocol 'http/protobuf' | Start-Meter

        Send metrics to a Prometheus server that was started with --web.enable-otlp-receiver.
    .NOTES
        Metrics are sent every 60 seconds and when Stop-Meter is called. Set $env:OTEL_METRIC_EXPORT_INTERVAL (ms) before Start-Meter to change that.
    .LINK
        New-TracerProviderBuilder
    .LINK
        Add-HttpClientInstrumentation
    .LINK
        Start-Tracer
    .LINK
        https://docs.honeycomb.io/getting-data-in/opentelemetry-overview/#using-the-honeycomb-opentelemetry-endpoint
    .LINK
        https://docs.dynatrace.com/docs/extend-dynatrace/opentelemetry/getting-started/otlp-export
	#>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = "Trace")]
        [OpenTelemetry.Trace.TracerProviderBuilderBase]
        $TracerProvider,

        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = "Meter" )]
        [OpenTelemetry.Metrics.MeterProviderBuilderBase]
        $MeterBuilder,

        [Parameter(Mandatory, ValueFromPipeline, ParameterSetName = "Logger")]
        [Potel.EventLoggerBuilder]
        $LoggerBuilder,

        [Parameter(Mandatory, Position = 0)]
        [string]
        $Endpoint,

        [Parameter(Position = 1)]
        [hashtable]
        $Headers,

        [Parameter(Position = 2)]
        [uint]
        $Timeout,

        [Parameter(Position = 3)]
        [ValidateSet('grpc', 'http/protobuf')]
        [string]
        $Protocol
    )

    $headerList = if ($Headers) { $Headers.Keys.ForEach({ "$_=$($Headers[$_])" }) -join ',' }
    $timeoutMs = if ($PSBoundParameters.ContainsKey('Timeout')) { [int]$Timeout }
    $builder = switch ($PSCmdlet.ParameterSetName) {
        'Trace' { $TracerProvider }
        'Meter' { $MeterBuilder }
        'Logger' { $LoggerBuilder }
    }

    [Potel.OtlpOptions]::AddExporter($builder, $Endpoint, $headerList, $timeoutMs, $Protocol)
}
