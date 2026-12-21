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
$simhub = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'SimHub.Plugins.dll'))
$official = [Reflection.Assembly]::LoadFrom((Join-Path $SimHubPath 'User.ActiveShifter.dll'))
$pluginType = $assembly.GetType('User.BDHEnhancedControls.BDHEnhancedControlsPlugin', $true)
$deviceType = $official.GetType('User.ActiveShifter.DeviceSettings', $true)
$formulaType = $simhub.GetType('SimHub.Plugins.OutputPlugins.Dash.WPFUI.FormulaPicker', $true)
$expressionType = $simhub.GetType('SimHub.Plugins.OutputPlugins.Dash.GLCDTemplating.ExpressionValue', $true)
$interpreterType = $simhub.GetType('SimHub.Plugins.OutputPlugins.Dash.GLCDTemplating.Interpreter', $true)
$flags = [Reflection.BindingFlags]'Instance,NonPublic'
$refreshType = [Collections.Generic.List``1].MakeGenericType([Action``1].MakeGenericType($deviceType))
$readType = [Func``2].MakeGenericType($deviceType, [object])
$parameter = [Linq.Expressions.Expression]::Parameter($deviceType, 'settings')
$read = [Linq.Expressions.Expression]::Lambda(
    $readType, [Linq.Expressions.Expression]::Constant([object]0, [object]),
    [Linq.Expressions.ParameterExpression[]]@($parameter)).Compile()
$application = New-Object System.Windows.Application
$application.ShutdownMode = [System.Windows.ShutdownMode]::OnExplicitShutdown
$theme = New-Object System.Windows.ResourceDictionary
$theme.Source = New-Object Uri('pack://application:,,,/SimHub.Plugins;component/Themes/Generic.xaml')
$application.Resources.MergedDictionaries.Add($theme)
$accentBrush = New-Object System.Windows.Media.SolidColorBrush([System.Windows.Media.Colors]::DarkCyan)
$application.Resources['AccentColorBrush'] = $accentBrush.PSObject.BaseObject
$application.Resources['BlackColor'] = [System.Windows.Media.Colors]::Black
$plugin = [Activator]::CreateInstance($pluginType)
$createSectionHeading = $pluginType.GetMethod('CreateSectionHeading', [Reflection.BindingFlags]'Static,NonPublic')
$sectionHeading = $createSectionHeading.Invoke($null, [object[]]@('Grinding Strength'))
if ($sectionHeading.FontSize -gt 14 -or $sectionHeading.Margin.Bottom -gt 6) {
    throw 'Section headings must use compact typography and vertical spacing.'
}
$setting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($plugin).Values['Grinding Strength']
$parent = New-Object System.Windows.Controls.StackPanel
$bindings = New-Object System.Windows.Controls.StackPanel
$refresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($plugin, [object[]]@(
    $parent.PSObject.BaseObject, 'Grinding Strength', 'Grinding Strength', $false, $read, $true,
    $refresh, $bindings.PSObject.BaseObject)) | Out-Null
$attachDismissal = $pluginType.GetMethod('AttachConditionSelectionDismissal', $flags)
$attachDismissal.Invoke($plugin, [object[]]@($parent.PSObject.BaseObject))
$parameterLayout = $parent.Children[0].Child
$details = $parameterLayout.Children[2]
$parameterHeader = $parameterLayout.Children[0]
$parameterSeparator = $parameterLayout.Children[1]
if ($null -eq $parameterSeparator -or $parameterSeparator -isnot [System.Windows.Controls.Border] -or
    $parameterSeparator.Visibility -ne [System.Windows.Visibility]::Collapsed -or
    $parameterSeparator.Margin.Bottom -ne 6 -or $parameterSeparator.VerticalAlignment -ne [System.Windows.VerticalAlignment]::Bottom) {
    throw 'The parameter separator must be hidden when the block is collapsed.'
}
$conditionBorder = $details.Children[0].Children[0]
$bindingBorder = $details.Children[1]
if ($null -ne $conditionBorder.Background -or
    $null -eq $bindingBorder.Background -or
    -not [object]::ReferenceEquals($bindingBorder.Child, $bindings)) {
    throw 'Only the bindings section should have a background.'
}
if ($details.ColumnDefinitions[0].Width.Value -ne 1 -or
    $details.ColumnDefinitions[1].Width.Value -ne 3) {
    throw 'The settings and bindings columns must use the compact 1:3 layout.'
}
if ($parameterHeader.ColumnDefinitions[0].Width.Value -ne 28 -or
    -not $parameterHeader.ColumnDefinitions[4].Width.IsAuto) {
    throw 'The Auto-Update toggle must have its full width available.'
}
if ($parameterHeader.ColumnDefinitions[1].Width.Value -ne 3 -or
    $parameterHeader.ColumnDefinitions[2].Width.Value -ne 1) {
    throw 'The slider must use one quarter of the flexible parameter header width.'
}
$dynamicToggle = $parameterHeader.Children | Where-Object {
    $_.GetType().Name -eq 'SHToggleCheckbox' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 4
}
if ($null -eq $dynamicToggle -or $dynamicToggle.IsEnabled -or $dynamicToggle.Opacity -ne 0.5) {
    throw 'Dynamic mode must be disabled and dimmed when no return block exists.'
}
$section = $conditionBorder.Child
$toolbar = $section.Children[0]
$rootZone = $section.Children[1]
$list = $rootZone.Child
$actions = $section.Children[2]
$addReturn = $toolbar.Children[0]
$addConditional = $toolbar.Children[1]
$addFilter = $toolbar.Children[2]
if ($list.GetType().Name -ne 'StackPanel' -or
    $addReturn.GetType().Name -ne 'SHButtonSecondary' -or
    $addConditional.GetType().Name -ne 'SHButtonSecondary' -or
    $addFilter.GetType().Name -ne 'SHButtonSecondary' -or $toolbar.GetType().Name -ne 'WrapPanel') {
    throw 'The block editor must use the shared panel and SimHub add buttons.'
}
if ($toolbar.HorizontalAlignment -ne [System.Windows.HorizontalAlignment]::Right) {
    throw 'The Add buttons must be aligned on the right of the editor.'
}
if ($addReturn.Height -ne $addConditional.Height -or $addReturn.Height -ne $addFilter.Height -or $addReturn.Height -ne 30) {
    throw 'All Add buttons must have the same fixed height.'
}
function Assert-ActionLayout($row, $button, $label, $control) {
    if ($null -eq $button -or $null -eq $label -or $null -eq $control -or
        [System.Windows.Controls.Grid]::GetColumn($button) -ne 0 -or
        [System.Windows.Controls.Grid]::GetColumn($label) -ne 1 -or
        [System.Windows.Controls.Grid]::GetColumn($control) -ne 2) {
        throw 'Add condition and fallback controls must share the same row.'
    }
    foreach ($width in @(360, 600)) {
        $row.Measure((New-Object System.Windows.Size($width, [double]::PositiveInfinity)))
        $row.Arrange((New-Object System.Windows.Rect(0, 0, $width, $row.DesiredSize.Height)))
        $buttonPoint = $button.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row)
        $labelPoint = $label.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row)
        $inputPoint = $control.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row)
        if ($button.ActualWidth -le 0 -or $label.ActualWidth -le 0 -or $control.ActualWidth -le 0 -or
            [Math]::Abs(($buttonPoint.Y + $button.ActualHeight / 2) - ($inputPoint.Y + $control.ActualHeight / 2)) -gt 1 -or
            [Math]::Abs(($buttonPoint.Y + $button.ActualHeight / 2) - ($labelPoint.Y + $label.ActualHeight / 2)) -gt 1 -or
            $buttonPoint.X + $button.ActualWidth -gt $labelPoint.X -or
            $labelPoint.X + $label.ActualWidth -gt $inputPoint.X -or
            $inputPoint.X + $control.ActualWidth -gt $width) {
            throw "Condition action controls overlap or are misaligned at width $width."
        }
    }
}
$hapticsParent = New-Object System.Windows.Controls.StackPanel
$hapticsBindings = New-Object System.Windows.Controls.StackPanel
$hapticsRefresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($plugin, [object[]]@(
    $hapticsParent.PSObject.BaseObject, 'Haptics', 'Haptics', $true, $read, $true,
    $hapticsRefresh, $hapticsBindings.PSObject.BaseObject)) | Out-Null
$hapticsSection = $hapticsParent.Children[0].Child.Children[2].Children[0].Children[0].Child
$hapticsActions = $hapticsSection.Children[2]
$hapticsFallback = $hapticsActions.Children | Where-Object { $_ -is [System.Windows.Controls.ComboBox] }
$hapticsSetting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($plugin).Values['Haptics']
$hapticsFallback.SelectedIndex = 1
if (-not $hapticsSetting.DefaultBoolean) { throw 'The haptics fallback selector did not update its setting.' }
$hapticsFallback.SelectedIndex = 0
if ($hapticsSetting.DefaultBoolean) { throw 'The haptics fallback selector did not clear its setting.' }
function Click-Button($button) {
    if ($button -is [System.Windows.Controls.Expander]) {
        $button.IsExpanded = -not $button.IsExpanded
        return
    }
    try {
        $button.RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent)))
    }
    catch {
        throw $_.Exception.ToString()
    }
}

$setting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($plugin).Values['Grinding Strength']
$addButtons = @($addReturn, $addConditional, $addFilter)
$blockKind = $assembly.GetType('User.BDHEnhancedControls.ConditionBlockKind', $true)
$returnMode = $assembly.GetType('User.BDHEnhancedControls.ReturnValueMode', $true)
if ($addButtons.Count -ne 3 -or $addButtons[0].Content -notmatch 'return value' -or
    $addButtons[1].Content -notmatch 'conditional block' -or $addButtons[2].Content -notmatch 'filter') {
    throw 'The editor toolbar must expose return-value, conditional-block and filter buttons.'
}

