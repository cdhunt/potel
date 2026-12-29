<#
.SYNOPSIS
    Write an OpenTelemetry event.
.DESCRIPTION
    Write a named log record to the running Logger. If an Activity is running, the event is linked to it by trace and span id.
.PARAMETER Name
    The event name, which identifies the kind of event, such as `job.finished`.
.PARAMETER Message
    A description of this occurrence. Defaults to the event name.
.PARAMETER Tags
    A collection of key/value pairs.
.PARAMETER Severity
    The severity of the event. Default is `Information`.
.PARAMETER Source
    The name of the component that writes the event. Default is `potel`.
.NOTES
    Nothing is written if no Logger has been started, so functions can call this unconditionally.

    Use Add-ActivityEvent to store a message inside an Activity instead.
.EXAMPLE
    Write-OtelEvent "job.finished" "Sent 12 messages" -Tags @{ queue = 'mail'; count = 12 }
.LINK
    Start-Logger
.LINK
    Add-ActivityEvent
#>
function Write-OtelEvent {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, Position = 0)]
        [string]
        $Name,

        [Parameter(Position = 1, ValueFromPipeline)]
        [string]
        $Message,

        [Parameter(Position = 2)]
        [hashtable]
        $Tags,

        [Parameter()]
        [ValidateSet('Trace', 'Debug', 'Information', 'Warning', 'Error', 'Critical')]
        [string]
        $Severity = 'Information',

        [Parameter()]
        [string]
        $Source = 'potel'
    )

    process {
        if ($null -eq $global:potel_logger_provider) {
            Write-Verbose "No Logger is running. Event '$Name' was not written."
            return
        }

        $body = if ($Message) { $Message } else { $Name }
        $global:potel_logger_provider.Write($Source, $Name, $body, $Severity, $Tags)
    }
}
