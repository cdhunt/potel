# The Activity Source binds Activities (Spans) to a Tracer.
$activitySource = New-ActivitySource -Name potel-sample

# A Tracer provides the configuration and lifecycle of  your instrumentation.
# The Tracer does nothing itself, but binds inputs and outputs.
New-TracerProviderBuilder |
Add-TracerSource -ActivitySource $activitySource |
Add-ResourceConfiguration -ServiceName potel-sample -Attribute @{"host.name" = $(hostname) } |
Add-HttpClientInstrumentation { $_.RequestUri -like '*google.com*' } |
Add-ExporterOtlpTrace -Endpoint http://localhost:4317 |
Add-ExporterConsole |
Start-Tracer

# Enabled the internal Otel SDK log
$diagConfig = Enable-OtelDiagnosticLog -LogLevel Warning

function Get-SampleSomething {
    [CmdletBinding()]
    param (
        [Parameter(Position = 0)]
        [int]
        $SecondsToWait
    )

    # An Activity defines a unit of work and has a start and a stop.
    # Each Activity is equivalent to an Otel Span.
    $activity = $activitySource | Start-Activity -Name "Get-SampleSomething"

    # Activities have lots of available metadata you can use to enrich your spans.
    $activity | Add-ActivityTag @{'SecondsToWait' = $SecondsToWait }

    # Activity Events are timestamped log entries within an Activity
    $activity | Add-ActivityEvent -Message "About to go to sleep"

    Start-Sleep -Seconds $SecondsToWait

    $activity | Add-ActivityEvent -Message "Finished sleeping"

    Get-Google -Path "/"

    # You can explicitly stop an activity to capture accurate timing
    $activity.Stop()
}

# The TraceActivity attribute starts and stops an Activity for each call, so there is nothing to do in the function itself.
# ActivityTag records the value of a parameter as a tag.
function Get-Google {
    [CmdletBinding()]
    [Potel.TraceActivity()]
    param (
        [Parameter(Position = 0)]
        [Potel.ActivityTag("google.path")]
        [string]
        $Path
    )

    # You can nest Activities. Since "Get-Google" is called while the "Get-SampleSomething" Activity is running it will be a child of "Get-SampleSomething".

    # Calls to methods that are part of HttpClient class will automatically create child spans because we included Add-HttpClientInstrumentation.
    # https://github.com/open-telemetry/opentelemetry-dotnet-contrib/blob/main/src/OpenTelemetry.Instrumentation.Http/README.md
    Invoke-WebRequest -Uri "https://google.com$Path" | Out-Null
}

# This makes the attributes work. Call it after the functions are defined.
Enable-ActivityAttribute -ActivitySource $activitySource
