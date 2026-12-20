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
$mahapps = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'MahApps.Metro.dll'))
$numericType = $mahapps.GetType('MahApps.Metro.Controls.NumericUpDown', $true)
$pluginType = $assembly.GetType('User.BDHEnhancedControls.BDHEnhancedControlsPlugin', $true)
$deviceType = $official.GetType('User.ActiveShifter.DeviceSettings', $true)
$flags = [Reflection.BindingFlags]'Instance,NonPublic'
$refreshType = [Collections.Generic.List``1].MakeGenericType([Action``1].MakeGenericType($deviceType))
$readType = [Func``2].MakeGenericType($deviceType, [object])
$parameter = [Linq.Expressions.Expression]::Parameter($deviceType, 'settings')
$read = [Linq.Expressions.Expression]::Lambda(
    $readType,
    [Linq.Expressions.Expression]::Convert(
        [Linq.Expressions.Expression]::PropertyOrField($parameter, 'GrindingStrength'), [object]),
    [Linq.Expressions.ParameterExpression[]]@($parameter)).Compile()
$application = New-Object System.Windows.Application
$plugin = [Activator]::CreateInstance($pluginType)
$setting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($plugin).Values['Grinding Strength']
$setting.DefaultValue = 200
$device = [Activator]::CreateInstance($deviceType)
$device.GrindingStrength = 300
$parent = New-Object System.Windows.Controls.StackPanel
$bindings = New-Object System.Windows.Controls.StackPanel
$refresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($plugin, [object[]]@(
    $parent.PSObject.BaseObject, 'Grinding Strength', 'Grinding Strength', $false, $read, $true,
    $refresh, $bindings.PSObject.BaseObject)) | Out-Null
$header = $parent.Children[0].Child.Children[0]
$popup = $header.Children | Where-Object { $_ -is [System.Windows.Controls.Primitives.Popup] }
$current = $popup.Child.Child
$valueBox = $header.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 3
}
$actions = $parent.Children[0].Child.Children[1].Children[0].Children[0].Child.Children[2]
$fallback = $actions.Children | Where-Object { $numericType.IsInstanceOfType($_) }
if (-not $numericType.IsInstanceOfType($current) -or $null -eq $fallback) { throw 'Both numeric fields must use the SimHub numeric input.' }
$slider = $header.Children | Where-Object { $_ -is [System.Windows.Controls.Slider] }

function Refresh-Controls {
    foreach ($action in $refresh) { $action.Invoke($device) }
}

Refresh-Controls
if ($fallback.Value -ne 200 -or $current.Value -ne 300 -or -not $current.IsEnabled -or
    $fallback.Interval -ne 1 -or $current.Interval -ne 10) {
    throw 'Numeric fields did not restore values, modes, and step sizes.'
}
if ($valueBox.Child.Text -ne '300' -or $valueBox.Background.Opacity -ne 1) {
    throw 'The value box must show the current device value without an active dynamic return.'
}
$activeBlock = [Activator]::CreateInstance($assembly.GetType('User.BDHEnhancedControls.ConditionBlock', $true))
$activeField = $setting.GetType().GetField('ActiveBlock', $flags)
$activeField.SetValue($setting, $activeBlock)
Refresh-Controls
if ($valueBox.Background.Opacity -ne 0.5) {
    throw 'A dynamically returned parameter value must use the accent background.'
}
$activeField.SetValue($setting, $null)
$parameters = New-Object System.Windows.Interop.HwndSourceParameters('NumericValuePopup')
$parameters.Width = 800
$parameters.Height = 600
$source = New-Object System.Windows.Interop.HwndSource($parameters)
$source.RootVisual = $parent
$click = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$click.RoutedEvent = [System.Windows.UIElement]::MouseLeftButtonDownEvent
$valueBox.RaiseEvent($click)
if (-not $click.Handled -or $current.Value -ne 200 -or -not [object]::ReferenceEquals($popup.PlacementTarget, $valueBox)) {
    throw 'Clicking the dynamic value editor must select the fallback and target the value box.'
}
$popup.IsOpen = $false
$source.RootVisual = $null
$source.Dispose()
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
    $inside = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    $inside.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
    $inside.Source = $current
    [System.Windows.Input.InputManager]::Current.ProcessInput($inside) | Out-Null
    if (-not $popup.IsOpen) { throw 'Clicking inside a numeric editor must not close it.' }
    $outside = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    $outside.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
    $outside.Source = $header
    [System.Windows.Input.InputManager]::Current.ProcessInput($outside) | Out-Null
    if ($popup.IsOpen) { throw 'Clicking outside a numeric editor must close it.' }
}
finally {
    $window.Close()
}
$fallback.Value = 245
if ($setting.DefaultValue -ne 245) { throw 'Editing fallback did not update its setting.' }
$fallback.Value = 1200
if ($setting.DefaultValue -ne 1000 -or $fallback.Value -ne 1000) {
    throw 'Fallback input did not enforce the upper bound.'
}
$fallback.Value = 123.6
if ($setting.DefaultValue -ne 124 -or $fallback.Value -ne 124) {
    throw 'Fallback input did not normalize fractional values.'
}
$current.Value = 400
if ($null -ne $setting.OverrideValue -or $setting.DefaultValue -ne 400) { throw 'Dynamic value editing must update only the fallback.' }
$setting.AutoUpdateEnabled = $false
Refresh-Controls
if (-not $current.IsEnabled -or $current.Value -ne 300) {
    throw 'Manual mode did not enable or refresh the current input.'
}
$current.Value = 555
if ($setting.OverrideValue -ne 555 -or $slider.Value -ne 555) {
    throw 'Manual current input did not update the override and slider.'
}
$slider.Value = 777
if ($setting.OverrideValue -ne 777 -or $current.Value -ne 777) {
    throw 'The slider did not update the current input.'
}
$device.GrindingStrength = 450
Refresh-Controls
if ($current.Value -ne 450 -or $setting.OverrideValue -ne 777) {
    throw 'Refreshing the official value must not create a manual override.'
}
Write-Output 'Numeric input tests passed.'
