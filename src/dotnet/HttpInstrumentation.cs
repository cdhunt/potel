using System.Collections;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using OpenTelemetry.Trace;

namespace Potel;

public static class HttpInstrumentation
{
    public static TracerProviderBuilder Add(TracerProviderBuilder builder, string? filterScript, IDictionary? variables, bool recordException)
    {
        var filter = string.IsNullOrEmpty(filterScript) ? null : new RequestFilter(filterScript, variables);

        // Registering the filter as instrumentation disposes it together with the provider.
        if (filter is not null) builder.AddInstrumentation(() => filter);

        return builder.AddHttpClientInstrumentation(options =>
        {
            options.RecordException = recordException;
            if (filter is not null) options.FilterHttpRequestMessage = filter.Invoke;
        });
    }

    /// <summary>
    /// Runs a filter script in its own runspace. HttpClient calls the filter on the thread that sends the request,
    /// which usually has no runspace, and the caller's runspace is busy running the web request command.
    /// </summary>
    private sealed class RequestFilter : IDisposable
    {
        private const string Invoker = """
            param($request, $filter)
            $context = [System.Collections.Generic.List[psvariable]]::new()
            foreach ($name in '_', 'this', 'PSItem') { $context.Add([psvariable]::new($name, $request)) }
            [scriptblock]::Create($filter).InvokeWithContext($null, $context)
            """;

        private readonly string _script;
        private readonly Runspace _runspace;

        public RequestFilter(string script, IDictionary? variables)
        {
            _script = script;
            _runspace = RunspaceFactory.CreateRunspace(InitialSessionState.CreateDefault2());
            _runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
            _runspace.Open();
            if (variables is null) return;
            foreach (DictionaryEntry variable in variables)
                _runspace.SessionStateProxy.SetVariable((string)variable.Key, variable.Value);
        }

        public bool Invoke(HttpRequestMessage request)
        {
            lock (_runspace)
            {
                using var shell = PowerShell.Create();
                shell.Runspace = _runspace;
                var result = shell.AddScript(Invoker, useLocalScope: true).AddArgument(request).AddArgument(_script).Invoke();
                return result.Count > 1 || (result.Count == 1 && LanguagePrimitives.IsTrue(result[0]));
            }
        }

        public void Dispose() => _runspace.Dispose();
    }
}
