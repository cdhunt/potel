BeforeAll {
    Import-Module $PSScriptRoot/../publish/potel/potel.psd1 -Force

    # The same functions, with and without tracing, to compare how they behave
    $functions = @'
using namespace System.Collections.Generic
using namespace Potel

enum Size { Small; Large }
$script:state = 'module state'
$script:defaults = 0

function Get-Item1 {
    <#
    .SYNOPSIS
        Gets an item.
    .PARAMETER Name
        Name of the item.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([string])]
    [TraceActivity(Name = 'get item', Kind = 'Client')]
    param (
        [Parameter(Mandatory, Position = 0)]
        [ValidateLength(1, 10)]
        [ArgumentCompleter({ 'alpha', 'beta' })]
        [ActivityTag('item.name')]
        [string]$Name,

        [ActivityTag()][Size]$Size = 'Small',
        [ActivityTag()][switch]$Force,
        [ActivityTag()][List[int]]$Numbers,
        [string]$Secret,
        [ActivityTag()][object]$Anything,
        [int]$Default = (++$script:defaults)
    )
    if ($PSCmdlet.ShouldProcess($Name)) { "$($MyInvocation.MyCommand.Name) $Name $Size $script:state $script:defaults" }
}
function Get-Default {
    [CmdletBinding()][TraceActivity()] param ([ActivityTag()][string]$Name = 'default')
    $Name
}
function Convert-Value {
    [CmdletBinding()][TraceActivity()]
    param ([Parameter(ValueFromPipeline)][ActivityTag('value')][int]$Value)
    begin { 'begin' } process { "p$Value" } end { 'end' }
}
function Add-One {
    [CmdletBinding()][TraceActivity()]
    param ([Parameter(ValueFromPipeline)][int]$Value)
    process { $Value + 1 }
}
function Invoke-Outer { [CmdletBinding()][TraceActivity()] param () Invoke-Inner; 1 | Add-One | Add-One }
function Invoke-Inner {
    [CmdletBinding()][TraceActivity()] param ()
    [System.Diagnostics.Activity]::Current | Add-ActivityTag @{ extra = 1 } | Out-Null
}
function Invoke-Failure {
    [CmdletBinding()][TraceActivity()] param ([string]$How)
    switch ($How) {
        'throw' { throw 'thrown' }
        'terminating' { $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([ArgumentException]::new('terminating'), 'MyId', 'InvalidArgument', 7)) }
        'method' { [int]::Parse('x') }
        'error' { Write-Error 'written' }
        'command' { Get-Item TestDrive:/missing -ErrorAction Stop }
    }
    'after'
}
function Get-Untraced { [CmdletBinding()] param () 'untraced' }
function Get-Simple { [TraceActivity()] param ($Name) 'simple' }
function Get-Dynamic { [CmdletBinding()][TraceActivity()] param () dynamicparam { } end { 'dynamic' } }
function Get-Credential1 {
    [CmdletBinding()][TraceActivity()]
    param ([ActivityTag()][pscredential]$Credential)
    'ok'
}
'@
    Set-Content TestDrive:/plain.psm1 $functions
    Set-Content TestDrive:/traced.psm1 ($functions + "`n`$script:warnings = `$null; `$source = New-ActivitySource 'attribute-test'`nEnable-ActivityAttribute `$source -WarningVariable script:warnings -WarningAction SilentlyContinue`nEnable-ActivityAttribute `$source -WarningAction SilentlyContinue")
    Import-Module TestDrive:/plain.psm1 -Prefix Plain -DisableNameChecking
    Import-Module TestDrive:/traced.psm1 -DisableNameChecking

    New-TracerProviderBuilder 'attribute-test' | Add-ExporterPowerShell | Start-Tracer
    $null = Receive-OtelData
}

AfterAll {
    if ($global:potel_provider) { Stop-Tracer }
    Remove-Module traced, plain, potel
}

