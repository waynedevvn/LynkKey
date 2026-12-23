using System.IO;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text.Json.Nodes;
using Microsoft.Win32;

namespace LynkKey;

/// <summary>The user's settings: the same JSON as on the Mac, in a file of their profile. What typing
/// needs also goes to the registry, where the text service reads it from inside any app.</summary>
public sealed class Settings
{
    private const string RegistryKey = @"Software\Lynk Key";

    private static string File => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Lynk Key", "settings.json");

    private readonly JsonObject _values;

    private Settings(JsonObject values) => _values = values;

    public string Json => _values.ToJsonString();

    public static Settings Load()
    {
        string json;
        try { json = System.IO.File.ReadAllText(File); }
        catch (IOException) { json = "{}"; }
        catch (UnauthorizedAccessException) { json = "{}"; }
        return Of(json);
    }

    public static Settings Of(string json) => new(Core.Normalized(json));

    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(File)!);
        // Whole or not at all.
        var draft = File + ".new";
        System.IO.File.WriteAllText(draft, Json);
        System.IO.File.Move(draft, File, overwrite: true);
        WriteOptions();
    }

    /// <summary>Deletes all that Lynk Key keeps for this user, with the key of the AI service; false
    /// when some of it is still there.</summary>
    public static bool Forget()
    {
        Action[] steps =
        [
            () =>
            {
                if (Load().Service?["id"]?.GetValue<string>() is { } id)
                    Task.Run(() => Core.RemoveServiceAsync(id)).GetAwaiter().GetResult();
            },
            () =>
            {
                var folder = Path.GetDirectoryName(File)!;
                if (Directory.Exists(folder)) Directory.Delete(folder, recursive: true);
            },
            () => Registry.CurrentUser.DeleteSubKeyTree(RegistryKey, throwOnMissingSubKey: false),
        ];
        var isDone = true;
        foreach (var step in steps)
        {
            try { step(); }
            catch (Exception) { isDone = false; }
        }
        return isDone;
    }

    public void WriteOptions()
    {
        using var key = Registry.CurrentUser.CreateSubKey(RegistryKey);
        // Apps from the Store run in a sandbox that reads only what is opened to all of them.
        var access = key.GetAccessControl();
        access.AddAccessRule(new RegistryAccessRule(
            new SecurityIdentifier("S-1-15-2-1"), RegistryRights.ReadKey,
            InheritanceFlags.None, PropagationFlags.None, AccessControlType.Allow));
        key.SetAccessControl(access);
        key.SetValue(
            "TypingOptions", unchecked((int)Core.Options(Json)), RegistryValueKind.DWord);
    }

    private string Word(string name) => _values[name]?.GetValue<string>() ?? "";
    private bool IsOn(string name) => _values[name]?.GetValue<bool>() ?? false;

    public string TypingMethod { get => Word("typingMethod"); set => _values["typingMethod"] = value; }
    public string TonePlacement { get => Word("tonePlacement"); set => _values["tonePlacement"] = value; }
    public string Advanced { get => Word("advanced"); set => _values["advanced"] = value; }
    public bool FreeMarking { get => IsOn("freeMarking"); set => _values["freeMarking"] = value; }
    public bool AutoRestore { get => IsOn("autoRestore"); set => _values["autoRestore"] = value; }
    public bool AddMarks
    {
        get => IsOn("addMarksToTypedWords");
        set => _values["addMarksToTypedWords"] = value;
    }
    public bool AiRefine { get => IsOn("aiRefine"); set => _values["aiRefine"] = value; }
    public string Voice { get => Word("voice"); set => _values["voice"] = value; }

    /// <summary>The AI service in use; null when there is none.</summary>
    public JsonObject? Service
    {
        get
        {
            var id = _values["aiServiceID"]?.GetValue<string>();
            return _values["aiServices"]!.AsArray().OfType<JsonObject>()
                .FirstOrDefault(one => one["id"]?.GetValue<string>() == id);
        }
    }

    /// <summary>Uses `service`, and only it; null for none.</summary>
    public void Use(JsonObject? service)
    {
        _values["aiServices"] = service is null ? [] : new JsonArray(service.DeepClone());
        _values["aiServiceID"] = service?["id"]?.GetValue<string>();
    }
}
