<#
.SYNOPSIS
Runs the unit tests with code coverage, prints the app's line coverage by folder, and fails below a minimum.

.DESCRIPTION
CI runs this too (.github/workflows/unit-tests.yml), so a local run gives the same result as a PR.
Pass -ResultBundle to check an existing result bundle without running the tests.

.EXAMPLE
./Invoke-TestCoverage.ps1

.EXAMPLE
./Invoke-TestCoverage.ps1 -Destination 'platform=iOS Simulator,name=iPhone 17,OS=27.2'

.EXAMPLE
./Invoke-TestCoverage.ps1 -ResultBundle TestResults.xcresult -MinimumLineCoverage 75
#>
param(
    # Coverage was 37.7–38.1% on 2026-12-13; it varies a little between runs. The target is 97%, after the App Store release.
    [double] $MinimumLineCoverage = 35,
    [string] $ResultBundle = '',
    [string] $Destination = 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.2'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$appTarget = 'PureReader.app'
$sourceRoot = '/PureReader/PureReader/'

function Write-Failure([string] $Message) {
    if ($env:GITHUB_ACTIONS -eq 'true') {
        Write-Output "::error::$Message"
    } else {
        Write-Host $Message -ForegroundColor Red
    }
}

function Invoke-UnitTest([string] $ResultBundle, [string] $Destination) {
    if (Test-Path -LiteralPath $ResultBundle) {
        Remove-Item -LiteralPath $ResultBundle -Recurse -Force
    }

    Write-Host "Running the unit tests on $Destination..."
    xcodebuild test `
        -project (Join-Path $PSScriptRoot 'PureReader/PureReader.xcodeproj') `
        -scheme PureReader `
        -destination $Destination `
        '-only-testing:PureReaderTests' `
        -parallel-testing-enabled NO `
        -enableCodeCoverage YES `
        -resultBundlePath $ResultBundle `
        -quiet
    if ($LASTEXITCODE -ne 0) {
        Write-Failure 'The unit tests failed.'
        exit 1
    }
}

function Get-Percent([int] $Covered, [int] $Executable) {
    if ($Executable -eq 0) {
        return 100.0
    }
    return 100.0 * $Covered / $Executable
}

if ($ResultBundle -eq '') {
    $ResultBundle = Join-Path $PSScriptRoot 'TestResults.xcresult'
    Invoke-UnitTest -ResultBundle $ResultBundle -Destination $Destination
} elseif ((Test-Path -LiteralPath $ResultBundle) -eq $false) {
    throw "No result bundle at $ResultBundle. Run without -ResultBundle to run the tests first."
}

$reportJson = xcrun xccov view --report --json $ResultBundle
if ($LASTEXITCODE -ne 0) {
    throw "xccov couldn't read $ResultBundle."
}
$target = ($reportJson | ConvertFrom-Json).targets | Where-Object name -EQ $appTarget
if ($null -eq $target) {
    throw "No coverage found for $appTarget."
}

$folders = $target.files | Group-Object {
    $relativePath = ($_.path -split [regex]::Escape($sourceRoot))[-1]
    $folder = Split-Path $relativePath -Parent
    if ($folder -eq '') { '(root)' } else { $folder }
} | Sort-Object Name

$coverage = Get-Percent $target.coveredLines $target.executableLines
$lines = @(
    '## Line coverage: {0:F1}% (minimum {1}%)' -f $coverage, $MinimumLineCoverage
    ''
    '| Folder | Coverage | Lines |'
    '|---|---:|---:|'
)
foreach ($folder in $folders) {
    $covered = ($folder.Group | Measure-Object coveredLines -Sum).Sum
    $executable = ($folder.Group | Measure-Object executableLines -Sum).Sum
    $lines += '| {0} | {1:F1}% | {2}/{3} |' -f $folder.Name, (Get-Percent $covered $executable), $covered, $executable
}
$report = $lines -join "`n"

Write-Output $report
if ([string]::IsNullOrEmpty($env:GITHUB_STEP_SUMMARY) -eq $false) {
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value $report
}

if ($coverage -lt $MinimumLineCoverage) {
    Write-Failure ('Line coverage {0:F1}% is below the minimum of {1}%.' -f $coverage, $MinimumLineCoverage)
    exit 1
}
