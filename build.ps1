#! /usr/bin/pwsh

[CmdletBinding()]
param (
    [Parameter(Position = 0)]
    [ValidateSet('clean', 'build', 'test', 'changelog', 'publish', 'docs', 'pack', 'integration')]
    [string[]]
    $Task,

    [Parameter(Position = 1)]
    [int]
    $Major,

    [Parameter(Position = 2)]
    [int]
    $Minor,

    [Parameter(Position = 3)]
    [int]
    $Build,

    [Parameter(Position = 4)]
    [int]
    $Revision,

    [Parameter(Position = 5)]
    [string]
    $Prerelease
)

if ( (Get-Command 'nbgv' -CommandType Application -ErrorAction SilentlyContinue) ) {
    if (!$PSBoundParameters.ContainsKey('Major')) { $Major = $(nbgv get-version -v VersionMajor) }
    if (!$PSBoundParameters.ContainsKey('Minor')) { $Minor = $(nbgv get-version -v VersionMinor) }
    if (!$PSBoundParameters.ContainsKey('Build')) { $Build = $(nbgv get-version -v BuildNumber) }
    if (!$PSBoundParameters.ContainsKey('Revision')) { $Revision = $(nbgv get-version -v VersionRevision) }
}

$module = 'potel'
$parent = $PSScriptRoot
$parent = [string]::IsNullOrEmpty($parent) ? $pwd.Path : $parent
$src = Join-Path $parent -ChildPath "src"
$docs = Join-Path $parent -ChildPath "docs"
$publish = [System.IO.Path]::Combine($parent, "publish", $module)
$csproj = Join-Path -Path $src -ChildPath "dotnet" -AdditionalChildPath "potel.csproj"
$bin = Join-Path -Path $src -ChildPath "dotnet" -AdditionalChildPath "bin"
$obj = Join-Path -Path $src -ChildPath "dotnet" -AdditionalChildPath "obj"
$lib = Join-Path -Path $publish -ChildPath "lib"

Write-Host "src: $src"
Write-Host "docs: $docs"
Write-Host "publish: $publish"
Write-Host "lib: $lib"
Write-Host "dotnet: $([Environment]::Version)"
Write-Host "ps: $($PSVersionTable.PSVersion)"

$manifest = @{
    Path                  = Join-Path -Path $publish -ChildPath  "$module.psd1"
    Author                = 'Chris Hunt'
    CompanyName           = 'Chris Hunt'
    Copyright             = '(c) Chris Hunt. All rights reserved.'
    CompatiblePSEditions  = "Core"
    Description           = 'PowerShell module for collecting and sending Open Telemetry'
    GUID                  = '0be70178-3d95-45cd-b3c5-d024ba8c18c7'
    LicenseUri            = "https://github.com/cdhunt/$module/blob/main/LICENSE"
    FunctionsToExport     = @()
    ModuleVersion         = [version]::new($Major, $Minor, $Build, $Revision)
    PowerShellVersion     = '7.7'
    ProjectUri            = "https://github.com/cdhunt/$module"
    RootModule            = "$module.psm1"
    Tags                  = @('otel', 'distributed-tracing', 'metrics', 'telemetry', 'diagnostics')
}

function Clean {
    param ()

    if (Test-Path $publish) {
        Remove-Item -Path $publish -Recurse -Force
    }
}

function Build {
    param ()

    New-Item -Path $publish -ItemType Directory -ErrorAction SilentlyContinue | Out-Null

    # No package has native code, so one set of assemblies works on every platform
    dotnet publish $csproj -c Release -o $lib
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed with exit code $LASTEXITCODE" }

    Get-ChildItem -Path $lib -Include "*.json", "*.pdb" -Recurse | Remove-Item -Force -ErrorAction SilentlyContinue

    Copy-Item -Path "$src/$module.psm1" -Destination $publish
    Copy-Item -Path @("$parent/LICENSE", "$parent/README.md") -Destination $publish

    $internalFunctions = Get-ChildItem -Path "$src/internal/*.ps1"
    $publicFunctions = Get-ChildItem -Path "$src/public/*.ps1"
    $privateFunctions = Get-ChildItem -Path "$src/private/*.ps1" -ErrorAction SilentlyContinue

    New-Item -Path "$publish/internal" -ItemType Directory -ErrorAction SilentlyContinue | Out-Null
    foreach ($function in $internalFunctions) {
        Copy-Item -Path $function.FullName -Destination "$publish/internal/$($function.Name)"
    }

    New-Item -Path "$publish/public" -ItemType Directory -ErrorAction SilentlyContinue | Out-Null
    foreach ($function in $publicFunctions) {
        Copy-Item -Path $function.FullName -Destination "$publish/public/$($function.Name)"
        '. "$PSSCriptRoot/public/{0}"' -f $function.Name | Add-Content "$publish/potel.psm1"
        $manifest.FunctionsToExport += $function.BaseName
    }

    New-Item -Path "$publish/private" -ItemType Directory -ErrorAction SilentlyContinue | Out-Null
    foreach ($function in $privateFunctions) {
        Copy-Item -Path $function.FullName -Destination "$publish/private/$($function.Name)"
        '. "$PSSCriptRoot/private/{0}"' -f $function.Name | Add-Content "$publish/potel.psm1"
    }

    if ($PSBoundParameters.ContainsKey('Prerelease')) {
        $manifest.Add('Prerelease', $PreRelease)
    }

    # The PowerShell Gallery only shows release notes that are in the manifest.
    # Without nbgv or a version argument, this is a local 0.0 build that has no notes.
    if ($Major -or $Minor) {
        $manifest.Add('ReleaseNotes', (ChangeLog))
    }

    New-ModuleManifest @manifest
}