Click-Button $addConditional
$refresh[0].Invoke($null)
if ($dynamicToggle.IsEnabled) {
    throw 'A conditional group without a return value must not enable dynamic mode.'
}
if ($setting.Blocks.Count -ne 1 -or $list.Children.Count -ne 1 -or
    $setting.Blocks[0].Kind -ne [Enum]::Parse($blockKind, 'Conditional')) {
    throw 'Add conditional block did not create a conditional root node.'
}
$group = $setting.Blocks[0]
if ($parameterSeparator.Visibility -ne [System.Windows.Visibility]::Visible) {
    throw 'Adding a block must show the expanded parameter separator.'
}
$groupCard = $list.Children[0]
$groupRoot = $groupCard.Child
$groupTitle = $groupRoot.Children[0]
$groupSeparator = $groupRoot.Children[1]
if ($null -eq $groupSeparator -or $groupSeparator -isnot [System.Windows.Controls.Border] -or
    $groupSeparator.Visibility -ne [System.Windows.Visibility]::Visible -or
    $groupSeparator.Margin.Bottom -ne 6) {
    throw 'An expanded block must show its separator.'
}
$groupFormulaRow = $groupRoot.Children[2]
$groupZone = $groupRoot.Children[3]
$groupChildren = $groupZone.Child
foreach ($zone in @($rootZone, $groupZone)) {
    if ($zone.GetType().Name -ne 'Border' -or $zone.CornerRadius.TopLeft -ne 5 -or
        $zone.CornerRadius.TopRight -ne 5 -or $zone.CornerRadius.BottomLeft -ne 5 -or
        $zone.CornerRadius.BottomRight -ne 5 -or $zone.Padding.Left -ne 5 -or
        $zone.Padding.Top -ne 5 -or $zone.Padding.Right -ne 5 -or $zone.Padding.Bottom -ne 5) {
        throw 'Root and nested insertion zones must have rounded corners and 5px padding on every side.'
    }
}
$groupFormula = $groupFormulaRow.Children | Where-Object { $formulaType.IsInstanceOfType($_) }
if ($group.ConditionFormula.Expression -ne '' -or $null -eq $groupFormula -or
    $groupFormulaRow.Children.Count -ne 1) {
    throw "A conditional block must use one SimHub formula editor without an interpreter selector (children=$($groupFormulaRow.Children.Count))."
}
if ($groupFormulaRow.ColumnDefinitions[0].MinWidth -gt 120 -or
    $groupTitle.MinHeight -gt 28) {
    throw 'The block formula editor still enforces an unnecessarily wide minimum.'
}
$groupFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('[Gear] > 0', [Enum]::Parse($interpreterType, 'NCalc')))
if ($group.ConditionFormula.Expression -ne '[Gear] > 0') {
    throw 'Editing a group predicate did not update its model.'
}
$groupActions = $groupTitle.Children | Where-Object { $_ -is [System.Windows.Controls.StackPanel] }
if (-not [object]::ReferenceEquals($groupActions.Background, [System.Windows.Media.Brushes]::Transparent)) {
    throw 'The action background must reveal the block background without blending it twice.'
}
$mouseEnter = New-Object System.Windows.Input.MouseEventArgs([System.Windows.Input.Mouse]::PrimaryDevice, 0)
$mouseEnter.RoutedEvent = [System.Windows.UIElement]::MouseEnterEvent
$groupTitle.RaiseEvent($mouseEnter)
if ($groupActions.Visibility -ne [System.Windows.Visibility]::Visible) {
    throw 'Block title actions did not appear on hover.'
}
$titleText = $groupTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.TextBlock] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 1
}
$titleSpace = $groupTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 1
}
$expandButton = $groupTitle.Children | Where-Object {
    $_.GetType().Name -eq 'SHExpander' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 0
}
$groupValueBox = $groupTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 4
}
$groupSlider = $groupTitle.Children | Where-Object { $_ -is [System.Windows.Controls.Slider] }
$groupHandle = $groupTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.TextBlock] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 6
}
if ($null -eq $groupSlider -or [System.Windows.Controls.Grid]::GetColumn($groupSlider) -ne 2 -or
    $null -eq $groupHandle -or $groupSlider.IsEnabled) {
    throw 'A numeric group header must place its read-only slider before the value and drag handle.'
}
$groupValueLabel = $groupValueBox.Child
if ($groupValueLabel -isnot [System.Windows.Controls.TextBlock] -or $groupValueLabel.Text -ne 'N/A' -or $groupValueBox.Width -ne 78 -or
    $groupValueBox.Background.Color.R -le $groupCard.Background.Color.R) {
    throw 'Each block must show an initially empty, lighter value box immediately before its expand button.'
}
if ($groupValueLabel.TextAlignment -ne [System.Windows.TextAlignment]::Center -or
    $groupValueLabel.VerticalAlignment -ne [System.Windows.VerticalAlignment]::Center) {
    throw 'The value text must be centered horizontally and vertically.'
}
if (-not $group.IsExpanded -or $groupFormulaRow.Visibility -ne [System.Windows.Visibility]::Visible -or
    $groupZone.Visibility -ne [System.Windows.Visibility]::Visible -or
    -not $expandButton.IsExpanded) {
    throw 'A newly added conditional block must be expanded.'
}
$nameEditor = $groupTitle.Children | Where-Object { $_ -is [System.Windows.Controls.TextBox] }
$sourceParameters = New-Object System.Windows.Interop.HwndSourceParameters('ConditionEditorRenameTests')
$sourceParameters.Width = 800
$sourceParameters.Height = 600
$presentationSource = New-Object System.Windows.Interop.HwndSource($sourceParameters)
$presentationSource.RootVisual = $parent
try {
    if ($null -eq $expandButton -or $expandButton.Width -ne 28 -or $expandButton.Height -ne 19 -or
        -not $expandButton.IsExpanded) {
        throw 'A conditional group must display a correctly sized expand button and chevron.'
    }
    Click-Button $expandButton
    if ($group.IsExpanded -or $groupZone.Visibility -ne [System.Windows.Visibility]::Collapsed -or
        $groupFormulaRow.Visibility -ne [System.Windows.Visibility]::Collapsed -or
        $expandButton.IsExpanded -or $groupSeparator.Visibility -ne [System.Windows.Visibility]::Collapsed) {
        throw 'The expand button must collapse the children and update its chevron.'
    }
    Click-Button $expandButton
    if (-not $group.IsExpanded -or $groupZone.Visibility -ne [System.Windows.Visibility]::Visible -or
        $groupFormulaRow.Visibility -ne [System.Windows.Visibility]::Visible -or
        -not $expandButton.IsExpanded -or $groupSeparator.Visibility -ne [System.Windows.Visibility]::Visible) {
        throw 'The expand button must expand the children and update its chevron.'
    }

    $groupTitle.Measure((New-Object System.Windows.Size(500, [double]::PositiveInfinity)))
    $groupTitle.Arrange((New-Object System.Windows.Rect(0, 0, 500, $groupTitle.DesiredSize.Height)))
    $groupValueLabel.Text = '345'
    $groupValueLabel.InvalidateMeasure()
    $groupTitle.InvalidateMeasure()
    $groupTitle.Measure((New-Object System.Windows.Size(500, [double]::PositiveInfinity)))
    $groupTitle.Arrange((New-Object System.Windows.Rect(0, 0, 500, $groupTitle.DesiredSize.Height)))
    $valuePosition = $groupValueLabel.TranslatePoint((New-Object System.Windows.Point(0, 0)), $groupValueBox)
    if ($groupValueLabel.ActualWidth -le 0 -or $groupValueLabel.ActualHeight -le 0 -or
        [Math]::Abs($valuePosition.X + $groupValueLabel.ActualWidth / 2 - $groupValueBox.ActualWidth / 2) -gt 1 -or
        [Math]::Abs($valuePosition.Y + $groupValueLabel.ActualHeight / 2 - $groupValueBox.ActualHeight / 2) -gt 1) {
        throw 'The value text must be laid out in the center of its box.'
    }
    $frenchResources = [xml](Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Languages\User.BDHEnhancedControls.fr.resx') -Raw -Encoding UTF8)
    $frenchDisabled = ($frenchResources.root.data | Where-Object { $_.name -eq 'BDHEnhancedControls_Disabled' }).value
    $groupValueLabel.Text = $frenchDisabled
    $groupValueLabel.Measure((New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)))
    if ($groupValueLabel.DesiredSize.Width -gt $groupValueBox.Width - $groupValueBox.Padding.Left - $groupValueBox.Padding.Right -or
        $groupValueLabel.DesiredSize.Height -gt $groupValueBox.Height - $groupValueBox.Padding.Top - $groupValueBox.Padding.Bottom) {
        throw 'The value box must fit the complete localized Disabled label.'
    }
    $groupValueLabel.Text = ''
    if ($titleText.HorizontalAlignment -ne [System.Windows.HorizontalAlignment]::Left -or
        $titleText.ActualWidth -le 0 -or $titleText.ActualWidth -ge $titleSpace.ActualWidth) {
        throw 'A short title must occupy only its actual text width, leaving a separate empty area.'
    }
    $groupTitle.RaiseEvent($mouseEnter)
    $shortTextPosition = $titleText.TranslatePoint((New-Object System.Windows.Point(0, 0)), $groupTitle)
    $shortActionsPosition = $groupActions.TranslatePoint((New-Object System.Windows.Point(0, 0)), $groupTitle)
    if ([Math]::Abs($shortActionsPosition.X - ($shortTextPosition.X + $titleText.ActualWidth + 4)) -gt 2) {
        throw 'The title actions must have a small gap after a short title.'
    }
    $gapPoint = $titleSpace.TranslatePoint(
        (New-Object System.Windows.Point(($titleSpace.ActualWidth - 10), ($titleSpace.ActualHeight / 2))), $groupTitle)
    $gapHit = [System.Windows.Media.VisualTreeHelper]::HitTest($groupTitle, $gapPoint)
    if ($null -eq $gapHit -or -not [object]::ReferenceEquals($gapHit.VisualHit, $titleSpace)) {
        throw 'A click in the free space after a short title must target the empty title area.'
    }
    $shortTitle = $titleText.Text
    $titleText.Text = 'A very long conditional block title that should use the entire available title area without covering the buttons'
    $titleText.InvalidateMeasure()
    $groupTitle.InvalidateMeasure()
    $mouseLeave = New-Object System.Windows.Input.MouseEventArgs([System.Windows.Input.Mouse]::PrimaryDevice, 0)
    $mouseLeave.RoutedEvent = [System.Windows.UIElement]::MouseLeaveEvent
    $groupTitle.RaiseEvent($mouseLeave)
    $groupTitle.Measure((New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)))
    $widthWithoutActions = $groupTitle.DesiredSize.Width
    $groupTitle.RaiseEvent($mouseEnter)
    $groupTitle.Measure((New-Object System.Windows.Size([double]::PositiveInfinity, [double]::PositiveInfinity)))
    if ($groupTitle.DesiredSize.Width -ne $widthWithoutActions -or
        [System.Windows.Controls.Grid]::GetColumn($groupActions) -ne 1 -or
        $groupActions.HorizontalAlignment -ne [System.Windows.HorizontalAlignment]::Left) {
        throw 'Showing title actions must not increase the desired width of a long title.'
    }
    $groupTitle.Measure((New-Object System.Windows.Size(500, [double]::PositiveInfinity)))
    $groupTitle.Arrange((New-Object System.Windows.Rect(0, 0, 500, $groupTitle.DesiredSize.Height)))
    $groupTitle.RaiseEvent($mouseEnter)
    $actionsPosition = $groupActions.TranslatePoint((New-Object System.Windows.Point(0, 0)), $groupTitle)
    $spacePosition = $titleSpace.TranslatePoint((New-Object System.Windows.Point(0, 0)), $groupTitle)
    if ($actionsPosition.X -lt $spacePosition.X -or
        $actionsPosition.X + $groupActions.ActualWidth -gt $spacePosition.X + $titleSpace.ActualWidth + 0.1 -or
        $null -eq $titleText.OpacityMask) {
        throw 'Title actions must stay within the title area.'
    }
    if ($titleText.ActualWidth -lt $titleSpace.ActualWidth - 12 -or
        $titleText.ActualWidth -gt $titleSpace.ActualWidth) {
        throw "A long title must consume its available space (text=$($titleText.ActualWidth), space=$($titleSpace.ActualWidth), column=$($groupTitle.ColumnDefinitions[1].ActualWidth))."
    }
    $textPoint = $titleText.TranslatePoint(
        (New-Object System.Windows.Point(($titleText.ActualWidth / 2), ($titleText.ActualHeight / 2))), $groupTitle)
    $textHit = [System.Windows.Media.VisualTreeHelper]::HitTest($groupTitle, $textPoint)
    if ($null -eq $textHit -or -not [object]::ReferenceEquals($textHit.VisualHit, $titleText)) {
        throw "A click on a long title must target the text (hit=$($textHit.VisualHit), point=$textPoint, clip=$($titleText.Clip.Rect), text=$($titleText.ActualWidth)x$($titleText.ActualHeight), actions=$($groupActions.RenderTransform.Value))."
    }
    $titleText.Text = $shortTitle

    $spaceDoubleClick = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    [System.Windows.Input.MouseButtonEventArgs].GetProperty('ClickCount').GetSetMethod($true).Invoke(
        $spaceDoubleClick, [object[]]@(2)) | Out-Null
    $spaceDoubleClick.RoutedEvent = [System.Windows.UIElement]::MouseLeftButtonDownEvent
    $titleSpace.RaiseEvent($spaceDoubleClick)
    if ($group.IsExpanded -or $groupZone.Visibility -ne [System.Windows.Visibility]::Collapsed -or
        $groupFormulaRow.Visibility -ne [System.Windows.Visibility]::Collapsed -or
        $nameEditor.Visibility -ne [System.Windows.Visibility]::Collapsed) {
        throw 'Double-clicking the empty title space must collapse the group without starting rename.'
    }
    $spaceDoubleClick.Handled = $false
    $titleSpace.RaiseEvent($spaceDoubleClick)
    if (-not $group.IsExpanded -or $groupZone.Visibility -ne [System.Windows.Visibility]::Visible -or
        $groupFormulaRow.Visibility -ne [System.Windows.Visibility]::Visible) {
        throw 'Double-clicking the empty title space again must expand the group.'
    }

    $doubleClick = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    [System.Windows.Input.MouseButtonEventArgs].GetProperty('ClickCount').GetSetMethod($true).Invoke(
        $doubleClick, [object[]]@(2)) | Out-Null
    $doubleClick.RoutedEvent = [System.Windows.UIElement]::MouseLeftButtonDownEvent
    $titleText.RaiseEvent($doubleClick)
    if ($nameEditor.Visibility -ne [System.Windows.Visibility]::Visible) {
        throw 'Double-clicking a block title must start renaming.'
    }
    $nameEditor.Text = 'Renamed group'
    $enter = New-Object System.Windows.Input.KeyEventArgs(
        [System.Windows.Input.Keyboard]::PrimaryDevice, $presentationSource, 0, [System.Windows.Input.Key]::Enter)
    $enter.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
    $nameEditor.RaiseEvent($enter)
    if ($group.Name -ne 'Renamed group' -or $titleText.Text -ne 'Renamed group' -or
        $nameEditor.Visibility -ne [System.Windows.Visibility]::Collapsed) {
        throw 'Enter must commit the edited name and exit rename mode.'
    }
    Click-Button $groupActions.Children[0]
    $nameEditor.Text = 'Cancelled rename'
    $escape = New-Object System.Windows.Input.KeyEventArgs(
        [System.Windows.Input.Keyboard]::PrimaryDevice, $presentationSource, 0, [System.Windows.Input.Key]::Escape)
    $escape.RoutedEvent = [System.Windows.Input.Keyboard]::PreviewKeyDownEvent
    $nameEditor.RaiseEvent($escape)
    if ($group.Name -ne 'Renamed group' -or $titleText.Text -ne 'Renamed group' -or
        $nameEditor.Visibility -ne [System.Windows.Visibility]::Collapsed) {
        throw 'Escape must restore the original name and exit rename mode.'
    }
}
finally {
    $presentationSource.RootVisual = $null
    $presentationSource.Dispose()
}
$conditionBlockType = $assembly.GetType('User.BDHEnhancedControls.ConditionBlock', $true)
$collapsedBlock = [Activator]::CreateInstance($conditionBlockType)
$collapsedBlock.Kind = [Enum]::Parse($blockKind, 'Conditional')
$collapsedBlock.IsExpanded = $false
$collapsedChild = [Activator]::CreateInstance($conditionBlockType)
$collapsedChild.Kind = [Enum]::Parse($blockKind, 'ReturnValue')
$collapsedBlock.Children.Add($collapsedChild)
$collapsedSiblingsType = [Collections.Generic.List``1].MakeGenericType($conditionBlockType)
$collapsedSiblings = [Activator]::CreateInstance($collapsedSiblingsType)
$collapsedSiblings.Add($collapsedBlock)
$collapsedPanel = New-Object System.Windows.Controls.StackPanel
$pluginType.GetMethod('AddConditionBlockEditor', $flags).Invoke($plugin, [object[]]@(
    $collapsedPanel.PSObject.BaseObject, 'Grinding Strength', $setting, $collapsedSiblings, $collapsedBlock, $false))
