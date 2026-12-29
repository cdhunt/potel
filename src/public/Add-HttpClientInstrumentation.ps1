<#
.SYNOPSIS
	Adds Http Client Instrumentation.
.DESCRIPTION
	Adds Http Client Instrumentation.
.PARAMETER TracerProvider
	Instance of TracerProviderBuilderBase.
.PARAMETER RequestFilter
    A filter function that determines whether or not to collect telemetry on a per request basis. Must return a `[bool]` and act on an instance of `[Net.Http.HttpRequestMessage]`.
.PARAMETER RecordException
    Indicating whether exception will be recorded ActivityEvent or not. This instrumentation automatically sets Activity Status to Error if the Http StatusCode is >= 400. Additionally, `RecordException` feature may be turned on, to store the exception to the Activity itself as ActivityEvent.
.NOTES
    The filter runs in a separate runspace. Variables it uses are copied when this command runs, so later changes to them have no effect, and functions defined in the session are not available.
.INPUTS
	Instance of TracerProviderBuilderBase
.OUTPUTS
	TracerProviderBuilderBase
.EXAMPLE
	New-TracerProviderBuilder | Add-HttpClientInstrumentation

    Enabled the zero-code instrumentation of System.Net.Http.HttpClient methods.
.EXAMPLE
	New-TracerProviderBuilder | Add-HttpClientInstrumentation { $_.Method -eq 'Get' }

    Only collect web requests with a `Method` of `Get`.
.EXAMPLE
	New-TracerProviderBuilder | Add-HttpClientInstrumentation  { $this.RequestUri -like '*google.com*' }

    Only collect web requests sent to the "google.com" domain.
.LINK
	New-TracerProviderBuilder
.LINK
	https://github.com/open-telemetry/opentelemetry-dotnet-contrib/blob/main/src/OpenTelemetry.Instrumentation.Http/README.md
.LINK
    https://learn.microsoft.com/en-us/dotnet/api/system.net.http.httprequestmessage?view=netstandard-2.1#properties
#>
function Add-HttpClientInstrumentation {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, Position = 1, ValueFromPipeline)]
        [OpenTelemetry.Trace.TracerProviderBuilderBase]
        $TracerProvider,

        [Parameter(Position = 0)]
        [scriptblock]
        $RequestFilter,

        [Parameter()]
        [switch]
        $RecordException
    )

    # The filter runs in another runspace, so give it the values of the variables it uses.
    $variables = @{}
    if ($RequestFilter) {
        $RequestFilter.Ast.FindAll({ $args[0] -is [System.Management.Automation.Language.VariableExpressionAst] }, $true) |
            ForEach-Object { $_.VariablePath.UserPath -replace '^(global|script|local|private):' } |
            Where-Object { $_ -notin '_', 'this', 'PSItem', 'true', 'false', 'null' } |
            Sort-Object -Unique |
            ForEach-Object {
                $variable = $PSCmdlet.SessionState.PSVariable.Get($_)
                if ($variable -and !($variable.Options -band [System.Management.Automation.ScopedItemOptions]'ReadOnly, Constant')) {
                    $variables[$_] = $variable.Value
                }
            }
    }

    [Potel.HttpInstrumentation]::Add($TracerProvider, "$RequestFilter", $variables, $RecordException)
}
