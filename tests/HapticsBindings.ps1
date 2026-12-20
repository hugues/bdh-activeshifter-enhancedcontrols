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

$window = New-Object System.Windows.Window
$window.ShowInTaskbar = $false
$window.ShowActivated = $false
$window.WindowStartupLocation = [System.Windows.WindowStartupLocation]::Manual
$window.Left = -32000
$window.Top = -32000
$window.Width = 800
$window.Height = 600
$window.Content = $parent
try {
    $window.Show()
    $window.UpdateLayout()
    $popup.IsOpen = $true
    $window.UpdateLayout()
    if (-not $popup.IsOpen -or -not $popup.StaysOpen) {
        throw 'The value editor must remain open until an outside click or Escape.'
    }
    $selector.IsDropDownOpen = $true
    $selector.UpdateLayout()
    $item = $selector.ItemContainerGenerator.ContainerFromIndex(0)
    $inside = $pluginType.GetMethod('IsInsideValueEditor', [Reflection.BindingFlags]'Static,NonPublic')
    if ($null -eq $item -or -not $inside.Invoke($null, [object[]]@($item, $popup.Child))) {
        throw 'An item in the nested dropdown must count as part of the editor.'
    }
    $insideClick = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    $insideClick.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
    $insideClick.Source = $item
    [System.Windows.Input.InputManager]::Current.ProcessInput($insideClick) | Out-Null
    if (-not $popup.IsOpen) { throw 'Clicking a nested dropdown item must not close the editor.' }
    $selector.SelectedIndex = 1
    $selector.IsDropDownOpen = $false
    if (-not $popup.IsOpen) { throw 'Selecting a dropdown value must not close the editor.' }
    $outside = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    $outside.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
    $outside.Source = $header
    [System.Windows.Input.InputManager]::Current.ProcessInput($outside) | Out-Null
    if ($popup.IsOpen) { throw 'Clicking outside the editor must close it.' }
    $popup.IsOpen = $true
    $escape = New-Object System.Windows.Input.KeyEventArgs(
        [System.Windows.Input.Keyboard]::PrimaryDevice, [System.Windows.PresentationSource]::FromVisual($window), 0,
        [System.Windows.Input.Key]::Escape)
    $escape.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
    $escape.Source = $selector
    [System.Windows.Input.InputManager]::Current.ProcessInput($escape) | Out-Null
    if ($popup.IsOpen -or -not $escape.Handled) { throw 'Escape must close the value editor.' }
}
finally {
    $window.Close()
}
Write-Output 'Haptics binding checks passed.'