$collapsedRoot = $collapsedPanel.Children[0].Child
$collapsedTitle = $collapsedRoot.Children[0]
$collapsedZone = $collapsedRoot.Children[2]
$collapsedButton = $collapsedTitle.Children | Where-Object {
    $_.GetType().Name -eq 'SHExpander' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 0
}
if ($collapsedZone.Visibility -ne [System.Windows.Visibility]::Collapsed -or
    $collapsedRoot.Children[2].Visibility -ne [System.Windows.Visibility]::Collapsed -or
    $collapsedButton.IsExpanded) {
    throw 'A previously collapsed group must restore its collapsed state and chevron.'
}
Click-Button $collapsedButton
if (-not $collapsedBlock.IsExpanded -or $collapsedZone.Visibility -ne [System.Windows.Visibility]::Visible -or
    $collapsedRoot.Children[2].Visibility -ne [System.Windows.Visibility]::Visible) {
    throw 'A restored collapsed group must expand when its chevron is clicked.'
}
$collapsedLeaf = [Activator]::CreateInstance($conditionBlockType)
$collapsedLeaf.Kind = [Enum]::Parse($blockKind, 'ReturnValue')
$collapsedLeaf.IsExpanded = $false
$conditionBlockType.GetField('EffectiveValue', $flags).SetValue($collapsedLeaf, [int]0)
$conditionBlockType.GetField('IsReturned', $flags).SetValue($collapsedLeaf, $true)
$collapsedSiblings.Add($collapsedLeaf)
$pluginType.GetMethod('AddConditionBlockEditor', $flags).Invoke($plugin, [object[]]@(
    $collapsedPanel.PSObject.BaseObject, 'Grinding Strength', $setting, $collapsedSiblings, $collapsedLeaf, $false))
$collapsedLeafRoot = $collapsedPanel.Children[1].Child
$initialActiveBox = $collapsedLeafRoot.Children[0].Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 4
}
$initialAccent = $pluginType.GetMethod('GetSimHubAccentBrush', [Reflection.BindingFlags]'Static,NonPublic').Invoke($null, @())
if ($initialActiveBox.Child.Children[1].Text -ne '0' -or $initialActiveBox.Background.ToString() -ne $initialAccent.ToString() -or
    $initialActiveBox.Background.Opacity -ne 0.5) {
    throw 'A block already holding an effective value must start with an accented value box.'
}
$collapsedLeafButton = $collapsedLeafRoot.Children[0].Children | Where-Object {
    $_.GetType().Name -eq 'SHExpander' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 0
}
if ($collapsedLeafRoot.Children[2].Visibility -ne [System.Windows.Visibility]::Collapsed -or
    $collapsedLeafButton.IsExpanded) {
    throw 'A previously collapsed return-value block must restore its collapsed state.'
}
Click-Button $collapsedLeafButton
if (-not $collapsedLeaf.IsExpanded -or $collapsedLeafRoot.Children[2].Visibility -ne [System.Windows.Visibility]::Visible) {
    throw 'A restored collapsed return-value block must open when clicked.'
}
$returnValueLabels = $pluginType.GetField('_conditionReturnValueLabels', $flags).GetValue($plugin)
$returnSliderUpdates = $pluginType.GetField('_conditionReturnSliderUpdates', $flags).GetValue($plugin)
$expansionUpdates = $pluginType.GetField('_conditionExpansionUpdates', $flags).GetValue($plugin)
$collapsedActions = $collapsedTitle.Children | Where-Object { $_ -is [System.Windows.Controls.StackPanel] }
Click-Button $collapsedActions.Children[2]
if ($returnValueLabels.ContainsKey($collapsedBlock) -or $returnValueLabels.ContainsKey($collapsedChild) -or
    $returnSliderUpdates.ContainsKey($collapsedBlock) -or $returnSliderUpdates.ContainsKey($collapsedChild) -or
    $expansionUpdates.ContainsKey($collapsedBlock) -or $expansionUpdates.ContainsKey($collapsedChild)) {
    throw 'Deleting a group must release its labels and expansion handlers for the entire subtree.'
}

