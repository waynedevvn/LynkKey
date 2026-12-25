using System.Windows;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>Suggests the next words (D46), or ways to say a chat message (D48), when the user pauses. Tab takes
/// the lit one, ↑ and ↓ light another, a click takes any, Esc ends them for this message, and the next key ends all
/// of it at once.</summary>
internal sealed class WritingHints : IDisposable
{
    /// <summary>How long a panel stays when nothing happens: three sentences take longer to read.</summary>
    private static readonly TimeSpan WordsLife = TimeSpan.FromSeconds(10), VersionsLife = TimeSpan.FromSeconds(20);
    /// <summary>In milliseconds: a press of Tab may be told after the watch saw that a key was pressed.</summary>
    private const long LateKey = 250;

    /// <summary>Texts on the screen; none while the panel asks about the app.</summary>
    /// <param name="IsWhole">They take the place of the whole message.</param>
    /// <param name="Chosen">The one that is lit.</param>
    private sealed record Shown(WritingField Field, string[] Texts, bool IsWhole, int Chosen = 0);

    private readonly WritingWatch _writing;
    private readonly DispatcherTimer _check = new() { Interval = TimeSpan.FromMilliseconds(800) };
    /// <summary>Apps the question was shown in and got no answer: not again until the next start.</summary>
    private readonly HashSet<string> _askedApps = [];
    private SuggestionKeys? _keys;
    private FloatingPanel? _panel;
    private Shown? _shown, _left;
    private long _leftAt;
    private DateTime _ends;
    /// <summary>Tells the latest pause from older ones still waiting for an answer.</summary>
    private int _turn;
    private CancellationTokenSource? _asking;

    /// <summary>Something else of Lynk Key's is open for a text.</summary>
    public Func<bool> IsBusy { get; init; } = () => false;
    public bool IsOpen => _panel is { IsOpen: true };
    /// <summary>The user turned the suggestions in chats off where they appear.</summary>
    public event Action? ChatsTurnedOff;

    public WritingHints(WritingWatch writing)
    {
        _writing = writing;
        var isWantedElse = writing.IsWanted;
        writing.IsWanted = () => isWantedElse() || (!IsBusy() && WritingField.AppInFront() is { } app && IsWantedIn(app));
        writing.Paused += Look;
        writing.Typed += () => Stop("typed", atOnce: true);
        // The press may be on the panel itself.
        writing.Left += () => { if (_panel is not { IsMouseOver: true }) Stop("typed", atOnce: true); };
        _check.Tick += (_, _) => Check();
    }

    /// <summary>Nothing is suggested any more, until the user goes on writing.</summary>
    public void Clear() => Stop("typed", atOnce: true);

    public void Dispose()
    {
        _check.Stop();
        _keys?.Dispose();
    }

    private static bool IsWantedIn(string app) => Core.WantsHints(Settings.Load().Json, app);

    // MARK: - After a pause

    private async void Look(WritingField field)
    {
        Stop("typed");
        if (IsBusy() || !IsWantedIn(field.App)) return;
        var (turn, settings) = (_turn, Settings.Load().Json);
        var asking = _asking = new CancellationTokenSource();
        var asked = new Core.HintField(field.App, field.AppName, field.Text, field.Caret, field.Before, field.After, turn);
        var plan = await Core.PlanHintAsync(settings, asked);
        if (turn != _turn || plan.Kind is null) return;
        if (plan.Kind == "question")
        {
            AskAbout(field, plan.Service ?? "");
            return;
        }
        var isVersions = plan.Kind == "versions";
        if (isVersions)
        {
            var (pieces, frame) = await ChatWindow.ReadAsync(field.Window, field.Frame, asking.Token);
            if (turn != _turn) return;
            asked = asked with { Pieces = pieces, Frame = frame };
        }
        var texts = await Core.HintAsync(settings, asked, isVersions);
        // The message may have been sent in a way no key or click tells.
        if (turn != _turn || texts.Length == 0 || !await field.StandsAsync() || turn != _turn || IsBusy()) return;
        Show(new Shown(field, texts, isVersions));
    }

    private void Show(Shown shown)
    {
        _shown = shown;
        _keys ??= Keys();
        var hasKeys = _keys.Hold(SuggestionKeys.Tab, SuggestionKeys.Escape);
        if (shown.IsWhole)
        {
            var hasArrows = hasKeys && shown.Texts.Length > 1 && _keys.Hold(SuggestionKeys.Up, SuggestionKeys.Down);
            Open(new VersionsPanel(
                shown.Texts, shown.Chosen, hasKeys, hasArrows, text => Take(shown, text), Refuse,
                () => { Stop("typed"); ChatsTurnedOff?.Invoke(); }), shown.Field, VersionsLife);
        }
        else Open(new NextWordsPanel(shown.Texts[0], hasKeys, () => Take(shown, shown.Texts[0])), shown.Field, WordsLife);
    }

