param(
    [string]$SimHubPath = "${env:ProgramFiles(x86)}\SimHub"
)

$ErrorActionPreference = 'Stop'
$pluginPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'bin\Release\net481\User.BDHEnhancedControls.dll'
if (-not (Test-Path -LiteralPath $pluginPath)) {
    throw "Build the plugin in Release mode before running this test: $pluginPath"
}

[AppDomain]::CurrentDomain.add_AssemblyResolve({
    param($sender, $eventArgs)
    $name = (New-Object System.Reflection.AssemblyName($eventArgs.Name)).Name + '.dll'
    $path = Join-Path $SimHubPath $name
    if (Test-Path -LiteralPath $path) {
        return [Reflection.Assembly]::LoadFrom($path)
    }
    return $null
})
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$assembly = [Reflection.Assembly]::LoadFrom($pluginPath)
$officialAssembly = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'User.ActiveShifter.dll'))
$pluginType = $assembly.GetType('User.BDHEnhancedControls.BDHEnhancedControlsPlugin', $true)
$conditionType = $assembly.GetType('User.BDHEnhancedControls.Condition', $true)
$settingsType = $officialAssembly.GetType('User.ActiveShifter.DeviceSettings', $true)
$flags = [Reflection.BindingFlags]'Instance,NonPublic'
$settingsField = $pluginType.GetField('_dynamicSettings', $flags)
$setAutoUpdate = $pluginType.GetMethod('SetAutoUpdate', $flags)
$update = $pluginType.GetMethod('UpdateDynamicSettings', $flags)

foreach ($parameter in @(
    @('Clutch Biting Point', 'ClutchBitingPoint'),
    @('Grinding Strength', 'GrindingStrength'),
    @('Retention Strength', 'RetentionStrength'),
    @('Unengaged RPM Strength', 'UnengagedRevolutionsStrength'),
    @('Engaged RPM Strength', 'EngagedRevolutionsStrength'),
    @('Spring Strength', 'SpringStrength')
)) {
    $plugin = [Activator]::CreateInstance($pluginType)
    $device = [Activator]::CreateInstance($settingsType)
    $setting = $settingsField.GetValue($plugin).Values[$parameter[0]]
    $setting.DefaultValue = 200
    $setting.OverrideValue = 900
    if ($parameter[0] -ne 'Clutch Biting Point') {
        $condition = [Activator]::CreateInstance($conditionType)
        $setting.Conditions.Add($condition)
        $setting.GetType().GetField('ActiveCondition', $flags).SetValue($setting, $condition)
    }
    $device.($parameter[1]) = 700

    $setAutoUpdate.Invoke($plugin, [object[]]@($null, $parameter[0], $false)) | Out-Null
    if ($setting.AutoUpdateEnabled -or $setting.OverrideValue -ne 200 -or
        $null -ne $setting.GetType().GetField('ActiveCondition', $flags).GetValue($setting)) {
        throw "Disabling $($parameter[0]) did not select its fallback value."
    }
    $update.Invoke($plugin, [object[]]@($device)) | Out-Null
    if ($device.($parameter[1]) -ne 200) {
        throw "The fallback value was not applied for $($parameter[0])."
    }

    $device.($parameter[1]) = 300
    $update.Invoke($plugin, [object[]]@($device)) | Out-Null
    if ($device.($parameter[1]) -ne 300) {
        throw "The fallback value was reapplied after switching to manual mode."
    }
}

$plugin = [Activator]::CreateInstance($pluginType)
$device = [Activator]::CreateInstance($settingsType)
$setting = $settingsField.GetValue($plugin).Values['Grinding Strength']
$setting.DefaultValue = 200
$device.GrindingStrength = 700
$setAutoUpdate.Invoke($plugin, [object[]]@($null, 'Grinding Strength', $false)) | Out-Null
$setting.OverrideValue = 250
$update.Invoke($plugin, [object[]]@($device)) | Out-Null
if ($device.GrindingStrength -ne 250) {
    throw 'A newer manual value was overwritten by a pending fallback.'
}

$condition = [Activator]::CreateInstance($conditionType)
$condition.Enabled = $false
$setting.Conditions.Add($condition)
$setAutoUpdate.Invoke($plugin, [object[]]@($null, 'Grinding Strength', $true)) | Out-Null
$setAutoUpdate.Invoke($plugin, [object[]]@($null, 'Grinding Strength', $false)) | Out-Null
$setAutoUpdate.Invoke($plugin, [object[]]@($null, 'Grinding Strength', $true)) | Out-Null
$device.GrindingStrength = 700
$setting.DefaultValue = 400
$update.Invoke($plugin, [object[]]@($device)) | Out-Null
if ($device.GrindingStrength -ne 400) {
    throw 'A pending manual value was applied after dynamic mode was re-enabled.'
}