$selectBlock = $pluginType.GetMethod('SelectConditionBlock', [Reflection.BindingFlags]'Instance,NonPublic')
$getAccent = $pluginType.GetMethod('GetSimHubAccentBrush', [Reflection.BindingFlags]'Static,NonPublic')
$resolvedAccent = $getAccent.Invoke($null, @())
$expectedAccent = $resolvedAccent.ToString()
$expectedAccentOpacity = $resolvedAccent.Opacity
$defaultGroupBackground = $groupCard.Background
$selectBlock.Invoke($plugin, [object[]]@($setting, $setting.Blocks, $list.PSObject.BaseObject, $group, $groupCard.PSObject.BaseObject))
if (-not [object]::ReferenceEquals($groupActions.Background, [System.Windows.Media.Brushes]::Transparent)) {
    throw 'The selected block background must remain visible behind its actions.'
}
if ($groupCard.Background.ToString() -ne $expectedAccent -or $groupCard.Background.Opacity -ne 0.5 -or
    $groupCard.BorderBrush.Opacity -ne $expectedAccentOpacity -or $resolvedAccent.Opacity -ne $expectedAccentOpacity) {
    throw 'The selected block must use the SimHub accent background at 50% opacity without changing the shared accent.'
}
foreach ($addButton in @($addReturn, $addConditional, $addFilter)) {
    $addMouseDown = New-Object System.Windows.Input.MouseButtonEventArgs(
        [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
    $addMouseDown.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
    $addButton.RaiseEvent($addMouseDown)
    if ($addMouseDown.Handled -or
        -not [object]::ReferenceEquals($pluginType.GetField('_selectedBlock', $flags).GetValue($plugin), $group)) {
        throw 'Clicking either Add button must preserve the selected block.'
    }
}
$outsideMouseDown = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$outsideMouseDown.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
$bindingBorder.RaiseEvent($outsideMouseDown)
if ($outsideMouseDown.Handled -or $null -ne $pluginType.GetField('_selectedBlock', $flags).GetValue($plugin) -or
    -not [object]::ReferenceEquals($groupCard.Background, $defaultGroupBackground)) {
    throw "Clicking outside blocks must clear the selection and restore the original background (handled=$($outsideMouseDown.Handled), selected=$($pluginType.GetField('_selectedBlock', $flags).GetValue($plugin)), background=$($groupCard.Background), original=$defaultGroupBackground)."
}
$blockMouseDown = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$blockMouseDown.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
$groupCard.RaiseEvent($blockMouseDown)
if (-not [object]::ReferenceEquals($pluginType.GetField('_selectedBlock', $flags).GetValue($plugin), $group) -or
    $groupCard.Background.ToString() -ne $expectedAccent -or $groupCard.Background.Opacity -ne 0.5) {
    throw 'Clicking a block must select it and show the accent background.'
}
$blockToggle = $groupTitle.Children | Where-Object { $_.GetType().Name -eq 'SHToggleCheckbox' }
if ([System.Windows.Controls.Grid]::GetColumn($blockToggle) -ne 5) {
    throw 'The block enabled/disabled toggle must be at the far right of the title.'
}
if (-not $groupTitle.ColumnDefinitions[5].Width.IsAuto) {
    throw 'The block switch column must fit the native toggle rather than clipping it to a fixed width.'
}
$blockToggle.Width = 60
$blockToggle.Height = 24
$layoutParameters = New-Object System.Windows.Interop.HwndSourceParameters('ConditionEditorToggleLayout')
$layoutParameters.Width = 800
$layoutParameters.Height = 600
$layoutSource = New-Object System.Windows.Interop.HwndSource($layoutParameters)
$layoutSource.RootVisual = $parent
$parameterSwitch = $dynamicToggle
$parameterSwitch.Width = 60
$parameterSwitch.Height = 24
$parameterHeader.Measure((New-Object System.Windows.Size(700, [double]::PositiveInfinity)))
$parameterHeader.Arrange((New-Object System.Windows.Rect(0, 0, 700, $parameterHeader.DesiredSize.Height)))
$parameterExpander = $parameterHeader.Children | Where-Object { $_.GetType().Name -eq 'SHExpander' }
$parameterSlider = $parameterHeader.Children | Where-Object { $_ -is [System.Windows.Controls.Slider] }
$parameterValue = $parameterHeader.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 3
}
$parameterHandle = $parameterHeader.Children | Where-Object {
    $_ -is [System.Windows.Controls.TextBlock] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 5
}
if ([System.Windows.Controls.Grid]::GetColumn($parameterExpander) -ne 0 -or
    [System.Windows.Controls.Grid]::GetColumn($parameterSlider) -ne 2 -or
    $null -eq $parameterValue -or $null -eq $parameterHandle) {
    throw 'The parameter title must place the expander, slider, value and drag handle in order.'
}
$switchPosition = $parameterSwitch.TranslatePoint((New-Object System.Windows.Point(0, 0)), $parameterHeader)
$expanderPosition = $parameterExpander.TranslatePoint((New-Object System.Windows.Point(0, 0)), $parameterHeader)
$sliderPosition = $parameterSlider.TranslatePoint((New-Object System.Windows.Point(0, 0)), $parameterHeader)
$parameterValuePosition = $parameterValue.TranslatePoint((New-Object System.Windows.Point(0, 0)), $parameterHeader)
$parameterHandlePosition = $parameterHandle.TranslatePoint((New-Object System.Windows.Point(0, 0)), $parameterHeader)
if ($parameterSwitch.ActualWidth -lt 60 -or $parameterSwitch.ActualHeight -lt 24 -or
    $switchPosition.X + $parameterSwitch.ActualWidth -gt $parameterHeader.ActualWidth -or
    $expanderPosition.X + $parameterExpander.ActualWidth -gt $sliderPosition.X -or
    $sliderPosition.X + $parameterSlider.ActualWidth -gt $parameterValuePosition.X -or
    $parameterValuePosition.X + $parameterValue.ActualWidth -gt $switchPosition.X -or
    $switchPosition.X + $parameterSwitch.ActualWidth -gt $parameterHandlePosition.X -or
    $parameterSlider.Margin.Right -ne $groupSlider.Margin.Right -or
    $parameterSwitch.GetType() -ne $blockToggle.GetType()) {
    throw 'The parameter switch must be fully visible and not overlap the expander.'
}
$groupTitle.Measure((New-Object System.Windows.Size(500, [double]::PositiveInfinity)))
$groupTitle.Arrange((New-Object System.Windows.Rect(0, 0, 500, $groupTitle.DesiredSize.Height)))
if ($blockToggle.ActualWidth -lt 60 -or $blockToggle.ActualHeight -lt 24 -or
    $groupTitle.ColumnDefinitions[5].ActualWidth -lt 60) {
    throw "The block switch was clipped during WPF layout (toggle=$($blockToggle.ActualWidth)x$($blockToggle.ActualHeight), column=$($groupTitle.ColumnDefinitions[5].ActualWidth), title=$($groupTitle.DesiredSize))."
}
$layoutSource.RootVisual = $null
$layoutSource.Dispose()
$blockToggle.ClearValue([System.Windows.FrameworkElement]::WidthProperty)
$blockToggle.ClearValue([System.Windows.FrameworkElement]::HeightProperty)
$blockToggle.IsChecked = $false
if ($group.Enabled -or $groupCard.Opacity -ge 1) {
    throw 'Disabling a group must gray the whole block and its descendants.'
}
$blockToggle.IsChecked = $true
if (-not $group.Enabled -or $groupCard.Opacity -ne 1) {
    throw 'Enabling a group did not restore its normal appearance.'
}
$previewMouseDown = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$previewMouseDown.RoutedEvent = [System.Windows.UIElement]::PreviewMouseLeftButtonDownEvent
$addReturn.RaiseEvent($previewMouseDown)
$selectedBlock = $pluginType.GetField('_selectedBlock', $flags).GetValue($plugin)
if ($previewMouseDown.Handled -or -not [object]::ReferenceEquals($selectedBlock, $group)) {
    throw 'A toolbar mouse event was intercepted or cleared the selected block before its click.'
}
Click-Button $addReturn
$refresh[0].Invoke($null)
if (-not $dynamicToggle.IsEnabled -or $dynamicToggle.Opacity -ne 1) {
    throw 'Adding an enabled return value must make dynamic mode available.'
}
$dynamicToggle.IsChecked = $false
if ($setting.AutoUpdateEnabled) { throw 'The dynamic switch must disable dynamic mode.' }
$dynamicToggle.IsChecked = $true
if (-not $setting.AutoUpdateEnabled) { throw 'The dynamic switch must enable dynamic mode when a return exists.' }
if ($group.Children.Count -ne 1 -or $group.Children[0].Kind -ne [Enum]::Parse($blockKind, 'ReturnValue')) {
    throw 'Adding a return value to the selected group did not create a leaf.'
}
$leaf = $group.Children[0]
$leaf.Enabled = $false
$refresh[0].Invoke($null)
if ($dynamicToggle.IsEnabled -or $dynamicToggle.Opacity -ne 0.5) {
    throw 'Disabling the only return value must make dynamic mode unavailable.'
}
$leaf.Enabled = $true
$refresh[0].Invoke($null)
if ($leaf.Children.Count -ne 0 -or $leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    $leaf.ReturnFormula.Expression -ne '') {
    throw 'Return-value blocks must start in fixed mode, have an empty formula and contain no children.'
}

$leafCard = $groupChildren.Children | Where-Object { $_ -is [System.Windows.Controls.Border] } | Select-Object -First 1
$leafMouseDown = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$leafMouseDown.RoutedEvent = [System.Windows.Input.Mouse]::PreviewMouseDownEvent
$leafCard.RaiseEvent($leafMouseDown)
if (-not [object]::ReferenceEquals($pluginType.GetField('_selectedBlock', $flags).GetValue($plugin), $leaf) -or
    $leafCard.Background.ToString() -ne $expectedAccent -or $leafCard.Background.Opacity -ne 0.5 -or
    -not [object]::ReferenceEquals($groupCard.Background, $defaultGroupBackground)) {
    throw 'Selecting a child must highlight it and restore its parent background.'
}
$selectBlock.Invoke($plugin, [object[]]@($setting, $setting.Blocks, $list.PSObject.BaseObject, $group, $groupCard.PSObject.BaseObject))
$leafRoot = $leafCard.Child
$leafTitle = $leafRoot.Children[0]
$leafSeparator = $leafRoot.Children[1]
if ($null -eq $leafSeparator -or $leafSeparator -isnot [System.Windows.Controls.Border] -or
    $leafSeparator.Visibility -ne [System.Windows.Visibility]::Visible -or
    $leafSeparator.Margin.Bottom -ne 6) {
    throw 'An expanded return block must show its separator.'
}
$leafEditor = $leafRoot.Children[2]
$leafModes = $leafEditor.Children | Where-Object { $_ -is [System.Windows.Controls.StackPanel] }
$leafNumericMode = $leafModes.Children[0]
$leafFormulaMode = $leafModes.Children[1]
$leafFixedInput = $leafEditor.Children | Where-Object { $_.GetType().Name -eq 'NumericUpDown' }
foreach ($unboundedValue in @(-500.5, 1500.25)) {
    $leafFixedInput.Value = $unboundedValue
    if ([Math]::Abs($leaf.FixedValue - $unboundedValue) -gt 0.0001) {
        throw "A fixed return-value input must preserve numbers outside 0-1000 and decimals (requested=$unboundedValue, actual=$($leaf.FixedValue), input=$($leafFixedInput.Value))."
    }
}
$leafExpandButton = $leafTitle.Children | Where-Object {
    $_.GetType().Name -eq 'SHExpander' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 0
}
if (-not $leaf.IsExpanded -or $leafEditor.Visibility -ne [System.Windows.Visibility]::Visible -or
    -not $leafExpandButton.IsExpanded) {
    throw 'A newly added return-value block must be expanded.'
}
$leafValueBox = $leafTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 4
}
$leafValueLabel = $leafValueBox.Child
if ($leafValueBox.Width -ne 78) {
    throw 'An unevaluated return-value block must show a value box with N/A.'
}
$leafPopup = $leafTitle.Children | Where-Object { $_ -is [System.Windows.Controls.Primitives.Popup] }
$valueClick = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$valueClick.RoutedEvent = [System.Windows.UIElement]::MouseLeftButtonDownEvent
$leafValueBox.RaiseEvent($valueClick)
$quickNumeric = $leafPopup.Child.Child.Children[0].Content
if (-not $valueClick.Handled -or $quickNumeric.GetType().Name -ne 'NumericUpDown') {
    throw 'Clicking a fixed return value must open its numeric editor.'
}
$quickNumeric.Value = 625
if ([Math]::Abs($leaf.FixedValue - 625) -gt 0.0001 -or [Math]::Abs($leafFixedInput.Value - 625) -gt 0.0001) {
    throw 'Editing a quick numeric return must update the model and editor.'
}
$quickModes = $leafPopup.Child.Child.Children[1]
Click-Button $quickModes.Children[1]
if ($leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or
    -not $formulaType.IsInstanceOfType($leafPopup.Child.Child.Children[0].Content) -or
    $leafFormulaMode.Background.Opacity -ne 0.5) {
    throw 'The quick fx button must update the editor and selected mode.'
}
Click-Button $quickModes.Children[0]
if ($leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    -not [object]::ReferenceEquals($leafPopup.Child.Child.Children[0].Content, $quickNumeric)) {
    throw 'The quick numeric button must restore the fixed editor.'
}
$leafFixedInput.Value = 1500.25
$leafValueLabel = $leafValueBox.Child
if ($null -eq $leafValueLabel -or $leafValueBox.Width -ne 78) {
    throw 'An unevaluated return-value block must show an empty value box.'
}
$effectiveValueField = $conditionBlockType.GetField('EffectiveValue', $flags)
$isReturnedField = $conditionBlockType.GetField('IsReturned', $flags)
$valueErrorField = $conditionBlockType.GetField('ValueError', $flags)
$errorDetailsField = $conditionBlockType.GetField('ValueErrorDetails', $flags)
$isEmptyField = $conditionBlockType.GetField('IsEmptyValue', $flags)
$refreshReturnValues = $pluginType.GetMethod('RefreshConditionReturnValueLabels', $flags)
$effectiveValueField.SetValue($group, [int]345)
$effectiveValueField.SetValue($leaf, $false)
$isReturnedField.SetValue($group, $true)
$isReturnedField.SetValue($leaf, $true)
$refreshReturnValues.Invoke($plugin, @())
if ($groupValueLabel.Text -ne '345') {
    throw "Effective numeric and boolean return values must be displayed in their block headers (group=$($groupValueLabel.Text))."
}
if ($groupSlider.Value -ne 345) { throw 'The group slider must show its effective numeric value.' }
if ($groupValueBox.Background.ToString() -ne $expectedAccent -or $groupValueBox.Background.Opacity -ne 0.5 -or
    $leafValueBox.Background.ToString() -ne $expectedAccent -or $leafValueBox.Background.Opacity -ne 0.5 -or
    $resolvedAccent.Opacity -ne $expectedAccentOpacity) {
    throw 'Active return values, including false, must use the accent at 50% without changing the shared brush.'
}
$effectiveValueField.SetValue($group, [int]0)
$refreshReturnValues.Invoke($plugin, @())
if ($groupValueLabel.Text -ne '0' -or $groupValueBox.Background.ToString() -ne $expectedAccent -or
    $groupValueBox.Background.Opacity -ne 0.5) {
    throw 'A zero return value must remain visibly active.'
}
$effectiveValueField.SetValue($leaf, $true)
$refreshReturnValues.Invoke($plugin, @())
if ($effectiveValueField.GetValue($leaf) -ne $true) {
    throw 'A true effective return value must be displayed as Enabled.'
}
$isReturnedField.SetValue($leaf, $false)
$refreshReturnValues.Invoke($plugin, @())
if ($effectiveValueField.GetValue($leaf) -ne $true -or $leafValueBox.Background.Opacity -ne 1) {
    throw 'A previewed value must not be highlighted as the applied return.'
}
$valueErrorField.SetValue($leaf, $true)
$errorDetailsField.SetValue($leaf, "Full formula error`nDetails on a second line")
$refreshReturnValues.Invoke($plugin, @())
if (-not $valueErrorField.GetValue($leaf) -or
    $leafValueBox.ToolTip -isnot [System.Windows.Controls.ToolTip] -or
    $leafValueBox.ToolTip.Content.Content.Text -ne "Full formula error`nDetails on a second line") {
    throw 'A return-value error must be shown in red.'
}
$errorTooltip = $leafValueBox.ToolTip
$refreshReturnValues.Invoke($plugin, @())
if (-not [object]::ReferenceEquals($errorTooltip, $leafValueBox.ToolTip)) {
    throw 'Refreshing an unchanged formula error must not replace its visible tooltip.'
}
$valueErrorField.SetValue($leaf, $false)
$valueErrorField.SetValue($group, $true)
$errorDetailsField.SetValue($group, 'Full condition error')
$refreshReturnValues.Invoke($plugin, @())
if ($groupValueLabel.Text -ne 'Error' -or $groupValueBox.ToolTip -isnot [System.Windows.Controls.ToolTip] -or
    $groupValueBox.ToolTip.Content.Content.Text -ne 'Full condition error') {
    throw 'An invalid condition must expose its full diagnostic in the value tooltip.'
}
$valueErrorField.SetValue($group, $false)
$isEmptyField.SetValue($leaf, $true)
$refreshReturnValues.Invoke($plugin, @())
if (-not $isEmptyField.GetValue($leaf) -or
    $leafValueBox.ToolTip -isnot [string]) {
    throw 'An empty return value must be shown as N/A in gray.'
}
$isEmptyField.SetValue($leaf, $false)
$effectiveValueField.SetValue($group, $null)
$effectiveValueField.SetValue($leaf, $null)
$refreshReturnValues.Invoke($plugin, @())
if ($groupValueLabel.Text -ne 'N/A' -or $effectiveValueField.GetValue($leaf) -ne $null) {
    throw 'Stale return-value labels must clear when no effective value exists.'
}
if ($groupValueBox.Background.Color.R -le 46 -or $leafValueBox.Background.Color.R -le 46 -or
    $groupValueBox.Background.Opacity -ne 1 -or $leafValueBox.Background.Opacity -ne 1) {
    throw 'Cleared return values must restore the lighter inactive background.'
}
$leafTitleSpace = $leafTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 1
}
Click-Button $leafExpandButton
if ($leaf.IsExpanded -or $leafEditor.Visibility -ne [System.Windows.Visibility]::Collapsed -or
    $leafExpandButton.IsExpanded -or $leafSeparator.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    throw 'A return-value block must collapse its editor when its chevron is clicked.'
}
Click-Button $quickModes.Children[1]
if ($leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or
    $leafFormulaMode.Background.Opacity -ne 0.5) {
    throw 'The collapsed watermark must follow formula mode.'
}
Click-Button $quickModes.Children[0]
if ($leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    $leafNumericMode.Background.Opacity -ne 0.5) {
    throw 'The collapsed watermark must follow fixed mode.'
}
$leafSpaceDoubleClick = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
[System.Windows.Input.MouseButtonEventArgs].GetProperty('ClickCount').GetSetMethod($true).Invoke(
    $leafSpaceDoubleClick, [object[]]@(2)) | Out-Null
$leafSpaceDoubleClick.RoutedEvent = [System.Windows.UIElement]::MouseLeftButtonDownEvent
$leafTitleSpace.RaiseEvent($leafSpaceDoubleClick)
if (-not $leaf.IsExpanded -or $leafEditor.Visibility -ne [System.Windows.Visibility]::Visible -or
    $leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed')) {
    throw 'Double-clicking the empty title space must reopen a fixed return without changing its mode.'
}
if ([System.Windows.Controls.Grid]::GetColumn($leafModes) -ne 1 -or
    $leafNumericMode.Content.Kind.ToString() -ne 'Numeric' -or
    $leafFormulaMode.Content.Kind.ToString() -ne 'FunctionVariant' -or
    $leafNumericMode.Background.Opacity -ne 0.5) {
    throw 'The return editor must show both modes and highlight the selected one.'
}
Click-Button $leafFormulaMode
if ($leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or $leaf.ReturnFormula.Expression -ne '') {
    throw 'Switching a new return to formula mode must keep its default formula empty.'
}
Click-Button $leafNumericMode
if ($leaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    [Math]::Abs($leaf.FixedValue - 1500.25) -gt 0.0001 -or [Math]::Abs($leafFixedInput.Value - 1500.25) -gt 0.0001) {
    throw 'Switching back to fixed mode must preserve the fixed value.'
}
Click-Button $addReturn
if ($group.Children.Count -ne 2) {
    throw 'Add return value did not append another leaf to the selected group.'
}

$secondLeaf = $group.Children[1]
$secondLeafCard = $groupChildren.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [object]::ReferenceEquals($_.Tag, $secondLeaf)
} | Select-Object -First 1
$secondLeafEditor = $secondLeafCard.Child.Children[2]
$secondModes = $secondLeafEditor.Children | Where-Object { $_ -is [System.Windows.Controls.StackPanel] }
$secondNumericMode = $secondModes.Children[0]
$secondFormulaMode = $secondModes.Children[1]
Click-Button $secondFormulaMode
if ($secondLeaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or
    $secondFormulaMode.Background.Opacity -ne 0.5 -or $secondLeaf.ReturnFormula.Expression -ne '') {
    throw 'Selecting formula mode did not update the return leaf.'
}
$secondFormula = $secondLeafEditor.Children | Where-Object { $_ -is [System.Windows.Controls.Grid] } |
    ForEach-Object { $_.Children | Where-Object { $formulaType.IsInstanceOfType($_) } } | Select-Object -First 1
$secondFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('[Gear] * 100', [Enum]::Parse($interpreterType, 'NCalc')))
if ($secondLeaf.ReturnFormula.Expression -ne '[Gear] * 100') {
    throw 'Editing a return-value formula did not update the model.'
}
$secondTitle = $secondLeafCard.Child.Children[0]
$secondValueBox = $secondTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 4
}
$secondPopup = $secondTitle.Children | Where-Object { $_ -is [System.Windows.Controls.Primitives.Popup] }
$formulaClick = New-Object System.Windows.Input.MouseButtonEventArgs(
    [System.Windows.Input.Mouse]::PrimaryDevice, 0, [System.Windows.Input.MouseButton]::Left)
