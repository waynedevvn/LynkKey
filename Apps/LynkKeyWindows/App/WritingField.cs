using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Text;

namespace LynkKey;

/// <summary>The paragraph the user is writing in another app, read once they pause, through UI Automation.
/// All of it runs off the thread of the windows, as an app may take long to answer.</summary>
internal sealed partial class WritingField
{
    /// <summary>In UTF-16 units; more is not worth a look at every pause (`RefineSelection`).</summary>
    private const int Longest = 4_000, Around = 600;
    private static readonly TimeSpan Patience = TimeSpan.FromMilliseconds(700);

    private readonly AutomationElement _field;
    private readonly TextPattern _pattern;
    private readonly TextPatternRange _range;

    /// <summary>The window in front.</summary>
    public required IntPtr Window { get; init; }
    /// <summary>The file name of the program in small letters, as "chrome.exe": what the settings call an app.</summary>
    public required string App { get; init; }
    /// <summary>For the user, as "Google Chrome".</summary>
    public required string AppName { get; init; }
    /// <summary>Of the paragraph, without the end of its line.</summary>
    public required string Text { get; init; }
    /// <summary>Where the caret is in `Text`, in UTF-16 units.</summary>
    public required int Caret { get; init; }
    public required string Before { get; init; }
    public required string After { get; init; }
    /// <summary>The line of the caret at the caret, in pixels of the screen; empty when the app does not
    /// tell.</summary>
    public required Rect CaretPlace { get; init; }
    /// <summary>The whole field, in pixels of the screen.</summary>
    public required Rect Frame { get; init; }

    private WritingField(AutomationElement field, TextPattern pattern, TextPatternRange range) =>
        (_field, _pattern, _range) = (field, pattern, range);

    /// <summary>Null when no field has the keyboard, it is a password, text is selected, or the app does not
    /// tell its text.</summary>
    public static Task<WritingField?> ReadAsync() => Ask(Read, null);

    /// <summary>`work`, or `other` when the app does not answer in time or answers wrongly.</summary>
    private static async Task<T> Ask<T>(Func<T> work, T other)
    {
        var asking = Task.Run(() =>
        {
            // The app went away, or whatever else it does wrong comes out as some error here.
            try { return work(); }
            catch (Exception) { return other; }
        });
        return await Task.WhenAny(asking, Task.Delay(Patience)) == asking ? await asking : other;
    }

    private static WritingField? Read()
    {
        var window = Selection.ForegroundApp();
        if (window == IntPtr.Zero || Selection.IsOwn(window)) return null;
        var field = AutomationElement.FocusedElement;
        if (field is null || field.Current.ProcessId == Environment.ProcessId || field.Current.IsPassword) return null;
        if (!field.TryGetCurrentPattern(TextPattern.Pattern, out var found)) return null;
        var pattern = (TextPattern)found;
        if (CaretOf(pattern) is not { } caret || SelectedText.IsWrittenIn(field, caret) != true) return null;
        // Such a field does not tell the word still being typed, and what is typed for the user would mix with it.
        if (GetPropW(new IntPtr(field.Current.NativeWindowHandle), OpenWord) != IntPtr.Zero) return null;
        var range = Paragraph(caret);
        var text = range.GetText(Longest + 1);
        if (text.Length > Longest) return null;
        using var process = ProcessOf(window);
        var (app, name) = NamesOf(process);
        return new WritingField(field, pattern, range)
        {
            Window = window, App = app, AppName = name, Text = text,
            Caret = Math.Min(LengthTo(caret, range), text.Length),
            Before = Beside(range, isBefore: true), After = Beside(range, isBefore: false),
            CaretPlace = PlaceOf(caret), Frame = field.Current.BoundingRectangle,
        };
    }

