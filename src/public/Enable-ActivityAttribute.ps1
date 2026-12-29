<#
.SYNOPSIS
    Start an Activity for every function that has the TraceActivity attribute.
.DESCRIPTION
    Find the functions in the calling module that have the `[Potel.TraceActivity()]` attribute, and wrap each one so that every call runs in its own Activity. Call this once, at the end of the module's .psm1 file.

    `[Potel.TraceActivity()]` goes above `param` and accepts `Name`, which defaults to the function name, and `Kind`.

    `[Potel.ActivityTag()]` goes on a parameter and records its value as a tag. Pass a name to use instead of the parameter name, such as `[Potel.ActivityTag('queue.name')]`.
.PARAMETER ActivitySource
    The ActivitySource that starts the activities.
.NOTES
    Only parameters with the ActivityTag attribute are recorded, and only when a value is passed. Default values are not recorded. Values from the pipeline are recorded as a list if there are several, up to 128. PSCredential and SecureString values are never recorded.

    An error that ends the function sets the Activity status to Error. An error written with Write-Error does not.

    Within the function, `[System.Diagnostics.Activity]::Current` is the Activity. Use it with Add-ActivityTag and Add-ActivityEvent.

    The attributes must be available when a function is first used, so load potel first, with `RequiredModules` in the module manifest or Import-Module at the top of the .psm1 file.

    Functions need `[CmdletBinding()]`. Functions with dynamic parameters are not supported.
.EXAMPLE
    function Send-Mail {
        [CmdletBinding()]
        [Potel.TraceActivity(Kind = 'Producer')]
        param (
            [Parameter(Mandatory)]
            [Potel.ActivityTag('queue.name')]
            [string]
            $Queue
        )
        "Sending to $Queue"
    }
    $source = New-ActivitySource -Name "MyModule"
    Enable-ActivityAttribute -ActivitySource $source

    Every call of Send-Mail is an Activity with the tag queue.name.
.LINK
    New-ActivitySource
.LINK
    Start-Activity
#>
function Enable-ActivityAttribute {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [System.Diagnostics.ActivitySource]
        $ActivitySource
    )

    # The module that contains the functions
    $module = $PSCmdlet.SessionState.Module
    if (!$module) {
        $exception = [System.InvalidOperationException]::new("Enable-ActivityAttribute only works in a module. Call it at the end of the .psm1 file.")
        $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new($exception, "NotInModule", "InvalidOperation", $null))
    }

    foreach ($function in & $module { Get-ChildItem function: }) {
        $body = $function.ScriptBlock.Ast.Body
        if ($function.Module -ne $module -or
            !($body.ParamBlock.Attributes.TypeName.Name -match '(^|\.)TraceActivity(Attribute)?$')) {
            continue
        }

        $name = $function.Name
        $trace = $function.ScriptBlock.Attributes | Where-Object { $_ -is [Potel.TraceActivityAttribute] }

        if (!$function.CmdletBinding) {
            Write-Warning "$name is not traced because it does not have [CmdletBinding()]."
            continue
        }
        if ($body.DynamicParamBlock) {
            Write-Warning "$name is not traced because it has dynamic parameters."
            continue
        }

        $tags = @{}
        foreach ($parameter in $function.Parameters.Values) {
            $tag = $parameter.Attributes | Where-Object { $_ -is [Potel.ActivityTagAttribute] }
            if (!$tag) { continue }

            if ($parameter.ParameterType -in [securestring], [pscredential], [securestring[]], [pscredential[]]) {
                Write-Warning "Parameter $($parameter.Name) of $name is not recorded because it holds a secret."
                continue
            }
            $tags[$parameter.Name] = $tag.Name ? $tag.Name : $parameter.Name
        }

        # Copy the parameters without their default values, which only the original function should evaluate.
        $parameters = foreach ($parameter in $body.ParamBlock.Parameters) {
            ($parameter.Attributes.Extent.Text + $parameter.Name.Extent.Text) -join "`n"
        }
        $attributes = $body.ParamBlock.Attributes.Where({ $_.TypeName.Name -notmatch '(^|\.)TraceActivity(Attribute)?$' }).Extent.Text

        $root = $body
        while ($root.Parent) { $root = $root.Parent }
        $usings = $root.UsingStatements.Where({ $_.UsingStatementKind -eq 'Namespace' }).Extent.Text
        $help = $function.ScriptBlock.Ast.GetHelpContent()

        # Updating the function below also changes $function, so make a separate copy of the original for the wrapper to call.
        $definition = [System.Collections.Generic.Dictionary[string, scriptblock]]::new()
        $definition[$name] = $function.ScriptBlock
        $original = { Get-Item -LiteralPath "function:$($args[0])" }.InvokeWithContext($definition, $null, @($name))[0].PSObject.BaseObject

        $command = [Potel.TracedCommand]::new($original, $ActivitySource, ($trace.Name ? $trace.Name : $name), $trace.Kind, $tags)

        $wrapper = @"
$(if ($help) { $help.GetCommentBlock() })

$($usings -join "`n")
$($attributes -join "`n")
param (
$($parameters -join ",`n")
)
begin {
    `$potelTrace = [Potel.TracedCommand]::Start('$($command.Register())', `$PSBoundParameters)
    `$potelCommand = `$potelTrace.Command
    `$potelPipeline = { & `$potelCommand @PSBoundParameters }.GetSteppablePipeline(`$MyInvocation.CommandOrigin)
    `$potelTrace.Begin(`$potelPipeline, `$PSCmdlet)
}
process { `$potelTrace.Process(`$potelPipeline, `$_, `$PSBoundParameters) }
end { `$potelTrace.End(`$potelPipeline) }
clean {
    if (`$potelPipeline) { `$potelPipeline.Clean() }
    if (`$potelTrace) { `$potelTrace.Stop() }
}
"@

        # Update the function instead of replacing it, so that it also works after Export-ModuleMember.
        # Dot-sourcing runs this in the scope of the module, which is where its functions are.
        . $module {
            Set-Item -LiteralPath "function:$($args[0])" -Value ([scriptblock]::Create($args[1])) -Force
        } $name $wrapper
    }
}
