namespace Potel;

/// <summary>
/// Holds exported telemetry until it is taken. Exporters run on whichever thread ended the span or
/// collected the metric, and only a running command may write to a PowerShell pipeline. Thread-safe.
/// </summary>
public sealed class TelemetryBuffer
{
    public const int DefaultCapacity = 10000;

    private readonly LinkedList<TelemetryData> _items = new();
    private readonly List<PowerShellMetricReader> _readers = [];
    private long _dropped;

    /// <param name="capacity">How many items to keep. The oldest are discarded first.</param>
    public TelemetryBuffer(int capacity = DefaultCapacity)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(capacity);
        Capacity = capacity;
    }

    public int Capacity { get; }

    internal void Add(TelemetryData item)
    {
        lock (_items)
        {
            if (_items.Count >= Capacity)
            {
                _items.RemoveFirst();
                _dropped++;
            }
            _items.AddLast(item);
        }
    }

    internal void Register(PowerShellMetricReader reader) { lock (_readers) _readers.Add(reader); }
    internal void Unregister(PowerShellMetricReader reader) { lock (_readers) _readers.Remove(reader); }

    /// <summary>Reads the current value of every metric into the buffer.</summary>
    public void CollectMetrics()
    {
        PowerShellMetricReader[] readers;
        lock (_readers) readers = [.. _readers];
        foreach (var reader in readers) reader.Collect();
    }

    /// <summary>Removes and returns the items of the given signals (Trace, Metric, Event), or all items if none are given. Oldest first.</summary>
    public TelemetryData[] Take(params string[] signals)
    {
        var result = new List<TelemetryData>();
        lock (_items)
        {
            for (var node = _items.First; node is not null;)
            {
                var next = node.Next;
                if (signals.Length == 0 || signals.Contains(node.Value.Signal, StringComparer.OrdinalIgnoreCase))
                {
                    result.Add(node.Value);
                    _items.Remove(node);
                }
                node = next;
            }
        }
        return [.. result];
    }

    /// <summary>Returns how many items were discarded since the last call because the buffer was full.</summary>
    public long TakeDroppedCount() { lock (_items) { var n = _dropped; _dropped = 0; return n; } }
}