    /// <summary>Set by the text service (`TextService::markWord`) on a field of the old kind while a word is open
    /// there.</summary>
    private const string OpenWord = "LynkKey.OpenWord";

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr GetPropW(IntPtr window, string name);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string kind, string? title);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);

    /// <summary>`App` of the window in front, without a look at its text; null when there is none.</summary>
    public static string? AppInFront()
    {
        try
        {
            using var process = ProcessOf(Selection.ForegroundApp());
            return NameOf(process);
        }
        // It has just ended.
        catch (Exception error) when (error is ArgumentException or InvalidOperationException) { return null; }
    }

    /// <summary>The program of the window, not of the field: the pages of many apps are in one of their own
    /// (msedgewebview2.exe). Windows holds the window of some apps from the Store in its frame.</summary>
    private static Process ProcessOf(IntPtr window)
    {
        _ = GetWindowThreadProcessId(window, out var owner);
        var process = Process.GetProcessById((int)owner);
        if (NameOf(process) != "applicationframehost.exe") return process;
        var inside = FindWindowExW(window, IntPtr.Zero, "Windows.UI.Core.CoreWindow", null);
        if (inside == IntPtr.Zero) return process;
        process.Dispose();
        _ = GetWindowThreadProcessId(inside, out owner);
        return Process.GetProcessById((int)owner);
    }

    private static string NameOf(Process process) => process.ProcessName.ToLowerInvariant() + ".exe";

    private static (string App, string Name) NamesOf(Process process)
    {
        var app = NameOf(process);
        try
        {
            var about = process.MainModule?.FileVersionInfo;
            return (app, about?.FileDescription is { Length: > 0 } name ? name : process.ProcessName);
        }
        // A program that runs as administrator does not show its file.
        catch (Exception) { return (app, process.ProcessName); }
    }

    /// <summary>Null when text is selected.</summary>
    private static TextPatternRange? CaretOf(TextPattern pattern)
    {
        var ranges = pattern.GetSelection();
        return ranges.Length == 1 && ranges[0].GetText(1).Length == 0 ? ranges[0] : null;
    }

    /// <summary>The one `caret` is in, without the end of its line; empty on a blank line.</summary>
    internal static TextPatternRange Paragraph(TextPatternRange caret)
    {
        var range = Line(caret);
        if (range.GetText(1).Length > 0) return range;
        // At the end of the text some apps give nothing, though the caret is behind a word.
        var letter = caret.Clone();
        letter.MoveEndpointByRange(TextPatternRangeEndpoint.End, caret, TextPatternRangeEndpoint.Start);
        if (letter.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -1) == 0
            || letter.GetText(2) is "" or [.., '\n' or '\r']) return range;
        letter.MoveEndpointByRange(TextPatternRangeEndpoint.End, letter, TextPatternRangeEndpoint.Start);
        var before = Line(letter);
        if (before.CompareEndpoints(TextPatternRangeEndpoint.End, caret, TextPatternRangeEndpoint.Start) < 0)
            before.MoveEndpointByRange(TextPatternRangeEndpoint.End, caret, TextPatternRangeEndpoint.Start);
        return before;
    }

    private static TextPatternRange Line(TextPatternRange caret)
    {
        var range = caret.Clone();
        range.ExpandToEnclosingUnit(TextUnit.Paragraph);
        // The end of the line belongs to no word.
        for (var count = 0; count < 2 && range.GetText(Longest + 1) is [.., '\n' or '\r']; count++)
            range.MoveEndpointByUnit(TextPatternRangeEndpoint.End, TextUnit.Character, -1);
        // On an empty last line some apps give the line before it.
        return range.CompareEndpoints(TextPatternRangeEndpoint.End, caret, TextPatternRangeEndpoint.Start) < 0
            ? caret.Clone() : range;
    }

    /// <summary>From the start of `range` to `caret`.</summary>
    private static int LengthTo(TextPatternRange caret, TextPatternRange range)
    {
        var part = range.Clone();
        part.MoveEndpointByRange(TextPatternRangeEndpoint.End, caret, TextPatternRangeEndpoint.Start);
        return part.GetText(Longest + 1).Length;
    }

    private static string Beside(TextPatternRange range, bool isBefore)
    {
        var part = range.Clone();
        if (isBefore)
        {
            part.MoveEndpointByRange(TextPatternRangeEndpoint.End, range, TextPatternRangeEndpoint.Start);
            part.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -Around);
        }
        else
        {
            part.MoveEndpointByRange(TextPatternRangeEndpoint.Start, range, TextPatternRangeEndpoint.End);
            part.MoveEndpointByUnit(TextPatternRangeEndpoint.End, TextUnit.Character, Around);
        }
        return part.GetText(Around);
    }

    /// <summary>An app may tell no place for a caret, but one for the letter beside it.</summary>
    private static Rect PlaceOf(TextPatternRange caret)
    {
        if (Lines(caret) is [.., var own]) return own;
        var letter = caret.Clone();
        if (letter.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -1) != 0
            && Lines(letter) is [.., var before]) return new Rect(before.Right, before.Top, 1, before.Height);
        letter = caret.Clone();
        return letter.MoveEndpointByUnit(TextPatternRangeEndpoint.End, TextUnit.Character, 1) != 0
            && Lines(letter) is [var after, ..] ? new Rect(after.Left, after.Top, 1, after.Height) : Rect.Empty;
    }

    private static Rect[] Lines(TextPatternRange range) =>
        [.. range.GetBoundingRectangles().Where(line => line is { Width: > 0, Height: > 0 })];

    /// <summary>`length` units at `start` of `Text`; null when the app counts its text in a way that does
    /// not lead there.</summary>
    private TextPatternRange? Part(int start, int length)
    {
        var part = _range.Clone();
        if (!Lead(part, TextPatternRangeEndpoint.Start, start)) return null;
        if (!Lead(part, TextPatternRangeEndpoint.End, start + length)) return null;
        return part.GetText(length + 1) == Text.Substring(start, length) ? part : null;
    }

    /// <summary>Moves an end of `part` to `place`. Apps count some characters of two units as one.</summary>
    private bool Lead(TextPatternRange part, TextPatternRangeEndpoint end, int place)
    {
        var way = _range.Clone();
        way.MoveEndpointByRange(TextPatternRangeEndpoint.End, _range, TextPatternRangeEndpoint.Start);
        for (var attempt = 0; attempt < 5; attempt++)
        {
            var left = place - way.GetText(Longest + 1).Length;
            if (left == 0)
            {
                part.MoveEndpointByRange(end, way, TextPatternRangeEndpoint.End);
                return true;
            }
            if (way.MoveEndpointByUnit(TextPatternRangeEndpoint.End, TextUnit.Character, left) == 0) return false;
        }
        return false;
    }

    /// <summary>Where the parts of `Text` are now, line by line, in pixels of the screen; empty for one
    /// that is scrolled away or that the app does not tell.</summary>
    public Task<Rect[][]> PlacesAsync((int Start, int Length)[] parts) => Ask(
        () => parts.Select(part => Part(part.Start, part.Length) is { } range ? Lines(range) : []).ToArray(),
        parts.Select(_ => Array.Empty<Rect>()).ToArray());

    /// <summary>The user still writes there, and the text and the caret are as they were read.</summary>
    public Task<bool> StandsAsync() => Ask(() => Stands(Caret), false);

    private bool Stands(int caret) =>
        Selection.ForegroundApp() == Window && Automation.Compare(AutomationElement.FocusedElement, _field)
            && CaretOf(_pattern) is { } now && Paragraph(now) is var range && range.GetText(Longest + 1) == Text
            && LengthTo(now, range) == caret;

    /// <summary>Types `text` at the caret, if nothing changed there since it was read.</summary>
    public async Task<bool> InsertAsync(string text) => await StandsAsync() && await Selection.TypeAsync(Window, text);

    /// <summary>Puts `text` in place of a part of `Text`, if that is unchanged, and the caret back where it
    /// was in the words.</summary>
    public async Task<bool> ReplaceAsync(int start, int length, string text)
    {
        var hasTried = false;
        var isSelected = await Ask(() =>
        {
            if (Selection.ForegroundApp() != Window || !Automation.Compare(AutomationElement.FocusedElement, _field)) return false;
            if (_range.GetText(Longest + 1) != Text || Part(start, length) is not { } part) return false;
            hasTried = true;
            part.Select();
            // What the app does with the wish counts, and browsers take a moment: the next keys go over
            // what is selected.
            for (var attempt = 0; attempt < 10; attempt++)
            {
                if (_pattern.GetSelection() is [var now] && now.GetText(length + 1) == Text.Substring(start, length)) return true;
                Thread.Sleep(30);
            }
            return false;
        }, false);
        if (!isSelected || !await (text.Length > 0 ? Selection.TypeAsync(Window, text) : Selection.EraseAsync(Window)))
        {
            // The next key would otherwise go over the word.
            if (hasTried) await Ask(() => { Part(Caret, 0)?.Select(); return true; }, false);
            return false;
        }
        // At the end of the new text it is already.
        if (Caret <= start || Caret > start + length) await PutCaretBackAsync(start, length, text);
        return true;
    }

    private async Task PutCaretBackAsync(int start, int length, string text)
    {
        var place = Caret <= start ? Caret : Caret - length + text.Length;
        var expected = Text.Remove(start, length).Insert(start, text);
        // The app takes the typed text in its own time.
        for (var attempt = 0; attempt < 10; attempt++)
        {
            await Task.Delay(40);
            var isBack = await Ask(() =>
            {
                if (CaretOf(_pattern) is not { } now || Paragraph(now) is not { } range) return false;
                if (range.GetText(Longest + 1) != expected) return false;
                var changed = new WritingField(_field, _pattern, range)
                {
                    Window = Window, App = App, AppName = AppName, Text = expected, Caret = place, Before = "",
                    After = "", CaretPlace = Rect.Empty, Frame = Rect.Empty,
                };
                changed.Part(place, 0)?.Select();
                return true;
            }, false);
            if (isBack) return;
        }
    }
}
