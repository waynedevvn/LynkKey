using System.Windows;
using System.Windows.Media;

namespace LynkKey;

/// <summary>The typeface of Lynk Key's own windows: the one it brings, or any on this PC that has the
/// Vietnamese letters (D25).</summary>
internal static class Typefaces
{
    /// <summary>The one Lynk Key brings.</summary>
    public const string Own = "Inter";
    /// <summary>Taken before `Own` when the user has installed them and chosen nothing.</summary>
    private static readonly string[] OfTheMac = ["SF Pro Text", "SF Pro Display"];

    /// <summary>The name of the one to use where the settings say `chosen`.</summary>
    public static string Current(string chosen)
    {
        if (chosen == Own) return Own;
        var installed = Fonts.SystemFontFamilies.Select(one => one.Source).ToHashSet();
        // A typeface can be removed from the PC after it was chosen.
        return OfTheMac.Prepend(chosen).FirstOrDefault(installed.Contains) ?? Own;
    }

    /// <summary>Every open window changes at once.</summary>
    public static void Use(string name) => Application.Current.Resources["Font"] = Family(name);

    /// <summary>`name`, with the letters it lacks from `Own`.</summary>
    internal static FontFamily Family(string name)
    {
        var first = name == Own ? "" : name.Replace(",", ",,") + ", ";
        return new FontFamily(new Uri("pack://application:,,,/"), $"{first}./Fonts/#{Own}, Segoe UI");
    }

    /// <summary>The names to choose from, in order. Opens every font file, so not on the thread of the
    /// windows.</summary>
    public static string[] All() =>
        [.. Fonts.SystemFontFamilies.Where(WritesVietnamese).Select(one => one.Source).Append(Own)
            .Distinct().OrderBy(name => name, StringComparer.CurrentCultureIgnoreCase)];

    private static bool WritesVietnamese(FontFamily family)
    {
        try
        {
            return new Typeface(family, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal)
                .TryGetGlyphTypeface(out var face)
                && "ađơữặỗ".All(letter => face.CharacterToGlyphMap.ContainsKey(letter));
        }
        // A broken font file.
        catch (Exception) { return false; }
    }
}
