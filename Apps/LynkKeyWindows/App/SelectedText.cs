using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Text;
using System.Windows.Input;

namespace LynkKey;

/// <summary>What Windows tells about the selected text of the app in front, without touching the
/// clipboard. Not every app answers.</summary>
/// <param name="Place">The lines of it, in pixels of the screen; empty when not told.</param>
/// <param name="IsWritten">The user can change it; null when not told.</param>
internal sealed record SelectedText(Rect Place, bool? IsWritten)
{
    /// <summary>A longer paragraph is left alone, as on the Mac (`RefineSelection`).</summary>
    private const int Longest = 4_000;

    /// <summary>With nothing selected, the paragraph the caret is in, empty on a blank line; null for
    /// selected text.</summary>
    public string? Paragraph { get; private init; }
    private TextPatternRange? _range;

    /// <summary>Selects the paragraph, to be replaced.</summary>
    public Task SelectAsync() => Task.Run(() =>
    {
        try { _range?.Select(); }
        // Whoever replaces it looks at what is selected.
        catch (Exception) { }
        _range = null;
    });

    /// <summary>An app that hangs must not hold the panel back.</summary>
    private static readonly TimeSpan Patience = TimeSpan.FromMilliseconds(700);

    /// <summary>Null when nothing is selected, or the app does not tell.</summary>
    /// <param name="orParagraph">With nothing selected in a field, finds the paragraph of the caret.</param>
    public static async Task<SelectedText?> FindAsync(bool orParagraph = false)
    {
        var finding = Task.Run(() => Find(orParagraph));
        return await Task.WhenAny(finding, Task.Delay(Patience)) == finding ? await finding : null;
    }

    private static SelectedText? Find(bool orParagraph)
    {
        try
        {
            var field = AutomationElement.FocusedElement;
            if (field is null || field.Current.ProcessId == Environment.ProcessId || field.Current.IsPassword) return null;
            if (!field.TryGetCurrentPattern(TextPattern.Pattern, out var pattern)) return null;
            var ranges = ((TextPattern)pattern).GetSelection();
            if (ranges.Length == 0) return null;
            if (string.IsNullOrWhiteSpace(ranges[0].GetText(200)))
                return orParagraph && IsWrittenIn(field, ranges[0]) == true ? ParagraphAt(ranges[0]) : null;
            return new SelectedText(PlaceOf(ranges[0]), IsWrittenIn(field, ranges[0]));
        }
        // The app went away, or answered wrongly: whatever it does wrong comes out as some error here.
        catch (Exception)
        {
            return null;
        }
    }

    private static SelectedText ParagraphAt(TextPatternRange caret)
    {
        var range = caret.Clone();
        range.ExpandToEnclosingUnit(TextUnit.Paragraph);
        var text = range.GetText(Longest);
        // The end of the line stays where it is.
        for (; text.EndsWith('\n') || text.EndsWith('\r'); text = range.GetText(Longest))
            if (range.MoveEndpointByUnit(TextPatternRangeEndpoint.End, TextUnit.Character, -1) == 0) break;
        var isBlank = string.IsNullOrWhiteSpace(text) || text.Length >= Longest;
        var place = PlaceOf(isBlank ? caret : range);
        return new SelectedText(place, true) { Paragraph = isBlank ? "" : text, _range = isBlank ? null : range };
    }

    private static Rect PlaceOf(TextPatternRange range)
    {
        var place = Rect.Empty;
        try
        {
            foreach (var line in range.GetBoundingRectangles())
                if (line is { Width: > 0, Height: > 0 }) place.Union(line);
        }
        // Some apps tell the text and not where it is.
        catch (Exception) { return Rect.Empty; }
        return place;
    }

    internal static bool? IsWrittenIn(AutomationElement field, TextPatternRange range)
    {
        if (range.GetAttributeValue(TextPattern.IsReadOnlyAttribute) is bool isRead) return !isRead;
        if (field.TryGetCurrentPattern(ValuePattern.Pattern, out var value))
            return !((ValuePattern)value).Current.IsReadOnly;
        return field.Current.ControlType == ControlType.Edit ? true : null;
    }
}
