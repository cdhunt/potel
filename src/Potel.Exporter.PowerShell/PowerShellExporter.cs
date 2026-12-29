using System.Diagnostics;
using OpenTelemetry;
using OpenTelemetry.Logs;
using OpenTelemetry.Metrics;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;

namespace Potel;

public static class PowerShellExporterExtensions
{
    public static TracerProviderBuilder AddPowerShellExporter(this TracerProviderBuilder builder, TelemetryBuffer buffer) =>
        builder.AddProcessor(new SimpleActivityExportProcessor(new PowerShellTraceExporter(buffer)));

    public static MeterProviderBuilder AddPowerShellExporter(this MeterProviderBuilder builder, TelemetryBuffer buffer) =>
        builder.AddReader(new PowerShellMetricReader(buffer));

    public static LoggerProviderBuilder AddPowerShellExporter(this LoggerProviderBuilder builder, TelemetryBuffer buffer) =>
        builder.AddProcessor(new SimpleLogRecordExportProcessor(new PowerShellEventExporter(buffer)));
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

internal sealed class PowerShellTraceExporter(TelemetryBuffer buffer) : BaseExporter<Activity>
{
    public override ExportResult Export(in Batch<Activity> batch)
    {
        var resource = Snapshot.Of(ParentProvider?.GetResource());
        foreach (var activity in batch)
        {
            buffer.Add(new TraceData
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

internal sealed class PowerShellMetricReader : BaseExportingMetricReader
{
    private readonly TelemetryBuffer _buffer;

    public PowerShellMetricReader(TelemetryBuffer buffer) : base(new PowerShellMetricExporter(buffer))
    {
        _buffer = buffer;
        buffer.Register(this);
    }

    protected override void Dispose(bool disposing)
    {
        _buffer.Unregister(this);
        base.Dispose(disposing);
    }
}

internal sealed class PowerShellMetricExporter(TelemetryBuffer buffer) : BaseExporter<Metric>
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

                buffer.Add(new MetricData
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

internal sealed class PowerShellEventExporter(TelemetryBuffer buffer) : BaseExporter<LogRecord>
{
    public override ExportResult Export(in Batch<LogRecord> batch)
    {
        var resource = Snapshot.Of(ParentProvider?.GetResource());
        foreach (var record in batch)
        {
            buffer.Add(new EventData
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