    /// <summary>Asks once whether the service may read in this chat app by itself.</summary>
    private void AskAbout(WritingField field, string service)
    {
        if (!_askedApps.Add(field.App)) return;
        _shown = new Shown(field, [], false);
        _keys ??= Keys();
        _keys.Hold(SuggestionKeys.Escape);
        Open(new ChatQuestionPanel(field.AppName, service, isAllowed =>
        {
            Stop("typed");
            Settings.Of(Core.LetRead(Settings.Load().Json, field.App, isAllowed)).Save();
            if (isAllowed) _writing.LookNow();
        }), field, VersionsLife);
    }

    private SuggestionKeys Keys()
    {
        var keys = new SuggestionKeys();
        keys.Pressed += Press;
        return keys;
    }

    private void Open(FloatingPanel panel, WritingField field, TimeSpan life)
    {
        var caret = field.CaretPlace;
        // An app may not tell where the caret is; a field of a few lines is place enough.
        if (caret.IsEmpty) caret = field.Frame;
        if (caret.IsEmpty)
        {
            Stop("typed");
            return;
        }
        _panel = panel;
        panel.Open(caret, Standing.Caret);
        _writing.Shows(this, true);
        _ends = DateTime.UtcNow + life;
        _check.Start();
    }

    /// <summary>What is suggested goes with the text it is about.</summary>
    private async void Check()
    {
        if (_shown is not { } shown) return;
        var isStanding = DateTime.UtcNow < _ends && await shown.Field.StandsAsync();
        if (_shown != shown) return;
        if (isStanding) _keys?.Renew();
        else Stop("typed");
    }

    // MARK: - The end

    /// <param name="how">As in `Core.EndHint`.</param>
    /// <param name="atOnce">For a key, which nothing may stand in the way of.</param>
    private void Stop(string how, string text = "", bool atOnce = false)
    {
        _turn++;
        if (_asking is not null || how != "typed") Core.EndHint(how, _turn, text);
        _asking?.Cancel();
        _asking = null;
        if (_shown is null) return;
        (_left, _leftAt, _shown) = (_shown, Environment.TickCount64, null);
        _keys?.Release();
        _check.Stop();
        _writing.Shows(this, false);
        if (atOnce) _panel?.Close();
        else _panel?.Leave();
        _panel = null;
    }

    /// <summary>No more suggestions for this message.</summary>
    private void Refuse() => Stop("refused", (_shown ?? _left)?.Field.Text ?? "");

    private void Press(ushort key)
    {
        var shown = _shown ?? (Environment.TickCount64 - _leftAt < LateKey ? _left : null);
        if (key is SuggestionKeys.Up or SuggestionKeys.Down)
        {
            if (shown is { IsWhole: true }) Step(shown, key);
            else
            {
                _keys?.Release();
                Selection.PassOn(key);
            }
        }
        else if (key == SuggestionKeys.Escape && shown is not null) Refuse();
        else if (key is SuggestionKeys.Tab or SuggestionKeys.Return && shown is { Texts.Length: > 0 })
            Take(shown, shown.Texts[shown.Chosen], key);
        else Selection.PassOn(key);
    }

    /// <summary>Lights the one above or below. From here on Return takes it too, as in any list one is choosing
    /// from; before, it sends the message.</summary>
    private void Step(Shown shown, ushort key)
    {
        _writing.Forgive(key);
        var next = shown with
        {
            Chosen = Math.Min(Math.Max(shown.Chosen + (key == SuggestionKeys.Up ? -1 : 1), 0), shown.Texts.Length - 1),
        };
        // The watch may have seen the press before it was told here, and taken it for typing.
        if (_shown is null) Show(next);
        else
        {
            _shown = next;
            (_panel as VersionsPanel)?.Light(next.Chosen);
        }
        _ends = DateTime.UtcNow + VersionsLife;
        _keys?.Hold(SuggestionKeys.Tab, SuggestionKeys.Escape, SuggestionKeys.Up, SuggestionKeys.Down, SuggestionKeys.Return);
    }

    /// <param name="key">What was pressed for it; the app gets it when the text cannot be put in.</param>
    private async void Take(Shown shown, string text, ushort? key = null)
    {
        if (shown.IsWhole) Stop("taken", text);
        else Stop("typed");
        // One press takes them once.
        _left = null;
        var field = shown.Field;
        var isDone = shown.IsWhole
            ? await field.StandsAsync() && await field.ReplaceAsync(0, field.Text.Length, text)
            : await field.InsertAsync(text);
        if (!isDone && key is { } taken && Selection.ForegroundApp() == field.Window) Selection.PassOn(taken);
    }
}
