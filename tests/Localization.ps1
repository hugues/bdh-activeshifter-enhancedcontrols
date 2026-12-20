param(
    [string]$SimHubPath = "${env:ProgramFiles(x86)}\SimHub"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$installer = Get-Content -LiteralPath (Join-Path $root 'installer.iss') -Raw
$frenchEntry = [regex]::Match($installer,
    '(?m)^Source:\s*"Languages\\User\.BDHEnhancedControls\.fr\.resx";\s*DestDir:\s*"\{app\}\\Languages";\s*DestName:\s*"([^"\r\n]+)";')
if (-not $frenchEntry.Success -or $frenchEntry.Groups[1].Value -cne 'User.BDHEnhancedControls.fr-FR.resx') {
    throw 'The installer must install the French translation with the fr-FR suffix.'
}

$directory = Join-Path ([IO.Path]::GetTempPath()) ('BDHLocalizationTests-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $directory | Out-Null
try {
    foreach ($name in @('SimHub.resx', 'SimHub.fr-FR.resx')) {
        Copy-Item -LiteralPath (Join-Path $SimHubPath "Languages\$name") -Destination $directory
    }
    Copy-Item -LiteralPath (Join-Path $root 'Languages\User.BDHEnhancedControls.resx') -Destination $directory
    $frenchSource = Join-Path $root 'Languages\User.BDHEnhancedControls.fr.resx'
    Copy-Item -LiteralPath $frenchSource -Destination (Join-Path $directory $frenchEntry.Groups[1].Value)

    Add-Type -AssemblyName PresentationFramework
    [void][Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'WoteverLocalization.dll'))
    $constructor = [WoteverLocalization.LocalizationProvider].GetConstructors(
        [Reflection.BindingFlags]'Instance,Public,NonPublic')[0]
    $provider = $constructor.Invoke([object[]]@([string]$directory))
    $provider.LoadLanguages()
    $french = $provider.Languages | Where-Object { $_.Code -eq 'fr-FR' } | Select-Object -First 1
    $resources = [xml](Get-Content -LiteralPath $frenchSource -Raw -Encoding UTF8)
    foreach ($key in @('BDHEnhancedControls_SettingsTab', 'BDHEnhancedControls_PropertiesTab',
        'BDHEnhancedControls_ConditionFormulaExpected', 'BDHEnhancedControls_BooleanFormulaExpected',
        'BDHEnhancedControls_NumericFormulaExpected', 'BDHEnhancedControls_FormulaEvaluationFailed',
        'BDHEnhancedControls_UnsupportedBlock')) {
        $expected = ($resources.root.data | Where-Object { $_.name -ceq $key }).value
        if ($null -eq $french -or [string]::IsNullOrEmpty($expected) -or $french.GetValue($key) -cne $expected) {
            throw "SimHub did not load the French translation for $key."
        }
    }
    Write-Output 'SimHub French localization tests passed.'
}
finally {
    Remove-Item -LiteralPath $directory -Recurse -Force
}