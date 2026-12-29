# Write-OtelEvent

Write a named log record to the running Logger. If an Activity is running, the event is linked to it by trace and span id.

## Parameters

### Parameter Set 1

- `[String]` **Name** _The event name, which identifies the kind of event, such as `job.finished`._ Mandatory
- `[String]` **Message** _A description of this occurrence. Defaults to the event name._ ValueFromPipeline
- `[Hashtable]` **Tags** _A collection of key/value pairs._ 
- `[String]` **Severity** _The severity of the event. Default is `Information`._ 
- `[String]` **Source** _The name of the component that writes the event. Default is `potel`._ 

## Examples

### Example 1



```powershell
Write-OtelEvent "job.finished" "Sent 12 messages" -Tags @{ queue = 'mail'; count = 12 }
```

## Links

- [Start-Logger](Start-Logger.md)
- [Add-ActivityEvent](Add-ActivityEvent.md)

## Notes

Nothing is written if no Logger has been started, so functions can call this unconditionally.

Use Add-ActivityEvent to store a message inside an Activity instead.
