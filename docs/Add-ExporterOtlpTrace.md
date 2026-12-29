# Add-ExporterOtlpTrace

Adds OpenTelemetry.Exporter.OpenTelemetryProtocol to a Tracer, Meter or Logger. Each exporter keeps its own settings, so every signal can be sent to a different destination.

## Parameters

### Parameter Set 1

- `[TracerProviderBuilderBase]` **TracerProvider** _Instance of TracerProviderBuilderBase._ Mandatory, ValueFromPipeline
- `[String]` **Endpoint** _OTLP endpoint address. With 'http/protobuf' the signal path, such as /v1/traces, is added if it is missing._ Mandatory
- `[Hashtable]` **Headers** _Headers to send_ 
- `[UInt32]` **Timeout** _Send timeout in ms_ 
- `[String]` **Protocol** _'grpc' or 'http/protobuf'. Defaults to $env:OTEL_EXPORTER_OTLP_PROTOCOL, or 'grpc' if that is not set._ 

### Parameter Set 2

- `[MeterProviderBuilderBase]` **MeterBuilder** _Instance of MeterProviderBuilderBase._ Mandatory, ValueFromPipeline
- `[String]` **Endpoint** _OTLP endpoint address. With 'http/protobuf' the signal path, such as /v1/traces, is added if it is missing._ Mandatory
- `[Hashtable]` **Headers** _Headers to send_ 
- `[UInt32]` **Timeout** _Send timeout in ms_ 
- `[String]` **Protocol** _'grpc' or 'http/protobuf'. Defaults to $env:OTEL_EXPORTER_OTLP_PROTOCOL, or 'grpc' if that is not set._ 

### Parameter Set 3

- `[EventLoggerBuilder]` **LoggerBuilder** _Instance of EventLoggerBuilder from New-LoggerProviderBuilder._ Mandatory, ValueFromPipeline
- `[String]` **Endpoint** _OTLP endpoint address. With 'http/protobuf' the signal path, such as /v1/traces, is added if it is missing._ Mandatory
- `[Hashtable]` **Headers** _Headers to send_ 
- `[UInt32]` **Timeout** _Send timeout in ms_ 
- `[String]` **Protocol** _'grpc' or 'http/protobuf'. Defaults to $env:OTEL_EXPORTER_OTLP_PROTOCOL, or 'grpc' if that is not set._ 

## Examples

### Example 1



```powershell
New-TracerProviderBuilder | Add-HttpClientInstrumentation | Add-ExporterOtlpTrace -Endpoint http://localhost:9999 | Start-Tracer
```
### Example 2

Configure the Otlp Exporter for Honeycomb.

```powershell
Add-ExporterOtlpTrace  https://api.honeycomb.io:443 -Headers @{'x-honeycomb-team'='token'}
```
### Example 3

Configure the Otlp Exporter for Dynatrace.

```powershell
Add-ExporterOtlpTrace -Endpoint https://{your-environment-id}.live.dynatrace.com/api/v2/otlp -Headers @{'Authorization'='Api-Token dt.....'} -Protocol 'http/protobuf'
```
### Example 4

Send metrics to a Prometheus server that was started with --web.enable-otlp-receiver.

```powershell
New-MeterProviderBuilder "potel" | Add-ExporterOtlpTrace http://localhost:9090/api/v1/otlp -Protocol 'http/protobuf' | Start-Meter
```

## Links

- [New-TracerProviderBuilder](New-TracerProviderBuilder.md)
- [Add-HttpClientInstrumentation](Add-HttpClientInstrumentation.md)
- [Start-Tracer](Start-Tracer.md)
- [https://docs.honeycomb.io/getting-data-in/opentelemetry-overview/#using-the-honeycomb-opentelemetry-endpoint](https://docs.honeycomb.io/getting-data-in/opentelemetry-overview/#using-the-honeycomb-opentelemetry-endpoint)
- [https://docs.dynatrace.com/docs/extend-dynatrace/opentelemetry/getting-started/otlp-export](https://docs.dynatrace.com/docs/extend-dynatrace/opentelemetry/getting-started/otlp-export)

## Notes

Metrics are sent every 60 seconds and when Stop-Meter is called. Set $env:OTEL_METRIC_EXPORT_INTERVAL (ms) before Start-Meter to change that.

## Outputs

- `TracerProviderBuilderBase`