$formulaClick.RoutedEvent = [System.Windows.UIElement]::MouseLeftButtonDownEvent
$secondValueBox.RaiseEvent($formulaClick)
$quickFormula = $secondPopup.Child.Child.Children[0].Content
if (-not $formulaClick.Handled -or -not $formulaType.IsInstanceOfType($quickFormula)) {
    throw 'Clicking a formula return value must open its formula editor.'
}
$quickFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('[Gear] * 50', [Enum]::Parse($interpreterType, 'NCalc')))
if ($secondLeaf.ReturnFormula.Expression -ne '[Gear] * 50' -or $secondFormula.Expression.Expression -ne '[Gear] * 50') {
    throw 'The quick formula editor must synchronize the model and normal editor.'
}
$secondFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('[Gear] * 100', [Enum]::Parse($interpreterType, 'NCalc')))
Click-Button $secondNumericMode
if ($secondLeaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    $secondNumericMode.Background.Opacity -ne 0.5) {
    throw 'The 123 button must restore fixed-value mode.'
}
Click-Button $secondFormulaMode
if ($secondLeaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or
    $secondLeaf.ReturnFormula.Expression -ne '[Gear] * 100') {
    throw 'Switching modes must preserve the return formula.'
}
$secondFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('return 42;', [Enum]::Parse($interpreterType, 'Javascript')))
if ($secondLeaf.ReturnFormula.Interpreter -ne [Enum]::Parse($interpreterType, 'Javascript')) {
    throw 'Return-value formulas must continue to support JavaScript.'
}
$secondFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('[Gear] * 100', [Enum]::Parse($interpreterType, 'NCalc')))
$secondLeafButton = $secondLeafCard.Child.Children[0].Children | Where-Object {
    $_.GetType().Name -eq 'SHExpander' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 0
}
Click-Button $secondLeafButton
if ($secondLeafEditor.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    throw 'A formula return-value editor must be hidden when collapsed.'
}
Click-Button $secondLeafButton
if ($secondLeafEditor.Visibility -ne [System.Windows.Visibility]::Visible -or
    $secondLeaf.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or
    $secondFormula.Visibility -ne [System.Windows.Visibility]::Visible) {
    throw 'Reopening a formula return-value block must preserve its formula mode.'
}
$leafTitle = $leafRoot.Children[0]
$leafToggle = $leafTitle.Children | Where-Object { $_.GetType().Name -eq 'SHToggleCheckbox' }
if ($leafCard.Opacity -ne 1 -or $secondLeafCard.Opacity -ge 1) {
    throw 'An enabled return-value block must gray all following siblings.'
}
$leafToggle.IsChecked = $false
if ($leafCard.Opacity -ge 1 -or $secondLeafCard.Opacity -ne 1) {
    throw 'Disabling a return-value block must restore following siblings.'
}
$leafToggle.IsChecked = $true
if ($secondLeafCard.Opacity -ge 1) {
    throw 'Re-enabling a return-value block must gray following siblings again.'
}
if (@($secondLeafEditor.Children | Where-Object { $_ -is [System.Windows.Controls.ComboBox] }).Count -ne 0) {
    throw 'Return-value modes must use the fx/123 button rather than a combo box.'
}

$pluginType.GetMethod('ClearConditionBlockSelection', [Reflection.BindingFlags]'Instance,NonPublic').Invoke($plugin, @())
Click-Button $addReturn
if ($setting.Blocks.Count -ne 2 -or $setting.Blocks[1].Kind -ne [Enum]::Parse($blockKind, 'ReturnValue')) {
    throw 'Without a selected group, Add return value should append a root leaf.'
}

$rootLeaf = $setting.Blocks[1]
$rootLeafCard = $list.Children | Where-Object { [object]::ReferenceEquals($_.Tag, $rootLeaf) }
$payloadType = $assembly.GetType('User.BDHEnhancedControls.ConditionBlockDragPayload', $true)
$payload = [Activator]::CreateInstance($payloadType,
    [object[]]@($rootLeaf, $setting.Blocks, $list.PSObject.BaseObject, $rootLeafCard.PSObject.BaseObject, $setting))
$showDropMarker = $pluginType.GetMethod('ShowConditionDropMarker', [Reflection.BindingFlags]'Instance,NonPublic')
$clearDropMarker = $pluginType.GetMethod('ClearConditionDropMarker', [Reflection.BindingFlags]'Instance,NonPublic')
$showDropMarker.Invoke($plugin, [object[]]@($list, $groupCard, $false))
$firstPositionMarker = $list.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and $null -eq $_.Tag
} | Select-Object -First 1
if ($null -eq $firstPositionMarker -or $list.Children.IndexOf($firstPositionMarker) -ne 0 -or
    $list.Children.IndexOf($groupCard) -ne 1) {
    throw 'The target before the first block must be visible at sibling index zero.'
}
$clearDropMarker.Invoke($plugin, @())
$showDropMarker.Invoke($plugin, [object[]]@($list, $groupCard, $true))
$rootDropMarker = $list.Children | Where-Object { $_ -is [System.Windows.Controls.Border] -and $null -eq $_.Tag } | Select-Object -First 1
if ($null -eq $rootDropMarker -or $list.Children.IndexOf($rootDropMarker) -ne $list.Children.IndexOf($groupCard) + 1) {
    throw 'Dragging after a block did not display a sibling insertion marker outside its target.'
}
$showDropMarker.Invoke($plugin, [object[]]@($groupChildren, $null, $false))
$nestedDropMarker = $groupChildren.Children | Where-Object { $_ -is [System.Windows.Controls.Border] -and $null -eq $_.Tag } | Select-Object -Last 1
if ($null -eq $nestedDropMarker -or $groupChildren.Children.IndexOf($nestedDropMarker) -ne $groupChildren.Children.Count - 1) {
    throw 'Dragging into a group did not display the same insertion marker at the end of its child panel.'
}
$clearDropMarker.Invoke($plugin, @())
if (@($list.Children | Where-Object { $_ -is [System.Windows.Controls.Border] -and $null -eq $_.Tag }).Count -ne 0 -or
    @($groupChildren.Children | Where-Object { $_ -is [System.Windows.Controls.Border] -and $null -eq $_.Tag }).Count -ne 0) {
    throw 'Leaving a drop target did not remove the sibling marker.'
}
$emptyNestedPanel = New-Object System.Windows.Controls.StackPanel
$showDropMarker.Invoke($plugin, [object[]]@($emptyNestedPanel.PSObject.BaseObject, $null, $false))
if ($emptyNestedPanel.Children.Count -ne 1 -or
    $emptyNestedPanel.Children[0].Height -ne 3) {
    throw 'An empty conditional group must expose a visible insertion target.'
}
$clearDropMarker.Invoke($plugin, @())
$moveBlock = $pluginType.GetMethod('MoveConditionBlock', [Reflection.BindingFlags]'Static,NonPublic')
$moved = $moveBlock.Invoke($null, [object[]]@($payload, $list, $setting.Blocks, $groupCard, $false))
if (-not $moved -or -not [object]::ReferenceEquals($setting.Blocks[0], $rootLeaf) -or
    -not [object]::ReferenceEquals($list.Children[0], $rootLeafCard)) {
    throw 'Reordering sibling blocks did not keep the model and rendered order aligned.'
}
$moveTo = $pluginType.GetMethod('MoveConditionBlockTo', [Reflection.BindingFlags]'Instance,NonPublic')
$moved = $moveTo.Invoke($plugin, [object[]]@($payload, $setting, $groupChildren, $group.Children, $null, $false, $null))
$selectedBlock = $pluginType.GetField('_selectedBlock', $flags).GetValue($plugin)
$selectedSiblings = $pluginType.GetField('_selectedBlockSiblings', $flags).GetValue($plugin)
$selectedPanel = $pluginType.GetField('_selectedBlockPanel', $flags).GetValue($plugin)
if (-not $moved -or $setting.Blocks.Count -ne 1 -or $group.Children.Count -ne 3 -or
    -not [object]::ReferenceEquals($group.Children[2], $rootLeaf) -or
    -not [object]::ReferenceEquals($groupChildren.Children[2], $rootLeafCard) -or
    -not [object]::ReferenceEquals($selectedBlock, $rootLeaf) -or
    -not [object]::ReferenceEquals($selectedSiblings, $group.Children) -or
    -not [object]::ReferenceEquals($selectedPanel, $groupChildren)) {
    throw 'Moving a sibling leaf into a group did not update the model, UI and selected context.'
}
$otherSetting = [Activator]::CreateInstance($setting.GetType())
$otherPanel = New-Object System.Windows.Controls.StackPanel
$rejected = $moveTo.Invoke($plugin, [object[]]@($payload, $otherSetting, $otherPanel.PSObject.BaseObject, $otherSetting.Blocks, $null, $false, $null))
if ($rejected -or $otherSetting.Blocks.Count -ne 0 -or $group.Children.Count -ne 3) {
    throw 'A drag payload from another parameter was accepted.'
}
Click-Button $addReturn
if ($group.Children.Count -ne 4 -or $group.Children[3].Kind -ne [Enum]::Parse($blockKind, 'ReturnValue') -or
    -not [object]::ReferenceEquals($groupChildren.Children[3].Tag, $group.Children[3])) {
    throw "Add return value did not use the moved block's new parent context."
}

$selectBlock.Invoke($plugin, [object[]]@($setting, $setting.Blocks, $list, $group, $groupCard))
$setBlockExpanded = $pluginType.GetMethod('SetConditionBlockExpanded', $flags)
$setBlockExpanded.Invoke($plugin, [object[]]@($group, $false, $false))
$setBlockExpanded.Invoke($plugin, [object[]]@($leaf, $false, $false))
$parameterExpander.IsExpanded = $false
Click-Button $addConditional
if ($group.Children.Count -ne 5 -or
    $group.Children[4].Kind -ne [Enum]::Parse($blockKind, 'Conditional') -or
    -not $group.IsExpanded -or -not $group.Children[4].IsExpanded -or
    -not $parameterExpander.IsExpanded -or $leaf.IsExpanded) {
    throw 'Adding a conditional block to a selected group did not create a nested group.'
}
$nestedGroup = $group.Children[4]
$nestedCard = $groupChildren.Children | Where-Object { [object]::ReferenceEquals($_.Tag, $nestedGroup) }
if ($nestedCard.Opacity -ge 1) {
    throw 'A conditional sibling after a return-value block must be grayed.'
}
$selectBlock.Invoke($plugin, [object[]]@($setting, $group.Children, $groupChildren, $nestedGroup, $nestedCard.PSObject.BaseObject))
$setBlockExpanded.Invoke($plugin, [object[]]@($group, $false, $false))
$setBlockExpanded.Invoke($plugin, [object[]]@($nestedGroup, $false, $false))
$parameterExpander.IsExpanded = $false
Click-Button $addReturn
if ($nestedGroup.Children.Count -ne 1 -or
    $nestedGroup.Children[0].Kind -ne [Enum]::Parse($blockKind, 'ReturnValue') -or
    -not $group.IsExpanded -or -not $nestedGroup.IsExpanded -or
    -not $nestedGroup.Children[0].IsExpanded -or -not $parameterExpander.IsExpanded -or $leaf.IsExpanded) {
    throw 'Adding a nested return must expand the new block and every ancestor without opening sibling branches.'
}
$nestedLeafCard = $nestedGroup.Children[0]
$nestedLeafVisual = $nestedCard.Child.Children[3].Child.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [object]::ReferenceEquals($_.Tag, $nestedLeafCard)
} | Select-Object -First 1
if ($null -eq $nestedLeafVisual -or $nestedCard.Opacity * $nestedLeafVisual.Opacity -ge 1) {
    throw 'Descendants of a grayed conditional sibling must also appear grayed.'
}

function Assert-BlockExpansion($block, $card, [bool]$expanded) {
    $root = $card.Child
    $button = $root.Children[0].Children | Where-Object {
        $_.GetType().Name -eq 'SHExpander' -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 0
    }
    $expectedVisibility = if ($expanded) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
    if ($block.IsExpanded -ne $expanded -or $button.IsExpanded -ne $expanded -or
        $root.Children[2].Visibility -ne $expectedVisibility) {
        throw "Expansion state, chevron or content did not match for block '$($block.Name)'."
    }
    if ($block.Kind -eq [Enum]::Parse($blockKind, 'Conditional')) {
        $zone = $root.Children[3]
        if ($zone.Visibility -ne $expectedVisibility) {
            throw "Child zone did not match the expansion state for '$($block.Name)'."
        }
        foreach ($child in $block.Children) {
            $childCard = $zone.Child.Children | Where-Object { [object]::ReferenceEquals($_.Tag, $child) }
            if ($null -eq $childCard) { throw 'A nested block card was not found.' }
            Assert-BlockExpansion $child $childCard $expanded
        }
    }
}

$previousChildStates = @($group.Children | ForEach-Object { $_.IsExpanded })
$previousNestedLeafState = $nestedGroup.Children[0].IsExpanded
Click-Button $expandButton
if ($group.IsExpanded -or ($group.Children | ForEach-Object { $_.IsExpanded }) -join ',' -ne ($previousChildStates -join ',') -or
    $nestedGroup.Children[0].IsExpanded -ne $previousNestedLeafState) {
    throw 'A normal collapse must not change the expansion states of descendants.'
}
Click-Button $expandButton
if (-not $group.IsExpanded -or ($group.Children | ForEach-Object { $_.IsExpanded }) -join ',' -ne ($previousChildStates -join ',')) {
    throw 'A normal expand must preserve the previous descendant expansion states.'
}

