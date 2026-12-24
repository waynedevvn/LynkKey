using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>Underlines wrong words in the app the user writes in, at each pause, and shows the right one when a
/// word is clicked (D46). Spelling is checked on this PC; the AI service corrects too, but only in the apps
/// where the user lets it read by itself, and its answer takes the place of the other. A key takes all of it
/// away.</summary>
internal sealed partial class WordMarks : IDisposable
{
    /// <summary>How much longer a pause must be for the AI service to check, in milliseconds.</summary>
    private const int GrammarWait = 500;
    /// <summary>More are not underlined: each costs calls to the app.</summary>
    private const int Most = 24;
    private static readonly TimeSpan HintLife = TimeSpan.FromSeconds(10);
    private static readonly TimeSpan Glance = TimeSpan.FromMilliseconds(100);
    /// <summary>How often the app is asked whether the words are still there, in glances: a message can be sent, or a
    /// field emptied, in ways no key or click tells.</summary>
    private const int AskEvery = 12;

    private sealed record Mark(Core.Mistake Mistake)
    {
        public Rect[] Places { get; set; } = [];
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct Edges
    {
        public int Left, Top, Right, Bottom;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetWindowRect(IntPtr window, out Edges edges);

    private readonly WritingWatch _writing;
    private readonly DispatcherTimer _glance = new() { Interval = Glance };
    private readonly List<Core.Mistake> _refused = [];
    private WritingField? _field;
    private List<Mark> _marks = [];
    private Underlines? _lines;
    private WordPanel? _panel;
    private MistakeHint? _hint;
    private DateTime _hintEnds;
    /// <summary>What `_lines` shows.</summary>
    private Underlines.Line[] _drawn = [];
    /// <summary>Of the app, now and when the field was read.</summary>
    private Rect _window, _home;
    private int _glances;
    /// <summary>How many times in a row the app told no place; after a few it is left alone.</summary>
    private int _misses;
    private const int MostMisses = 3;
    /// <summary>Tells the latest text and the latest places from older ones still being asked about.</summary>
    private int _turn, _placing;
    /// <summary>The keys are Lynk Key's own.</summary>
    private bool _isFixing;

    /// <summary>Beside the caret or at a word, where the suggestions would also stand.</summary>
    public bool IsTelling => _hint is { IsOpen: true } || _panel is { IsOpen: true };
    /// <summary>Words are underlined, or about to be.</summary>
    public bool IsMarking => _field is not null;
    /// <summary>A suggestion already stands beside the caret.</summary>
    public Func<bool> IsHeld { get; init; } = () => false;

    public WordMarks(SelectionWatch mouse, WritingWatch writing)
    {
        _writing = writing;
        var others = writing.IsWanted;
        writing.IsWanted = () => others() || Settings.Load().PointsOutMistakes;
        writing.Paused += Check;
        writing.Typed += () => { if (!_isFixing) Clear(); };
        // A click in the text leaves its words where they are.
        writing.Left += () => { if (_field is { } field && Selection.ForegroundApp() != field.Window) Clear(); };
        mouse.Pressed += place => { if (!Selection.IsOwnAt(place)) _panel?.Leave(); };
        mouse.Clicked += Click;
        mouse.Scrolled += () =>
        {
            if (_field is null) return;
            Hide();
            (_glances, _misses) = (AskEvery - 3, 0);
        };
        _glance.Tick += (_, _) => Look();
    }

    public void Dispose()
    {
        _glance.Stop();
        Clear();
    }

    /// <summary>Nothing about the text is shown any more.</summary>
    public void Clear()
    {
        _turn++;
        _panel?.Leave();
        _panel = null;
        if (_field is null) return;
        _field = null;
        _marks = [];
        Hide();
        _glance.Stop();
        _writing.Shows(this, false);
    }

    private void Hide()
    {
        _placing++;
        foreach (var mark in _marks) mark.Places = [];
        Draw();
        HideHint();
    }

    private void HideHint()
    {
        _hint?.Leave();
        _hint = null;
    }

    // MARK: - What is wrong

    private async void Check(WritingField field)
    {
        if (_isFixing) return;
        var settings = Settings.Load();
        if (!settings.PointsOutMistakes) return;
        var turn = ++_turn;
        var answers = await Dictionaries.AnswersAsync(field.Text);
        if (turn != _turn) return;
        if (await Core.MistakesAsync(settings.Json, field, answers, _refused, usesService: false) is { } spelling && turn == _turn)
            Take(field, spelling);
        if (settings.Service is null || !settings.AiApps.Contains(field.App)) return;
        await Task.Delay(GrammarWait);
        if (turn != _turn) return;
        if (await Core.MistakesAsync(settings.Json, field, answers, _refused, usesService: true) is { } all && turn == _turn)
            Take(field, all);
    }

    private void Take(WritingField field, Core.Mistake[] mistakes)
    {
        if (mistakes.Length == 0)
        {
            _marks = [];
            Hide();
            _field = null;
            _writing.Shows(this, false);
            return;
        }
        var old = _marks;
        _field = field;
        // Those that stay keep their place, so that nothing flickers while the app is asked.
        _marks = [.. mistakes.TakeLast(Most).Select(one =>
            new Mark(one) { Places = old.Find(mark => mark.Mistake with { IsSpelling = one.IsSpelling } == one)?.Places ?? [] })];
        _window = _home = WindowPlace(field.Window);
        (_glances, _misses) = (0, 0);
        _glance.Start();
        _writing.Shows(this, true);
        Place(mayHint: true);
    }

    // MARK: - Where

    private static Rect WindowPlace(IntPtr window) => GetWindowRect(window, out var edges)
        ? new Rect(edges.Left, edges.Top, Math.Max(0, edges.Right - edges.Left), Math.Max(0, edges.Bottom - edges.Top)) : Rect.Empty;

    private void Look()
    {
        if (_field is not { } field) { _glance.Stop(); return; }
        if (_isFixing) return;
        if (Selection.ForegroundApp() != field.Window) { Clear(); return; }
        if (DateTime.UtcNow > _hintEnds) HideHint();
        var window = WindowPlace(field.Window);
        if (window != _window)
        {
            // Moved or resized: the words are elsewhere, and shown again once it rests.
            _window = window;
            _panel?.Leave();
            Hide();
            (_glances, _misses) = (AskEvery - 2, 0);
            return;
        }
        if (_misses >= MostMisses || ++_glances < AskEvery) return;
        _glances = 0;
        Place(mayHint: false);
    }

    /// <summary>Asks the app where the words are now, and draws under them.</summary>
    /// <param name="mayHint">Shows a word beside the caret when the app tells no place.</param>
    private async void Place(bool mayHint)
    {
        if (_field is not { } field || _marks is not { Count: > 0 } marks) return;
        var placing = ++_placing;
        var places = await field.PlacesAsync([.. marks.Select(one => (one.Mistake.Location, one.Mistake.Before.Length))]);
        if (placing != _placing || marks != _marks) return;
        // Browsers also tell the places of words scrolled out of the field.
        var seen = _window == _home && !field.Frame.IsEmpty ? Rect.Intersect(_window, field.Frame) : _window;
        for (var index = 0; index < marks.Count; index++)
            marks[index].Places = [.. places[index].Where(place => seen.Contains(place.X + place.Width / 2, place.Y + place.Height / 2))];
        // The waves would come to lie over the panel.
        if (_panel is not { IsOpen: true }) Draw();
        if (marks.Any(one => one.Places.Length > 0))
        {
            _misses = 0;
            HideHint();
        }
        else
        {
            _misses++;
            if (mayHint) ShowHint(field, marks);
        }
    }

    private void Draw()
    {
        Underlines.Line[] lines =
            [.. _marks.SelectMany(one => one.Places.Select(place => new Underlines.Line(place, one.Mistake.IsSpelling)))];
        if (lines.SequenceEqual(_drawn)) return;
        var old = _lines;
        _lines = Underlines.Show(lines, isAnimated: old is null);
        _drawn = lines;
        old?.Close();
    }

    private void ShowHint(WritingField field, List<Mark> marks)
    {
        HideHint();
        if (field.CaretPlace.IsEmpty || IsHeld()) return;
        var hint = new MistakeHint(marks[0].Mistake, marks.Count - 1, () =>
        {
            HideHint();
            Open(marks[0], field.CaretPlace);
        });
        _hint = hint;
        _hintEnds = DateTime.UtcNow + HintLife;
        hint.Open(field.CaretPlace, Standing.Bar);
    }

    // MARK: - Clicks

    private void Click(System.Drawing.Point pointer)
    {
        if (_field is null || _isFixing || Selection.IsOwnAt(pointer)) return;
        var place = new Point(pointer.X, pointer.Y);
        foreach (var mark in _marks)
        {
            foreach (var line in mark.Places)
            {
                var near = line;
                var scale = FloatingPanel.ScaleAt(line);
                near.Inflate(2 * scale, 3 * scale);
                if (!near.Contains(place)) continue;
                Open(mark, line);
                return;
            }
        }
    }

    private void Open(Mark mark, Rect place)
    {
        _panel?.Leave();
        if (_field is not { } field) return;
        _panel = new WordPanel(mark.Mistake, _marks.Count - 1, act => Do(act, mark.Mistake, field));
        _panel.Open(place, Standing.Bubble);
    }

    private async void Do(WordPanel.Act act, Core.Mistake mistake, WritingField field)
    {
        switch (act)
        {
            case WordPanel.Act.Fix: await FixAsync(field, [mistake]); break;
            case WordPanel.Act.FixAll: await FixAsync(field, [.. _marks.Select(one => one.Mistake)]); break;
            default:
                if (act == WordPanel.Act.Learn)
                {
                    var settings = Settings.Load();
                    settings.Learn(mistake.Before);
                    settings.Save();
                }
                _refused.Add(mistake);
                // Not changed in place: the app may be telling the places of the old ones.
                _marks = [.. _marks.Where(one => one.Mistake.Before != mistake.Before || one.Mistake.After != mistake.After)];
                if (_marks.Count == 0) Clear();
                else Draw();
                break;
        }
    }

    /// <summary>The last one first, so that no place moves before its turn. The keys this takes begin a pause
    /// of their own, after which the text is looked at again.</summary>
    private async Task FixAsync(WritingField field, Core.Mistake[] mistakes)
    {
        Clear();
        _isFixing = true;
        var text = field.Text;
        foreach (var one in mistakes.OrderByDescending(one => one.Location))
        {
            if (text != field.Text)
            {
                if (await ReadAgainAsync(text) is not { } now) break;
                field = now;
            }
            if (!await field.ReplaceAsync(one.Location, one.Before.Length, one.After)) break;
            text = text.Remove(one.Location, one.Before.Length).Insert(one.Location, one.After);
        }
        _isFixing = false;
    }

    /// <summary>The field once the app shows `text`; null when it shows another.</summary>
    private static async Task<WritingField?> ReadAgainAsync(string text)
    {
        for (var attempt = 0; attempt < 10; attempt++)
        {
            if (await WritingField.ReadAsync() is { } field && field.Text == text) return field;
            await Task.Delay(50);
        }
        return null;
    }
}