function Pack {
    param ()

    # Creates the NuGet package of the exporter library. It is not published.
    $project = [System.IO.Path]::Combine($src, "Potel.Exporter.PowerShell", "Potel.Exporter.PowerShell.csproj")
    dotnet pack $project -c Release -o (Join-Path $parent "publish" "nuget") "-p:Version=$Major.$Minor.$Build"
    if ($LASTEXITCODE -ne 0) { throw "dotnet pack failed with exit code $LASTEXITCODE" }
}

function Test {
    param (
        [string]$Path = 'test',

        # For CI, where a skipped test would go unnoticed
        [switch]$FailOnSkip
    )

    if ($null -eq (Get-Module Pester -ListAvailable | Where-Object { [version]$_.Version -ge [version]"5.5.0" })) {
        Install-Module -Name Pester -MinimumVersion 5.5.0 -Confirm:$false -Force
    }

    $config = New-PesterConfiguration -Hashtable @{
        Run        = @{ Path = $Path; PassThru = $true }
        TestResult = @{
            Enabled      = $true
            OutputFormat = "NUnitXml"
        }
        Output     = @{ Verbosity = "Detailed" }
    }

    $result = Invoke-Pester -Configuration $config

    if ($FailOnSkip -and $result.SkippedCount -gt 0) {
        throw "$($result.SkippedCount) tests were skipped. Set the POTEL_TEST_ variables described in $Path."
    }
}

function ChangeLog {
    param ()

    # The section of Changelog.md for this version, such as "## 1.0". It covers every 1.0.x release.
    $heading = "## $Major.$Minor"
    $found = $false
    $lines = foreach ($line in Get-Content "$parent/Changelog.md") {
        if ($line -match '^## ') { $found = $line.Trim() -eq $heading }
        elseif ($found) { $line }
    }
    $notes = ($lines -join "`n").Trim()

    if (!$notes) { throw "Changelog.md needs a '$heading' section. It becomes the release notes on the PowerShell Gallery and GitHub." }
    $notes
}

function Commit {
    param ()

    git rev-parse --short HEAD
}

function Publish {
    param ()

    <# Disabled for now
    $docChanges = git status docs -s

    if ($docChanges.count -gt 0) {
        Write-Warning "There are pending Docs change. Run './build.ps1 docs', review and commit updated docs."
    }
    #>

    $repo = if ($env:PSPublishRepo) { $env:PSPublishRepo } else { 'PSGallery' }

    Publish-Module -Path $publish -Repository $repo -NuGetApiKey $env:PSPublishApiKey
}

function Docs {
    param ()

    if ($null -eq (Get-Module Build-Docs -ListAvailable | Where-Object { [version]$_.Version -ge [version]"0.2.0.2" })) {
        Install-Module -Name Build-Docs -MinimumVersion 0.2.0.2 -Confirm:$false -Force
    }

    Import-Module $publish -Force

    $help = Get-HelpModuleData $module

    # docs/README.md
    $help | New-HelpDoc |
    Add-ModuleProperty Name -H1 |
    Add-ModuleProperty Description |
    Add-HelpDocText "Commands" -H2 |
    Add-ModuleCommand -AsLinks |
    Out-HelpDoc -Path 'docs/README.md'

    # Individual Commands
    foreach ($command in $help.Commands) {
        $name = $command.Name
        $doc = New-HelpDoc -HelpModuleData $help
        $doc.Text = $command.ToMD()
        $doc | Out-HelpDoc -Path "docs/$name.md"
    }
}

switch ($Task) {
    { $_ -contains 'clean' } {
        Clean
    }
    { $_ -contains 'build' } {
        Clean
        Build
    }
    { $_ -contains 'pack' } {
        Pack
    }
    { $_ -contains 'test' } {
        Test
    }
    { $_ -contains 'integration' } {
        Test -Path 'test/Integration.Tests.ps1' -FailOnSkip
    }
    { $_ -contains 'changelog' } {
        ChangeLog
    }
    { $_ -contains 'publish' } {
        Docs
        Publish
    }
    { $_ -contains 'docs' } {
        Docs
    }
    Default {
        Clean
        Build
    }
}