$unrelatedBlock = [Activator]::CreateInstance($conditionBlockType)
$unrelatedBlock.IsExpanded = $true
$otherSetting.Blocks.Add($unrelatedBlock)
$toggleExpansion = $pluginType.GetMethod('ToggleConditionBlockExpanded', $flags)
$toggleExpansion.Invoke($plugin, [object[]]@($group, [System.Windows.Input.ModifierKeys]::Control))
Assert-BlockExpansion $group $groupCard $false
if (-not $unrelatedBlock.IsExpanded) {
    throw 'Ctrl-clicking one group must not change blocks in another parameter.'
}
$toggleExpansion.Invoke($plugin, [object[]]@($group, [System.Windows.Input.ModifierKeys]::Control))
Assert-BlockExpansion $group $groupCard $true
$toggleExpansion.Invoke($plugin, [object[]]@($nestedGroup, [System.Windows.Input.ModifierKeys]::Control))
Assert-BlockExpansion $nestedGroup $nestedCard $false
if (-not $group.IsExpanded -or -not $leaf.IsExpanded) {
    throw 'Ctrl-clicking a nested group must not change its parent or siblings.'
}
$toggleExpansion.Invoke($plugin, [object[]]@($nestedGroup,
    ([System.Windows.Input.ModifierKeys]::Control -bor [System.Windows.Input.ModifierKeys]::Shift)))
Assert-BlockExpansion $nestedGroup $nestedCard $true
$propagateParameter = $pluginType.GetMethod('PropagateParameterBlockExpansion', $flags)
$propagateParameter.Invoke($plugin, [object[]]@($setting, $false, [System.Windows.Input.ModifierKeys]::None))
Assert-BlockExpansion $group $groupCard $true
$propagateParameter.Invoke($plugin, [object[]]@($setting, $false, [System.Windows.Input.ModifierKeys]::Control))
Assert-BlockExpansion $group $groupCard $false
if (-not $unrelatedBlock.IsExpanded) {
    throw 'Ctrl-clicking a parameter must not change blocks in another parameter.'
}
$propagateParameter.Invoke($plugin, [object[]]@($setting, $true, [System.Windows.Input.ModifierKeys]::Control))
Assert-BlockExpansion $group $groupCard $true

$groupPayload = [Activator]::CreateInstance($payloadType,
    [object[]]@($group, $setting.Blocks, $list.PSObject.BaseObject, $groupCard.PSObject.BaseObject, $setting))
$rejectedCycle = $moveTo.Invoke($plugin, [object[]]@($groupPayload, $setting, $groupChildren,
    $group.Children, $nestedCard.PSObject.BaseObject, $false, $null))
$rejectedNestedDrop = $moveTo.Invoke($plugin, [object[]]@($groupPayload, $setting, $groupChildren,
    $group.Children, $null, $false, $nestedGroup))
if ($rejectedCycle -or $rejectedNestedDrop -or $setting.Blocks.Count -ne 1 -or
    -not [object]::ReferenceEquals($setting.Blocks[0], $group)) {
    throw 'Dragging a group before its descendant or into a descendant created a cycle.'
}
$nestedPayload = [Activator]::CreateInstance($payloadType,
    [object[]]@($nestedGroup, $group.Children, $groupChildren.PSObject.BaseObject,
        $nestedCard.PSObject.BaseObject, $setting))
$movedOut = $moveTo.Invoke($plugin, [object[]]@($nestedPayload, $setting, $list, $setting.Blocks, $null, $false, $null))
$selectedBlock = $pluginType.GetField('_selectedBlock', $flags).GetValue($plugin)
$selectedSiblings = $pluginType.GetField('_selectedBlockSiblings', $flags).GetValue($plugin)
$selectedPanel = $pluginType.GetField('_selectedBlockPanel', $flags).GetValue($plugin)
if (-not $movedOut -or $group.Children.Count -ne 4 -or $setting.Blocks.Count -ne 2 -or
    -not [object]::ReferenceEquals($setting.Blocks[1], $nestedGroup) -or
    -not [object]::ReferenceEquals($list.Children[1], $nestedCard) -or
    -not [object]::ReferenceEquals($selectedBlock, $nestedGroup) -or
    -not [object]::ReferenceEquals($selectedSiblings, $setting.Blocks) -or
    -not [object]::ReferenceEquals($selectedPanel, $list)) {
    throw 'Dragging a nested group to the root did not update its model, UI and selected context.'
}

$nestedContext = $nestedCard.DataContext
if (-not [object]::ReferenceEquals($nestedContext.SourcePanel, $list) -or
    -not [object]::ReferenceEquals($nestedContext.SourceSiblings, $setting.Blocks)) {
    throw 'The moved conditional card retained its original drag source.'
}
$movedBack = $moveTo.Invoke($plugin, [object[]]@($nestedContext, $setting, $groupChildren,
    $group.Children, $groupChildren.Children[0], $false, $group))
if (-not $movedBack -or -not [object]::ReferenceEquals($group.Children[0], $nestedGroup) -or
    -not [object]::ReferenceEquals($nestedContext.SourcePanel, $groupChildren)) {
    throw 'The same conditional block could not be moved a second time to the first child position.'
}

$rootLeafContext = $rootLeafCard.DataContext
if (-not [object]::ReferenceEquals($rootLeafContext.SourcePanel, $groupChildren) -or
    -not [object]::ReferenceEquals($rootLeafContext.SourceSiblings, $group.Children)) {
    throw 'The moved return-value card retained its original drag source.'
}
$reorderedChild = $moveTo.Invoke($plugin, [object[]]@($rootLeafContext, $setting, $groupChildren,
    $group.Children, $nestedCard.PSObject.BaseObject, $false, $group))
if (-not $reorderedChild -or -not [object]::ReferenceEquals($group.Children[0], $rootLeaf) -or
    -not [object]::ReferenceEquals($groupChildren.Children[0], $rootLeafCard)) {
    throw 'An existing child could not be moved before another child.'
}
$movedOutAgain = $moveTo.Invoke($plugin, [object[]]@($rootLeafContext, $setting, $list,
    $setting.Blocks, $groupCard, $false, $null))
if (-not $movedOutAgain -or -not [object]::ReferenceEquals($setting.Blocks[0], $rootLeaf) -or
    -not [object]::ReferenceEquals($rootLeafContext.SourcePanel, $list)) {
    throw 'A return-value block could not be moved again from a child panel to the root.'
}

$insideChildren = $pluginType.GetMethod('IsConditionDropInsideChildren', [Reflection.BindingFlags]'Instance,NonPublic')
if (-not $insideChildren.Invoke($plugin, [object[]]@($nestedCard.PSObject.BaseObject, $group)) -or
    $insideChildren.Invoke($plugin, [object[]]@($groupCard.PSObject.BaseObject, $group))) {
    throw 'A parent group did not distinguish its child targets from its own drop area.'
}
$targetChildCard = $groupChildren.Children[1]
$sourceChildCard = $groupChildren.Children[$groupChildren.Children.Count - 1]
$registerPayload = $pluginType.GetMethod('RegisterConditionBlockPayload', [Reflection.BindingFlags]'Static,NonPublic')
$releasePayload = $pluginType.GetMethod('ReleaseConditionBlockPayload', [Reflection.BindingFlags]'Static,NonPublic')
$token = $registerPayload.Invoke($null, [object[]]@($sourceChildCard.DataContext))
try {
    $dragData = New-Object System.Windows.DataObject
    $dragData.SetData([System.Windows.DataFormats]::StringFormat, $token, $false)
    $dragConstructor = [System.Windows.DragEventArgs].GetConstructors(
        [Reflection.BindingFlags]'Instance,NonPublic') | Select-Object -First 1
    $dragPoint = New-Object System.Windows.Point(2, 0)
    $dragArgs = $dragConstructor.Invoke([object[]]@($dragData.PSObject.BaseObject,
        [System.Windows.DragDropKeyStates]::LeftMouseButton, [System.Windows.DragDropEffects]::Move,
        $targetChildCard.PSObject.BaseObject, $dragPoint.PSObject.BaseObject))
    $dragArgs.RoutedEvent = [System.Windows.DragDrop]::PreviewDragOverEvent
    $targetChildCard.RaiseEvent($dragArgs)
    $markerPanel = $pluginType.GetField('_conditionInsertionPanel', $flags).GetValue($plugin)
    if ($dragArgs.Effects -ne [System.Windows.DragDropEffects]::Move -or
        -not [object]::ReferenceEquals($markerPanel, $groupChildren)) {
        throw 'A routed drag over a child was intercepted by its parent group.'
    }
    $sourceChild = $sourceChildCard.Tag
    $targetChild = $targetChildCard.Tag
    $previousIndex = $group.Children.IndexOf($sourceChild)
    $dropArgs = $dragConstructor.Invoke([object[]]@($dragData.PSObject.BaseObject,
        [System.Windows.DragDropKeyStates]::LeftMouseButton, [System.Windows.DragDropEffects]::Move,
        $targetChildCard.PSObject.BaseObject, $dragPoint.PSObject.BaseObject))
    $dropArgs.RoutedEvent = [System.Windows.DragDrop]::PreviewDropEvent
    $targetChildCard.RaiseEvent($dropArgs)
    $newIndex = $group.Children.IndexOf($sourceChild)
    if ($dropArgs.Effects -ne [System.Windows.DragDropEffects]::Move -or
        $newIndex -eq $previousIndex -or
        [Math]::Abs($newIndex - $group.Children.IndexOf($targetChild)) -ne 1 -or
        -not [object]::ReferenceEquals($groupChildren.Children[$newIndex], $sourceChildCard)) {
        throw 'A routed drop failed to reorder child cards and their model together.'
    }
}
finally {
    $clearDropMarker.Invoke($plugin, @())
    $releasePayload.Invoke($null, [object[]]@($token))
}
foreach ($dropPanel in @($list, $groupChildren)) {
    $background = $dropPanel.Background
    if ($null -eq $background -or $background.Color.R -gt 40 -or $background.Color.A -ne 255) {
        throw 'Root and nested drop zones must have a visible dark background.'
    }
}
$token = $registerPayload.Invoke($null, [object[]]@($rootLeafCard.DataContext))
try {
    $paddingData = New-Object System.Windows.DataObject
    $paddingData.SetData([System.Windows.DataFormats]::StringFormat, $token, $false)
    foreach ($zone in @($rootZone, $groupZone)) {
        $paddingDrag = $dragConstructor.Invoke([object[]]@($paddingData.PSObject.BaseObject,
            [System.Windows.DragDropKeyStates]::LeftMouseButton, [System.Windows.DragDropEffects]::Move,
            $zone.PSObject.BaseObject, $dragPoint.PSObject.BaseObject))
        $paddingDrag.RoutedEvent = [System.Windows.DragDrop]::DragOverEvent
        $zone.RaiseEvent($paddingDrag)
        if ($paddingDrag.Effects -ne [System.Windows.DragDropEffects]::Move -or
            -not [object]::ReferenceEquals($pluginType.GetField('_conditionInsertionPanel', $flags).GetValue($plugin), $zone.Child)) {
            throw 'The padded part of an insertion zone must accept a drag and show its marker.'
        }
        $clearDropMarker.Invoke($plugin, @())
    }
    $paddingDrop = $dragConstructor.Invoke([object[]]@($paddingData.PSObject.BaseObject,
        [System.Windows.DragDropKeyStates]::LeftMouseButton, [System.Windows.DragDropEffects]::Move,
        $groupZone.PSObject.BaseObject, $dragPoint.PSObject.BaseObject))
    $paddingDrop.RoutedEvent = [System.Windows.DragDrop]::DropEvent
    $groupZone.RaiseEvent($paddingDrop)
    if ($paddingDrop.Effects -ne [System.Windows.DragDropEffects]::Move -or
        -not [object]::ReferenceEquals($group.Children[$group.Children.Count - 1], $rootLeaf)) {
        throw 'Dropping on the padding of a nested zone must move the block into that group.'
    }
}
finally {
    $clearDropMarker.Invoke($plugin, @())
    $releasePayload.Invoke($null, [object[]]@($token))
}

$filterPlugin = [Activator]::CreateInstance($pluginType)
$filterParent = New-Object System.Windows.Controls.StackPanel
$filterBindings = New-Object System.Windows.Controls.StackPanel
$filterRefresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($filterPlugin, [object[]]@(
    $filterParent.PSObject.BaseObject, 'Retention Strength', 'Retention Strength', $false, $read, $true,
    $filterRefresh, $filterBindings.PSObject.BaseObject)) | Out-Null
