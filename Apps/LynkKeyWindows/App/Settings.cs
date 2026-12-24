using System.IO;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text.Json;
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
        System.IO.File.Replace(draft, File);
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
                foreach (var one in Load().Services)
                    Task.Run(() => Core.RemoveServiceAsync(Id(one))).GetAwaiter().GetResult();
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
    /// <summary>The button of selected text also stands beside text that is only read.</summary>
    public bool OffersAnywhere { get => IsOn("offersAnywhere"); set => _values["offersAnywhere"] = value; }
    /// <summary>The one chosen for Lynk Key's windows; empty for the usual one (`Typefaces`).</summary>
    public string Typeface { get => Word("typeface"); set => _values["typeface"] = value; }
    /// <summary>The icon of Lynk Key in place of the language indicator of Windows (`SystemIndicator`).</summary>
    public bool OneIcon { get => IsOn("ownMenuBarIcon"); set => _values["ownMenuBarIcon"] = value; }
    public bool SuggestNext { get => IsOn("suggestNext"); set => _values["suggestNext"] = value; }
    /// <summary>Ways to say a message, in chats (D48).</summary>
    public bool SuggestVersions { get => IsOn("suggestVersions"); set => _values["suggestVersions"] = value; }
    public string ChatName { get => Word("chatName"); set => _values["chatName"] = value; }
    public string Voice { get => Word("voice"); set => _values["voice"] = value; }

    /// <summary>Spelling and grammar are one thing to the user.</summary>
    public bool PointsOutMistakes
    {
        get => IsOn("checkSpelling");
        set => _values["checkSpelling"] = _values["checkGrammar"] = value;
    }
    /// <summary>Something for which a service may read what is written, where the user lets it.</summary>
    public bool ReadsWhileWriting => IsOn("checkGrammar") || IsOn("suggestNext") || IsOn("suggestVersions");

    /// <summary>The apps whose text the AI service may read without being asked, as "winword.exe".</summary>
    public string[] AiApps
    {
        get => Words("aiApps");
        set => _values["aiApps"] = new JsonArray([.. value.Select(one => JsonValue.Create(one))]);
    }
    /// <summary>Right as the user writes them.</summary>
    public string[] OwnWords
    {
        get => Words("ownWords");
        set => _values["ownWords"] = new JsonArray([.. value.Select(one => JsonValue.Create(one))]);
    }
    private string[] Words(string name) => [.. _values[name]?.AsArray().Select(one => one!.GetValue<string>()) ?? []];

    /// <summary>Adds a name or term, once whatever its case (`LynkKeySettings.learn`).</summary>
    public void Learn(string word)
    {
        const int most = 500;
        word = word.Trim();
        var known = OwnWords;
        if (word.Length == 0 || known.Length >= most || known.Contains(word, StringComparer.CurrentCultureIgnoreCase)) return;
        OwnWords = [.. known, word];
    }

    /// <summary>The keys for `job`; null when the user turned them off.</summary>
    public Shortcut? KeysFor(string job) =>
        _values["shortcuts"]?[job].Deserialize<Shortcut>(JsonSerializerOptions.Web);

    public void SetKeys(string job, Shortcut? keys) =>
        _values["shortcuts"]![job] = JsonSerializer.SerializeToNode(keys, JsonSerializerOptions.Web);

    /// <summary>The AI services the user added.</summary>
    public IEnumerable<JsonObject> Services => _values["aiServices"]!.AsArray().OfType<JsonObject>();

    /// <summary>The one in use; null when there is none.</summary>
    public JsonObject? Service => Services.FirstOrDefault(one => Id(one) == _values["aiServiceID"]?.GetValue<string>());

    public static string Id(JsonObject service) => service["id"]?.GetValue<string>() ?? "";

    /// <summary>Uses `service`, new or changed.</summary>
    public void Use(JsonObject service)
    {
        var all = Services.Select(one => (JsonObject)one.DeepClone()).ToList();
        var place = all.FindIndex(one => Id(one) == Id(service));
        if (place < 0) all.Add((JsonObject)service.DeepClone());
        else all[place] = (JsonObject)service.DeepClone();
        _values["aiServices"] = new JsonArray([.. all]);
        _values["aiServiceID"] = Id(service);
    }

    /// <summary>Forgets a service; the first of the others is used when it was the one in use.</summary>
    public void Remove(string id)
    {
        var wasUsed = Service is { } used && Id(used) == id;
        var left = Services.Where(one => Id(one) != id).Select(one => one.DeepClone()).ToArray();
        _values["aiServices"] = new JsonArray(left);
        if (wasUsed) _values["aiServiceID"] = left.Length > 0 ? Id((JsonObject)left[0]) : null;
    }
}
