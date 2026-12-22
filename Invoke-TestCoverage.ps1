<#
.SYNOPSIS
Runs the unit tests with code coverage, prints the app's line coverage by folder, and fails below a minimum.

.DESCRIPTION
Only the folders in $countedFolders count toward the minimum. Views are left out, because unit tests can't
meaningfully test SwiftUI bodies; they're covered only incidentally, when the test host launches the app.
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
    # Counted coverage was 62.5% on 2026-12-13. The target is 97%, after the App Store release.
    [double] $MinimumLineCoverage = 60,
    [string] $ResultBundle = '',
    [string] $Destination = 'platform=iOS Simulator,name=iPhone 18 Pro,OS=latest'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$appTarget = 'PureReader.app'
$sourceRoot = '/PureReader/PureReader/'
# Listed rather than excluded, so a new folder only counts once it's added here on purpose.
$countedFolders = @('Models', 'Services', 'ViewModels')
# The AI summary needs Apple Intelligence, which CI runners don't have. Count these again once tests use a fake model.
$uncountedFiles = @('PDFSummaryService.swift', 'PDFSummaryViewModel.swift')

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

& (Join-Path $PSScriptRoot 'Select-Xcode.ps1')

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

$folders = $target.files | Where-Object { $uncountedFiles -notcontains $_.name } | Group-Object {
    $relativePath = ($_.path -split [regex]::Escape($sourceRoot))[-1]
    $folder = Split-Path $relativePath -Parent
    if ($folder -eq '') { '(root)' } else { $folder }
} | Sort-Object Name

$folderSummaries = foreach ($folder in $folders) {
    [pscustomobject]@{
        Name       = $folder.Name
        Covered    = ($folder.Group | Measure-Object coveredLines -Sum).Sum
        Executable = ($folder.Group | Measure-Object executableLines -Sum).Sum
        IsCounted  = $countedFolders -contains $folder.Name
    }
}
$counted = @($folderSummaries | Where-Object IsCounted -EQ $true)
if ($counted.Count -eq 0) {
    throw "None of the counted folders ($($countedFolders -join ', ')) has coverage."
}
$countedCovered = ($counted | Measure-Object Covered -Sum).Sum
$countedExecutable = ($counted | Measure-Object Executable -Sum).Sum
$coverage = Get-Percent $countedCovered $countedExecutable
$wholeAppCoverage = Get-Percent $target.coveredLines $target.executableLines

$lines = @(
    '## Line coverage: {0:F1}% (minimum {1}%)' -f $coverage, $MinimumLineCoverage
    ''
    'Counts {0}: {1}/{2} lines. The whole app, including views, is at {3:F1}%.' -f ($countedFolders -join ', '), $countedCovered, $countedExecutable, $wholeAppCoverage
    ''
    'Not counted until they can be tested without Apple Intelligence: {0}.' -f ($uncountedFiles -join ', ')
    ''
    '| Folder | Counted | Coverage | Lines |'
    '|---|:---:|---:|---:|'
)
foreach ($summary in $folderSummaries) {
    $countedMark = if ($summary.IsCounted) { 'Yes' } else { 'No' }
    $lines += '| {0} | {1} | {2:F1}% | {3}/{4} |' -f $summary.Name, $countedMark, (Get-Percent $summary.Covered $summary.Executable), $summary.Covered, $summary.Executable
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