$filterSection = $filterParent.Children[0].Child.Children[2].Children[0].Children[0].Child
$filterToolbar = $filterSection.Children[0]
$filterList = $filterSection.Children[1].Child
$filterSetting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($filterPlugin).Values['Retention Strength']
if ($null -eq [System.Windows.Application]::Current -or
    $null -eq [System.Windows.Application]::Current.TryFindResource('AccentColorBrush') -or
    $null -eq [System.Windows.Application]::Current.TryFindResource('BlackColor')) {
    throw 'The SimHub spline test requires an active WPF application and its accent and foreground resources.'
}
Click-Button $filterToolbar.Children[2]
if ($filterSetting.Blocks.Count -ne 1 -or $filterSetting.Blocks[0].Kind -ne [Enum]::Parse($blockKind, 'Filter')) {
    throw 'The Add filter button must create a filter block.'
}
$filterBlock = $filterSetting.Blocks[0]
$filterCard = $filterList.Children[0]
$filterRoot = $filterCard.Child
$filterRootTypes = @($filterRoot.Children | ForEach-Object { $_.GetType().FullName })
$filterAreaIndex = 2
if ($filterRoot.Children.Count -le $filterAreaIndex) {
    throw "Filter card root has unexpected children: count=$($filterRoot.Children.Count), types=$($filterRootTypes -join ',')"
}
$filterArea = $filterRoot.Children[$filterAreaIndex]
$filterContent = $filterArea.Children[0]
$curvePreview = $filterContent.Children[0]
$boundsRow = $filterContent.Children[1]
$filterChildren = $filterRoot.Children[3].Child
$hasConditions = $pluginType.GetMethod('HasConditions', [Reflection.BindingFlags]'Static,NonPublic')
if (-not $filterBlock.IsExpanded -or $curvePreview.GetType().FullName -ne
    'SimHub.Plugins.GenericResponseFilters.SplineResponseCurve' -or
    $null -eq $filterBlock.ResponseCurve -or
    [object]::ReferenceEquals($curvePreview.Filter, $filterBlock.ResponseCurve) -or
    $filterContent.Children.Count -ne 2 -or $hasConditions.Invoke($null, [object[]]@($filterSetting))) {
    throw 'A numeric filter must use an independent native spline editor without a boolean threshold.'
}
$boundNames = @('MinInput', 'MaxInput', 'MinOutput', 'MaxOutput')
$boundDefaults = @(0, 1000, 0, 1000)
if ($boundsRow.ColumnDefinitions.Count -ne 4 -or $boundsRow.Children.Count -ne 4) {
    throw 'The filter must show four bounds on one row beneath its curve.'
}
for ($index = 0; $index -lt $boundNames.Count; $index++) {
    $cell = $boundsRow.Children[$index]
    $row = $cell.Children[1]
    $numericBound = $row.Children | Where-Object { $_.GetType().Name -eq 'NumericUpDown' }
    $formulaBound = $row.Children | Where-Object { $formulaType.IsInstanceOfType($_) }
    $modeButton = $row.Children | Where-Object { $_.GetType().Name -eq 'SHButtonChromeless' }
    if ([System.Windows.Controls.Grid]::GetColumn($cell) -ne $index -or
        [System.Windows.Automation.AutomationProperties]::GetAutomationId($cell) -ne $boundNames[$index] -or
        $numericBound.Value -ne $boundDefaults[$index] -or $null -eq $formulaBound -or $null -eq $modeButton -or
        $numericBound.Visibility -ne [System.Windows.Visibility]::Visible -or
        $formulaBound.Visibility -ne [System.Windows.Visibility]::Collapsed) {
        throw "Filter bound $($boundNames[$index]) is missing, misplaced or has the wrong default."
    }
}
$minInputRow = $boundsRow.Children[0].Children[1]
$minInputNumeric = $minInputRow.Children | Where-Object { $_.GetType().Name -eq 'NumericUpDown' }
$minInputFormula = $minInputRow.Children | Where-Object { $formulaType.IsInstanceOfType($_) }
$minInputMode = $minInputRow.Children | Where-Object { $_.GetType().Name -eq 'SHButtonChromeless' }
$minInputNumeric.Value = 125.5
if ([Math]::Abs($filterBlock.MinInput.Value - 125.5) -gt 0.0001) {
    throw 'Editing a numeric filter bound must update its model.'
}
Click-Button $minInputMode
if ($filterBlock.MinInput.Mode -ne [Enum]::Parse($returnMode, 'Formula') -or
    $minInputFormula.Visibility -ne [System.Windows.Visibility]::Visible -or
    $minInputNumeric.Visibility -ne [System.Windows.Visibility]::Collapsed -or
    $filterBlock.MinInput.Formula.Expression -ne '125.5') {
    throw 'Switching a bound to NCalc must start with the previous numeric value.'
}
$minInputFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('50 + 75', [Enum]::Parse($interpreterType, 'NCalc')))
if ($filterBlock.MinInput.Formula.Expression -ne '50 + 75') {
    throw 'Editing an NCalc bound must update its model.'
}
$minInputFormula.Expression.Expression = '100 + 25'
if ($filterBlock.MinInput.Formula.Expression -ne '100 + 25') {
    throw 'In-place edits to an NCalc bound must update its model.'
}
$minInputFormula.Expression.Interpreter = [Enum]::Parse($interpreterType, 'Javascript')
if ($filterBlock.MinInput.Formula.Interpreter -ne [Enum]::Parse($interpreterType, 'NCalc') -or
    $minInputFormula.Expression.Interpreter -ne [Enum]::Parse($interpreterType, 'NCalc')) {
    throw 'Filter-bound formulas must remain in NCalc mode.'
}
Click-Button $minInputMode
if ($filterBlock.MinInput.Mode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    $minInputNumeric.Visibility -ne [System.Windows.Visibility]::Visible -or
    $minInputNumeric.Value -ne 125.5) {
    throw 'Switching back to numeric mode must preserve the previous numeric value.'
}
Click-Button $minInputMode
if ($filterBlock.MinInput.Formula.Expression -ne '100 + 25') {
    throw 'Switching back to formula mode must preserve the previous formula.'
}
for ($index = 1; $index -lt $boundNames.Count; $index++) {
    $boundName = $boundNames[$index]
    $row = $boundsRow.Children[$index].Children[1]
    $numericBound = $row.Children | Where-Object { $_.GetType().Name -eq 'NumericUpDown' }
    $formulaBound = $row.Children | Where-Object { $formulaType.IsInstanceOfType($_) }
    $modeButton = $row.Children | Where-Object { $_.GetType().Name -eq 'SHButtonChromeless' }
    $numericBound.Value = 200 + $index
    if ($filterBlock.$boundName.Value -ne 200 + $index) {
        throw "Editing numeric bound $boundName did not update its model."
    }
    Click-Button $modeButton
    $formulaBound.Expression = [Activator]::CreateInstance($expressionType,
        [object[]]@("100 + $index", [Enum]::Parse($interpreterType, 'NCalc')))
    if ($filterBlock.$boundName.Mode -ne [Enum]::Parse($returnMode, 'Formula') -or
        $filterBlock.$boundName.Formula.Expression -ne "100 + $index") {
        throw "Editing formula bound $boundName did not update its model."
    }
}
$boundsSourceParameters = New-Object System.Windows.Interop.HwndSourceParameters('FilterBoundsLayoutTests')
$boundsSourceParameters.Width = 800
$boundsSourceParameters.Height = 600
$boundsSource = New-Object System.Windows.Interop.HwndSource($boundsSourceParameters)
$boundsSource.RootVisual = $filterParent
try {
    foreach ($layoutWidth in @(400, 560)) {
        $boundsRow.Measure((New-Object System.Windows.Size($layoutWidth, [double]::PositiveInfinity)))
        $boundsRow.Arrange((New-Object System.Windows.Rect(0, 0, $layoutWidth, $boundsRow.DesiredSize.Height)))
        $previousRight = 0
        foreach ($cell in $boundsRow.Children) {
            $position = $cell.TranslatePoint((New-Object System.Windows.Point(0, 0)), $boundsRow)
            $row = $cell.Children[1]
            $visibleEditor = $row.Children | Where-Object {
                ($_.GetType().Name -eq 'NumericUpDown' -or $formulaType.IsInstanceOfType($_)) -and
                $_.Visibility -eq [System.Windows.Visibility]::Visible
            }
            $modeButton = $row.Children | Where-Object { $_.GetType().Name -eq 'SHButtonChromeless' }
            $editorPosition = $visibleEditor.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row)
            $buttonPosition = $modeButton.TranslatePoint((New-Object System.Windows.Point(0, 0)), $row)
            if ($cell.ActualWidth -le 0 -or $position.X -lt $previousRight - 0.1 -or
                $position.X + $cell.ActualWidth -gt $boundsRow.ActualWidth + 0.1 -or
                $visibleEditor.ActualWidth -le 0 -or $editorPosition.X + $visibleEditor.ActualWidth -gt $buttonPosition.X + 0.1 -or
                $buttonPosition.X + $modeButton.ActualWidth -gt $row.ActualWidth + 0.1) {
                throw "The four filter bounds must fit without overlapping on one row at width $layoutWidth."
            }
            $previousRight = $position.X + $cell.ActualWidth
        }
    }
}
finally {
    $boundsSource.RootVisual = $null
    $boundsSource.Dispose()
}
$previousCurve = $filterBlock.ResponseCurve
$curvePreview.Filter.ControlPointsEx[1].Y = 10
if ([Math]::Abs($filterBlock.ResponseCurve.GetOutput([double]0.2) - 0.1) -gt 0.0001 -or
    [Math]::Abs($previousCurve.GetOutput([double]0.2) - 0.2) -gt 0.0001 -or
    [object]::ReferenceEquals($filterBlock.ResponseCurve, $curvePreview.Filter)) {
    throw 'Editing a curve must atomically replace the evaluated model with an independent copy.'
}
$nativeEditorType = $simhub.GetType('SimHub.Plugins.GenericResponseFilters.SplineResponseCurveEditor', $true)
$nativeEditor = [Activator]::CreateInstance($nativeEditorType, [object[]]@($curvePreview.Filter))
$nativeEditor.EditedFilter.ControlPointsEx[2].Y = 20
$nativeSave = $nativeEditorType.GetMethod('SaveButton_Click', [Reflection.BindingFlags]'Instance,NonPublic')
$saveArgs = New-Object System.Windows.RoutedEventArgs
$nativeSave.Invoke($nativeEditor, [object[]]@($null, $saveArgs.PSObject.BaseObject))
if ([Math]::Abs($filterBlock.ResponseCurve.GetOutput([double]0.4) - 0.2) -gt 0.0001 -or
    [object]::ReferenceEquals($filterBlock.ResponseCurve, $curvePreview.Filter)) {
    throw 'Saving the native curve editor must update the independently evaluated filter.'
}
$cancelEditor = [Activator]::CreateInstance($nativeEditorType, [object[]]@($curvePreview.Filter))
$cancelEditor.EditedFilter.ControlPointsEx[2].Y = 70
$nativeCancel = $nativeEditorType.GetMethod('CancelButton_Click', [Reflection.BindingFlags]'Instance,NonPublic')
$nativeCancel.Invoke($cancelEditor, [object[]]@($null, $saveArgs.PSObject.BaseObject))
if ([Math]::Abs($filterBlock.ResponseCurve.GetOutput([double]0.4) - 0.2) -gt 0.0001) {
    throw 'Cancelling the native curve editor must leave the evaluated filter unchanged.'
}
$curvePreview.Filter.ControlPointsEx[2].Y = 5
if ([Math]::Abs($filterBlock.ResponseCurve.GetOutput([double]0.4) - 0.05) -gt 0.0001) {
    throw 'A non-monotonic response curve must remain usable in the native editor.'
}
$curvePreview.Filter.ControlPointsEx[2].Y = 20
$selectBlock.Invoke($filterPlugin, [object[]]@($filterSetting, $filterSetting.Blocks, $filterList,
    $filterBlock, $filterCard))
Click-Button $filterToolbar.Children[0]
if ($filterBlock.Children.Count -ne 1 -or
    $filterBlock.Children[0].Kind -ne [Enum]::Parse($blockKind, 'ReturnValue') -or
    -not [object]::ReferenceEquals($filterChildren.Children[0].Tag, $filterBlock.Children[0]) -or
    -not $hasConditions.Invoke($null, [object[]]@($filterSetting))) {
    throw "A selected filter must accept return-value children (children=$($filterBlock.Children.Count), childKind=$($filterBlock.Children[0].Kind), selected=$($pluginType.GetField('_selectedBlock',$flags).GetValue($filterPlugin)), visual=$($filterChildren.Children.Count), tag=$($filterChildren.Children[0].Tag))."
}
Click-Button $filterToolbar.Children[2]
if ($filterBlock.Children.Count -ne 2 -or
    $filterBlock.Children[1].Kind -ne [Enum]::Parse($blockKind, 'Filter')) {
    throw 'A selected filter must accept nested filter blocks.'
}
$containsChildren = $pluginType.GetMethod('IsConditionDropInsideChildren', $flags)
if (-not $containsChildren.Invoke($filterPlugin, [object[]]@($filterChildren.Children[0], $filterBlock))) {
    throw 'A filter must route drag events to its children like a conditional group.'
}
$filterToggle = $pluginType.GetMethod('ToggleConditionBlockExpanded', $flags)
$filterToggle.Invoke($filterPlugin, [object[]]@($filterBlock, [System.Windows.Input.ModifierKeys]::Control))
if ($filterBlock.IsExpanded -or $filterBlock.Children[0].IsExpanded -or
    $filterArea.Visibility -ne [System.Windows.Visibility]::Collapsed) {
    throw 'Ctrl-clicking a filter must collapse its curve and child blocks.'
}
$filterToggle.Invoke($filterPlugin, [object[]]@($filterBlock, [System.Windows.Input.ModifierKeys]::Control))
$pluginType.GetMethod('ClearConditionBlockSelection', $flags).Invoke($filterPlugin, @())
Click-Button $filterToolbar.Children[0]
$filterSourceCard = $filterList.Children[1]
$filterTargetCard = $filterChildren.Children[0]
$token = $registerPayload.Invoke($null, [object[]]@($filterSourceCard.DataContext))
try {
    $filterDragData = New-Object System.Windows.DataObject
    $filterDragData.SetData([System.Windows.DataFormats]::StringFormat, $token, $false)
    $filterDragArgs = $dragConstructor.Invoke([object[]]@($filterDragData.PSObject.BaseObject,
        [System.Windows.DragDropKeyStates]::LeftMouseButton, [System.Windows.DragDropEffects]::Move,
        $filterTargetCard.PSObject.BaseObject, $dragPoint.PSObject.BaseObject))
    $filterDragArgs.RoutedEvent = [System.Windows.DragDrop]::PreviewDragOverEvent
    $filterTargetCard.RaiseEvent($filterDragArgs)
    if ($filterDragArgs.Effects -ne [System.Windows.DragDropEffects]::Move -or
        -not [object]::ReferenceEquals($pluginType.GetField('_conditionInsertionPanel', $flags).GetValue($filterPlugin), $filterChildren)) {
        throw 'Dragging over a filter child must show the insertion marker inside the filter.'
    }
    $filterDropArgs = $dragConstructor.Invoke([object[]]@($filterDragData.PSObject.BaseObject,
        [System.Windows.DragDropKeyStates]::LeftMouseButton, [System.Windows.DragDropEffects]::Move,
        $filterTargetCard.PSObject.BaseObject, $dragPoint.PSObject.BaseObject))
    $filterDropArgs.RoutedEvent = [System.Windows.DragDrop]::PreviewDropEvent
    $filterTargetCard.RaiseEvent($filterDropArgs)
    if ($filterDropArgs.Effects -ne [System.Windows.DragDropEffects]::Move -or
        $filterSetting.Blocks.Count -ne 1 -or $filterBlock.Children.Count -ne 3 -or
        -not $filterBlock.Children.Contains($filterSourceCard.Tag)) {
        throw 'A root block must be movable into a filter using the normal nested drop behavior.'
    }
}
finally {
    $clearDropMarker.Invoke($filterPlugin, @())
    $releasePayload.Invoke($null, [object[]]@($token))
}
$filterActions = $filterRoot.Children[0].Children | Where-Object { $_ -is [System.Windows.Controls.StackPanel] }
Click-Button $filterActions.Children[1]
$filterCopy = $filterSetting.Blocks[1]
if ($filterCopy.Kind -ne [Enum]::Parse($blockKind, 'Filter') -or
    $filterCopy.Children.Count -ne $filterBlock.Children.Count -or
    [object]::ReferenceEquals($filterCopy.ResponseCurve, $filterBlock.ResponseCurve) -or
    [object]::ReferenceEquals($filterCopy.MinInput, $filterBlock.MinInput) -or
    $filterCopy.MinInput.Formula.Expression -ne '100 + 25' -or
    $filterCopy.MaxOutput.Formula.Expression -ne '100 + 3' -or
    [Math]::Abs($filterCopy.ResponseCurve.GetOutput([double]0.4) - 0.2) -gt 0.0001) {
    throw 'Duplicating a filter must preserve its subtree and independently copy its curve.'
}

