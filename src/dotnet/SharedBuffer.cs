namespace Potel;

/// <summary>The buffer behind Add-ExporterPowerShell and Receive-OtelData. It outlives a re-import of the module.</summary>
public static class SharedBuffer
{
    public static TelemetryBuffer Instance { get; } = new();
}
