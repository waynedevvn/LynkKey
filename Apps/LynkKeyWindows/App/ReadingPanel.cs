using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media.Animation;

namespace LynkKey;

/// <summary>What a selected text says (D47): the thing to know first, then the rest, and an answer to a
/// message. A click outside closes it; it can be dragged.</summary>
internal sealed class ReadingPanel : FloatingPanel
{
    private const double Wide = 400;

    private readonly string _settings;
    private string _text;
    private readonly TextBlock _title = Parts.Words("", 11.5, color: "Soft");
    private readonly ContentControl _copy = new() { Focusable = false, Margin = new Thickness(0, 0, 8, 0) };
    private readonly ContentControl _body = new() { Focusable = false };
    /// <summary>Only the newest request may show its answer.</summary>
    private int _request;

    private readonly Border _copied = Copied();

    public event Action? AddsService;

    private ReadingPanel(string settings, string text, bool takesKeys = true) : base(16, takesKeys)
    {
        (_settings, _text) = (settings, text.Trim());
        var icon = HintParts.Mark();
        icon.Margin = new Thickness(0, 0, 5, 0);
        DockPanel.SetDock(icon, Dock.Left);
        var right = new StackPanel { Orientation = Orientation.Horizontal, Children = { _copy, Parts.Close(Leave) } };
        var header = Parts.Sides(_title, right);
        header.Children.Insert(0, icon);
        // Transparent, not null: the empty part of the header is to be dragged too.
        (header.Height, header.Background) = (46, System.Windows.Media.Brushes.Transparent);
        header.Margin = new Thickness(18, 0, 12, 0);
        header.MouseLeftButtonDown += (_, _) => DragAlong();
        var all = Parts.Stack(header, _body);
        all.Width = Wide;
        Inside = new Grid { Children = { all, _copied } };
    }

    /// <summary>Translates and explains `text`.</summary>
    public static ReadingPanel ToRead(string settings, string text)
    {
        var panel = new ReadingPanel(settings, text);
        panel._title.Text = Text.Of("Lynk translates:");
        if (panel._text.Length == 0) panel.Offer(Text.Of("Select some text first."));
        else panel.Loaded += async (_, _) => await panel.ReadAsync();
        return panel;
    }

    /// <summary>The same for the text in `picture`, a file of any kind that Windows opens.</summary>
    /// <param name="isCopied">The user copied it, and maybe something that is no picture.</param>
    public static ReadingPanel ToRead(string settings, Func<byte[]> picture, bool isCopied = false)
    {
        var panel = new ReadingPanel(settings, "");
        panel._title.Text = Text.Of("Lynk translates:");
        panel.Loaded += async (_, _) =>
        {
            panel.ShowWorking();
            var (outcome, text) = await PictureReader.ReadAsync(picture);
            if (!panel.IsOpen) return;
            panel._text = text;
            if (outcome == PictureReader.Outcome.Read) await panel.ReadAsync();
            else panel.ShowLack(outcome, isCopied);
        };
        return panel;
    }

    /// <summary>Why there is no text to read in a picture.</summary>
    private void ShowLack(PictureReader.Outcome outcome, bool isCopied)
    {
        if (outcome == PictureReader.Outcome.NoLanguage)
            Offer(Text.Of("Windows can’t read text in pictures yet. Add English to its languages."),
                (Text.Of("Open Windows Settings"), () => { MainWindow.Browse("ms-settings:regionlanguage"); Leave(); }));
        else Offer(Text.Of(outcome == PictureReader.Outcome.NoPicture && isCopied ? Nothing : "There is no text in this picture."));
    }

    private const string Nothing = "Copy a text or a picture first.";

    /// <summary>There is nothing copied that can be read.</summary>
    public static ReadingPanel OfNothing()
    {
        var panel = new ReadingPanel("", "");
        panel._title.Text = Text.Of("Lynk translates:");
        panel.Offer(Text.Of(Nothing));
        return panel;
    }

    /// <summary>A PC that can read no picture, for `Pictures`.</summary>
    internal static ReadingPanel WithoutLanguage()
    {
        var panel = OfNothing();
        panel.ShowLack(PictureReader.Outcome.NoLanguage, false);
        return panel;
    }

