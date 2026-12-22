<#
.SYNOPSIS
Makes this PowerShell session use the Xcode version pinned in .xcode-version.

.DESCRIPTION
Reads each installed Xcode's version from its property lists, because folder names can mislead: GitHub's runner
keeps the final 27.3 in Xcode_27.3_Release_Candidate.app. Betas are skipped, since they share the release's version.
Sets DEVELOPER_DIR, so it needs no sudo and leaves the Mac's selected Xcode alone.
If the pinned version isn't installed, it fails on GitHub Actions and only warns elsewhere.

.EXAMPLE
./Select-Xcode.ps1
#>
param(
    [string] $ApplicationsFolder = '/Applications'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-PlistValue([string] $Path, [string] $Key) {
    $value = plutil -extract $Key raw -o - $Path 2>$null
    if ($LASTEXITCODE -ne 0) {
        return ''
    }
    return $value
}

$pinnedVersion = (Get-Content -LiteralPath (Join-Path $PSScriptRoot '.xcode-version') -Raw).Trim()

$installedXcodes = @(Get-ChildItem -Path $ApplicationsFolder -Directory -Filter 'Xcode*.app' | ForEach-Object {
    $contents = Join-Path $_.FullName 'Contents'
    [pscustomobject]@{
        Version      = Get-PlistValue -Path "$contents/version.plist" -Key 'CFBundleShortVersionString'
        Build        = Get-PlistValue -Path "$contents/version.plist" -Key 'ProductBuildVersion'
        LicenseType  = Get-PlistValue -Path "$contents/Resources/LicenseInfo.plist" -Key 'licenseType'
        DeveloperDir = Join-Path $contents 'Developer'
    }
})

$pinnedXcode = $installedXcodes |
    Where-Object { $_.Version -eq $pinnedVersion -and $_.LicenseType -ne 'Beta' } |
    Select-Object -First 1

if ($null -ne $pinnedXcode) {
    $env:DEVELOPER_DIR = $pinnedXcode.DeveloperDir
    Write-Host "Using Xcode $pinnedVersion ($($pinnedXcode.Build)) from $($pinnedXcode.DeveloperDir)"
    return
}

$installedVersions = ($installedXcodes | ForEach-Object {
    if ($_.LicenseType -eq 'Beta') { "$($_.Version) beta" } else { $_.Version }
} | Sort-Object -Unique) -join ', '
$message = "Xcode $pinnedVersion, pinned in .xcode-version, isn't installed. Found: $installedVersions."
if ($env:GITHUB_ACTIONS -eq 'true') {
    throw $message
}
Write-Warning "$message Using the selected Xcode instead."
