using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace LynkKey;

/// <summary>The shared core (Packages/LynkKeyWindowsCore, Sources/LynkKeyService).</summary>
public static partial class Core
{
    private const string Library = "LynkKeyService.dll";

    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_settings([MarshalAs(UnmanagedType.LPUTF8Str)] string json);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint lks_options([MarshalAs(UnmanagedType.LPUTF8Str)] string json);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_preview([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string keys);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_offer([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string text, int isSelected, int hasCopied);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_presets();
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_ai_service([MarshalAs(UnmanagedType.LPUTF8Str)] string request);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_write([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string job);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_picture_text([MarshalAs(UnmanagedType.LPUTF8Str)] string readings);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_unknown_words([MarshalAs(UnmanagedType.LPUTF8Str)] string text);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_mistakes([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string check);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern void lks_free(IntPtr text);

    public sealed record Preset(string Name, string Address, string[] Models, string KeyPage);

    /// <summary>What the menu of a text offers, as names of actions.</summary>
    /// <param name="TakesRequest">There is a service, which any request can go to.</param>
    /// <param name="Replies">A copied text can be answered or worked on.</param>
    public sealed record Offer(
        string[] First, string[] More, int Words, bool TakesRequest = true, bool Replies = false);

    public sealed record Line(string Name, string Meaning, string? Price);

    public sealed record Reading(string Kind, string Translation, string[] Points, Line[] Items, Line[] Terms)
    {
        /// <summary>Of a chat, each named by its sender, or by nothing when the text does not tell.</summary>
        public Line[] Messages { get; init; } = [];
    }

    /// <summary>`Service.Reply` of the core, with the problem in words.</summary>
    public sealed record Answer(string? Text, int? Changes, Reading? Reading, string? Problem)
    {
        public string[] Next { get; init; } = [];
        public string[] Words { get; init; } = [];
        public Line[] View { get; init; } = [];
        public bool LacksService { get; init; }
    }

    /// <summary>One line found in a picture, in pixels.</summary>
    public sealed record PictureLine(string[] Words, double X, double Y, double Width, double Height)
    {
        /// <summary>Of the first word and of those after it: tells an icon that was read as a letter.</summary>
        public PictureLook? Lead { get; init; }
        public PictureLook? Rest { get; init; }
    }

    /// <summary>`PictureText.Look` of the core: shares of the pixels, from 0 to 1.</summary>
    public sealed record PictureLook(double Coloured, double Shaded);

    /// <param name="Language">The tag of the language it was read in.</param>
    public sealed record PictureReading(string Language, PictureLine[] Lines);

    private static string Take(IntPtr text)
    {
        try { return Marshal.PtrToStringUTF8(text) ?? ""; }
        finally { lks_free(text); }
    }

    static Core()
    {
        // The word list that finds set phrases written wrong; read by the core when it starts.
        Environment.SetEnvironmentVariable(
            "LYNKKEY_PHRASES", System.IO.Path.Combine(AppContext.BaseDirectory, "Viet74K.txt"));
    }

    /// <summary>The settings with every key present.</summary>
    public static JsonObject Normalized(string json) =>
        JsonNode.Parse(Take(lks_settings(json)))!.AsObject();

    public static uint Options(string json) => lks_options(json);

    public static string Preview(string json, string keys) => Take(lks_preview(json, keys));

    public static Preset[] Presets() =>
        JsonSerializer.Deserialize<Preset[]>(Take(lks_presets()), JsonSerializerOptions.Web)!;

    /// <summary>The text as a person reads it, from the reading in the language of the picture.</summary>
    public static string PictureText(int width, int height, IEnumerable<PictureReading> readings) =>
        Take(lks_picture_text(JsonSerializer.Serialize(new { width, height, readings }, JsonSerializerOptions.Web)));

    /// <summary>Tries a service with `key`, or else the key kept, and keeps both when it works; gives the service as it
    /// works, or what to tell the user.</summary>
    public static async Task<(JsonObject? Service, string? Problem)> SaveServiceAsync(
        JsonObject service, string? key, string[] models)
    {
        var request = new JsonObject
        {
            ["save"] = new JsonObject
            {
                ["_0"] = service.DeepClone(),
                ["key"] = key,
                ["preferring"] = new JsonArray([.. models.Select(name => JsonValue.Create(name))]),
            },
        }.ToJsonString();
        var reply = JsonNode.Parse(await Task.Run(() => Take(lks_ai_service(request))))!.AsObject();
        return reply["saved"]?["_0"] is JsonObject saved
            ? ((JsonObject)saved.DeepClone(), null) : (null, Problem(reply["failed"]?["_0"]));
    }

    public static Task RemoveServiceAsync(string id)
    {
        var request = new JsonObject { ["remove"] = new JsonObject { ["id"] = id } }.ToJsonString();
        return Task.Run(() => Take(lks_ai_service(request)));
    }

    public static async Task<Answer> WriteAsync(
        string settings, string action, string text, string? note = null)
    {
        var job = new JsonObject
        {
            ["action"] = action, ["text"] = text, ["note"] = note,
            ["answers"] = action == "correct" && Settings.Of(settings).Service is null ? await Dictionaries.AnswersAsync(text) : null,
        }.ToJsonString();
        var reply = JsonNode.Parse(await Task.Run(() => Take(lks_write(settings, job))))!.AsObject();
        T? part<T>(string name) => reply[name].Deserialize<T>(JsonSerializerOptions.Web);
        return new Answer(
            part<string>("text"), part<int?>("changes"), part<Reading>("reading"),
            reply.ContainsKey("problem") ? Problem(reply["problem"]) : null)
        {
            Next = part<string[]>("next") ?? [], Words = part<string[]>("words") ?? [],
            View = part<Line[]>("view") ?? [],
            LacksService = reply["problem"]?["noService"] is not null,
        };
    }

    public static Task<Offer> OfferAsync(string settings, string text, bool isSelected, bool hasCopied) => Task.Run(
        () => JsonSerializer.Deserialize<Offer>(
            Take(lks_offer(settings, text, isSelected ? 1 : 0, hasCopied ? 1 : 0)), JsonSerializerOptions.Web)!);

    /// <summary>One correction of a text being written.</summary>
    /// <param name="Location">In UTF-16 units.</param>
    public sealed record Mistake(int Location, string Before, string After, bool IsSpelling);

    /// <summary>The words of `text` the dictionaries of Windows are to be asked about.</summary>
    public static Task<string[]> UnknownWordsAsync(string text) =>
        Task.Run(() => JsonSerializer.Deserialize<string[]>(Take(lks_unknown_words(text))) ?? []);

    /// <summary>What is wrong in the paragraph the user is writing; null when it was not looked at.</summary>
    /// <param name="answers">Of `Dictionaries`.</param>
    /// <param name="usesService">Sends it to the AI service, where the user lets that read by itself.</param>
    internal static Task<Mistake[]?> MistakesAsync(
        string settings, WritingField field, JsonObject answers, IEnumerable<Mistake> refused, bool usesService)
    {
        var check = new JsonObject
        {
            ["text"] = field.Text, ["before"] = field.Before, ["after"] = field.After, ["caret"] = field.Caret,
            ["app"] = field.App, ["appName"] = field.AppName, ["answers"] = answers.DeepClone(),
            ["refused"] = JsonSerializer.SerializeToNode(refused, JsonSerializerOptions.Web), ["usesService"] = usesService,
        }.ToJsonString();
        return Task.Run(() => JsonSerializer.Deserialize<Mistake[]?>(Take(lks_mistakes(settings, check)), JsonSerializerOptions.Web));
    }

    /// <summary>A `RefineProblem` in words.</summary>
    private static string Problem(JsonNode? problem)
    {
        var (kind, value) = problem is JsonObject one && one.Count > 0
            ? (one.First().Key, one.First().Value) : ("", null);
        var service = value?["_0"]?.GetValue<string>() ?? "";
        return kind switch
        {
            "noService" => Text.Of("Add an AI service in Lynk Settings"),
            "wrongKey" => Text.Of("The key for %@ doesn’t work", service),
            "noCredit" => Text.Of("%@ is out of credit", service),
            "offline" => Text.Of("No connection"),
            _ => Text.Of("That didn’t work"),
        };
    }
}
