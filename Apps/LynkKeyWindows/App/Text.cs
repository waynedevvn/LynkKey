using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace LynkKey;

/// <summary>The words of the interface, from the String Catalogs both apps share (D41): the key is the
/// English text.</summary>
public static partial class Text
{
    private static readonly Dictionary<string, Dictionary<string, string>> All = Load();

    /// <summary>"vi" when Windows is in Vietnamese, else "en".</summary>
    public static string Language { get; set; } =
        CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "vi" ? "vi" : "en";

    /// <summary>The texts asked for that a catalog lacks (`SelfCheck`).</summary>
    public static HashSet<string> Missing { get; } = [];

    public static string Of(string key, params object[] values)
    {
        var isKnown = All.TryGetValue(key, out var found) && found.TryGetValue(Language, out _);
        if (!isKnown) Missing.Add($"{key} ({Language})");
        var text = isKnown ? found![Language] : key;
        if (values.Length == 0) return text;
        var next = 0;
        return Place().Replace(text, match =>
        {
            var index = match.Groups[1].Success
                ? int.Parse(match.Groups[1].Value, CultureInfo.InvariantCulture) - 1 : next++;
            return index < values.Length ? values[index].ToString() ?? "" : match.Value;
        });
    }

    private static Regex Place() => PlacePattern;
    private static readonly Regex PlacePattern = new(@"%(?:(\d)\$)?(?:@|lld)");

    private static Dictionary<string, Dictionary<string, string>> Load()
    {
        var all = new Dictionary<string, Dictionary<string, string>>();
        foreach (var name in new[] { "refine", "input-method", "app", "windows" })
        {
            using var stream = typeof(Text).Assembly.GetManifestResourceStream(name + ".xcstrings")!;
            using var catalog = JsonDocument.Parse(stream);
            foreach (var entry in catalog.RootElement.GetProperty("strings").EnumerateObject())
            {
                if (!entry.Value.TryGetProperty("localizations", out var languages)) continue;
                var texts = new Dictionary<string, string>();
                foreach (var language in languages.EnumerateObject())
                    if (language.Value.TryGetProperty("stringUnit", out var unit))
                        texts[language.Name] = unit.GetProperty("value").GetString()!;
                all[entry.Name] = texts;
            }
        }
        return all;
    }
}
