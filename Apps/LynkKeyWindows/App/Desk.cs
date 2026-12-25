using System.IO;
using System.Windows;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>Leads through the help with one text at a time (D46, D47): the button beside it, its menu, the
/// work and the new text in its place. Only the text the user selected is sent, and only for what they
/// chose.</summary>
internal sealed class Desk : IDisposable
{
    /// <summary>When the app may have applied the selection, after the mouse went up.</summary>
    private static readonly int[] Checks = [120, 330];
    private static readonly TimeSpan ButtonLife = TimeSpan.FromSeconds(8);
    /// <summary>Until a closed or minimized window is off the screen.</summary>
    private static readonly TimeSpan WindowsLeave = TimeSpan.FromMilliseconds(400);

    /// <summary>One text the user asked about.</summary>
    /// <param name="Place">In pixels of the screen.</param>
    /// <param name="Lines">Where the text is, for the light over it; empty when the app does not tell.</param>
    private sealed record Job(IntPtr App, string Original, Rect Place, Rect Lines, bool? IsWritten)
    {
        /// <summary>What the help is about: the original text, or one the user copied.</summary>
        public string Source { get; set; } = Original;
        /// <summary>The paragraph of the caret, when nothing was selected.</summary>
        public SelectedText? Paragraph { get; set; }
        public string Action { get; set; } = "";
        public string? Note { get; set; }
        /// <summary>The new text; the original one while there is none.</summary>
        public string New { get; set; } = Original;
        public int? Fixes { get; set; }
        public string[] Next { get; set; } = [];
        /// <summary>The new text stands in the app.</summary>
        public bool IsPlaced { get; set; }
        /// <summary>Only the newest request may change the text.</summary>
        public int Request { get; set; }
    }

    private readonly SelectionWatch _watch = new();
    private readonly WritingWatch _writing;
    private readonly WritingHints _hints;
    private readonly WordMarks _marks;
    private readonly DispatcherTimer _glance = new() { Interval = TimeSpan.FromMilliseconds(120) };
    private SelectionButton? _button;
    private DateTime _buttonEnds;
    private int _gesture;
    /// <summary>The last key that Lynk Key itself pressed, or the start.</summary>
    private uint _settled;
    private Job? _job;
    private ResultBar? _bar;
    private Shimmer? _shimmer;
    private FloatingPanel? _panel;
    private bool _isPicking;

    /// <summary>The user wants to add an AI service.</summary>
    public event Action? AddsService;
    /// <summary>The user turned the suggestions in chats off where they appear.</summary>
    public event Action? ChatsTurnedOff;

    public Desk()
    {
        _writing = new WritingWatch(_watch);
        _hints = new WritingHints(_writing) { IsBusy = () => _bar is { IsOpen: true } || _panel is { IsOpen: true } || _marks!.IsTelling };
        _hints.ChatsTurnedOff += () => ChatsTurnedOff?.Invoke();
        _marks = new WordMarks(_watch, _writing) { IsHeld = () => _hints.IsOpen };
        _watch.MaySelect += Selected;
        _watch.Pressed += place => { if (_button?.IsMouseOver != true) HideButton(); };
        _glance.Tick += (_, _) =>
        {
            // Both are in the way of who goes on typing, and undo would then take back something else.
            var hasTyped = SelectionWatch.HasTyped(_settled);
            if (_button is not null && (hasTyped || DateTime.UtcNow > _buttonEnds)) HideButton();
            if (_job is { IsPlaced: true } && _bar is { IsOpen: true } && hasTyped) _bar.Leave();
            if (_button is null && _bar is not { IsOpen: true }) _glance.Stop();
        };
    }

    public void Dispose()
    {
        _hints.Dispose();
        _marks.Dispose();
        _writing.Dispose();
        _watch.Dispose();
    }

    // MARK: - The button

    private async void Selected(System.Drawing.Point pointer)
    {
        var gesture = ++_gesture;
        var app = Selection.ForegroundApp();
        if (app == IntPtr.Zero || Selection.IsOwn(app)) return;
        SelectedText? found = null;
        foreach (var wait in Checks)
        {
            await Task.Delay(wait);
            if (gesture != _gesture) return;
            found = await SelectedText.FindAsync();
            if (gesture != _gesture || app != Selection.ForegroundApp()) return;
            if (found is not null) break;
        }
        if (found is null) return;
        var settings = Settings.Load();
        var isWritten = found.IsWritten != false;
        if (!(isWritten ? settings.AiRefine : settings.OffersAnywhere)) return;
        HideButton();
        var button = new SelectionButton(isWritten, () =>
        {
            HideButton();
            if (isWritten) OpenMenu(found);
            else Read(found);
        });
        _button = button;
        var scale = FloatingPanel.ScaleAt(new Rect(pointer.X, pointer.Y, 1, 1));
        button.Open(new Rect(pointer.X + 6 * scale, pointer.Y + 12 * scale, 1, 1), Standing.Corner);
        _buttonEnds = DateTime.UtcNow + ButtonLife;
        Settle();
    }