$plugin = [Activator]::CreateInstance($pluginType)
$device = [Activator]::CreateInstance($settingsType)
$manager = New-Object SimHub.Plugins.PluginManager
$managerType = $manager.GetType()
$pluginsField = $managerType.GetField('plugins', $flags)
$plugins = $pluginsField.GetValue($manager)
$instanceType = $pluginsField.FieldType.GetGenericArguments()[0]
$devicePluginType = $officialAssembly.GetType('User.ActiveShifter.DevicePlugin', $true)
$controllerType = $officialAssembly.GetType('User.ActiveShifter.DeviceController', $true)
$officialPlugin = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject($devicePluginType)
$controller = [System.Runtime.Serialization.FormatterServices]::GetUninitializedObject($controllerType)
$devicePluginType.GetField('Settings').SetValue($officialPlugin, $device)
$pluginInstance = [Activator]::CreateInstance($instanceType, [object[]]@($officialPlugin))
([System.Collections.IList]$plugins).Add($pluginInstance) | Out-Null

$dynamicSettings = $settingsField.GetValue($plugin)
$numericSetting = $dynamicSettings.Values['Grinding Strength']
$hapticsSetting = $dynamicSettings.Values['Haptics']
$manualSetting = $dynamicSettings.Values['Clutch Biting Point']
$blockType = $assembly.GetType('User.BDHEnhancedControls.ConditionBlock', $true)
$kindType = $assembly.GetType('User.BDHEnhancedControls.ConditionBlockKind', $true)
$simhubAssembly = [SimHub.Plugins.PluginManager].Assembly
$expressionType = $simhubAssembly.GetType('SimHub.Plugins.OutputPlugins.Dash.GLCDTemplating.ExpressionValue', $true)
$interpreterType = $simhubAssembly.GetType('SimHub.Plugins.OutputPlugins.Dash.GLCDTemplating.Interpreter', $true)
foreach ($value in @($numericSetting, $hapticsSetting)) {
    $group = [Activator]::CreateInstance($blockType)
    $group.Kind = [Enum]::Parse($kindType, 'Conditional')
    $group.ConditionFormula = [Activator]::CreateInstance($expressionType,
        [object[]]@('', [Enum]::Parse($interpreterType, 'NCalc')))
    $leaf = [Activator]::CreateInstance($blockType)
    $leaf.Kind = [Enum]::Parse($kindType, 'ReturnValue')
    $leaf.FixedValue = 345
    $leaf.FixedBoolean = $true
    $group.Children.Add($leaf)
    $value.Blocks.Add($group)
    $value.GetType().GetField('ActiveBlock', $flags).SetValue($value, $leaf)
    $blockType.GetField('EffectiveValue', $flags).SetValue($group, 123)
    $blockType.GetField('EffectiveValue', $flags).SetValue($leaf, 123)
    $value.GetType().GetField('ActiveCondition', $flags).SetValue($value,
        [Activator]::CreateInstance($conditionType))
}
$manualSetting.AutoUpdateEnabled = $false
$manualSetting.OverrideValue = 321
$pendingManual = $pluginType.GetField('_pendingManualValues', $flags).GetValue($plugin)
$pendingManual.Add('Clutch Biting Point') | Out-Null
$device.GrindingStrength = 700
$device.ClutchBitingPoint = 900
$device.IsEnabled = $false
$pluginType.GetField('_dynamicSendPending', $flags).SetValue($plugin, $true)
$pluginType.GetField('_nextDynamicSendAttempt', $flags).SetValue($plugin, [DateTime]::MaxValue)
$updateActiveShifter = $pluginType.GetMethod('UpdateActiveShifter', $flags)

