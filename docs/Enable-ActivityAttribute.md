# Enable-ActivityAttribute

Find the functions in the calling module that have the `[Potel.TraceActivity()]` attribute, and wrap each one so that every call runs in its own Activity. Call this once, at the end of the module's .psm1 file.

`[Potel.TraceActivity()]` goes above `param` and accepts `Name`, which defaults to the function name, and `Kind`.

`[Potel.ActivityTag()]` goes on a parameter and records its value as a tag. Pass a name to use instead of the parameter name, such as `[Potel.ActivityTag('queue.name')]`.

## Parameters

### Parameter Set 1

- `[ActivitySource]` **ActivitySource** _The ActivitySource that starts the activities._ Mandatory, ValueFromPipeline

## Examples

### Example 1

Every call of Send-Mail is an Activity with the tag queue.name.

```powershell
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
```

## Links

- [New-ActivitySource](New-ActivitySource.md)
- [Start-Activity](Start-Activity.md)

## Notes

Only parameters with the ActivityTag attribute are recorded, and only when a value is passed. Default values are not recorded. Values from the pipeline are recorded as a list if there are several, up to 128. PSCredential and SecureString values are never recorded.

An error that ends the function sets the Activity status to Error. An error written with Write-Error does not.

Within the function, `[System.Diagnostics.Activity]::Current` is the Activity. Use it with Add-ActivityTag and Add-ActivityEvent.

The attributes must be available when a function is first used, so load potel first, with `RequiredModules` in the module manifest or Import-Module at the top of the .psm1 file.

Functions need `[CmdletBinding()]`. Functions with dynamic parameters are not supported.
