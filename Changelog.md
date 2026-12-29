# Changelog

<!-- The section for the current major.minor version becomes the release notes on the PowerShell Gallery and GitHub. -->

## 1.0

potel 1.0 covers traces, metrics and events on PowerShell 7.7 and OpenTelemetry 1.22. You can also trace functions with attributes, and get telemetry back as PowerShell objects.

These notes describe changes since 0.3. If you already use 0.4.10, the module's commands are unchanged.

### Breaking changes

#### PowerShell 7.7 is the minimum version

0.3 supported PowerShell 7.4. OpenTelemetry 1.22 needs a .NET library that PowerShell 7.6 and earlier can't load. If you can't upgrade PowerShell yet, stay on 0.3:

```powershell
Install-PSResource potel -Version 0.3.2.12629
```

#### `Add-ExporterOtlpTrace` no longer sets environment variables

It used to store its settings in `OTEL_EXPORTER_OTLP_*` variables, so the endpoint and auth headers of one exporter carried over to the next. Each exporter now keeps its own settings.

**What to do:** pass `-Endpoint`, `-Headers`, `-Timeout` and `-Protocol` to every exporter that needs them. If other code in the session relied on potel setting the variables, set them yourself. potel still uses variables you set for anything you don't pass as a parameter.

#### `Add-HttpClientInstrumentation` filters run in their own runspace

- Variables used in `-RequestFilter` are copied when you run the command. Changing them later has no effect on the filter.
- Functions defined in your session aren't available in the filter.

**What to do:** set variables before calling `Add-HttpClientInstrumentation`, and put any logic from your own functions directly in the filter.

### New

- **Trace functions with attributes.** Mark a function with `[Potel.TraceActivity()]`, and the parameters to record with `[Potel.ActivityTag()]`. Then call [`Enable-ActivityAttribute`](https://github.com/cdhunt/potel/blob/v1.0.2/docs/Enable-ActivityAttribute.md) at the end of your module.
- **Metrics:** `New-Meter`, `New-MetricInstrument`, `Add-MetricMeasurement`, `New-MeterProviderBuilder`, `Add-MeterSource`, `Start-Meter` and `Stop-Meter`.
- **Events:** `New-LoggerProviderBuilder`, `Start-Logger`, `Stop-Logger` and `Write-OtelEvent`. Events are linked to the running activity.
- **Telemetry as objects:** `Add-ExporterPowerShell` collects telemetry in memory, and `Receive-OtelData` writes it to the pipeline.
- **Exporter library for C#:** `Potel.Exporter.PowerShell` is the same exporter as a NuGet package, attached to the [GitHub releases](https://github.com/cdhunt/potel/releases).
- **Grafana demo:** a [sample module and dashboard](https://github.com/cdhunt/potel/tree/v1.0.2/samples/demo) that run in Docker.

`Add-ExporterConsole`, `Add-ExporterOtlpTrace` and `Add-ResourceConfiguration` now work with traces, metrics and events.

### Fixed

- `Add-ActivityTag`, `Add-ActivityEvent` and `Set-ActivityStatus` no longer fail when `Start-Activity` returns nothing because no tracer is listening.
- `Add-ActivityTag` returns the activity once, not once per tag.
- `Stop-Tracer` shows a warning instead of an error when no tracer is running.

## 0.3

- `Add-HttpClientInstrumentation` can filter requests with `-RequestFilter`, and record exceptions with `-RecordException`.

## v0.1.21

- [f62dd7f](https://github.com/cdhunt/potel/commit/f62dd7fb2dadacc747dd1974f491db5941cad113) Fixes some parameter names

## v0.1.20

- [e4092f7](https://github.com/cdhunt/potel/commit/e4092f7d5bbd891e10c4968db2ab5498d85602ff) Attempt to green the build
