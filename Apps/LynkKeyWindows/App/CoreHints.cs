using System.Runtime.InteropServices;
using System.Text.Json;

namespace LynkKey;

/// <summary>What the shared core knows of hints while writing (`Hints` in LynkKeyService).</summary>
public static partial class Core
{
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int lks_hints_wanted([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string app);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_hint_plan([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string field);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_hint([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string field, int versions);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern void lks_hint_end([MarshalAs(UnmanagedType.LPUTF8Str)] string how, int turn, [MarshalAs(UnmanagedType.LPUTF8Str)] string text);
    [DllImport(Library, CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr lks_let_read([MarshalAs(UnmanagedType.LPUTF8Str)] string json, [MarshalAs(UnmanagedType.LPUTF8Str)] string app, int isAllowed);

    /// <summary>In units of the screen, from its top left.</summary>
    public sealed record HintFrame(double X, double Y, double Width, double Height);

    public sealed record HintPiece(HintFrame Frame, string Text);

    /// <param name="Turn">Older turns than the newest one count no more.</param>
    public sealed record HintField(
        string App, string Name, string Text, int Caret, string Before, string After, int Turn)
    {
        /// <summary>What the window shows, and where the field is; for a conversation.</summary>
        public HintPiece[]? Pieces { get; init; }
        public HintFrame? Frame { get; init; }
    }

    /// <param name="Kind">"next", "versions", "question", or null for nothing.</param>
    /// <param name="Service">Who is asked.</param>
    public sealed record HintPlan(string? Kind, string? Service);

    /// <summary>Whether a text in `app` is to be looked at at all.</summary>
    public static bool WantsHints(string settings, string app) => lks_hints_wanted(settings, app) != 0;

    public static Task<HintPlan> PlanHintAsync(string settings, HintField field) => Task.Run(() =>
        JsonSerializer.Deserialize<HintPlan>(Take(lks_hint_plan(settings, Of(field))), JsonSerializerOptions.Web)!);

    /// <summary>The next words, alone, or the versions; empty when there is nothing good.</summary>
    public static Task<string[]> HintAsync(string settings, HintField field, bool isVersions) => Task.Run(() =>
        JsonSerializer.Deserialize<string[]>(
            Take(lks_hint(settings, Of(field), isVersions ? 1 : 0)), JsonSerializerOptions.Web)!);

    /// <param name="how">"typed", "refused" or "taken".</param>
    /// <param name="turn">The first that counts from now on.</param>
    /// <param name="text">The message refused, or the version taken.</param>
    public static void EndHint(string how, int turn, string text = "") => lks_hint_end(how, turn, text);

    /// <summary>The settings with the answer to whether the service may read in `app` by itself.</summary>
    public static string LetRead(string settings, string app, bool isAllowed) =>
        Take(lks_let_read(settings, app, isAllowed ? 1 : 0));

    private static string Of(HintField field) => JsonSerializer.Serialize(field, JsonSerializerOptions.Web);
}