    /// <summary>A new text that cannot stand in place of the old one, as that is only read.</summary>
    public static ReadingPanel ToTake(string title, string text)
    {
        var panel = new ReadingPanel("", "");
        panel._title.Text = title;
        panel._copy.Content = Parts.CopyButton(text, panel.ShowCopied);
        var words = Parts.Reading(text);
        words.Margin = new Thickness(16, 0, 16, 16);
        panel._body.Content = Scrolling(words);
        return panel;
    }

    /// <summary>A new text that waits on the clipboard: the user reads it, then puts it in place. The app keeps the
    /// keyboard, and the next key or click takes the panel away.</summary>
    public static ReadingPanel ToPaste(string title, string text)
    {
        var panel = new ReadingPanel("", "", takesKeys: false);
        panel._title.Text = title;
        panel._copy.Content = Parts.CopyButton(text, panel.ShowCopied);
        var words = Parts.Reading(text);
        words.Margin = new Thickness(16, 0, 16, 13);
        // It takes no keys, so it has no use for a caret.
        words.Focusable = false;
        var hint = Parts.Words(Text.Of("Press Ctrl+V to replace the original"), 12, FontWeights.Medium);
        hint.Margin = new Thickness(6, 0, 0, 0);
        var foot = new StackPanel
        {
            Orientation = Orientation.Horizontal, Height = 36, Margin = new Thickness(16, 0, 16, 0),
            Children = { Parts.Icon("Copied", 15), hint },
        };
        foreach (FrameworkElement part in foot.Children) part.VerticalAlignment = VerticalAlignment.Center;
        panel._body.Content = Parts.Stack(Scrolling(words), Parts.Line(default), foot);
        var opened = SelectionWatch.LastInputTime();
        var watch = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(150) };
        watch.Tick += (_, _) => { if (SelectionWatch.HasTyped(opened)) panel.Leave(); };
        panel.Loaded += (_, _) => { opened = SelectionWatch.LastInputTime(); watch.Start(); };
        panel.Closed += (_, _) => watch.Stop();
        return panel;
    }

    /// <summary>One already read, for `Pictures` and `SelfCheck`.</summary>
    internal static ReadingPanel ToShow(Core.Reading reading)
    {
        var panel = new ReadingPanel("", "");
        panel.Show(reading, reading.Translation);
        return panel;
    }

    /// <summary>What stands instead of a reading, for `SelfCheck`.</summary>
    internal void ShowProblems()
    {
        _ = Text.Of("Reading…");
        foreach (var outcome in (PictureReader.Outcome[])Enum.GetValues(typeof(PictureReader.Outcome))) ShowLack(outcome, isCopied: true);
        ShowLack(PictureReader.Outcome.NoText, isCopied: false);
        Fail(new Core.Answer(null, null, null, "a"));
        Fail(new Core.Answer(null, null, null, "a") { LacksService = true });
    }

    private static ScrollViewer Scrolling(UIElement content) => new()
    {
        Content = content, MaxHeight = 430, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false,
    };

    private async Task ReadAsync()
    {
        var request = ++_request;
        ShowWorking();
        var answer = await Core.WriteAsync(_settings, "read", _text);
        if (request != _request || !IsOpen) return;
        if (answer.Reading is not { } reading) Fail(answer);
        else Show(reading, answer.Text ?? "");
    }

    /// <summary>Over the foot of the panel for a moment, once something was copied.</summary>
    private static Border Copied()
    {
        var icon = Parts.Badge("Check", 15, ResultBar.Good);
        icon.Margin = new Thickness(0, 0, 6, 0);
        var toast = new Border
        {
            Child = new StackPanel
            {
                Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center,
                Children = { icon, Parts.Words(Text.Of("Copied"), 13, FontWeights.Medium) },
            },
            Height = 30, Padding = new Thickness(11, 0, 13, 0), Margin = new Thickness(0, 0, 0, 12),
            CornerRadius = new CornerRadius(15), BorderThickness = new Thickness(1), Opacity = 0, IsHitTestVisible = false,
            HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Bottom,
        };
        toast.SetResourceReference(Border.BackgroundProperty, "Toast");
        toast.SetResourceReference(Border.BorderBrushProperty, "PanelLine");
        return toast;
    }

    private void ShowCopied()
    {
        var show = new DoubleAnimationUsingKeyFrames { Duration = TimeSpan.FromSeconds(2) };
        foreach (var (time, opacity) in new[] { (0.0, 0.0), (0.18, 1.0), (1.78, 1.0), (2.0, 0.0) })
            show.KeyFrames.Add(new LinearDoubleKeyFrame(opacity, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(time))));
        _copied.BeginAnimation(OpacityProperty, show);
    }

    private void ShowWorking()
    {
        _copy.Content = null;
        var what = Parts.Words(_text, color: "Soft");
        (what.TextWrapping, what.MaxHeight) = (TextWrapping.Wrap, 52);
        // A picture shows no text until it is read.
        what.Visibility = _text.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        var wait = Parts.Words(Text.Of("Reading…"), color: "Soft");
        wait.Margin = new Thickness(8, 0, 0, 0);
        var working = Parts.Stack(
            what,
            new StackPanel
            {
                Orientation = Orientation.Horizontal, Margin = new Thickness(0, _text.Length > 0 ? 12 : 0, 0, 0),
                Children = { new Spinner(), wait },
            });
        working.Margin = new Thickness(18, 0, 18, 18);
        _body.Content = working;
    }

    private void Fail(Core.Answer answer)
    {
        if (answer.LacksService)
            Offer(Text.Of("To translate, connect an AI service."), (Text.Of("Add AI…"), () => { AddsService?.Invoke(); Leave(); }));
        else Offer(answer.Problem ?? "", (Text.Of("Try Again"), async () => await ReadAsync()));
    }

    private void Offer(string text, (string Title, Action Act)? button = null)
    {
        var words = Parts.Words(text, color: "Soft");
        words.TextWrapping = TextWrapping.Wrap;
        var all = Parts.Stack(words);
        all.Margin = new Thickness(18, 0, 18, 16);
        if (button is { } one)
        {
            var push = new Button { Content = one.Title, Margin = new Thickness(0, 10, 0, 0), HorizontalAlignment = HorizontalAlignment.Left };
            push.Click += (_, _) => one.Act();
            all.Children.Add(push);
        }
        _body.Content = all;
    }

    private void Show(Core.Reading reading, string plain)
    {
        _title.Text = Text.Of(reading.Kind switch
        {
            "message" => "Lynk passes it on:", "menu" => "Lynk reads the menu:", "listing" => "Lynk weighs the offer:",
            "article" => "Lynk sums it up:", _ => "Lynk translates:",
        });
        _copy.Content = Parts.CopyButton(plain, ShowCopied);
        var parts = new List<UIElement>();
        if (reading.Items.Length > 0)
        {
            var items = new StackPanel();
            foreach (var item in reading.Items)
            {
                var name = Parts.Reading(item.Name);
                name.FontWeight = FontWeights.Medium;
                var row = Parts.Sides(
                    Parts.Stack(name, Parts.Reading(item.Meaning, "Soft")), Parts.Words(item.Price ?? ""));
                row.Margin = new Thickness(0, items.Children.Count == 0 ? 0 : 11, 0, 0);
                items.Children.Add(row);
            }
            parts.Add(items);
        }
        if (reading.Points.Length > 0)
        {
            var points = reading.Kind == "menu" ? Parts.Stack() : Parts.Stack(Small("In short"));
            foreach (var point in reading.Points)
            {
                var dot = Parts.Words("•", color: "Accent");
                (dot.Margin, dot.VerticalAlignment) = (new Thickness(0, 0, 7, 0), VerticalAlignment.Top);
                DockPanel.SetDock(dot, Dock.Left);
                points.Children.Add(new DockPanel
                {
                    Margin = new Thickness(0, 5, 0, 0), Children = { dot, Parts.Reading(point) },
                });
            }
            parts.Add(points);
        }
        if (reading.Translation.Length > 0)
        {
            var words = Parts.Reading(reading.Translation);
            System.Windows.Documents.TextElement.SetFontSize(words, 13);
            TextBlock.SetLineHeight(words, 20);
            words.Margin = new Thickness(-2, reading.Points.Length > 0 ? 5 : 0, -2, 0);
            parts.Add(reading.Points.Length > 0 ? Parts.Stack(Small("Translation"), words) : words);
        }
        if (reading.Messages.Length > 0)
        {
            var messages = reading.Points.Length > 0 ? Parts.Stack(Small("Translation")) : Parts.Stack();
            foreach (var message in reading.Messages)
            {
                var bubble = Bubble(message);
                bubble.Margin = new Thickness(0, messages.Children.Count == 0 ? 0 : 8, 0, 0);
                messages.Children.Add(bubble);
            }
            parts.Add(messages);
        }
        if (reading.Terms.Length > 0)
        {
            var terms = Parts.Stack(Small("Worth knowing"));
            foreach (var term in reading.Terms)
            {
                var line = new TextBlock { TextWrapping = TextWrapping.Wrap, FontSize = 12, Margin = new Thickness(0, 5, 0, 0) };
                line.Inlines.Add(new Run(term.Name) { FontWeight = FontWeights.Medium });
                var meaning = new Run("  " + term.Meaning);
                meaning.SetResourceReference(TextElement.ForegroundProperty, "Soft");
                line.Inlines.Add(meaning);
                terms.Children.Add(line);
            }
            parts.Add(terms);
        }
        for (var index = 1; index < parts.Count; index++)
        {
            var part = (FrameworkElement)parts[index];
            part.Margin = new Thickness(part.Margin.Left, part.Margin.Top + 14, part.Margin.Right, 0);
        }
        var all = Parts.Stack([.. parts]);
        all.Margin = new Thickness(18, 0, 18, 16);
        var body = Parts.Stack(Scrolling(all));
        if (reading.Kind == "message") body.Children.Add(Answering());
        _body.Content = body;
    }

    /// <summary>Apart from the next one at a glance, as in the chat it is from.</summary>
    private static Border Bubble(Core.Line message)
    {
        var words = Parts.Reading(message.Meaning);
        System.Windows.Documents.TextElement.SetFontSize(words, 13);
        TextBlock.SetLineHeight(words, 20);
        words.Margin = default;
        var all = Parts.Stack();
        if (message.Name.Length > 0)
        {
            var name = Parts.Words(message.Name, 12, FontWeights.SemiBold);
            (name.TextWrapping, name.Margin) = (TextWrapping.Wrap, new Thickness(0, 0, 0, 2));
            all.Children.Add(name);
        }
        all.Children.Add(words);
        var bubble = new Border { Child = all, CornerRadius = new CornerRadius(12), Padding = new Thickness(12, 8, 12, 9) };
        bubble.SetResourceReference(Border.BackgroundProperty, "Fill");
        return bubble;
    }

    private static TextBlock Small(string key) => Parts.Words(Text.Of(key), 11.5, FontWeights.Medium, "Soft");

    /// <summary>The user says what to answer in their language; it is written in the sender's.</summary>
    private StackPanel Answering()
    {
        var note = new TextBox { Tag = Text.Of("What do you want to answer?"), TextWrapping = TextWrapping.Wrap, MaxHeight = 76 };
        note.SetResourceReference(ForegroundProperty, "PanelText");
        AutomationProperties.SetName(note, Text.Of("What do you want to answer?"));
        var spinner = new Spinner { Visibility = Visibility.Collapsed };
        var result = new ContentControl { Focusable = false };
        Button? send = null;
        async void write()
        {
            var wish = note.Text.Trim();
            if (wish.Length == 0 || spinner.IsVisible) return;
            var request = ++_request;
            (send!.Visibility, spinner.Visibility) = (Visibility.Collapsed, Visibility.Visible);
            var answer = await Core.WriteAsync(_settings, "reply", _text, wish);
            (send.Visibility, spinner.Visibility) = (Visibility.Visible, Visibility.Collapsed);
            if (request != _request || !IsOpen) return;
            var shown = answer.Text is { } text
                ? (FrameworkElement)Parts.Sides(Parts.Reading(text), Parts.CopyButton(text, ShowCopied))
                : Parts.Words(answer.Problem ?? "", color: "Soft");
            shown.Margin = new Thickness(0, 10, 0, 0);
            result.Content = shown;
        }
        send = Parts.Lit(Parts.Badge("Up", 20, "Accent"), 10, write, Text.Of("Write the Answer"));
        send.IsEnabled = false;
        note.TextChanged += (_, _) => send.IsEnabled = note.Text.Trim().Length > 0;
        note.KeyDown += (_, press) =>
        {
            if (press.Key != Key.Enter) return;
            press.Handled = true;
            write();
        };
        note.Loaded += (_, _) => note.Focus();
        var line = Parts.Sides(note, new Grid { Children = { send, spinner }, Margin = new Thickness(8, 0, 0, 0) });
        var form = Parts.Stack(line, result);
        form.Margin = new Thickness(16, 13, 18, 13);
        return Parts.Stack(Parts.Line(default), form);
    }
}
