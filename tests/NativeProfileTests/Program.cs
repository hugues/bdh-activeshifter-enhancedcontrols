using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.Remoting.Messaging;
using System.Runtime.Remoting.Proxies;
using GameReaderCommon;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using SimHub.Plugins;
using SimHub.Plugins.GenericResponseFilters;
using SimHub.Plugins.OutputPlugins.Dash.GLCDTemplating;
using SimHub.Plugins.OutputPlugins.Dash.TemplatingCommon;
using SimHub.Plugins.ProfilesCommon;
using User.BDHEnhancedControls;

internal sealed class GameManagerProxy : RealProxy
{
    private readonly GameReaderCommon.GameSettings.Car.CarManager _cars;

    public GameManagerProxy() : base(typeof(IGameManager))
    {
        _cars = (GameReaderCommon.GameSettings.Car.CarManager)
            System.Runtime.Serialization.FormatterServices.GetUninitializedObject(
                typeof(GameReaderCommon.GameSettings.Car.CarManager));
        _cars.GameSettings = (GameReaderCommon.GameSettings.Car.GameSettings)Activator.CreateInstance(
            typeof(GameReaderCommon.GameSettings.Car.GameSettings), true);
        var choices = _cars.GameSettings.GetType().GetProperty("CarSettings");
        if (choices.GetValue(_cars.GameSettings) == null)
        {
            choices.SetValue(_cars.GameSettings, Activator.CreateInstance(choices.PropertyType));
        }
    }

    public override IMessage Invoke(IMessage message)
    {
        var call = (IMethodCallMessage)message;
        var method = (MethodInfo)call.MethodBase;
        object result = method.Name == "get_CarManager" ? _cars :
            method.ReturnType == typeof(string) ? "AssettoCorsa" :
            method.ReturnType == typeof(void) || !method.ReturnType.IsValueType ? null :
            Activator.CreateInstance(method.ReturnType);
        return new ReturnMessage(result, null, 0, call.LogicalCallContext, call);
    }
}

internal sealed class InvalidResponseCurve : SplineFilter
{
    public bool Throws { get; set; }

