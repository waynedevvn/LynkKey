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
    /// <summary>An app that hangs must not hold the panel back.</summary>
    private static readonly TimeSpan Patience = TimeSpan.FromMilliseconds(700);

    /// <summary>Null when nothing is selected, or the app does not tell.</summary>
    public static async Task<SelectedText?> FindAsync()
    {
        var finding = Task.Run(Find);
        return await Task.WhenAny(finding, Task.Delay(Patience)) == finding ? await finding : null;
    }

    private static SelectedText? Find()
    {
        try
        {
            var field = AutomationElement.FocusedElement;
            if (field is null || field.Current.ProcessId == Environment.ProcessId || field.Current.IsPassword) return null;
            if (!field.TryGetCurrentPattern(TextPattern.Pattern, out var pattern)) return null;
            var ranges = ((TextPattern)pattern).GetSelection();
            if (ranges.Length == 0 || string.IsNullOrWhiteSpace(ranges[0].GetText(200))) return null;
            var place = Rect.Empty;
            foreach (var line in ranges[0].GetBoundingRectangles())
                if (line is { Width: > 0, Height: > 0 }) place.Union(line);
            return new SelectedText(place, IsWrittenIn(field, ranges[0]));
        }
        // The app, or the field, went away meanwhile.
        catch (Exception error) when (error is ElementNotAvailableException or InvalidOperationException
            or System.Runtime.InteropServices.COMException or ArgumentException or TimeoutException)
        {
            return null;
        }
    }

    private static bool? IsWrittenIn(AutomationElement field, TextPatternRange range)
    {
        if (range.GetAttributeValue(TextPattern.IsReadOnlyAttribute) is bool isRead) return !isRead;
        if (field.TryGetCurrentPattern(ValuePattern.Pattern, out var value))
            return !((ValuePattern)value).Current.IsReadOnly;
        return field.Current.ControlType == ControlType.Edit ? true : null;
    }
}