    /// <summary>From now on a key is the user's.</summary>
    private void Settle()
    {
        _settled = SelectionWatch.LastInputTime();
        _glance.Start();
    }

    private void HideButton()
    {
        _gesture++;
        _button?.Leave();
        _button = null;
    }

    // MARK: - From a shortcut or the button

    public async void OpenMenu(SelectedText? found = null)
    {
        if (await TakeAsync(found, orParagraph: true) is not { } job) return;
        if (job.Original.Length == 0 && job.Paragraph is null)
        {
            Bar(job).ShowNotice(Text.Of("Select the text first"));
            return;
        }
        var offer = await Core.OfferAsync(
            Settings.Load().Json, job.Original, isSelected: job.Paragraph is null, hasCopied: Selection.HasCopied());
        if (_job != job) return;
        var menu = new TextMenu(offer);
        menu.Chosen += (action, note) => Run(job, action, note);
        menu.CopiedChosen += (action, note) => UseCopied(job, action, note);
        menu.AddsService += () => AddsService?.Invoke();
        Show(menu, job);
    }

    /// <summary>The copied text is read only now.</summary>
    private void UseCopied(Job job, string action, string note)
    {
        var copied = Selection.Copied().Trim();
        if (copied.Length == 0)
        {
            Bar(job).ShowNotice(Text.Of("There is no copied text"));
            return;
        }
        (job.Source, job.New) = (copied, copied);
        Run(job, action, note);
    }

    public async void Read(SelectedText? found = null)
    {
        if (await TakeAsync(found) is not { } job) return;
        ReadText(job.Original, job.Place);
    }

    /// <summary>The text or the picture the user copied, from the panel of the icon.</summary>
    /// <param name="icon">What that panel stood at; the answer takes its place.</param>
    public void ReadCopied(Rect icon)
    {
        End();
        var (settings, text) = (Settings.Load().Json, Selection.Copied());
        Show(text.Trim().Length > 0 ? ReadingPanel.ToRead(settings, text)
            : Selection.CopiedPicture() is { } picture ? ReadingPanel.ToRead(settings, picture, isCopied: true)
            : ReadingPanel.OfNothing(), icon, Standing.Icon);
    }

    private static Rect Pointer
    {
        get
        {
            var pointer = Forms.Cursor.Position;
            return new Rect(pointer.X, pointer.Y, 1, 1);
        }
    }

    /// <summary>The picture in a file that the user chose in File Explorer.</summary>
    public void ReadPicture(string path)
    {
        End();
        Show(ReadingPanel.ToRead(Settings.Load().Json, () => File.ReadAllBytes(path)), Pointer);
    }

    /// <summary>The user draws an area of the screen, and its text is read.</summary>
    /// <param name="isCovered">A window of Lynk Key is on its way out, and is not to be in the picture.</param>
    public async void ReadArea(bool isCovered = false)
    {
        if (_isPicking) return;
        _isPicking = true;
        try
        {
            isCovered |= _button is not null || _panel is { IsVisible: true } || _bar is { IsVisible: true };
            // The waves under words would be read as parts of the letters.
            isCovered |= _marks.IsMarking || _hints.IsOpen;
            _marks.Clear();
            _hints.Clear();
            End();
            if (isCovered) await Task.Delay(WindowsLeave);
            if (await ScreenArea.PickAsync() is not { } area) return;
            // The panel takes a picture of what is behind it, which the dark screen still is for a moment.
            await Task.Delay(60);
            Show(ReadingPanel.ToRead(Settings.Load().Json, () => area.Picture), area.Place);
        }
        finally { _isPicking = false; }
    }

    private void ReadText(string text, Rect place) => Show(ReadingPanel.ToRead(Settings.Load().Json, text), place);

    private void Show(ReadingPanel panel, Rect place, Standing standing = Standing.Bar)
    {
        panel.AddsService += () => AddsService?.Invoke();
        _panel = panel;
        panel.Open(place, standing);
    }

    private async Task<Job?> TakeAsync(SelectedText? found, bool orParagraph = false)
    {
        var app = Selection.ForegroundApp();
        // Lynk Key's own windows have nothing to help with.
        if (app == IntPtr.Zero || Selection.IsOwn(app)) return null;
        End();
        _marks.Clear();
        found ??= await SelectedText.FindAsync(orParagraph);
        var text = found?.Paragraph ?? await Selection.ReadAsync();
        var pointer = Forms.Cursor.Position;
        var lines = found?.Place ?? Rect.Empty;
        // A long selection may be larger than the screen, with its ends far from the user.
        var place = lines.IsEmpty || lines.Height > 400 ? new Rect(pointer.X, pointer.Y, 1, 18) : lines;
        return _job = new Job(app, text, place, lines, found?.IsWritten)
        {
            Paragraph = found?.Paragraph is null ? null : found,
        };
    }

    private void Show(FloatingPanel panel, Job job)
    {
        _panel = panel;
        panel.Open(job.Place, Standing.Bubble);
    }