    public override double GetOutput(double value)
    {
        if (Throws) throw new InvalidOperationException("Invalid response curve");
        return double.NaN;
    }
}

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        if (Environment.GetEnvironmentVariable("BDH_PROFILE_TEST_CHILD") != "1")
        {
            RunIsolated();
            return;
        }

        string simHub = Environment.GetEnvironmentVariable("SIMHUB_TEST_PATH") ??
            @"C:\Program Files (x86)\SimHub";
        AppDomain.CurrentDomain.AssemblyResolve += (sender, args) =>
        {
            string path = Path.Combine(simHub, new AssemblyName(args.Name).Name + ".dll");
            return File.Exists(path) ? Assembly.LoadFrom(path) : null;
        };
        Run();
    }

    private static void RunIsolated()
    {
        string directory = Path.Combine(Path.GetTempPath(), "BDHNativeProfileTests-" + Guid.NewGuid());
        Directory.CreateDirectory(directory);
        try
        {
            string executable = Path.Combine(directory, "NativeProfileTests.exe");
            File.Copy(Assembly.GetExecutingAssembly().Location, executable);
            File.Copy(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "User.BDHEnhancedControls.dll"),
                Path.Combine(directory, "User.BDHEnhancedControls.dll"));
            var start = new ProcessStartInfo(executable)
            {
                UseShellExecute = false,
                WorkingDirectory = directory
            };
            start.EnvironmentVariables["BDH_PROFILE_TEST_CHILD"] = "1";
            using (Process process = Process.Start(start))
            {
                process.WaitForExit();
                if (process.ExitCode != 0)
                {
                    throw new InvalidOperationException("Isolated profile tests failed: " + process.ExitCode);
                }
            }
        }
        finally
        {
            Directory.Delete(directory, true);
        }
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private static void Run()
    {
        Environment.CurrentDirectory = AppDomain.CurrentDomain.BaseDirectory;
        Directory.CreateDirectory(Path.Combine(Environment.CurrentDirectory, "JavascriptExtensions"));
        string data = Path.Combine(Environment.CurrentDirectory, "PluginsData");
        if (Directory.Exists(data))
        {
            throw new InvalidOperationException("Run the tests from a clean output directory: " + data);
        }

        string oldProfiles = Path.Combine(data, "BDHExternalControls", "Profiles");
        Directory.CreateDirectory(oldProfiles);
        string legacyPath = Path.Combine(oldProfiles, "Legacy.json");
        var oldProfile = new ParameterProfile { AutoLoad = true };
        var oldSetting = new ConditionalValue { DefaultValue = 640, AutoUpdateEnabled = true };
        oldSetting.Conditions.Add(new Condition
        {
            ConditionFormula = new ExpressionValue("true", Interpreter.NCalc),
            ValueFormula = new ExpressionValue("450", Interpreter.NCalc)
        });
        oldProfile.Values.Add("Spring Strength", oldSetting);
        JObject oldDocument = JObject.FromObject(oldProfile);
        oldDocument["BlockOrder"] = new JArray("Haptics");
        string legacy = oldDocument.ToString();
        File.WriteAllText(legacyPath, legacy);

        var manager = new PluginManager();
        typeof(PluginManager).GetField("_manager", BindingFlags.Instance | BindingFlags.NonPublic)
            .SetValue(manager, new GameManagerProxy().GetTransparentProxy());
        typeof(PluginManager).GetField("Instance", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
            .SetValue(null, manager);
        var plugin = new BDHEnhancedControlsPlugin { PluginManager = manager };
        var flags = BindingFlags.Instance | BindingFlags.NonPublic;
        string oldCommon = manager.GetCommonStoragePath("BdhExternalControlsPlugin.DynamicSettings.json");
        string newCommon = manager.GetCommonStoragePath("BDHEnhancedControlsPlugin.DynamicSettings.json");
        Directory.CreateDirectory(Path.GetDirectoryName(oldCommon));
        File.WriteAllText(oldCommon, "{\"SelectedTabIndex\":1}");
        var migrateCommon = typeof(BDHEnhancedControlsPlugin).GetMethod("MigrateLegacyCommonSettings", flags);
        migrateCommon.Invoke(plugin, null);
        Require(File.ReadAllText(newCommon) == File.ReadAllText(oldCommon), "Legacy settings were not copied.");
        File.WriteAllText(newCommon, "{\"SelectedTabIndex\":2}");
        migrateCommon.Invoke(plugin, null);
        Require(File.ReadAllText(newCommon).Contains("2"), "Existing new settings were overwritten.");
        var state = (DynamicSettings)typeof(BDHEnhancedControlsPlugin).GetField("_dynamicSettings", flags).GetValue(plugin);
        state.Values["Spring Strength"].IsExpanded = true;
        state.BlockOrder.Add("Spring Strength");

        typeof(BDHEnhancedControlsPlugin).GetMethod("InitializeNativeProfiles", flags).Invoke(plugin, null);
        var settings = (BdhNativeProfileSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_nativeProfiles", flags).GetValue(plugin);
        Require(settings.LegacyMigrationComplete && settings.Profiles.Count == 1, "Legacy profile was not migrated.");
        Require(settings.Profiles[0].Settings == settings && settings.Profiles[0].MigrationNeedsReview,
            "The migrated profile was not initialized or marked for review.");
        Require(File.ReadAllText(legacyPath) == legacy, "Migration modified the legacy profile.");
        Require(state.Values["Spring Strength"].DefaultValue == 640, "Migrated values were not activated.");
        var migratedBlocks = state.Values["Spring Strength"].Blocks;
        Require(state.Values["Spring Strength"].AutoUpdateEnabled &&
            migratedBlocks.Count == 1 &&
            migratedBlocks[0].Kind == ConditionBlockKind.Conditional &&
            migratedBlocks[0].ConditionFormula.Expression == "true" &&
            migratedBlocks[0].Children.Count == 1 &&
            migratedBlocks[0].Children[0].Kind == ConditionBlockKind.ReturnValue &&
            migratedBlocks[0].Children[0].ReturnFormula.Expression == "450" &&
            state.Values["Spring Strength"].Conditions.Count == 1,
            "Migration did not preserve the legacy rule as a conditional group containing a return-value leaf.");
        Require(state.Values["Spring Strength"].IsExpanded && state.BlockOrder[0] == "Spring Strength",
            "Migration changed the interface state.");

        var first = settings.CurrentProfile;
        var duplicate = first.Clone();
        Require(JToken.DeepEquals(duplicate.Values, first.Values),
            "Duplicating a profile did not preserve its values and conditions.");
        duplicate.Values["Spring Strength"]["DefaultValue"] = 101;
        Require((int)first.Values["Spring Strength"]["DefaultValue"] == 640,
            "Editing a duplicated profile modified the original profile.");

        var empty = new BdhNativeProfile { Name = "Empty" };
        settings.SetProfileDefaults(empty);
        var emptyValues = empty.ToParameterProfile().Values;
        Require(emptyValues.Count == state.Values.Count && emptyValues.Values.All(value =>
            value.DefaultValue == 0 && !value.DefaultBoolean &&
            value.Conditions.Count == 0 && value.Blocks.Count == 0 &&
            !value.OverrideValue.HasValue && !value.OverrideBoolean.HasValue),
            "A new profile inherited values or conditions from the current profile.");
        settings.AddProfile(empty, false);
        settings.CurrentProfile = empty;
        Require(state.Values.Values.All(value => value.DefaultValue == 0 && !value.DefaultBoolean &&
            value.Conditions.Count == 0 && value.Blocks.Count == 0 && !value.AutoUpdateEnabled),
            "Activating a new profile retained values or conditions from the previous profile.");
        settings.CurrentProfile = first;
        Require(state.Values["Spring Strength"].DefaultValue == 640 &&
            state.Values["Spring Strength"].Blocks.Count == 1,
            "Switching back from a new profile did not restore the previous profile.");
        settings.RemoveProfile(empty);

        state.Values["Spring Strength"].DefaultValue = 222;
        var second = new BdhNativeProfile { Name = "Second", Values = (JObject)first.Values.DeepClone() };
        second.Values["Spring Strength"]["DefaultValue"] = 800;
        second.Values["Spring Strength"]["AutoUpdateEnabled"] = false;
        settings.AddProfile(second, false);
        settings.CurrentProfile = second;
        Require((int)first.Values["Spring Strength"]["DefaultValue"] == 222, "Switching lost the previous profile.");
        Require(state.Values["Spring Strength"].DefaultValue == 800, "Switching did not apply the new profile.");
        var official = Assembly.LoadFrom(Path.Combine(
            Environment.GetEnvironmentVariable("SIMHUB_TEST_PATH") ?? @"C:\Program Files (x86)\SimHub",
            "User.ActiveShifter.dll"));
        Type deviceType = official.GetType("User.ActiveShifter.DeviceSettings", true);
        object device = Activator.CreateInstance(deviceType);
        string unsupportedJson = "{\"Kind\":999,\"Name\":\"Future filter\",\"Enabled\":true," +
            "\"ResponseCurve\":{\"Points\":[0.25,0.75]},\"MinInput\":{\"Mode\":1,\"Value\":-100.5}," +
            "\"Children\":[{\"Kind\":1,\"FixedValue\":123.5,\"FutureData\":{\"Nested\":true}}]}";
        var compatibilityPlugin = new BDHEnhancedControlsPlugin();
        var compatibilityState = (DynamicSettings)typeof(BDHEnhancedControlsPlugin).GetField("_dynamicSettings", flags).GetValue(compatibilityPlugin);
        compatibilityState.Values["Haptics"].AutoUpdateEnabled = false;
        var compatibilityProfile = new ParameterProfile();
        var unsupportedNumeric = JsonConvert.DeserializeObject<ConditionBlock>(unsupportedJson);
        var unsupportedBoolean = JsonConvert.DeserializeObject<ConditionBlock>(unsupportedJson);
        var compatibilityNumeric = new ConditionalValue { AutoUpdateEnabled = true, DefaultValue = 245 };
        var compatibilityBoolean = new ConditionalValue { AutoUpdateEnabled = true };
        compatibilityNumeric.Blocks.Add(unsupportedNumeric);
        compatibilityNumeric.Blocks.Add(new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 999 });
        compatibilityBoolean.Blocks.Add(unsupportedBoolean);
        compatibilityProfile.Values["Spring Strength"] = compatibilityNumeric;
        compatibilityProfile.Values["Haptics"] = compatibilityBoolean;
        typeof(BDHEnhancedControlsPlugin).GetMethod("ApplyProfile", flags).Invoke(compatibilityPlugin, new object[] { compatibilityProfile });
        var appliedNumeric = compatibilityState.Values["Spring Strength"];
        var appliedBoolean = compatibilityState.Values["Haptics"];
        Require(appliedNumeric.AutoUpdateEnabled && appliedBoolean.AutoUpdateEnabled,
            "Loading a profile with unsupported blocks must preserve its dynamic mode.");
        var savedCompatibility = (JObject)typeof(BDHEnhancedControlsPlugin).GetMethod("CaptureNativeProfileValues", flags)
            .Invoke(compatibilityPlugin, null);
        var originalUnsupported = JObject.Parse(unsupportedJson);
        foreach (string parameterName in new[] { "Spring Strength", "Haptics" })
        {
            var savedBlock = (JObject)savedCompatibility[parameterName]["Blocks"][0];
            bool fieldsPreserved = savedBlock["ResponseCurve"] != null &&
                savedBlock["MinInput"] != null &&
                savedBlock["Children"][0]["FixedValue"] != null &&
                (Math.Abs(Convert.ToDouble(savedBlock["Children"][0]["FixedValue"], CultureInfo.InvariantCulture) - 123.5) < 0.0001) &&
                JToken.DeepEquals(savedBlock["Children"][0]["FutureData"], originalUnsupported["Children"][0]["FutureData"]);
            Require(fieldsPreserved,
                "Unsupported block data and nested decimal values must survive profile application and capture. Saved fields: " +
                string.Join(",", savedBlock.Properties().Select(property => property.Name)) +
                "; child fields: " + string.Join(",", ((JObject)savedBlock["Children"][0]).Properties().Select(property => property.Name)) +
                "; fixed: " + savedBlock["Children"][0]["FixedValue"]);
        }
        var compatibilityDevice = Activator.CreateInstance(deviceType);
        deviceType.GetProperty("SpringStrength").SetValue(compatibilityDevice, 432);
        deviceType.GetProperty("IsEnabled").SetValue(compatibilityDevice, true);
        var updateCompatibility = typeof(BDHEnhancedControlsPlugin).GetMethod("UpdateDynamicSettings", flags);
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(compatibilityDevice) == 432 &&
            (bool)deviceType.GetProperty("IsEnabled").GetValue(compatibilityDevice),
            "Unsupported active blocks must not change the device's numeric or boolean values.");
        var setCompatibilityMode = typeof(BDHEnhancedControlsPlugin).GetMethod("SetAutoUpdate", flags);
        setCompatibilityMode.Invoke(compatibilityPlugin, new object[] { null, "Haptics", false });
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require(!(bool)deviceType.GetProperty("IsEnabled").GetValue(compatibilityDevice),
            "Manual Haptics control must remain available when a profile contains an unsupported block.");
        deviceType.GetProperty("IsEnabled").SetValue(compatibilityDevice, true);
        setCompatibilityMode.Invoke(compatibilityPlugin, new object[] { null, "Haptics", true });
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require(appliedBoolean.AutoUpdateEnabled && (bool)deviceType.GetProperty("IsEnabled").GetValue(compatibilityDevice),
            "An unsupported Haptics block must pause updates after dynamic mode is re-enabled.");
        setCompatibilityMode.Invoke(compatibilityPlugin, new object[] { null, "Spring Strength", false });
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(compatibilityDevice) == 245,
            "Manual numeric control must remain available when a profile contains an unsupported block.");
        appliedNumeric.Blocks[0].Enabled = false;
        appliedNumeric.Blocks.RemoveAt(1);
        appliedNumeric.Blocks.Add(new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 450.5 });
        setCompatibilityMode.Invoke(compatibilityPlugin, new object[] { null, "Spring Strength", true });
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(compatibilityDevice) == 451 &&
            appliedNumeric.Blocks[1].FixedValue == 450.5,
            "An inactive unsupported block must not prevent rounded updates or change saved decimal values.");
        var nestedUnsupported = appliedNumeric.Blocks[0];
        appliedNumeric.Blocks.RemoveAt(0);
        nestedUnsupported.Enabled = true;
        var compatibilityGroup = new ConditionBlock { Kind = ConditionBlockKind.Conditional };
        compatibilityGroup.Children.Add(nestedUnsupported);
        appliedNumeric.Blocks.Insert(0, compatibilityGroup);
        deviceType.GetProperty("SpringStrength").SetValue(compatibilityDevice, 777);
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(compatibilityDevice) == 777,
            "An enabled nested unsupported block must pause dynamic updates.");
        compatibilityGroup.Enabled = false;
        updateCompatibility.Invoke(compatibilityPlugin, new[] { compatibilityDevice });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(compatibilityDevice) == 451,
            "An unsupported block inside a disabled group must not pause supported updates.");
        typeof(BDHEnhancedControlsPlugin).GetMethod("UpdateDynamicSettings", flags).Invoke(plugin, new[] { device });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(device) == 800,
            "A manual value from the selected profile was not applied to the shifter.");
        Require(state.Values["Spring Strength"].IsExpanded && state.BlockOrder[0] == "Spring Strength",
            "Switching profiles changed the interface state.");
        settings.CurrentProfile = first;
        settings.CurrentProfile = second;
        settings.CurrentProfile = first;
        var engine = typeof(BDHEnhancedControlsPlugin).GetField("_formulaEngine", flags);
        engine.SetValue(plugin, Activator.CreateInstance(engine.FieldType));
        typeof(BDHEnhancedControlsPlugin).GetMethod("AttachFormulaDiagnostics", flags).Invoke(plugin, null);

        var evaluateNumeric = typeof(BDHEnhancedControlsPlugin).GetMethod("EvaluateConditionalNumeric", flags);
        var unboundedLeaf = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue };
        var unboundedSetting = new ConditionalValue { AutoUpdateEnabled = true };
        unboundedSetting.Blocks.Add(unboundedLeaf);
        var unboundedEffective = typeof(ConditionBlock).GetField("EffectiveValue", flags);
        foreach (var sample in new[]
        {
            new[] { -125.5, 0.0 }, new[] { 1500.5, 1000.0 },
            new[] { 500.5, 501.0 }, new[] { double.MaxValue, 1000.0 },
            new[] { -double.MaxValue, 0.0 }
        })
        {
            unboundedLeaf.FixedValue = sample[0];
            Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", unboundedSetting }) == (int)sample[1] &&
                Convert.ToDouble(unboundedEffective.GetValue(unboundedLeaf)) == sample[0],
                "A fixed return value was bounded or rounded before the final parameter output.");
        }
        unboundedLeaf.ReturnMode = ReturnValueMode.Formula;
        unboundedLeaf.ReturnFormula = new ExpressionValue("-500.5", Interpreter.NCalc);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", unboundedSetting }) == 0 &&
            Convert.ToDouble(unboundedEffective.GetValue(unboundedLeaf)) == -500.5,
            "A formula return value was bounded or rounded before the final parameter output.");
        var legacyFixedLeaf = JsonConvert.DeserializeObject<ConditionBlock>("{\"Kind\":1,\"FixedValue\":1500}");
        Require(legacyFixedLeaf.FixedValue == 1500,
            "A fixed value from an existing profile was not restored.");
        var innerUnboundedFilter = new ConditionBlock
        {
            Kind = ConditionBlockKind.Filter,
            ResponseCurve = new SplineFilter(),
            MinInput = new FilterBound { Value = -1000 },
            MaxInput = new FilterBound { Value = 1000 },
            MinOutput = new FilterBound { Value = -2000 },
            MaxOutput = new FilterBound { Value = 0 }
        };
        unboundedLeaf.ReturnMode = ReturnValueMode.Fixed;
        unboundedLeaf.FixedValue = -500;
        innerUnboundedFilter.Children.Add(unboundedLeaf);
        var outerUnboundedFilter = new ConditionBlock
        {
            Kind = ConditionBlockKind.Filter,
            ResponseCurve = new SplineFilter(),
            MinInput = new FilterBound { Value = -2000 },
            MaxInput = new FilterBound { Value = 0 },
            MinOutput = new FilterBound { Value = 0 },
            MaxOutput = new FilterBound { Value = 1000 }
        };
        outerUnboundedFilter.Children.Add(innerUnboundedFilter);
        unboundedSetting.Blocks.Clear();
        unboundedSetting.Blocks.Add(outerUnboundedFilter);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", unboundedSetting }) == 250 &&
            Convert.ToDouble(unboundedEffective.GetValue(unboundedLeaf)) == -500 &&
            Convert.ToDouble(unboundedEffective.GetValue(innerUnboundedFilter)) == -1500,
            "Nested filters must receive unbounded child and intermediate return values.");
        var rangedFilter = new ConditionBlock
        {
            Kind = ConditionBlockKind.Filter,
            ResponseCurve = new SplineFilter(),
            MinInput = new FilterBound { Value = 100 },
            MaxInput = new FilterBound { Value = 900 },
            MinOutput = new FilterBound { Value = 200 },
            MaxOutput = new FilterBound { Value = 800 }
        };
        var rangedChild = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 300 };
        rangedFilter.Children.Add(rangedChild);
        var rangedSetting = new ConditionalValue { AutoUpdateEnabled = true, DefaultValue = 123 };
        rangedSetting.Blocks.Add(rangedFilter);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 350,
            "The filter did not map its input and output bounds around the response curve.");
        foreach (var sample in new[] { new[] { 0, 200 }, new[] { 100, 200 }, new[] { 900, 800 }, new[] { 1000, 800 } })
        {
            rangedChild.FixedValue = sample[0];
            Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == sample[1],
                "A filter input bound or endpoint was not applied correctly.");
        }
        rangedChild.FixedValue = 300;
        rangedFilter.MinOutput.Value = 800;
        rangedFilter.MaxOutput.Value = 200;
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 650,
            "An inverted output range must map the curve endpoints in the configured order.");
        rangedFilter.MinInput = new FilterBound { Mode = ReturnValueMode.Formula, Formula = new ExpressionValue("50 * 2", Interpreter.NCalc) };
        rangedFilter.MaxInput = new FilterBound { Mode = ReturnValueMode.Formula, Formula = new ExpressionValue("600 + 300", Interpreter.NCalc) };
        rangedFilter.MinOutput = new FilterBound { Mode = ReturnValueMode.Formula, Formula = new ExpressionValue("100 + 100", Interpreter.NCalc) };
        rangedFilter.MaxOutput = new FilterBound { Mode = ReturnValueMode.Formula, Formula = new ExpressionValue("1600 / 2", Interpreter.NCalc) };
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 350,
            "NCalc formulas did not configure the filter bounds.");
        rangedFilter.MinOutput.Formula.Expression = "300";
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 425,
            "A changed NCalc bound must be reevaluated for the next filter output.");
        rangedFilter.MinOutput.Formula.Expression = "100 + 100";
        var rangedJson = JsonConvert.SerializeObject(rangedSetting);
        var restoredRangedSetting = JsonConvert.DeserializeObject<ConditionalValue>(rangedJson);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", restoredRangedSetting }) == 350 &&
            restoredRangedSetting.Blocks[0].MaxOutput.Formula.Expression == "1600 / 2",
            "Filter bounds did not survive profile serialization.");
        var rangedProfile = new BdhNativeProfile
        {
            Values = JObject.FromObject(new System.Collections.Generic.Dictionary<string, ConditionalValue>
            {
                ["Spring Strength"] = rangedSetting
            })
        };
        var rangedProfileValues = rangedProfile.ToParameterProfile();
        var rangedProfilePlugin = new BDHEnhancedControlsPlugin();
        typeof(BDHEnhancedControlsPlugin).GetField("_formulaEngine", flags).SetValue(rangedProfilePlugin,
            Activator.CreateInstance(engine.FieldType));
        typeof(BDHEnhancedControlsPlugin).GetMethod("ApplyProfile", flags).Invoke(rangedProfilePlugin,
            new object[] { rangedProfileValues });
        var rangedProfileState = (DynamicSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_dynamicSettings", flags).GetValue(rangedProfilePlugin);
        var appliedRangedSetting = rangedProfileState.Values["Spring Strength"];
        Require((int)evaluateNumeric.Invoke(rangedProfilePlugin, new object[] { "Spring Strength", appliedRangedSetting }) == 350 &&
            !ReferenceEquals(appliedRangedSetting.Blocks[0].MinInput, rangedProfileValues.Values["Spring Strength"].Blocks[0].MinInput),
            "Applying a native profile must preserve independent filter bounds and formulas.");
        var cloneRanged = typeof(BDHEnhancedControlsPlugin).GetMethod("CloneConditionBlock", BindingFlags.Static | BindingFlags.NonPublic);
        var rangedCopy = (ConditionBlock)cloneRanged.Invoke(null, new object[] { rangedFilter });
        rangedCopy.MinInput.Formula.Expression = "200";
        Require(rangedFilter.MinInput.Formula.Expression == "50 * 2",
            "Duplicating a filter shared a bound formula with the original.");

        var rangedBoolean = new ConditionBlock
        {
            Kind = ConditionBlockKind.Filter,
            ResponseCurve = new SplineFilter(),
            MinOutput = new FilterBound { Value = 0.2 },
            MaxOutput = new FilterBound { Value = 0.8 },
            BooleanThreshold = 0.75
        };
        var booleanChild = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedBoolean = true };
        rangedBoolean.Children.Add(booleanChild);
        var booleanRangeSetting = new ConditionalValue { AutoUpdateEnabled = true };
        booleanRangeSetting.Blocks.Add(rangedBoolean);
        var evaluateBoolean = typeof(BDHEnhancedControlsPlugin).GetMethod("EvaluateConditionalBoolean", flags);
        Require((bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", booleanRangeSetting }),
            "The boolean threshold was not applied to the scaled filter output.");
        rangedBoolean.BooleanThreshold = 0.85;
        Require(!(bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", booleanRangeSetting }),
            "A scaled boolean output below the threshold should be false.");
        rangedBoolean.MinInput = new FilterBound { Value = 0 };
        rangedBoolean.MaxInput = new FilterBound { Value = 2 };
        rangedBoolean.MinOutput = new FilterBound { Value = 0 };
        rangedBoolean.MaxOutput = new FilterBound { Value = 1 };
        rangedBoolean.BooleanThreshold = 0.6;
        Require(!(bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", booleanRangeSetting }),
            "A true boolean input must be normalized using its configured input bounds.");
        rangedBoolean.BooleanThreshold = 0.5;
        Require((bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", booleanRangeSetting }),
            "A true boolean input at the configured threshold should be enabled.");

        rangedSetting.Blocks.Add(new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 444 });
        rangedFilter.MaxInput = new FilterBound { Value = 100 };
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 444,
            "Equal filter input bounds must allow the next sibling to run.");
        rangedFilter.MaxInput = new FilterBound { Mode = ReturnValueMode.Formula, Formula = new ExpressionValue("", Interpreter.NCalc) };
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 444,
            "An empty bound formula must allow the next sibling to run.");
        rangedFilter.MaxInput = new FilterBound { Mode = ReturnValueMode.Formula, Formula = new ExpressionValue("return 900;", Interpreter.Javascript) };
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 444,
            "A JavaScript bound must not be evaluated as an NCalc bound.");
        rangedFilter.MaxInput = new FilterBound { Value = double.NaN };
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 444,
            "A non-finite filter bound must allow the next sibling to run.");
        rangedFilter.MinInput = new FilterBound { Value = -double.MaxValue };
        rangedFilter.MaxInput = new FilterBound { Value = double.MaxValue };
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", rangedSetting }) == 444,
            "An input range whose span overflows must allow the next sibling to run.");
        var responseCurve = new SplineFilter { CurveFitting = CurveFitting.Linear };
        responseCurve.SetControlPoints(new[] { new ControlPoint(0, 0), new ControlPoint(50, 25), new ControlPoint(100, 80) });
        responseCurve.LoadScaler();
        var filterSetting = new ConditionalValue { DefaultValue = 123, DefaultBoolean = true, AutoUpdateEnabled = true };
        var filterBlock = new ConditionBlock { Kind = ConditionBlockKind.Filter, ResponseCurve = responseCurve };
        var filterChild = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 500, FixedBoolean = true };
        filterBlock.Children.Add(filterChild);
        filterSetting.Blocks.Add(filterBlock);
        var filterEffectiveValue = typeof(ConditionBlock).GetField("EffectiveValue", flags);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", filterSetting }) == 250 &&
            Convert.ToDouble(filterEffectiveValue.GetValue(filterChild)) == 500 && Convert.ToDouble(filterEffectiveValue.GetValue(filterBlock)) == 250,
            "The response filter did not transform the child's numeric return value.");
        var nonMonotonicCurve = new SplineFilter { CurveFitting = CurveFitting.Linear };
        nonMonotonicCurve.SetControlPoints(new[] { new ControlPoint(0, 0), new ControlPoint(50, 80), new ControlPoint(100, 20) });
        nonMonotonicCurve.LoadScaler();
        filterBlock.ResponseCurve = nonMonotonicCurve;
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", filterSetting }) == 800,
            "A non-monotonic response curve must still be usable by the filter.");
        filterBlock.ResponseCurve = responseCurve;
        filterBlock.BooleanThreshold = 0.75;
        Require((bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", filterSetting }),
            "A filtered boolean output above the threshold should be true.");
        filterBlock.BooleanThreshold = 0.8;
        Require((bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", filterSetting }),
            "A filtered boolean output exactly at the threshold should be true.");
        filterBlock.BooleanThreshold = 0.85;
        Require(!(bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", filterSetting }),
            "A filtered boolean output below the threshold should be false.");
        filterChild.FixedBoolean = false;
        Require(!(bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", filterSetting }),
            "A false boolean child should use zero as the curve input.");
        var emptyFilter = new ConditionBlock { Kind = ConditionBlockKind.Filter, ResponseCurve = responseCurve };
        filterSetting.Blocks.Insert(0, emptyFilter);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", filterSetting }) == 250,
            "An empty filter should not prevent later siblings from returning a value.");
        filterSetting.Blocks.RemoveAt(0);
        var outerFilter = new ConditionBlock { Kind = ConditionBlockKind.Filter, ResponseCurve = responseCurve };
        outerFilter.Children.Add(filterBlock);
        filterSetting.Blocks.Clear();
        filterSetting.Blocks.Add(outerFilter);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", filterSetting }) == 125 &&
            Convert.ToDouble(filterEffectiveValue.GetValue(filterBlock)) == 250 && Convert.ToDouble(filterEffectiveValue.GetValue(outerFilter)) == 125,
            "Nested filters did not compose their response curves in order.");
        filterSetting.Blocks.Clear();
        filterSetting.Blocks.Add(filterBlock);
        var invalidCurve = new InvalidResponseCurve();
        var invalidFilter = new ConditionBlock { Kind = ConditionBlockKind.Filter, ResponseCurve = invalidCurve };
        var invalidChild = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 500 };
        invalidFilter.Children.Add(invalidChild);
        var fallbackSetting = new ConditionalValue { AutoUpdateEnabled = true };
        fallbackSetting.Blocks.Add(invalidFilter);
        fallbackSetting.Blocks.Add(new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 111 });
        foreach (bool throws in new[] { false, true })
        {
            invalidCurve.Throws = throws;
            Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", fallbackSetting }) == 111 &&
                filterEffectiveValue.GetValue(invalidFilter) == null && filterEffectiveValue.GetValue(invalidChild) == null,
                "An invalid response curve must allow the next block and clear its child value.");
        }
        var filterJson = JsonConvert.SerializeObject(filterSetting);
        var restoredFilterSetting = JsonConvert.DeserializeObject<ConditionalValue>(filterJson);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", restoredFilterSetting }) == 250 &&
            restoredFilterSetting.Blocks[0].BooleanThreshold == 0.85,
            "The response curve and threshold did not survive profile serialization.");
        var nativeFilterProfile = new BdhNativeProfile
        {
            Values = JObject.FromObject(new System.Collections.Generic.Dictionary<string, ConditionalValue>
            {
                ["Spring Strength"] = filterSetting
            })
        };
        var profileValues = nativeFilterProfile.ToParameterProfile();
        var profilePlugin = new BDHEnhancedControlsPlugin();
        typeof(BDHEnhancedControlsPlugin).GetMethod("ApplyProfile", flags).Invoke(profilePlugin, new object[] { profileValues });
        var profileState = (DynamicSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_dynamicSettings", flags).GetValue(profilePlugin);
        var appliedFilterSetting = profileState.Values["Spring Strength"];
        Require((int)evaluateNumeric.Invoke(profilePlugin, new object[] { "Spring Strength", appliedFilterSetting }) == 250 &&
            appliedFilterSetting.Blocks[0].BooleanThreshold == 0.85 &&
            !ReferenceEquals(appliedFilterSetting.Blocks[0].ResponseCurve, profileValues.Values["Spring Strength"].Blocks[0].ResponseCurve),
            "Applying a native profile did not preserve an independent response curve and threshold.");
        var cloneBlock = typeof(BDHEnhancedControlsPlugin).GetMethod("CloneConditionBlock", BindingFlags.Static | BindingFlags.NonPublic);
        var filterCopy = (ConditionBlock)cloneBlock.Invoke(null, new object[] { filterBlock });
        Require(!ReferenceEquals(filterCopy.ResponseCurve, filterBlock.ResponseCurve) &&
            filterCopy.BooleanThreshold == filterBlock.BooleanThreshold &&
            Math.Abs(filterCopy.ResponseCurve.GetOutput(0.5) - 0.25) < 0.0001,
            "Duplicating a filter did not make an independent copy of its response curve.");
        var emptyFormulaPlugin = new BDHEnhancedControlsPlugin();
        var emptyFormulaSetting = new ConditionalValue { DefaultValue = 123, DefaultBoolean = true, AutoUpdateEnabled = true };
        var emptyFormulaLeaf = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, ReturnMode = ReturnValueMode.Formula };
        Require(emptyFormulaLeaf.ReturnFormula.Expression == "", "A new return formula was not empty.");
        emptyFormulaSetting.Blocks.Add(emptyFormulaLeaf);
        emptyFormulaSetting.Blocks.Add(new ConditionBlock
        {
            Kind = ConditionBlockKind.ReturnValue,
            FixedValue = 888,
            FixedBoolean = true
        });
        var emptyEffectiveValue = typeof(ConditionBlock).GetField("EffectiveValue", flags);
        var emptyValue = typeof(ConditionBlock).GetField("IsEmptyValue", flags);
        foreach (var expression in new[]
        {
            new ExpressionValue("", Interpreter.NCalc),
            new ExpressionValue("  ", Interpreter.NCalc),
            new ExpressionValue("", Interpreter.Javascript),
            null
        })
        {
            emptyFormulaLeaf.ReturnFormula = expression;
            Require((int)evaluateNumeric.Invoke(emptyFormulaPlugin, new object[] { "Spring Strength", emptyFormulaSetting }) == 0 &&
                (int)emptyEffectiveValue.GetValue(emptyFormulaLeaf) == 0 && (bool)emptyValue.GetValue(emptyFormulaLeaf),
                "A blank return formula must return zero, even without an initialized formula engine.");
            Require(!(bool)evaluateBoolean.Invoke(emptyFormulaPlugin, new object[] { "Haptics", emptyFormulaSetting }) &&
                !(bool)emptyEffectiveValue.GetValue(emptyFormulaLeaf),
                "A blank boolean return formula must return false, even without an initialized formula engine.");
        }
        var nestedValue = new ConditionalValue { DefaultValue = 123, AutoUpdateEnabled = true };
        var outerGroup = new ConditionBlock
        {
            Kind = ConditionBlockKind.Conditional,
            ConditionFormula = new ExpressionValue("true", Interpreter.NCalc)
        };
        var innerGroup = new ConditionBlock
        {
            Kind = ConditionBlockKind.Conditional,
            ConditionFormula = new ExpressionValue("true", Interpreter.NCalc)
        };
        innerGroup.Children.Add(new ConditionBlock
        {
            Kind = ConditionBlockKind.ReturnValue,
            ReturnMode = ReturnValueMode.Fixed,
            FixedValue = 321
        });
        outerGroup.Children.Add(innerGroup);
        nestedValue.Blocks.Add(outerGroup);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 321,
            "Nested conditional groups did not return a fixed numeric leaf.");
        var effectiveValue = typeof(ConditionBlock).GetField("EffectiveValue", flags);
        Require(Convert.ToDouble(effectiveValue.GetValue(outerGroup)) == 321 &&
            Convert.ToDouble(effectiveValue.GetValue(innerGroup)) == 321 &&
            Convert.ToDouble(effectiveValue.GetValue(innerGroup.Children[0])) == 321,
            "The effective return value was not propagated through the active group path.");
        Require(!JsonConvert.SerializeObject(nestedValue).Contains("EffectiveValue"),
            "An ephemeral effective value was serialized into a profile.");
        foreach (string expression in new[] { "", "  " })
        {
            outerGroup.ConditionFormula = new ExpressionValue(expression, Interpreter.NCalc);
            Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 321,
                "A blank conditional expression did not evaluate as true.");
        }
        outerGroup.ConditionFormula = null;
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 321,
            "A missing conditional expression did not evaluate as true.");
        outerGroup.ConditionFormula = new ExpressionValue("false", Interpreter.NCalc);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 123 &&
            effectiveValue.GetValue(outerGroup) == null && effectiveValue.GetValue(innerGroup) == null &&
            effectiveValue.GetValue(innerGroup.Children[0]) == null,
            "A return in an inactive group must not be evaluated or highlighted.");
        var invalidInactiveLeaf = innerGroup.Children[0];
        invalidInactiveLeaf.ReturnMode = ReturnValueMode.Formula;
        invalidInactiveLeaf.ReturnFormula = new ExpressionValue("1 + )", Interpreter.NCalc);
        var inactiveValueError = typeof(ConditionBlock).GetField("ValueError", flags);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 123 &&
            !(bool)inactiveValueError.GetValue(invalidInactiveLeaf) &&
            effectiveValue.GetValue(invalidInactiveLeaf) == null,
            "An invalid formula under a false condition must not generate an error or value.");
        invalidInactiveLeaf.ReturnMode = ReturnValueMode.Fixed;
        invalidInactiveLeaf.FixedValue = 321;

        var winningLeaf = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 400 };
        var laterLeaf = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 700 };
        var disabledGroup = new ConditionBlock { Kind = ConditionBlockKind.Conditional, Enabled = false };
        var disabledLeaf = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 900 };
        disabledGroup.Children.Add(disabledLeaf);
        var invalidLeaf = new ConditionBlock
        {
            Kind = ConditionBlockKind.ReturnValue,
            ReturnMode = ReturnValueMode.Formula,
            ReturnFormula = new ExpressionValue("'not a number'", Interpreter.NCalc)
        };
        nestedValue.Blocks.Clear();
        nestedValue.Blocks.Add(winningLeaf);
        nestedValue.Blocks.Add(laterLeaf);
        nestedValue.Blocks.Add(disabledGroup);
        nestedValue.Blocks.Add(invalidLeaf);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 400 &&
            Convert.ToDouble(effectiveValue.GetValue(laterLeaf)) == 700 && effectiveValue.GetValue(disabledLeaf) == null,
            "Previewing later returns must preserve the first result and skip disabled subtrees.");
        var isReturned = typeof(ConditionBlock).GetField("IsReturned", flags);
        var valueError = typeof(ConditionBlock).GetField("ValueError", flags);
        var errorDetails = typeof(ConditionBlock).GetField("ValueErrorDetails", flags);
        Require((bool)isReturned.GetValue(winningLeaf) && !(bool)isReturned.GetValue(laterLeaf) &&
            (bool)valueError.GetValue(invalidLeaf) &&
            ((string)errorDetails.GetValue(invalidLeaf)).Contains("finite number"),
            "Returned, previewed, and invalid values must retain distinct states.");
        string formulaDiagnostic = null;
        var formulaEngine = (NCalcEngineBase)engine.GetValue(plugin);
        EventHandler<SimHub.Plugins.OutputPlugins.Dash.TemplatingCommon.ErrorEventArgs> errorHandler =
            (sender, args) => formulaDiagnostic = args.Message;
        formulaEngine.OnError += errorHandler;
        try
        {
            invalidLeaf.ReturnFormula = new ExpressionValue("1 + )", Interpreter.NCalc);
            evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue });
            Require(!string.IsNullOrWhiteSpace(formulaDiagnostic), "The SimHub engine did not provide a formula diagnostic.");
            Require((bool)valueError.GetValue(invalidLeaf) && (string)errorDetails.GetValue(invalidLeaf) == formulaDiagnostic,
                "The complete NCalc diagnostic was not saved on the failing block.");
            string previousDiagnostic = formulaDiagnostic;
            formulaDiagnostic = null;
            evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue });
            Require((bool)valueError.GetValue(invalidLeaf) && (string)errorDetails.GetValue(invalidLeaf) == previousDiagnostic,
                "The NCalc diagnostic must survive the engine's repeated-error suppression.");
            formulaDiagnostic = null;
            invalidLeaf.ReturnFormula = new ExpressionValue("return (", Interpreter.Javascript);
            evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue });
            Require((bool)valueError.GetValue(invalidLeaf) && !string.IsNullOrWhiteSpace(formulaDiagnostic) &&
                (string)errorDetails.GetValue(invalidLeaf) == formulaDiagnostic && formulaDiagnostic.Contains("Expression (JS)"),
                "The JavaScript diagnostic was not saved on the failing block.");
            previousDiagnostic = formulaDiagnostic;
            evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue });
            Require((bool)valueError.GetValue(invalidLeaf) && (string)errorDetails.GetValue(invalidLeaf) == previousDiagnostic,
                "The JavaScript diagnostic must survive repeated evaluation.");
            invalidLeaf.ReturnFormula = new ExpressionValue("234", Interpreter.NCalc);
            evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue });
            Require(!(bool)valueError.GetValue(invalidLeaf) && errorDetails.GetValue(invalidLeaf) == null &&
                Convert.ToDouble(effectiveValue.GetValue(invalidLeaf)) == 234,
                "Correcting a formula must clear its previous diagnostic.");
        }
        finally { formulaEngine.OnError -= errorHandler; }
        var precheckedFormula = new ExpressionValue("7 + )", Interpreter.NCalc);
        formulaEngine.ParseValue(precheckedFormula, () => "BDH Active Shifter - Enhanced Controls: Spring Strength");
        var findDiagnostic = typeof(BDHEnhancedControlsPlugin).GetMethod("FindRecentFormulaDiagnostic", flags);
        Require(findDiagnostic.Invoke(plugin, new object[] { "Grinding Strength", precheckedFormula }) == null &&
            findDiagnostic.Invoke(plugin, new object[] { "Spring Strength", new ExpressionValue("70 + )", Interpreter.NCalc) }) == null,
            "A cached diagnostic must not leak to a different parameter or expression.");
        invalidLeaf.ReturnFormula = precheckedFormula;
        evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue });
        Require((bool)valueError.GetValue(invalidLeaf) && ((string)errorDetails.GetValue(invalidLeaf)).Contains("7 + )"),
            "A diagnostic emitted before block evaluation must remain available for the tooltip.");
        var invalidCondition = new ConditionBlock
        {
            Kind = ConditionBlockKind.Conditional,
            ConditionFormula = new ExpressionValue("2 + )", Interpreter.NCalc)
        };
        invalidCondition.Children.Add(new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 800 });
        nestedValue.Blocks.Clear();
        nestedValue.Blocks.Add(invalidCondition);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 123 &&
            (bool)valueError.GetValue(invalidCondition) &&
            ((string)errorDetails.GetValue(invalidCondition)).Contains("2 + )"),
            "An invalid condition must report its diagnostic and preserve the fallback.");
        invalidCondition.ConditionFormula = new ExpressionValue("true", Interpreter.NCalc);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 800 &&
            !(bool)valueError.GetValue(invalidCondition) && errorDetails.GetValue(invalidCondition) == null,
            "Correcting a condition must clear its previous diagnostic.");
        Require(!JsonConvert.SerializeObject(nestedValue).Contains("ValueErrorDetails"),
            "Transient formula diagnostics must not be serialized into profiles.");
        var invalidBoolean = new ConditionBlock
        {
            Kind = ConditionBlockKind.ReturnValue,
            ReturnMode = ReturnValueMode.Formula,
            ReturnFormula = new ExpressionValue("'not a boolean'", Interpreter.NCalc)
        };
        var invalidBooleanSetting = new ConditionalValue { AutoUpdateEnabled = true, DefaultBoolean = false };
        invalidBooleanSetting.Blocks.Add(invalidBoolean);
        Require(!(bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", invalidBooleanSetting }) &&
            (bool)valueError.GetValue(invalidBoolean) &&
            ((string)errorDetails.GetValue(invalidBoolean)).Contains("true, false, 1 or 0"),
            "An invalid boolean return must expose its expected value types.");

        var previewPlugin = new BDHEnhancedControlsPlugin();
        var previewState = (DynamicSettings)typeof(BDHEnhancedControlsPlugin).GetField("_dynamicSettings", flags).GetValue(previewPlugin);
        var previewSetting = previewState.Values["Spring Strength"];
        previewSetting.AutoUpdateEnabled = false;
        previewSetting.OverrideValue = 333;
        var previewLeaf = new ConditionBlock { Kind = ConditionBlockKind.ReturnValue, FixedValue = 654 };
        previewSetting.Blocks.Add(previewLeaf);
        var previewDevice = Activator.CreateInstance(deviceType);
        deviceType.GetProperty("SpringStrength").SetValue(previewDevice, 777);
        typeof(BDHEnhancedControlsPlugin).GetMethod("UpdateDynamicSettings", flags).Invoke(previewPlugin, new[] { previewDevice });
        Require(Convert.ToDouble(effectiveValue.GetValue(previewLeaf)) == 654 && !(bool)isReturned.GetValue(previewLeaf) &&
            (int)deviceType.GetProperty("SpringStrength").GetValue(previewDevice) == 777,
            "Manual mode must preview enabled returns without changing the device value.");

        var formulaLeaf = new ConditionBlock
        {
            Kind = ConditionBlockKind.ReturnValue,
            ReturnMode = ReturnValueMode.Formula,
            ReturnFormula = new ExpressionValue("450", Interpreter.NCalc)
        };
        nestedValue.Blocks.Clear();
        nestedValue.Blocks.Add(formulaLeaf);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 450,
            "An NCalc return-value leaf did not evaluate.");
        Require(Convert.ToDouble(effectiveValue.GetValue(formulaLeaf)) == 450,
            "A formula leaf did not retain its effective return value.");
        formulaLeaf.ReturnFormula = new ExpressionValue("return 525;", Interpreter.Javascript);
        Require(formulaLeaf.ReturnFormula.Interpreter == Interpreter.Javascript,
            "The JavaScript interpreter selection was not retained by the return-value model.");
        formulaLeaf.ReturnFormula = new ExpressionValue("450", Interpreter.NCalc);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 450,
            "Restoring NCalc did not restore numeric formula evaluation.");

        var noMatch = new ConditionBlock
        {
            Kind = ConditionBlockKind.Conditional,
            ConditionFormula = new ExpressionValue("false", Interpreter.NCalc)
        };
        nestedValue.Blocks.Clear();
        nestedValue.Blocks.Add(noMatch);
        Require((int)evaluateNumeric.Invoke(plugin, new object[] { "Spring Strength", nestedValue }) == 123,
            "A non-matching group did not use the setting fallback.");

        var booleanSetting = new ConditionalValue { DefaultBoolean = false, AutoUpdateEnabled = true };
        var booleanGroup = new ConditionBlock
        {
            Kind = ConditionBlockKind.Conditional,
            ConditionFormula = new ExpressionValue("true", Interpreter.NCalc)
        };
        booleanGroup.Children.Add(new ConditionBlock
        {
            Kind = ConditionBlockKind.ReturnValue,
            ReturnMode = ReturnValueMode.Fixed,
            FixedBoolean = true
        });
        booleanSetting.Blocks.Add(booleanGroup);
        Require((bool)evaluateBoolean.Invoke(plugin, new object[] { "Haptics", booleanSetting }),
            "A conditional group did not return a fixed boolean leaf.");
        Require((bool)effectiveValue.GetValue(booleanGroup) &&
            (bool)effectiveValue.GetValue(booleanGroup.Children[0]),
            "The effective boolean return value was not propagated through its group.");

        deviceType.GetProperty("SpringStrength").SetValue(device, 700);
        typeof(BDHEnhancedControlsPlugin).GetMethod("UpdateDynamicSettings", flags).Invoke(plugin, new[] { device });
        Require((int)deviceType.GetProperty("SpringStrength").GetValue(device) == 450,
            "A pending manual value replaced the new profile's dynamic value.");

        var haptics = state.Values["Haptics"];
        haptics.DefaultBoolean = false;
        haptics.AutoUpdateEnabled = true;
        haptics.Conditions.Add(new Condition
        {
            ConditionFormula = new ExpressionValue("true", Interpreter.NCalc),
            ValueFormula = new ExpressionValue("true", Interpreter.NCalc)
        });
        var toggleHaptics = typeof(BDHEnhancedControlsPlugin).GetMethod("ToggleHaptics", flags);
        toggleHaptics.Invoke(plugin, new[] { device });
        toggleHaptics.Invoke(plugin, new[] { device });
        typeof(BDHEnhancedControlsPlugin).GetMethod("UpdateDynamicSettings", flags).Invoke(plugin, new[] { device });
        Require((bool)deviceType.GetProperty("IsEnabled").GetValue(device) && !haptics.DefaultBoolean,
            "An active haptics condition did not take priority over its fallback.");
        typeof(BDHEnhancedControlsPlugin).GetMethod("SetAutoUpdate", flags)
            .Invoke(plugin, new object[] { manager, "Haptics", false });
        typeof(BDHEnhancedControlsPlugin).GetMethod("UpdateDynamicSettings", flags).Invoke(plugin, new[] { device });
        Require(!(bool)deviceType.GetProperty("IsEnabled").GetValue(device),
            "Disabling dynamic haptics did not apply Off.");
        settings.CurrentProfile = second;

        settings.EnablePerGameProfile = false;
        string json = JsonConvert.SerializeObject(settings);
        Require(!json.Contains("\"IsExpanded\"") && !json.Contains("\"BlockOrder\""),
            "Native profiles contain interface state.");
        var imported = JsonConvert.DeserializeObject<BdhNativeProfile>(
            "{\"Values\":{\"Spring Strength\":{\"DefaultValue\":123,\"IsExpanded\":true}},\"BlockOrder\":[\"Haptics\"]}");
        Require(!JsonConvert.SerializeObject(imported).Contains("\"IsExpanded\""),
            "Importing an old profile retained the block expansion state.");
        oldProfile.Game = "AssettoCorsa";
        oldProfile.Car = "car1";
        var migratedCar = BdhNativeProfile.FromLegacy("Car", oldProfile);
        Require(migratedCar.GameCode == "AssettoCorsa" && migratedCar.CarChoices.Count == 1 &&
            migratedCar.CarChoices[0].CarId == "car1" && migratedCar.MigrationNeedsReview,
            "Migration did not retain the legacy game and car for review.");
        var restored = JsonConvert.DeserializeObject<BdhNativeProfileSettings>(json);
        Require(restored.LegacyMigrationComplete && restored.Profiles.Count == 2 && !restored.EnablePerGameProfile,
            "Native settings did not survive serialization.");
        settings.EnablePerGameProfile = true;
        var clone = second.Clone();
        Require(clone.ProfileId != second.ProfileId && (int)clone.Values["Spring Strength"]["DefaultValue"] == 800,
            "Native profile cloning lost the parameter values.");
        var metadata = first.Clone();
        metadata.Name = "Edited";
        first.CopyProfilePropertiesFrom(metadata);
        Require(first.Name == "Edited" && !first.MigrationNeedsReview &&
            (int)first.Values["Spring Strength"]["DefaultValue"] == 222,
            "Editing profile metadata changed its parameters or retained its migration warning.");
        var application = new System.Windows.Application();
        application.Resources["MetroComboBox"] = new System.Windows.Style(typeof(System.Windows.Controls.ComboBox));
        var ui = new ProfilesManager<BdhNativeProfile, BdhNativeProfileSettings>(settings);
        Require(ui.Settings == settings, "Native profile manager did not bind to the plugin settings.");
        var selector = new ProfileCombobox { ProfileSettings = settings, DataContext = settings };
        Require(selector.ProfileSettings == settings, "Native profile selector did not bind to the plugin settings.");
        var editor = new ProfileProperties(first);
        Require(editor.ProfileContent == first.ProfileContentControl,
            "Native profile editor did not accept the migrated profile.");
        var choices = ((System.Windows.Controls.Grid)selector.Content).Children
            .OfType<System.Windows.Controls.ComboBox>().Single();
        Require(choices.Items.Count == 2, "Native selector did not display the profiles.");
        choices.SelectedItem = first;
        Require(ReferenceEquals(settings.CurrentProfile, first) &&
            state.Values["Spring Strength"].DefaultValue == 222,
            "The native selector did not activate the chosen profile.");
        choices.SelectedItem = second;
        Require(ReferenceEquals(settings.CurrentProfile, second) &&
            state.Values["Spring Strength"].DefaultValue == 800,
            "The native selector did not reactivate the second profile.");

        var targeted = new BdhNativeProfile
        {
            Name = "Targeted",
            GameCode = "AssettoCorsa",
            Values = (JObject)second.Values.DeepClone()
        };
        targeted.Values["Spring Strength"]["DefaultValue"] = 950;
        targeted.CarChoices.Add(new CarChoice { GameCode = "AssettoCorsa", CarId = "car1", CarModel = "Car One" });
        settings.AddProfile(targeted, false);
        typeof(PluginManager).GetProperty("LastCarId").GetSetMethod(true).Invoke(manager, new object[] { "car1" });
        typeof(BdhNativeProfileSettings).BaseType.GetMethod("GameLoaded", BindingFlags.Instance | BindingFlags.NonPublic)
            .Invoke(settings, new object[] { null, EventArgs.Empty });
        Require(ReferenceEquals(settings.CurrentProfile, targeted) &&
            state.Values["Spring Strength"].DefaultValue == 950,
            "The native best-match selection did not activate the matching car profile.");
        Require((int)second.Values["Spring Strength"]["DefaultValue"] == 800,
            "Automatic switching did not preserve the previous profile.");

        var restarted = new BDHEnhancedControlsPlugin { PluginManager = manager };
        typeof(BDHEnhancedControlsPlugin).GetMethod("InitializeNativeProfiles", flags).Invoke(restarted, null);
        var reloaded = (BdhNativeProfileSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_nativeProfiles", flags).GetValue(restarted);
        Require(reloaded.LegacyMigrationComplete && reloaded.Profiles.Count == 3,
            "Restarting lost profiles or repeated the legacy migration.");
        var restartedState = (DynamicSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_dynamicSettings", flags).GetValue(restarted);
        Require(restartedState.Values["Spring Strength"].DefaultValue == 950,
            "Restarting did not restore the active native profile.");

        var invalid = new BdhNativeProfile { Name = "Invalid", Values = new JObject() };
        settings.AddProfile(invalid, false);
        settings.CurrentProfile = invalid;
        Require(ReferenceEquals(settings.CurrentProfile, targeted) &&
            state.Values["Spring Strength"].DefaultValue == 950,
            "An invalid profile replaced the previously active profile.");
        settings.RemoveProfile(invalid);

        settings.RemoveProfile(targeted);
        var remaining = settings.CurrentProfile;
        var loaded = (BdhNativeProfile)typeof(BDHEnhancedControlsPlugin)
            .GetField("_loadedNativeProfile", flags).GetValue(plugin);
        Require(ReferenceEquals(remaining, loaded) && remaining != null &&
            state.Values["Spring Strength"].DefaultValue == (int)remaining.Values["Spring Strength"]["DefaultValue"],
            "Deleting the active profile did not activate a remaining profile.");

        var currentProfiles = new BdhNativeProfileSettings { LegacyMigrationComplete = true };
        currentProfiles.Init();
        var currentProfile = new BdhNativeProfile
        {
            Name = "Collision",
            Values = JObject.FromObject(new System.Collections.Generic.Dictionary<string, ConditionalValue>
                { ["Spring Strength"] = new ConditionalValue { DefaultValue = 321 } })
        };
        currentProfiles.AddProfile(currentProfile, false);
        var legacyProfiles = new BdhNativeProfileSettings();
        legacyProfiles.Init();
        var legacyProfile = new BdhNativeProfile
        {
            Name = "Collision",
            Values = JObject.FromObject(new System.Collections.Generic.Dictionary<string, ConditionalValue>
                { ["Spring Strength"] = new ConditionalValue { DefaultValue = 654 } })
        };
        legacyProfiles.AddProfile(legacyProfile, false);
        string oldNative = manager.GetCommonStoragePath("BdhExternalControlsPlugin.NativeProfiles.json");
        string newNative = manager.GetCommonStoragePath("BDHEnhancedControlsPlugin.NativeProfiles.json");
        File.WriteAllText(oldNative, JsonConvert.SerializeObject(legacyProfiles));
        File.WriteAllText(newNative, JsonConvert.SerializeObject(currentProfiles));
        var migrationPlugin = new BDHEnhancedControlsPlugin { PluginManager = manager };
        typeof(BDHEnhancedControlsPlugin).GetMethod("InitializeNativeProfiles", flags).Invoke(migrationPlugin, null);
        var migrated = (BdhNativeProfileSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_nativeProfiles", flags).GetValue(migrationPlugin);
        Require(migrated.Profiles.Any(p => p.Name == "Collision" && (int)p.Values["Spring Strength"]["DefaultValue"] == 321) &&
            migrated.Profiles.Any(p => p.Name == "Collision (imported 1)" && (int)p.Values["Spring Strength"]["DefaultValue"] == 654),
            "Conflicting old and new profiles were not preserved under separate names.");
        var migratedRestart = new BDHEnhancedControlsPlugin { PluginManager = manager };
        typeof(BDHEnhancedControlsPlugin).GetMethod("InitializeNativeProfiles", flags).Invoke(migratedRestart, null);
        var migratedAgain = (BdhNativeProfileSettings)typeof(BDHEnhancedControlsPlugin)
            .GetField("_nativeProfiles", flags).GetValue(migratedRestart);
        Require(migratedAgain.Profiles.Count == migrated.Profiles.Count,
            "Restarting imported legacy profiles more than once.");

        var propertyManager = new PluginManager();
        typeof(PluginManager).GetField("_manager", flags)
            .SetValue(propertyManager, new GameManagerProxy().GetTransparentProxy());
        typeof(PluginManager).GetField("Instance", BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic)
            .SetValue(null, propertyManager);
        new BDHEnhancedControlsPlugin().Init(propertyManager);
        string[] parameters = {
            "ClutchBitingPoint", "GrindingStrength", "RetentionStrength",
            "UnengagedRevolutionsStrength", "EngagedRevolutionsStrength", "SpringStrength", "Haptics"
        };
        var expectedProperties = parameters.SelectMany(name =>
            new[] { "", ".Dynamic", ".Fallback" }
                .Select(suffix => "BDHEnhancedControlsPlugin." + name + suffix))
            .Concat(new[] { "BDHEnhancedControlsPlugin.BdhPluginAvailable", "BDHEnhancedControlsPlugin.ShifterConnected" })
            .OrderBy(name => name, StringComparer.Ordinal);
        var actualProperties = propertyManager.GetAllPropertiesNames()
            .Where(name => name.StartsWith("BDHEnhancedControlsPlugin.", StringComparison.Ordinal) ||
                           name.StartsWith("BdhExternalControlsPlugin.", StringComparison.Ordinal))
            .OrderBy(name => name, StringComparer.Ordinal);
        Require(expectedProperties.SequenceEqual(actualProperties),
            "Plugin initialization did not register exactly the current property names.");
        Console.WriteLine("Native profile tests passed.");
    }

    private static void Require(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException(message);
    }
}
