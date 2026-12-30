# Sample.psm1

This is an overly simplified sample module used to explain some of the basic functionality of **potel**.

This sample assumes you have a local instance of Jaeger running to receive trace data. You can start up a server with the following Docker command.

```powershell
docker run --rm --name jaeger `
  -p 16686:16686 `
  -p 4317:4317 `
  -p 4318:4318 `
  -p 5778:5778 `
  -p 9411:9411 `
  jaegertracing/jaeger:2.1.0
```

## Terminology

Here are some terms as documented at [opentelemetry.io/docs/concepts/signals/traces](https://opentelemetry.io/docs/concepts/signals/traces/) and [opentelemetry.io/docs/languages/net/instrumentation/#a-note-on-terminology](https://opentelemetry.io/docs/languages/net/instrumentation/#a-note-on-terminology).

### Tracer

A Tracer creates spans containing more information about what is happening for a given operation, such as a request in a service. Tracers are created from Tracer Providers.

### Tracer Provider

A Tracer Provider is a factory for Tracers. In most applications, a Tracer Provider is initialized once and its lifecycle matches the application's lifecycle.

PowerShell modules and cmdlets don't seamlessly line up with the typical Tracer lifecycle. More on that later.

### Activities (aka Spans)

A span represents a unit of work or operation. Spans are the building blocks of Traces.

### Activity Events (aka Span Events)

An Activity Event can be thought of as a structured log message on an Activity, typically used to denote a meaningful, singular point in time during the Activity's duration.

### Resources

A Resource represents the entity producing telemetry as resource attributes. The `$env:OTEL_RESOURCE_ATTRIBUTES` environment variable can also be used to inject resources into your application.

## How it works

### Set up the Tracer

The Sample module creates a Tracer in `sample.psm1` using the Service Name `potel-sample`. The Service Name is the topmost piece of metadata and should not change if you want to compare traces across time. It also defines an Activity Source named `potel-sample`. The Activity Source and Service Name do not need to be the same. Along with the Service Name, we add a `host.name` Resource Attribute. You can find an Attribute Registry at [opentelemetry.io/docs/specs/semconv/attributes-registry](https://opentelemetry.io/docs/specs/semconv/attributes-registry/).

We attach two Exporters - OtlpTrace and Console. All activities will be sent to both Exporters. The OtlpTrace exporter will send data to Jaeger in this instance and the Console exporter will write output to StdOut.

This sample also uses the [Zero-code instrumentation](https://opentelemetry.io/docs/concepts/instrumentation/zero-code/) for `System.Net.Http.HttpClient`, which will automatically create Activities when methods of `HttpClient` are invoked. In this case, we pass a filter script to only collect requests made to any google.com address.

The Tracer exists globally in the PowerShell session in the current version of **potel**. This brings with it some considerations. Without a filter, the `HttpClient` instrumentation will record every use of `HttpClient` in the PowerShell process. It will also continue to generate new Activities/Spans until `Stop-Tracer` is called or the PowerShell process is stopped.

```powershell
$activitySource = New-ActivitySource -Name potel-sample
New-TracerProviderBuilder |
Add-TracerSource -ActivitySource $activitySource |
Add-ResourceConfiguration -ServiceName potel-sample -Attribute @{"host.name" = $(hostname) } |
Add-HttpClientInstrumentation { $_.RequestUri -like '*google.com*' } |
Add-ExporterOtlpTrace -Endpoint http://localhost:4317 |
Add-ExporterConsole |
Start-Tracer
```

### Record an Activity

`Start-Activity` will create a new Activity instance from the given Activity Source. Remember that the Activity Source is what routes Activities to Tracers and their Exporters.

```powershell
$activity = $activitySource | Start-Activity -Name "Get-SampleSomething"
```

If you create a new Activity while another Activity instance is still in scope you will create a nested Activity.

### Trace a function with attributes

`Get-Google` does not call `Start-Activity`. It has the `[Potel.TraceActivity()]` attribute, and `Enable-ActivityAttribute` at the end of the module starts and stops an Activity for every call. `[Potel.ActivityTag()]` records the value of a parameter.

```powershell
function Get-Google {
    [CmdletBinding()]
    [Potel.TraceActivity()]
    param (
        [Potel.ActivityTag("google.path")]
        [string]
        $Path
    )
    ...
}

Enable-ActivityAttribute -ActivitySource $activitySource
```

### Example output

Here is what the data looks like in Jaeger when you import the module `sample.psm1` and invoke `Get-SampleSomething`.

![Jaeger showing a trace with the spans Get-SampleSomething, Get-Google and two GET requests](jaegersample.jpg)

You see nested spans: `Get-SampleSomething` calls `Get-Google`, which makes an HTTP GET request to google.com. The second GET follows a redirect. Within `Get-SampleSomething` you can see the two Events logged, and all spans include the resource attribute `host.name = chunt`.

With HttpClientInstrumentation the GET request will include a standard `traceparent` header, and if that request hits a service that is also reporting OTel traces to the same backend, you should be able to follow the Distributed Trace across multiple services.
