using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text.Json.Nodes;

namespace LynkKey;

/// <summary>The spelling dictionaries of Windows (spellcheck.h). They run in a process of their own, on this
/// PC. Vietnamese is also in the word list Lynk Key ships, as not every PC has a dictionary for it; what is a mistake is
/// decided by the core (`WordListDictionary`).</summary>
internal static class Dictionaries
{
    /// <summary>By the names the core has for the languages, with the tags to look for.</summary>
    private static readonly (string Name, string[] Tags)[] Languages = [("vi", ["vi-VN", "vi"]), ("en", ["en-US", "en-GB"])];
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(1.5);
    /// <summary>For one word.</summary>
    private const int MostGuesses = 3;

    [ComImport, Guid("8E018A9D-2415-4677-BF08-794EA61F94BB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IFactory
    {
        void SupportedLanguages(out IEnumString languages);
        [PreserveSig]
        int IsSupported([MarshalAs(UnmanagedType.LPWStr)] string tag, out int isSupported);
        [PreserveSig]
        int CreateSpellChecker([MarshalAs(UnmanagedType.LPWStr)] string tag, out IChecker checker);
    }

    [ComImport, Guid("B6FD0B71-E2BC-4653-8D05-F197E412770B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IChecker
    {
        void LanguageTag(out IntPtr tag);
        [PreserveSig]
        int Check([MarshalAs(UnmanagedType.LPWStr)] string text, out IErrors errors);
        [PreserveSig]
        int Suggest([MarshalAs(UnmanagedType.LPWStr)] string word, out IEnumString guesses);
    }

    [ComImport, Guid("803E3BD4-2828-4410-8290-418D1D73C762"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IErrors
    {
        /// <summary>1 after the last one.</summary>
        [PreserveSig]
        int Next(out IError? error);
    }

    [ComImport, Guid("B7C82D61-FBE8-4B47-9B27-6C0D2E0DE0A3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IError
    {
        void StartIndex(out uint start);
    }

    /// <summary>What Windows says of the words of `text` that Lynk Key does not know: for each language it has a
    /// dictionary for, those that are not in it, with what may be meant.</summary>
    public static async Task<JsonObject> AnswersAsync(string text)
    {
        var asking = Task.Run(async () => Answers(await Core.UnknownWordsAsync(text)));
        // Late or broken, it is as if Windows had no dictionary.
        return await Task.WhenAny(asking, Task.Delay(Patience)) == asking ? await asking : [];
    }

    private static JsonObject Answers(string[] words)
    {
        var answers = new JsonObject();
        if (words.Length == 0) return answers;
        try
        {
            var type = Type.GetTypeFromCLSID(new Guid("7AB36653-1796-484B-BDFA-E74F1DB7C1DC"));
            if (type is null || Activator.CreateInstance(type) is not IFactory factory) return answers;
            foreach (var (name, tags) in Languages)
                if (Checker(factory, tags) is { } checker && Lacking(checker, words) is { } lacking) answers[name] = lacking;
        }
        // Whatever else that process does wrong comes out as some error here.
        catch (Exception) { }
        return answers;
    }

    private static IChecker? Checker(IFactory factory, string[] tags)
    {
        foreach (var tag in tags)
            if (factory.IsSupported(tag, out var isSupported) == 0 && isSupported != 0
                && factory.CreateSpellChecker(tag, out var checker) == 0) return checker;
        return null;
    }

    /// <summary>Null when the dictionary does not answer.</summary>
    private static JsonObject? Lacking(IChecker checker, string[] words)
    {
        // All in one call, as each goes to another process.
        if (checker.Check(string.Join("\n", words), out var errors) != 0) return null;
        var lacking = new JsonObject();
        while (errors.Next(out var error) == 0 && error is not null)
        {
            error.StartIndex(out var start);
            var place = 0;
            foreach (var word in words)
            {
                if (start < place + word.Length)
                {
                    lacking[word] ??= Guesses(checker, word);
                    break;
                }
                place += word.Length + 1;
            }
        }
        return lacking;
    }

    private static JsonArray Guesses(IChecker checker, string word)
    {
        var guesses = new JsonArray();
        if (checker.Suggest(word, out var all) != 0) return guesses;
        var one = new string[1];
        while (guesses.Count < MostGuesses && all.Next(1, one, IntPtr.Zero) == 0) guesses.Add(one[0]);
        return guesses;
    }
}
