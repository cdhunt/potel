using System.Diagnostics;

namespace Potel;

// Snapshots of telemetry. The SDK reuses Metric and LogRecord instances after an export, so nothing here may refer to them.

public abstract class TelemetryData
{
    public abstract string Signal { get; }
    /// <summary>One line for display, so that mixed signals share the same default columns.</summary>
    public abstract string Summary { get; }
    public required string Name { get; init; }
    public required string Source { get; init; }
    public required DateTimeOffset Timestamp { get; init; }
    public required IReadOnlyDictionary<string, object?> Tags { get; init; }
    public required IReadOnlyDictionary<string, object?> Resource { get; init; }
}

public sealed class TraceData : TelemetryData
{
    public override string Signal => "Trace";
    public override string Summary => $"{Duration.TotalMilliseconds:0.##} ms, {Status}{(StatusDescription is null ? "" : ": " + StatusDescription)}";
    public required string TraceId { get; init; }
    public required string SpanId { get; init; }
    public string? ParentSpanId { get; init; }
    public ActivityKind Kind { get; init; }
    public TimeSpan Duration { get; init; }
    public ActivityStatusCode Status { get; init; }
    public string? StatusDescription { get; init; }
    public required SpanEvent[] Events { get; init; }
    public required SpanLink[] Links { get; init; }
}

public sealed record SpanEvent(string Name, DateTimeOffset Timestamp, IReadOnlyDictionary<string, object?> Tags);

public sealed record SpanLink(string TraceId, string SpanId, IReadOnlyDictionary<string, object?> Tags);

/// <summary>One metric point: a single combination of instrument and tags.</summary>
public sealed class MetricData : TelemetryData
{
    public override string Signal => "Metric";
    public override string Summary => $"{Type} {Value:0.####}{(string.IsNullOrEmpty(Unit) ? "" : " " + Unit)}{(Count is null ? "" : $" in {Count} measurements")}{(Tags.Count == 0 ? "" : " {" + string.Join(", ", Tags.Select(t => $"{t.Key}={t.Value}")) + "}")}";
    public required string Type { get; init; }
    public string? Unit { get; init; }
    public string? Description { get; init; }
    public DateTimeOffset StartTime { get; init; }
    /// <summary>The sum or last value. For a histogram, the sum of all measurements.</summary>
    public double Value { get; init; }
    public long? Count { get; init; }
    public double? Min { get; init; }
    public double? Max { get; init; }
    public HistogramBucketData[]? Buckets { get; init; }
}

public sealed record HistogramBucketData(double UpperBound, long Count);

public sealed class EventData : TelemetryData
{
    public override string Signal => "Event";
    public override string Summary => $"{Severity}: {Message}";
    public required string Severity { get; init; }
    public string? Message { get; init; }
    public string? TraceId { get; init; }
    public string? SpanId { get; init; }
}
