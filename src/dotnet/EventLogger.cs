using Microsoft.Extensions.Logging;
using OpenTelemetry;
using OpenTelemetry.Logs;

namespace Potel;

/// <summary>
/// Collects LoggerProvider configuration. The SDK has no public Sdk.CreateLoggerProviderBuilder,
/// so the configuration is replayed when the provider is built.
/// </summary>
public sealed class EventLoggerBuilder
{
    private readonly List<Action<LoggerProviderBuilder>> _configure = [];

    public EventLoggerBuilder Configure(Action<LoggerProviderBuilder> action)
    {
        _configure.Add(action);
        return this;
    }

    public EventLoggerBuilder AddConsoleExporter() => Configure(b => b.AddConsoleExporter());

    public EventLoggerBuilder AddPowerShellExporter(TelemetryBuffer buffer) => Configure(b => b.AddPowerShellExporter(buffer));

    public EventLoggerBuilder ConfigureResource(Action<OpenTelemetry.Resources.ResourceBuilder> action) => Configure(b => b.ConfigureResource(action));

    public EventLogger Build() => new(OpenTelemetrySdk.Create(sdk => sdk.WithLogging(
        builder => _configure.ForEach(action => action(builder)),
        options => options.IncludeFormattedMessage = true)));
}

/// <summary>Writes OpenTelemetry events: log records that have an event name.</summary>
public sealed class EventLogger : IDisposable
{
    private readonly OpenTelemetrySdk _sdk;

    internal EventLogger(OpenTelemetrySdk sdk) => _sdk = sdk;

    public void Write(string source, string name, string message, LogLevel level, System.Collections.IDictionary? attributes) =>
        _sdk.GetLoggerFactory().CreateLogger(source)
            .Log(level, new EventId(0, name), Tags.ToArray(attributes), null, (_, _) => message);

    public bool Shutdown() => _sdk.LoggerProvider.Shutdown();

    public void Dispose() => _sdk.Dispose();
}