$boolPlugin = [Activator]::CreateInstance($pluginType)
$boolParent = New-Object System.Windows.Controls.StackPanel
$boolBindings = New-Object System.Windows.Controls.StackPanel
$boolRefresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($boolPlugin, [object[]]@(
    $boolParent.PSObject.BaseObject, 'Haptics', 'Haptics', $true, $read, $true,
    $boolRefresh, $boolBindings.PSObject.BaseObject)) | Out-Null
$boolSection = $boolParent.Children[0].Child.Children[2].Children[0].Children[0].Child
$boolToolbar = $boolSection.Children[0]
$boolSetting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($boolPlugin).Values['Haptics']
Click-Button $boolToolbar.Children[2]
$boolFilter = $boolSetting.Blocks[0]
$boolFilterContent = $boolSection.Children[1].Child.Children[0].Child.Children[2].Children[0]
$boolBoundsRow = $boolFilterContent.Children[1]
$thresholdInput = $boolFilterContent.Children[2].Children | Where-Object { $_.GetType().Name -eq 'NumericUpDown' }
if ($boolBoundsRow.Children.Count -ne 4 -or $boolFilter.MinInput.Value -ne 0 -or
    $boolFilter.MaxInput.Value -ne 1 -or $boolFilter.MinOutput.Value -ne 0 -or
    $boolFilter.MaxOutput.Value -ne 1) {
    throw 'A boolean filter must default to input and output bounds of 0 to 1.'
}
if ($null -eq $thresholdInput -or $thresholdInput.Value -ne 50 -or $boolFilter.BooleanThreshold -ne 0.5) {
    throw 'A boolean filter must expose its default 50 percent activation threshold.'
}
$thresholdInput.Value = 65
if ([Math]::Abs($boolFilter.BooleanThreshold - 0.65) -gt 0.0001) {
    throw 'Editing the boolean threshold must update the filter model.'
}
$thresholdInput.Value = 0
if ($boolFilter.BooleanThreshold -ne 0) {
    throw 'The boolean activation threshold must accept 0 percent.'
}
$thresholdInput.Value = 100
if ($boolFilter.BooleanThreshold -ne 1) {
    throw 'The boolean activation threshold must accept 100 percent.'
}
Click-Button $boolToolbar.Children[0]
$boolReturn = $boolSetting.Blocks[$boolSetting.Blocks.Count - 1]
$boolReturnCard = $boolSection.Children[1].Child.Children | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and [object]::ReferenceEquals($_.Tag, $boolReturn)
} | Select-Object -First 1
$boolReturnEditor = $boolReturnCard.Child.Children[2]
$boolReturnFixed = $boolReturnEditor.Children | Where-Object { $_ -is [System.Windows.Controls.ComboBox] }
$boolReturnModes = $boolReturnEditor.Children | Where-Object { $_ -is [System.Windows.Controls.StackPanel] }
$boolReturnNumericMode = $boolReturnModes.Children[0]
$boolReturnFormulaMode = $boolReturnModes.Children[1]
$boolReturnFormula = $boolReturnEditor.Children | Where-Object { $_ -is [System.Windows.Controls.Grid] } |
    ForEach-Object { $_.Children | Where-Object { $formulaType.IsInstanceOfType($_) } } | Select-Object -First 1
if ($null -eq $boolReturnFixed -or $boolReturnNumericMode.Background.Opacity -ne 0.5) {
    throw 'A boolean return must use a fixed selector with the same fx button.'
}
$boolReturnFixed.SelectedIndex = 1
Click-Button $boolReturnFormulaMode
if (-not $boolReturn.FixedBoolean -or $boolReturn.ReturnMode -ne [Enum]::Parse($returnMode, 'Formula') -or
    $boolReturnFormulaMode.Background.Opacity -ne 0.5 -or $boolReturnNumericMode.ToolTip -ne 'Use fixed value') {
    throw 'Switching a boolean return to formula mode must preserve its fixed value.'
}
$boolReturnFormula.Expression = [Activator]::CreateInstance($expressionType,
    [object[]]@('true', [Enum]::Parse($interpreterType, 'NCalc')))
Click-Button $boolReturnNumericMode
if (-not $boolReturn.FixedBoolean -or $boolReturnFixed.SelectedIndex -ne 1 -or
    $boolReturn.ReturnMode -ne [Enum]::Parse($returnMode, 'Fixed') -or
    $boolReturn.ReturnFormula.Expression -ne 'true') {
    throw 'Switching a boolean return back to fixed mode must preserve both values.'
}
if (-not $boolReturn.FixedBoolean -or $boolReturnFixed.SelectedIndex -ne 1) {
    throw 'The boolean fixed selector must preserve Enabled/Disabled.'
}

$scrollContent = New-Object System.Windows.Controls.StackPanel
$scrollContent.MinWidth = 600
$scrollContent.Margin = New-Object System.Windows.Thickness(24)
$scrollContent.Children.Add($parent) | Out-Null
$titleText.Text = 'A very long conditional block title that should not increase the width of the entire settings page'
$createScrollViewer = $pluginType.GetMethod('CreateSettingsScrollViewer', [Reflection.BindingFlags]'Static,NonPublic')
$settingsScroll = $createScrollViewer.Invoke($null, [object[]]@($scrollContent.PSObject.BaseObject))
$settingsScroll.Width = 800
$settingsScroll.Height = 500
$scrollSourceParameters = New-Object System.Windows.Interop.HwndSourceParameters('ConditionEditorScrollTests')
$scrollSourceParameters.Width = 900
$scrollSourceParameters.Height = 600
$scrollSource = New-Object System.Windows.Interop.HwndSource($scrollSourceParameters)
$scrollSource.RootVisual = $settingsScroll
try {
    $settingsScroll.UpdateLayout()
    $groupTitle.RaiseEvent($mouseEnter)
    $settingsScroll.UpdateLayout()
    if ($settingsScroll.ComputedHorizontalScrollBarVisibility -ne [System.Windows.Visibility]::Collapsed -or
        $settingsScroll.ExtentWidth -gt $settingsScroll.ViewportWidth + 0.1) {
        throw "A long hovered title must not create horizontal overflow (extent=$($settingsScroll.ExtentWidth), viewport=$($settingsScroll.ViewportWidth))."
    }
    $settingsScroll.Width = 500
    $settingsScroll.UpdateLayout()
    if ($settingsScroll.ComputedHorizontalScrollBarVisibility -ne [System.Windows.Visibility]::Visible -or
        $settingsScroll.ExtentWidth -le $settingsScroll.ViewportWidth) {
        throw 'A window narrower than the settings minimum must retain horizontal scrolling.'
    }
}
finally {
    $scrollSource.RootVisual = $null
    $scrollSource.Dispose()
}

$lastPlugin = [Activator]::CreateInstance($pluginType)
$lastParent = New-Object System.Windows.Controls.StackPanel
$lastBindings = New-Object System.Windows.Controls.StackPanel
$lastRefresh = [Activator]::CreateInstance($refreshType)
$pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($lastPlugin, [object[]]@(
    $lastParent.PSObject.BaseObject, 'Grinding Strength', 'Grinding Strength', $false, $read, $true,
    $lastRefresh, $lastBindings.PSObject.BaseObject)) | Out-Null
$lastSetting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($lastPlugin).Values['Grinding Strength']
$lastSection = $lastParent.Children[0].Child.Children[2].Children[0].Children[0].Child
Click-Button $lastSection.Children[0].Children[0]
$lastCard = $lastSection.Children[1].Child.Children[0]
$lastTitle = $lastCard.Child.Children[0]
$lastToggle = $lastTitle.Children | Where-Object { $_.GetType().Name -eq 'SHToggleCheckbox' }
$lastSetting.AutoUpdateEnabled = $true
$lastToggle.IsChecked = $false
if ($lastSetting.AutoUpdateEnabled) {
    throw 'Disabling the last return must leave dynamic mode.'
}
$lastToggle.IsChecked = $true
$pluginType.GetMethod('SetAutoUpdate', $flags).Invoke($lastPlugin, [object[]]@($null, 'Grinding Strength', $true))
if (-not $lastSetting.AutoUpdateEnabled) { throw 'Re-enabling a return must allow dynamic mode again.' }
$lastActions = $lastTitle.Children | Where-Object {
    $_ -is [System.Windows.Controls.StackPanel] -and [System.Windows.Controls.Grid]::GetColumn($_) -eq 1
}
Click-Button $lastActions.Children[2]
if ($lastSetting.AutoUpdateEnabled -or $lastSetting.Blocks.Count -ne 0) {
    throw 'Deleting the last return must leave dynamic mode.'
}

foreach ($compatibilityCase in @(@('Grinding Strength', $false), @('Haptics', $true))) {
    $compatibilityPlugin = [Activator]::CreateInstance($pluginType)
    $compatibilityParent = New-Object System.Windows.Controls.StackPanel
    $compatibilityBindings = New-Object System.Windows.Controls.StackPanel
    $compatibilityRefresh = [Activator]::CreateInstance($refreshType)
    $compatibilitySetting = $pluginType.GetField('_dynamicSettings', $flags).GetValue($compatibilityPlugin).Values[$compatibilityCase[0]]
    $unsupported = [Activator]::CreateInstance($conditionBlockType)
    $unsupported.Kind = [Enum]::ToObject($blockKind, 999)
    $unsupported.Name = 'Future filter'
    $unsupportedChild = [Activator]::CreateInstance($conditionBlockType)
    $unsupportedChild.Kind = [Enum]::Parse($blockKind, 'ReturnValue')
    $unsupportedChild.FixedValue = 123.5
    $unsupported.Children.Add($unsupportedChild)
    $compatibilitySetting.Blocks.Add($unsupported)
    $pluginType.GetMethod('AddDynamicEditor', $flags).Invoke($compatibilityPlugin, [object[]]@(
        $compatibilityParent.PSObject.BaseObject, $compatibilityCase[0], $compatibilityCase[0], $compatibilityCase[1],
        $read, $true, $compatibilityRefresh, $compatibilityBindings.PSObject.BaseObject)) | Out-Null
    $compatibilityHeader = $compatibilityParent.Children[0].Child.Children[0]
    $compatibilitySection = $compatibilityParent.Children[0].Child.Children[2].Children[0].Children[0].Child
    $unsupportedCard = $compatibilitySection.Children[1].Child.Children[0]
    $compatibilityToggle = $compatibilityHeader.Children | Where-Object { $_.GetType().Name -eq 'SHToggleCheckbox' }
    if ($unsupportedCard.Child.Children[0].Text -ne 'Future filter' -or
        $unsupportedCard.Child.Children[1].Text -notmatch 'Unsupported block' -or
        -not $compatibilityToggle.IsEnabled -or $unsupported.Children[0].FixedValue -ne 123.5) {
        throw 'An unknown filter must render as a warning, preserve its values, and allow leaving dynamic mode.'
    }
}

Write-Output 'Condition block editor tests passed.'
