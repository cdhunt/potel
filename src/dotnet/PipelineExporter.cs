using System.Diagnostics;
using OpenTelemetry;
using OpenTelemetry.Logs;
using OpenTelemetry.Metrics;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;

namespace Potel;

/// <summary>
/// Holds exported telemetry until Receive-OtelData writes it to the pipeline. Exporters run on
/// whichever thread ended the span or collected the metric, and only a running command may write to a pipeline.
/// </summary>
public static class PipelineBuffer
{
    public const int Capacity = 10000;

    private static readonly LinkedList<TelemetryData> Items = new();
    private static readonly List<PipelineMetricReader> Readers = [];
    private static long _dropped;

    internal static void Add(TelemetryData item)
    {
        lock (Items)
        {
            if (Items.Count >= Capacity)
            {
                Items.RemoveFirst();
                _dropped++;
            }
            Items.AddLast(item);
        }
    }

    internal static void Register(PipelineMetricReader reader) { lock (Readers) Readers.Add(reader); }
    internal static void Unregister(PipelineMetricReader reader) { lock (Readers) Readers.Remove(reader); }

    /// <summary>Reads the current value of every metric into the buffer.</summary>
    public static void CollectMetrics()
    {
        PipelineMetricReader[] readers;
        lock (Readers) readers = [.. Readers];
        foreach (var reader in readers) reader.Collect();
    }

    /// <summary>Removes and returns the buffered items for the given signals, oldest first.</summary>
    public static TelemetryData[] Take(string[] signals)
    {
        var result = new List<TelemetryData>();
        lock (Items)
        {
            for (var node = Items.First; node is not null;)
            {
                var next = node.Next;
                if (signals.Contains(node.Value.Signal, StringComparer.OrdinalIgnoreCase))
                {
                    result.Add(node.Value);
                    Items.Remove(node);
                }
                node = next;
            }
        }
        return [.. result];
    }

    /// <summary>Returns how many items were discarded since the last call because the buffer was full.</summary>
    public static long TakeDroppedCount() { lock (Items) { var n = _dropped; _dropped = 0; return n; } }
}

public static class PipelineExporterExtensions
{
    public static TracerProviderBuilder AddPipelineExporter(TracerProviderBuilder builder) =>
        builder.AddProcessor(new SimpleActivityExportProcessor(new PipelineTraceExporter()));

    public static MeterProviderBuilder AddPipelineExporter(MeterProviderBuilder builder) =>
        builder.AddReader(new PipelineMetricReader());

    public static LoggerProviderBuilder AddPipelineExporter(LoggerProviderBuilder builder) =>
        builder.AddProcessor(new SimpleLogRecordExportProcessor(new PipelineEventExporter()));
}

internal static class Snapshot
{
    public static Dictionary<string, object?> Of(IEnumerable<KeyValuePair<string, object?>>? pairs)
    {
        var result = new Dictionary<string, object?>();
        foreach (var pair in pairs ?? []) result[pair.Key] = pair.Value;
        return result;
    }

    public static Dictionary<string, object?> Of(Resource? resource) =>
        Of(resource?.Attributes.Select(a => new KeyValuePair<string, object?>(a.Key, a.Value)));
}

internal sealed class PipelineTraceExporter : BaseExporter<Activity>
{
    public override ExportResult Export(in Batch<Activity> batch)
    {
        var resource = Snapshot.Of(ParentProvider?.GetResource());
        foreach (var activity in batch)
        {
            PipelineBuffer.Add(new TraceData
            {
                Name = activity.DisplayName,
                Source = activity.Source.Name,
                Timestamp = activity.StartTimeUtc,
                Tags = Snapshot.Of(activity.TagObjects),
                Resource = resource,
                TraceId = activity.TraceId.ToString(),
                SpanId = activity.SpanId.ToString(),
                ParentSpanId = activity.ParentSpanId == default ? null : activity.ParentSpanId.ToString(),
                Kind = activity.Kind,
                Duration = activity.Duration,
                Status = activity.Status,
                StatusDescription = activity.StatusDescription,
                Events = [.. activity.Events.Select(e => new SpanEvent(e.Name, e.Timestamp, Snapshot.Of(e.Tags)))],
                Links = [.. activity.Links.Select(l => new SpanLink(l.Context.TraceId.ToString(), l.Context.SpanId.ToString(), Snapshot.Of(l.Tags)))],
            });
        }
        return ExportResult.Success;
    }
}

