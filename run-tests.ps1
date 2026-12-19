param(
    [string]$SimHubPath = "${env:ProgramFiles(x86)}\SimHub"
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$testsDirectory = Join-Path $root 'tests'
$nativeProject = Join-Path $testsDirectory 'NativeProfileTests\NativeProfileTests.csproj'
$releaseProject = Join-Path $testsDirectory 'ReleaseInfoTests\ReleaseInfoTests.csproj'
$nativeTest = Join-Path $testsDirectory 'NativeProfileTests\bin\Release\net481\NativeProfileTests.exe'
$releaseTest = Join-Path $testsDirectory 'ReleaseInfoTests\bin\Release\net10.0\ReleaseInfoTests.dll'
$failures = [System.Collections.Generic.List[string]]::new()
$previousSimHubPath = $env:SIMHUB_TEST_PATH

try {
    if (-not (Test-Path -LiteralPath $SimHubPath -PathType Container)) {
        throw "SimHub directory not found: $SimHubPath"
    }
    $env:SIMHUB_TEST_PATH = $SimHubPath

    foreach ($project in @($nativeProject, $releaseProject)) {
        Write-Host "Building $project"
        & dotnet build $project --configuration Release --nologo "-p:SimHubInstallPath=$SimHubPath"
        if ($LASTEXITCODE -ne 0) {
            throw "Build failed: $project (exit code $LASTEXITCODE)."
        }
    }

    foreach ($script in Get-ChildItem -LiteralPath $testsDirectory -Filter '*.ps1' -File | Sort-Object Name) {
        Write-Host "`nRunning $($script.Name)"
        & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $script.FullName -SimHubPath $SimHubPath
        if ($LASTEXITCODE -ne 0) {
            $failures.Add($script.Name)
        }
    }

    Write-Host "`nRunning NativeProfileTests"
    & $nativeTest
    if ($LASTEXITCODE -ne 0) {
        $failures.Add('NativeProfileTests')
    }

    Write-Host "`nRunning ReleaseInfoTests"
    & dotnet $releaseTest
    if ($LASTEXITCODE -ne 0) {
        $failures.Add('ReleaseInfoTests')
    }

    if ($failures.Count -gt 0) {
        Write-Host "`nFailed tests: $($failures -join ', ')" -ForegroundColor Red
        exit 1
    }
    Write-Host "`nAll tests passed." -ForegroundColor Green
}
catch {
    Write-Host "`n$($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
finally {
    $env:SIMHUB_TEST_PATH = $previousSimHubPath
}