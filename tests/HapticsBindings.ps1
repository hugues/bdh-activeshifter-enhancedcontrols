param(
    [string]$SimHubPath = "${env:ProgramFiles(x86)}\SimHub"
)

$ErrorActionPreference = 'Stop'
$pluginPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'bin\Release\net481\User.BDHEnhancedControls.dll'
[AppDomain]::CurrentDomain.add_AssemblyResolve({
    param($sender, $eventArgs)
    $name = (New-Object System.Reflection.AssemblyName($eventArgs.Name)).Name + '.dll'
    $path = Join-Path $SimHubPath $name
    if (Test-Path -LiteralPath $path) { return [Reflection.Assembly]::LoadFrom($path) }
    return $null
})
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$assembly = [Reflection.Assembly]::LoadFrom($pluginPath)
$official = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'User.ActiveShifter.dll'))
$pluginType = $assembly.GetType('User.BDHEnhancedControls.BDHEnhancedControlsPlugin', $true)
$deviceType = $official.GetType('User.ActiveShifter.DeviceSettings', $true)
$flags = [Reflection.BindingFlags]'Instance,NonPublic'
$refreshType = [Collections.Generic.List``1].MakeGenericType([Action``1].MakeGenericType($deviceType))
$application = New-Object System.Windows.Application
$plugin = [Activator]::CreateInstance($pluginType)
$parent = New-Object System.Windows.Controls.StackPanel
$refresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddHapticsSection', $flags).Invoke(
    $plugin, [object[]]@($parent.PSObject.BaseObject, $refresh)) | Out-Null
$details = $parent.Children[0].Child.Children[1]
$names = @($details.Children[1].Child.Children | ForEach-Object { $_.ActionName })
if ($names -notcontains 'BDHEnhancedControlsPlugin.Toggle Dynamic Haptics' -or
    $names -notcontains 'BDHEnhancedControlsPlugin.Toggle Haptics') {
    throw 'Haptics bindings must reference the registered value and dynamic actions.'
}
$simhub = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'SimHub.Plugins.dll'))
$managerType = $simhub.GetType('SimHub.Plugins.PluginManager', $true)
$manager = [Activator]::CreateInstance($managerType)
$officialPluginType = $official.GetType('User.ActiveShifter.DevicePlugin', $true)
$officialPlugin = [Activator]::CreateInstance($officialPluginType)
$device = [Activator]::CreateInstance($deviceType)
$officialPluginType.GetField('Settings').SetValue($officialPlugin, $device)
$instanceType = $simhub.GetType('SimHub.Plugins.PluginInstance', $true)
$instance = [Activator]::CreateInstance($instanceType, [object[]]@($officialPlugin))
$managerType.GetField('plugins', $flags).GetValue($manager).Add($instance)
$plugin.PluginManager = $manager
$setting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($plugin).Values['Haptics']
$header = $parent.Children[0].Child.Children[0]
$valueBox = $header.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 3
} | Select-Object -First 1
$popup = $header.Children | Where-Object { $_ -is [System.Windows.Controls.Primitives.Popup] } | Select-Object -First 1
$selector = $popup.Child.Child
$actions = $details.Children[0].Children[0].Child.Children[2]
$fallback = $actions.Children | Where-Object { $_ -is [System.Windows.Controls.ComboBox] } | Select-Object -First 1

function Refresh-Controls {
    foreach ($action in $refresh) { $action.Invoke($device) }
    return $valueBox.Child.Text
}

$setting.DefaultBoolean = $true
$device.IsEnabled = $false
if ((Refresh-Controls) -ne 'Disabled') {
    throw 'The value box must show the current off state, even with fallback on.'
}
if ($fallback.SelectedIndex -ne 1) { throw 'Enabled fallback should be selected.' }
$device.IsEnabled = $true
$setting.DefaultBoolean = $false
if ((Refresh-Controls) -ne 'Enabled') {
    throw 'The value box must show the current on state, independently of fallback.'
}
if ($fallback.SelectedIndex -ne 0) { throw 'Disabled fallback should be selected.' }
$fallback.SelectedIndex = 1
if (-not $setting.DefaultBoolean) {
    throw 'Selecting Enabled did not update the fallback.'
}
$fallback.SelectedIndex = 0
if ($setting.DefaultBoolean) {
    throw 'Selecting Disabled did not update the fallback.'
}
$selector.SelectedIndex = 1
if (-not $setting.DefaultBoolean -or $null -ne $setting.OverrideBoolean) {
    throw 'Editing a dynamic haptics value must update only the fallback.'
}
$setting.DefaultBoolean = $false
$setting.AutoUpdateEnabled = $false
if ((Refresh-Controls) -ne 'Enabled') {
    throw 'Manual value must show the current state.'
}
$selector.SelectedIndex = 0
$pluginType.GetMethod('UpdateDynamicSettings', $flags).Invoke($plugin, [object[]]@($device)) | Out-Null
if ($device.IsEnabled -or (Refresh-Controls) -ne 'Disabled' -or $setting.DefaultBoolean) {
    throw 'Manual editing must change the current state without changing the fallback.'
}
Write-Output 'Haptics binding checks passed.'