internal sealed class PipelineMetricReader : BaseExportingMetricReader
{
    public PipelineMetricReader() : base(new PipelineMetricExporter()) => PipelineBuffer.Register(this);

    protected override void Dispose(bool disposing)
    {
        PipelineBuffer.Unregister(this);
        base.Dispose(disposing);
    }
}

internal sealed class PipelineMetricExporter : BaseExporter<Metric>
{
    public override ExportResult Export(in Batch<Metric> batch)
    {
        var resource = Snapshot.Of(ParentProvider?.GetResource());
        foreach (var metric in batch)
        {
            foreach (ref readonly var point in metric.GetMetricPoints())
            {
                var tags = new Dictionary<string, object?>();
                foreach (var tag in point.Tags) tags[tag.Key] = tag.Value;

                var isHistogram = metric.MetricType is MetricType.Histogram or MetricType.ExponentialHistogram;
                double? min = null, max = null;
                if (isHistogram && point.TryGetHistogramMinMaxValues(out var low, out var high)) (min, max) = (low, high);

                List<HistogramBucketData>? buckets = null;
                if (metric.MetricType == MetricType.Histogram)
                {
                    buckets = [];
                    foreach (var bucket in point.GetHistogramBuckets()) buckets.Add(new(bucket.ExplicitBound, bucket.BucketCount));
                }

                PipelineBuffer.Add(new MetricData
                {
                    Name = metric.Name,
                    Source = metric.MeterName,
                    Timestamp = point.EndTime,
                    StartTime = point.StartTime,
                    Tags = tags,
                    Resource = resource,
                    Type = metric.MetricType switch
                    {
                        MetricType.LongSum or MetricType.DoubleSum => "Counter",
                        MetricType.LongSumNonMonotonic or MetricType.DoubleSumNonMonotonic => "UpDownCounter",
                        MetricType.LongGauge or MetricType.DoubleGauge => "Gauge",
                        _ => "Histogram",
                    },
                    Unit = metric.Unit,
                    Description = metric.Description,
                    Value = metric.MetricType switch
                    {
                        MetricType.LongSum or MetricType.LongSumNonMonotonic => point.GetSumLong(),
                        MetricType.DoubleSum or MetricType.DoubleSumNonMonotonic => point.GetSumDouble(),
                        MetricType.LongGauge => point.GetGaugeLastValueLong(),
                        MetricType.DoubleGauge => point.GetGaugeLastValueDouble(),
                        _ => point.GetHistogramSum(),
                    },
                    Count = isHistogram ? point.GetHistogramCount() : null,
                    Min = min,
                    Max = max,
                    Buckets = buckets?.ToArray(),
                });
            }
        }
        return ExportResult.Success;
    }
}

internal sealed class PipelineEventExporter : BaseExporter<LogRecord>
{
    public override ExportResult Export(in Batch<LogRecord> batch)
    {
        var resource = Snapshot.Of(ParentProvider?.GetResource());
        foreach (var record in batch)
        {
            PipelineBuffer.Add(new EventData
            {
                Name = record.EventId.Name ?? string.Empty,
                Source = record.CategoryName ?? string.Empty,
                Timestamp = record.Timestamp,
                Tags = Snapshot.Of(record.Attributes),
                Resource = resource,
                Severity = record.LogLevel.ToString(),
                Message = record.FormattedMessage ?? record.Body,
                TraceId = record.TraceId == default ? null : record.TraceId.ToString(),
                SpanId = record.SpanId == default ? null : record.SpanId.ToString(),
            });
        }
        return ExportResult.Success;
    }
}