foreach ($connectedController in @($null, $controller)) {
    $devicePluginType.GetField('DeviceController').SetValue($officialPlugin, $connectedController)
    $device.GrindingStrength = 700
    $device.ClutchBitingPoint = 900
    $device.IsEnabled = $false
    $pendingManual.Add('Clutch Biting Point') | Out-Null
    $updateActiveShifter.Invoke($plugin, [object[]]@($manager.PSObject.BaseObject)) | Out-Null
    if ($device.GrindingStrength -ne 345 -or $device.ClutchBitingPoint -ne 321 -or -not $device.IsEnabled -or
        $pendingManual.Contains('Clutch Biting Point') -or
        -not $pluginType.GetField('_dynamicSendPending', $flags).GetValue($plugin)) {
        throw 'A missing or disconnected controller must not stop dynamic evaluation or manual updates.'
    }
    if ($blockType.GetField('EffectiveValue', $flags).GetValue($numericSetting.Blocks[0]) -ne 345 -or
        $blockType.GetField('EffectiveValue', $flags).GetValue($hapticsSetting.Blocks[0]) -ne $true) {
        throw 'A disconnected shifter must still update effective block values.'
    }
}

$controllerType.GetField('_isConnected', $flags).SetValue($controller, $true)
$device.GrindingStrength = 700
$device.ClutchBitingPoint = 900
$device.IsEnabled = $false
$pendingManual.Add('Clutch Biting Point') | Out-Null
$updateActiveShifter.Invoke($plugin, [object[]]@($manager.PSObject.BaseObject)) | Out-Null
if ($device.GrindingStrength -ne 345 -or $device.ClutchBitingPoint -ne 321 -or -not $device.IsEnabled -or
    $pendingManual.Contains('Clutch Biting Point') -or
    $blockType.GetField('EffectiveValue', $flags).GetValue($numericSetting.Blocks[0]) -ne 345 -or
    $blockType.GetField('EffectiveValue', $flags).GetValue($hapticsSetting.Blocks[0]) -ne $true) {
    throw 'Reconnecting the shifter must resume dynamic evaluation and apply pending manual values.'
}
$setAutoUpdate.Invoke($plugin, [object[]]@($null, 'Grinding Strength', $false)) | Out-Null
if ($null -ne $blockType.GetField('EffectiveValue', $flags).GetValue($numericSetting.Blocks[0]) -or
    $null -ne $blockType.GetField('EffectiveValue', $flags).GetValue($numericSetting.Blocks[0].Children[0])) {
    throw 'Disabling dynamic mode must clear effective values for the whole block tree.'
}

$loggingType = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'SimHub.Logging.dll')).GetType('SimHub.Logging', $true)
$logger = $loggingType.GetProperty('Current').GetValue($null, $null)
$repository = $logger.Logger.Repository
$rootLogger = $repository.Root
$previousLevel = $rootLogger.Level
$previousConfigured = $repository.Configured
$memoryAppender = New-Object log4net.Appender.MemoryAppender
$rootLogger.AddAppender($memoryAppender)
$rootLogger.Level = [log4net.Core.Level]::All
$repository.Configured = $true
try {
    $sendSettings = $pluginType.GetMethod('SendSettings', $flags)
    $controllerType.GetField('_isConnected', $flags).SetValue($controller, $false)
    foreach ($settingName in @('dynamic settings', 'manual override', 'dynamic settings')) {
        $sent = $sendSettings.Invoke($plugin, [object[]]@($officialPlugin, $settingName))
        if ($sent) { throw 'A disconnected shifter must not report a successful send.' }
    }
    $warnings = @($memoryAppender.GetEvents() | Where-Object {
        $_.RenderedMessage -like '*the shifter is not connected.*'
    })
    if ($warnings.Count -ne 1) {
        throw "Repeated sends during one disconnection must log exactly one warning (actual: $($warnings.Count))."
    }

    $controllerType.GetField('_isConnected', $flags).SetValue($controller, $true)
    $updateActiveShifter.Invoke($plugin, [object[]]@($manager.PSObject.BaseObject)) | Out-Null
    $controllerType.GetField('_isConnected', $flags).SetValue($controller, $false)
    $sendSettings.Invoke($plugin, [object[]]@($officialPlugin, 'dynamic settings')) | Out-Null
    $warnings = @($memoryAppender.GetEvents() | Where-Object {
        $_.RenderedMessage -like '*the shifter is not connected.*'
    })
    if ($warnings.Count -ne 2) {
        throw "A new disconnection after reconnecting must log one new warning (actual: $($warnings.Count))."
    }
}
finally {
    $rootLogger.RemoveAppender($memoryAppender) | Out-Null
    $rootLogger.Level = $previousLevel
    $repository.Configured = $previousConfigured
    $memoryAppender.Close()
}

Write-Output 'Dynamic default transition tests passed.'
