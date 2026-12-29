using System.Collections;
using System.Diagnostics.Metrics;
using System.Management.Automation;

namespace Potel;

internal static class Tags
{
    public static KeyValuePair<string, object?>[] ToArray(IDictionary? tags)
    {
        if (tags is null) return [];
        var result = new List<KeyValuePair<string, object?>>(tags.Count);
        foreach (DictionaryEntry entry in tags)
            result.Add(new(entry.Key.ToString()!, entry.Value is PSObject o ? o.BaseObject : entry.Value));
        return [.. result];
    }
}

/// <summary>Creates and records to instruments without PowerShell having to resolve generic and span overloads.</summary>
public static class Instruments
{
    public static Instrument Create(Meter meter, string type, string name, string? unit, string? description, double[]? boundaries) => type switch
    {
        "Counter" => meter.CreateCounter<double>(name, unit, description),
        "UpDownCounter" => meter.CreateUpDownCounter<double>(name, unit, description),
        "Gauge" => meter.CreateGauge<double>(name, unit, description),
        "Histogram" => meter.CreateHistogram(name, unit, description, null,
            boundaries is null ? null : new InstrumentAdvice<double> { HistogramBucketBoundaries = boundaries }),
        _ => throw new ArgumentException($"Unknown instrument type '{type}'.", nameof(type)),
    };

    public static void Record(Instrument instrument, double value, IDictionary? tags)
    {
        var tagArray = Tags.ToArray(tags);
        switch (instrument)
        {
            case Counter<double> counter:
                if (value < 0) throw new ArgumentOutOfRangeException(nameof(value), "A Counter can only increase. Use an UpDownCounter.");
                counter.Add(value, tagArray);
                break;
            case UpDownCounter<double> upDown: upDown.Add(value, tagArray); break;
            case Gauge<double> gauge: gauge.Record(value, tagArray); break;
            case Histogram<double> histogram: histogram.Record(value, tagArray); break;
            default: throw new ArgumentException($"Unsupported instrument {instrument.GetType()}. Create it with New-MetricInstrument.", nameof(instrument));
        }
    }
}
