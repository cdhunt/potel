using System.Collections;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Management.Automation;
using System.Management.Automation.Internal;
using System.Security;

namespace Potel;

/// <summary>Marks a function that Enable-ActivityAttribute should start an activity for.</summary>
[AttributeUsage(AttributeTargets.Class)]
public sealed class TraceActivityAttribute : Attribute
{
    /// <summary>The activity name. Defaults to the function name.</summary>
    public string? Name { get; set; }
    public ActivityKind Kind { get; set; } = ActivityKind.Internal;
}

/// <summary>Marks a parameter whose bound value is recorded as a tag of the activity.</summary>
[AttributeUsage(AttributeTargets.Property | AttributeTargets.Field)]
public sealed class ActivityTagAttribute : Attribute
{
    public ActivityTagAttribute() { }
    public ActivityTagAttribute(string name) => Name = name;

    /// <summary>The tag name. Defaults to the parameter name.</summary>
    public string? Name { get; set; }
}

/// <summary>A function that was replaced by a wrapper, together with how to trace it.</summary>
public sealed class TracedCommand(FunctionInfo command, ActivitySource source, string name, ActivityKind kind, IDictionary tags)
{
    private static readonly ConcurrentDictionary<string, TracedCommand> Commands = new();

    internal FunctionInfo Command => command;
    internal ActivitySource Source => source;
    internal string Name => name;
    internal ActivityKind Kind => kind;
    /// <summary>Parameter names and the tag each is recorded as.</summary>
    internal IDictionary Tags => tags;

    /// <summary>Makes the command available to its wrapper and returns the id to look it up by.</summary>
    public string Register()
    {
        var id = Guid.NewGuid().ToString("n");
        Commands[id] = this;
        return id;
    }

    /// <summary>Called by the wrapper when the function is called.</summary>
    public static TracedInvocation Start(string id, IDictionary boundParameters) => new(Commands[id], boundParameters);
}

/// <summary>
/// One call of a traced function. The activity is only current while the function itself runs, so other
/// commands in the same pipeline don't become its children.
/// </summary>
public sealed class TracedInvocation
{
    private const int MaxValues = 128;

    private readonly TracedCommand _command;
    private readonly Activity? _activity;
    // Parameters that were not bound yet when the call began get their values from the pipeline
    private readonly Dictionary<string, List<object>> _pipelineValues = [];

    internal TracedInvocation(TracedCommand command, IDictionary boundParameters)
    {
        _command = command;
        var outer = Activity.Current;
        _activity = command.Source.StartActivity(command.Name, command.Kind);
        Activity.Current = outer;
        if (_activity is null) return;

        foreach (DictionaryEntry tag in command.Tags)
        {
            var parameter = (string)tag.Key;
            if (!boundParameters.Contains(parameter)) _pipelineValues[parameter] = [];
            else if (ToTagValue(boundParameters[parameter]) is { } value) _activity.SetTag((string)tag.Value!, value);
        }
    }

    public FunctionInfo Command => _command.Command;

    public void Begin(SteppablePipeline pipeline, InternalCommand caller) => Run(() => pipeline.Begin(caller));

    public void Process(SteppablePipeline pipeline, object? input, IDictionary boundParameters)
    {
        foreach (var (parameter, values) in _pipelineValues)
        {
            if (values.Count < MaxValues && boundParameters.Contains(parameter) && ToTagValue(boundParameters[parameter]) is { } value)
                values.Add(value);
        }
        Run(() => pipeline.Process(input));
    }

    public void End(SteppablePipeline pipeline) => Run(() => pipeline.End());

    public void Stop()
    {
        if (_activity is null) return;
        foreach (var (parameter, values) in _pipelineValues)
        {
            if (values.Count > 0)
                _activity.SetTag((string)_command.Tags[parameter]!, values.Count == 1 ? values[0] : ToArray(values));
        }
        var outer = Activity.Current;
        _activity.Stop();
        Activity.Current = outer;
    }

    private void Run(Action step)
    {
        if (_activity is null)
        {
            step();
            return;
        }

        var outer = Activity.Current;
        Activity.Current = _activity;
        try
        {
            step();
        }
        // Stopping a pipeline early, such as with Select-Object -First, is not an error
        catch (RuntimeException e) when (e is not PipelineStoppedException)
        {
            var exception = e.ErrorRecord?.Exception ?? e;
            _activity.SetStatus(ActivityStatusCode.Error, exception.Message);
            _activity.AddException(exception);
            throw;
        }
        finally
        {
            Activity.Current = outer;
        }
    }

    /// <summary>Converts a parameter value to a type that OpenTelemetry supports, or null if it must not be recorded.</summary>
    private static object? ToTagValue(object? value)
    {
        value = value is PSObject wrapped ? wrapped.BaseObject : value;
        return value switch
        {
            null or SecureString or PSCredential => null,
            string or bool or int or long or double => value,
            SwitchParameter flag => flag.IsPresent,
            byte or sbyte or short or ushort or uint => Convert.ToInt64(value),
            float => Convert.ToDouble(value),
            DateTime or DateTimeOffset => ((IFormattable)value).ToString("o", null),
            IDictionary => value.ToString(),
            IEnumerable items => ToArray(items.Cast<object?>().Take(MaxValues).Select(ToTagValue).OfType<object>()),
            _ => LanguagePrimitives.ConvertTo<string>(value),
        };
    }

    /// <summary>Tag arrays must have a single element type. Anything mixed becomes strings.</summary>
    private static Array? ToArray(IEnumerable<object> values)
    {
        var items = values.ToArray();
        if (items.Length == 0) return null;
        var type = items[0].GetType();
        if (type.IsArray || items.Any(i => i.GetType() != type))
        {
            type = typeof(string);
            items = [.. items.Select(i => (object)LanguagePrimitives.ConvertTo<string>(i))];
        }
        var result = Array.CreateInstance(type, items.Length);
        items.CopyTo(result, 0);
        return result;
    }
}