Describe 'Activity attributes' -Tag @('unit', 'trace') {
    BeforeEach { $null = Receive-OtelData }

    It 'Starts one activity for each call, with the given name, kind and tags' {
        Get-Item1 'x' -Size Large -Force -Numbers 1, 2 -Secret 'hidden' | Should -BeLike 'Get-Item1 x Large module state*'
        $span = Receive-OtelData
        @($span).Count | Should -Be 1
        $span.Name | Should -Be 'get item'
        $span.Kind | Should -Be 'Client'
        $span.Status | Should -Be 'Unset'
        $span.Tags['item.name'] | Should -Be 'x'
        $span.Tags['Size'] | Should -Be 'Large'
        $span.Tags['Force'] | Should -BeTrue
        $span.Tags['Numbers'] | Should -Be 1, 2
        $span.Tags.Keys | Should -Not -Contain 'Secret'
    }

    It 'Does not record default values, or evaluate them twice' {
        Get-Default | Should -Be 'default'
        (Receive-OtelData).Tags.Count | Should -Be 0
        $first = [int](Get-Item1 'x').Split(' ')[-1]
        [int](Get-Item1 'x').Split(' ')[-1] | Should -Be ($first + 1)
    }

    It 'Records pipeline input as one value or a list' {
        5 | Convert-Value | Should -Be 'begin', 'p5', 'end'
        1..3 | Convert-Value | Should -Be 'begin', 'p1', 'p2', 'p3', 'end'
        Convert-Value -Value 9 | Should -Be 'begin', 'p9', 'end'
        $null = 1..200 | Convert-Value
        $spans = Receive-OtelData
        $spans[0].Tags.value | Should -Be 5
        $spans[1].Tags.value | Should -Be 1, 2, 3
        $spans[2].Tags.value | Should -Be 9
        $spans[3].Tags.value.Count | Should -Be 128
    }

    It 'Nests calls, and makes commands in one pipeline siblings' {
        Invoke-Outer | Should -Be 3
        $spans = Receive-OtelData
        $outer = $spans | Where-Object Name -EQ 'Invoke-Outer'
        $spans.Count | Should -Be 4
        $outer.ParentSpanId | Should -BeNullOrEmpty
        ($spans | Where-Object Name -NE 'Invoke-Outer').ParentSpanId | Should -Be $outer.SpanId, $outer.SpanId, $outer.SpanId
        ($spans | Where-Object Name -EQ 'Invoke-Inner').Tags.extra | Should -Be 1
        [System.Diagnostics.Activity]::Current | Should -BeNullOrEmpty
    }

    It 'Ends the activity without an error when the pipeline stops early' {
        1..9 | Convert-Value | Select-Object -First 2 | Should -Be 'begin', 'p1'
        $span = Receive-OtelData
        @($span).Count | Should -Be 1
        $span.Status | Should -Be 'Unset'
        [System.Diagnostics.Activity]::Current | Should -BeNullOrEmpty
    }

    It 'Behaves the same as the original for <How> with <Action>' -ForEach @(
        foreach ($how in 'throw', 'terminating', 'method', 'error', 'command') {
            foreach ($action in 'Continue', 'Stop', 'SilentlyContinue') { @{ How = $how; Action = $action } }
        }
    ) {
        $results = foreach ($command in 'Invoke-PlainFailure', 'Invoke-Failure') {
            # Whether the caller goes on after the error depends on the kind of error
            $output = try {
                & { $ErrorActionPreference = 'Continue'; & $command $How -ErrorAction $Action 2>$null; 'caller went on' }
            }
            catch { "caught $_ | $($_.FullyQualifiedErrorId -replace 'Plain') | $($_.Exception.GetType()) | $($_.CategoryInfo.Category)" }
            $output -join ' / '
        }
        $results[1] | Should -Be $results[0]

        $span = Receive-OtelData
        @($span).Count | Should -Be 1
        $ended = $results[1] -notlike 'after*'
        $span.Status | Should -Be ($ended ? 'Error' : 'Unset')
        @($span.Events).Count | Should -Be ([int]$ended)
    }

    It 'Keeps help, common parameters, validation and completion' {
        (Get-Help Get-Item1).Synopsis | Should -Be 'Gets an item.'
        (Get-Help Get-Item1 -Parameter Name).Description.Text | Should -Be 'Name of the item.'
        Get-Item1 'x' -WhatIf | Should -BeNullOrEmpty
        { Get-Item1 'longer than ten' } | Should -Throw '*Name*'
        $traced, $plain = (Get-Command Get-Item1), (Get-Command Get-PlainItem1)
        $traced.Parameters.Keys | Should -Be $plain.Parameters.Keys
        $traced.OutputType.Name | Should -Be $plain.OutputType.Name
        (TabExpansion2 'Get-Item1 -Name ').CompletionMatches.CompletionText | Should -Be 'alpha', 'beta'
    }

    It 'Never records secrets' {
        $credential = [pscredential]::new('user', (ConvertTo-SecureString 'pw' -AsPlainText))
        Get-Credential1 -Credential $credential | Should -Be 'ok'
        $null = Get-Item1 'x' -Anything $credential
        $null = Get-Item1 'x' -Anything $credential.Password
        $spans = Receive-OtelData
        $spans[0].Tags.Count | Should -Be 0
        $spans[1].Tags.Keys | Should -Not -Contain 'Anything'
        $spans[2].Tags.Keys | Should -Not -Contain 'Anything'
    }

    It 'Warns about functions and parameters it cannot trace' {
        $warnings = & (Get-Module traced) { $script:warnings }
        $warnings.Count | Should -Be 3
        $warnings -match 'Get-Simple is not traced' | Should -Not -BeNullOrEmpty
        $warnings -match 'Get-Dynamic is not traced' | Should -Not -BeNullOrEmpty
        $warnings -match 'Credential of Get-Credential1' | Should -Not -BeNullOrEmpty
        Get-Simple | Should -Be 'simple'
        Get-Dynamic | Should -Be 'dynamic'
        Get-Untraced | Should -Be 'untraced'
        Receive-OtelData | Should -BeNullOrEmpty
    }

    It "Traces functions that were already exported" {
        Set-Content TestDrive:/exported.psm1 "function Get-Exported { [CmdletBinding()][Potel.TraceActivity()] param () `$MyInvocation.MyCommand.Name; Get-Internal }`nfunction Get-Internal { [CmdletBinding()][Potel.TraceActivity()] param () }`nExport-ModuleMember Get-Exported`nEnable-ActivityAttribute (New-ActivitySource attribute-test)"
        Import-Module TestDrive:/exported.psm1
        try { Get-Exported | Should -Be "Get-Exported" } finally { Remove-Module exported }
        (Receive-OtelData).Name | Should -Be "Get-Internal", "Get-Exported"
    }

    It 'Works after the module is imported again' {
        Import-Module TestDrive:/traced.psm1 -DisableNameChecking -Force
        Get-Default 'again' | Should -Be 'again'
        @(Receive-OtelData).Count | Should -Be 1
    }

    It 'Works without a running Tracer' {
        Stop-Tracer
        1..2 | Convert-Value | Should -Be 'begin', 'p1', 'p2', 'end'
        { Invoke-Failure throw } | Should -Throw 'thrown'
        Receive-OtelData | Should -BeNullOrEmpty
    }
}

Describe 'Enable-ActivityAttribute outside a module' -Tag @('unit', 'trace') {
    BeforeAll { Import-Module $PSScriptRoot/../publish/potel/potel.psd1 -Force }

    It 'Fails with an explanation' {
        # A new process, because Pester runs tests inside a module
        $output = pwsh -NoProfile -Command "Import-Module '$PSScriptRoot/../publish/potel/potel.psd1'; New-ActivitySource x | Enable-ActivityAttribute" 2>&1
        "$output" | Should -BeLike '*only works in a module*'
    }
}