    /// <summary>Nothing of an earlier text stays.</summary>
    private void End()
    {
        HideButton();
        if (_job is not null) _job.Request++;
        _job = null;
        StopShimmer();
        _panel?.Leave();
        _panel = null;
        _bar?.Leave();
        _bar = null;
    }

    private void StopShimmer()
    {
        _shimmer?.Close();
        _shimmer = null;
    }

    // MARK: - The work

    private ResultBar Bar(Job job)
    {
        if (_bar is { IsOpen: true }) return _bar;
        var bar = new ResultBar();
        bar.Ends += () => { job.Request++; StopShimmer(); };
        bar.Swaps += () => Swap(job);
        bar.AsksAgain += () => Run(job, job.Action, job.Note);
        bar.Changes += action => Run(job, action, null);
        _bar = bar;
        bar.Open(job.Place, Standing.Bar);
        return bar;
    }

    private async void Run(Job job, string action, string? note)
    {
        if (_job != job) return;
        // A change goes on from the new text; the same thing once more, from what it was asked for.
        var from = action == job.Action ? job.Source : job.New;
        (job.Action, job.Note) = (action, note);
        var request = ++job.Request;
        // The menu had the keyboard; the app gets it back while its text is worked on.
        Selection.GiveFront(job.App);
        Bar(job).ShowWorking();
        StopShimmer();
        _shimmer = Shimmer.Wait(job.Lines);
        var answer = await Core.WriteAsync(Settings.Load().Json, action, from, note);
        if (_job != job || request != job.Request) return;
        StopShimmer();
        if (answer.Problem is { } problem)
        {
            Bar(job).ShowFailed(problem);
        }
        else if (answer.Words.Length > 0)
        {
            _bar?.Leave();
            Show(new WordsPanel(answer.Words, word => Take(job, word, answer)), job);
        }
        else if (answer.View.Length > 0)
        {
            _bar?.Leave();
            Show(new ReaderPanel(answer.View), job);
        }
        else if (answer.Changes == 0)
        {
            job.Fixes = 0;
            Bar(job).ShowDone(action, 0, [], isOriginal: false);
        }
        else if (answer.Changes is null && (answer.Text ?? "").Trim() == from.Trim())
        {
            var isTranslation = action is "english" or "vietnamese" or "translate";
            Bar(job).ShowNotice(Text.Of(isTranslation ? "Nothing to translate here" : "Nothing to change here"));
        }
        else Take(job, answer.Text ?? "", answer);
    }

    private void Take(Job job, string text, Core.Answer answer)
    {
        (job.New, job.Fixes, job.Next) = (text, answer.Changes, answer.Next);
        Put(job);
    }

    private async void Put(Job job)
    {
        if (job.IsWritten == false)
        {
            GiveToTake(job);
            return;
        }
        var request = ++job.Request;
        // The app's own undo brings back the text the user wrote, selected.
        if (job.IsPlaced && !await Selection.UndoAsync(job.App)) { Hand(job); return; }
        job.IsPlaced = false;
        if (job.Paragraph is { } paragraph) await paragraph.SelectAsync();
        var outcome = await Selection.ReplaceAsync(job.App, job.Original, job.New, isSure: job.IsWritten == true, placed: () =>
        {
            if (_job != job || request != job.Request) return;
            job.IsPlaced = true;
            Settle();
            Bar(job).ShowDone(job.Action, job.Fixes, job.Next, isOriginal: false);
            Shimmer.Reveal(job.Lines);
        });
        if (_job != job || request != job.Request) return;
        if (outcome == Selection.Outcome.Moved) Hand(job);
        if (outcome == Selection.Outcome.OnlyRead) GiveToTake(job);
    }

    /// <summary>The selection is not what it was: the new text waits on the clipboard, and nothing the
    /// user wrote is lost.</summary>
    private void Hand(Job job)
    {
        job.IsPlaced = false;
        if (Selection.Copy(job.New))
        {
            _bar?.Leave();
            var card = ReadingPanel.ToPaste(Jobs.Title(job.Action), job.New);
            void leave(System.Drawing.Point place) { if (!Selection.IsOwnAt(place)) card.Leave(); }
            _watch.Pressed += leave;
            card.Closed += (_, _) => _watch.Pressed -= leave;
            _panel = card;
            card.Open(job.Place, Standing.Bar);
        }
        else Bar(job).ShowNotice(Text.Of("The text has changed"));
    }

    /// <summary>The text cannot be changed where it is.</summary>
    private void GiveToTake(Job job)
    {
        job.IsPlaced = false;
        _bar?.Leave();
        _panel = ReadingPanel.ToTake(Jobs.Title(job.Action), job.New);
        _panel.Open(job.Place, Standing.Bar);
    }

    /// <summary>Exchanges the new text and the user's own.</summary>
    private async void Swap(Job job)
    {
        if (_job != job) return;
        if (!job.IsPlaced) { Put(job); return; }
        var request = ++job.Request;
        if (!await Selection.UndoAsync(job.App) || request != job.Request) return;
        job.IsPlaced = false;
        Bar(job).ShowDone(job.Action, job.Fixes, [], isOriginal: true);
    }
}
