function Add-PackageTypes {
    param(
        [Parameter(Mandatory = $true)]
        [string]$LibsDirectory
    )

    process {
        # PowerShell ships some of the same assemblies. Its own copies always win, so loading ours would fail.
        $provided = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($path in ([System.AppContext]::GetData('TRUSTED_PLATFORM_ASSEMBLIES') -split [System.IO.Path]::PathSeparator)) {
            $null = $provided.Add([System.IO.Path]::GetFileName($path))
        }

        Get-ChildItem -Path $LibsDirectory -Filter '*.dll' |
            Where-Object { !$provided.Contains($_.Name) } |
            ForEach-Object { Add-Type -Path $_.FullName }
    }
}
