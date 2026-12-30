#! /usr/bin/pwsh
#Requires -Version 7.6

<#
.SYNOPSIS
    Builds, tests and publishes potel with bob.builder.
.EXAMPLE
    ./build.ps1 Build, Test
#>
[CmdletBinding()]
param (
    # Version, Changelog, Module, Clean, Build, Test, Integration, Pack, Docs or Publish
    [Parameter(Position = 0)]
    [string[]] $Target = 'Build',

    # The default comes from nbgv, if it is installed
    [version] $Version,

    [string] $Prerelease,

    # Test or publish the module in publish/, instead of assembling it
    [switch] $Prebuilt,

    # Runs the tests in another shell: powershell for Windows PowerShell 5.1
    [string] $TestShell,

    [string] $Progress = 'Auto'
)

if (!(Get-Module bob.builder -ListAvailable | Where-Object { $_.Version -ge '1.1' -and $_.Version -lt '2.0' })) {
    Install-PSResource -Name bob.builder -Version '[1.1,2.0)' -Repository PSGallery -TrustRepository
}
Import-Module bob.builder -MinimumVersion 1.1 -MaximumVersion 1.999.999

$PSBoundParameters.Remove('Target') | Out-Null
Invoke-ModuleBuild $Target @PSBoundParameters -Changelog Changelog.md -Settings @{
    Name     = 'potel'
    Docs     = 'docs'
    # No package has native code, so one set of assemblies works on every platform
    DotNet   = @{ Project = 'src/dotnet/potel.csproj'; Destination = 'lib'; SetVersion = $false }
    Manifest = @{
        Author               = 'Chris Hunt'
        CompanyName          = 'Chris Hunt'
        Copyright            = '(c) Chris Hunt. All rights reserved.'
        CompatiblePSEditions = 'Core'
        Description          = 'PowerShell module for collecting and sending Open Telemetry'
        GUID                 = '0be70178-3d95-45cd-b3c5-d024ba8c18c7'
        LicenseUri           = 'https://github.com/cdhunt/potel/blob/main/LICENSE'
        PowerShellVersion    = '7.7'
        ProjectUri           = 'https://github.com/cdhunt/potel'
        Tags                 = 'otel', 'distributed-tracing', 'metrics', 'telemetry', 'diagnostics'
    }
} -Test @{
    Include = 'samples'
} -Tasks {
    # Creates the NuGet package of the exporter library. The release job of the pipeline attaches it to the GitHub release.
    Task Pack {
        $project = "$ProjectRoot/src/Potel.Exporter.PowerShell"
        Import-TaskItem "$project/*.cs", "$project/*.csproj", "$project/README.md" ./exporter
        dotnet pack ./exporter/Potel.Exporter.PowerShell.csproj -c Release -o ./nuget "-p:Version=$(($using:Version).PackageVersion)" | Write-Host
        Export-TaskItem ./nuget ./publish
    }

    # Needs the services described in test/Integration.Tests.ps1. A skipped test would go unnoticed in the pipeline.
    Task Integration {
        Import-Module $using:Builder
        Invoke-ModuleTest -Build $using:BuildSettings -Module $using:Module -Path test/Integration.Tests.ps1 -FailOnSkip
    }
}
