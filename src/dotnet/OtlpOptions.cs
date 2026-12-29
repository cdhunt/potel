using OpenTelemetry.Exporter;
using OpenTelemetry.Logs;
using OpenTelemetry.Metrics;
using OpenTelemetry.Trace;

namespace Potel;

/// <summary>Builds per-exporter OTLP options so each signal can have its own destination.</summary>
public static class OtlpOptions
{
    public static TracerProviderBuilder AddExporter(TracerProviderBuilder builder, string endpoint, string? headers, int? timeout, string? protocol) =>
        builder.AddOtlpExporter(Create("traces", endpoint, headers, timeout, protocol));

    public static MeterProviderBuilder AddExporter(MeterProviderBuilder builder, string endpoint, string? headers, int? timeout, string? protocol) =>
        builder.AddOtlpExporter(Create("metrics", endpoint, headers, timeout, protocol));

    public static EventLoggerBuilder AddExporter(EventLoggerBuilder builder, string endpoint, string? headers, int? timeout, string? protocol) =>
        builder.Configure(b => b.AddOtlpExporter(Create("logs", endpoint, headers, timeout, protocol)));

    public static Action<OtlpExporterOptions> Create(string signal, string endpoint, string? headers, int? timeout, string? protocol) => options =>
    {
        // Anything not given keeps the value the SDK read from the OTEL_EXPORTER_OTLP_* variables.
        if (!string.IsNullOrEmpty(protocol))
            options.Protocol = protocol == "grpc" ? OtlpExportProtocol.Grpc : OtlpExportProtocol.HttpProtobuf;
        if (!string.IsNullOrEmpty(headers)) options.Headers = headers;
        if (timeout is int ms) options.TimeoutMilliseconds = ms;

        // The SDK only appends the signal path to endpoints that come from the environment.
        var path = "/v1/" + signal;
        if (options.Protocol == OtlpExportProtocol.HttpProtobuf && !endpoint.TrimEnd('/').EndsWith(path, StringComparison.Ordinal))
            endpoint = endpoint.TrimEnd('/') + path;
        options.Endpoint = new Uri(endpoint);
    };
}
