using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace LynkKey;

/// <summary>What the AI can do, by the names the core has for it (`Service.actions`).</summary>
internal static class Jobs
{
    public static string Title(string action) => Text.Of(action switch
    {
        "correct" => "Fix Mistakes",
        "clarify" => "Make It Better",
        "shorten" => "Concise",
        "formal" => "Professional",
        "friendly" => "Friendly",
        "expand" => "More Detail",
        "natural" => "More Natural",
        "summarize" => "Summarize",
        "keyPoints" => "Key Points",
        "compose" => "Write from This",
        "otherWords" => "Other Words",
        "readerView" => "How It Reads",
        "english" => "Translate to English",
        "vietnamese" => "Translate to Vietnamese",
        "translate" => "Translate",
        "reply" => "Reply",
        _ => "Your Request",
    });

    /// <summary>Beside a result, as a change to it.</summary>
    public static string AsChange(string action) => action switch
    {
        "shorten" => Text.Of("Shorter"),
        "friendly" => Text.Of("Friendlier"),
        "formal" => Text.Of("More Formal"),
        _ => Title(action),
    };

    public static string Glyph(string action) => action switch
    {
        "correct" => "Mistakes",
        "clarify" => "Rewrite",
        "shorten" => "Concise",
        "formal" => "Formal",
        "friendly" => "Friendly",
        "expand" => "Expand",
        "natural" => "Natural",
        "summarize" => "Summary",
        "keyPoints" => "KeyPoints",
        "otherWords" => "OtherWords",
        "readerView" => "Reader",
        "english" or "vietnamese" or "translate" => "Translate",
        "reply" => "Reply",
        _ => "Compose",
    };
}

/// <summary>The menu of a selected text: a line for any request, and the few things likely wanted for
/// that text (`RefineOffer` of the core).</summary>
internal sealed class TextMenu : FloatingPanel
{
    private readonly TextBox _request = new();

    /// <summary>What was chosen, with what the user typed for "ask".</summary>
    public event Action<string, string?>? Chosen;
    /// <summary>What to do with the text the user copied, and what they typed for it.</summary>
    public event Action<string, string>? CopiedChosen;
    public event Action? AddsService;

    /// <summary>Opens the rest of the actions.</summary>
    internal Action ShowMore { get; } = () => { };

    public TextMenu(Core.Offer offer) : base(PanelSkin.Bubble, takesKeys: true)
    {
        var rows = new StackPanel { Width = 259, Margin = new Thickness(0, 14, 0, 14) };
        if (!offer.TakesRequest)
        {
            void add() { AddsService?.Invoke(); Leave(); }
            var title = Text.Of("Add AI to rewrite and translate…");
            Inside = rows;
            if (offer.First.Length == 0)
            {
                rows.Children.Add(Parts.Row("Service", title, add));
                return;
            }
            foreach (var action in offer.First) rows.Children.Add(Row(action));
            // Smaller than the jobs above it, as it does none.
            var more = Parts.Lit(Parts.Words(title, 11, color: "Soft"), 6, add);
            System.Windows.Automation.AutomationProperties.SetName(more, title);
            (more.Height, more.Padding, more.Margin) = (24, new Thickness(12, 0, 12, 0), new Thickness(8, 0, 8, 0));
            more.HorizontalContentAlignment = HorizontalAlignment.Left;
            rows.Children.Add(more);
            PreviewKeyDown += (sender, press) =>
            {
                if (rows.IsKeyboardFocusWithin) { MoveByArrows(sender, press); return; }
                if (press.Key == Key.Down) FirstRow?.Focus();
                else if (press.Key == Key.Enter) Ask();
                else return;
                press.Handled = true;
            };
            return;
        }
        var request = Request(offer.Words == 0 ? "Say what to write…" : "Say what to change…");
        if (offer.Words == 0 && !offer.Replies) request.Margin = new Thickness(16, 0, 16, 0);
        rows.Children.Add(request);
        if (offer.Replies && offer.Words == 0)
        {
            var copied = Parts.Words(Text.Of("The text you copied"), 11, color: "Soft");
            copied.Margin = new Thickness(20, 5, 20, 5);
            rows.Children.Add(copied);
            rows.Children.Add(CopiedRow("Reply", Text.Of("Reply"), "reply"));
            foreach (var action in new[] { "correct", "clarify" })
                rows.Children.Add(CopiedRow(Jobs.Glyph(action), Jobs.Title(action), action));
            rows.Children.Add(CopiedRow("Translate", Text.Of("Translate"), "translate"));
        }
        foreach (var action in offer.First) rows.Children.Add(Row(action));
        if (offer.More.Length > 0)
        {
            var more = new StackPanel { Visibility = Visibility.Collapsed };
            more.Children.Add(Parts.Line(new Thickness(20, 6, 20, 6)));
            foreach (var action in offer.More) more.Children.Add(Row(action));
            if (offer.Replies) more.Children.Add(CopiedRow("Reply", Text.Of("Reply to What I Copied"), "reply"));
            var count = Parts.Words(Text.Of("%lld words", offer.Words), 11, color: "Soft");
            count.Margin = new Thickness(20, 8, 20, 0);
            more.Children.Add(count);
            Button? open = null;
            ShowMore = () => (open!.Visibility, more.Visibility) = (Visibility.Collapsed, Visibility.Visible);
            open = Parts.Row("More", Text.Of("More"), ShowMore);
            rows.Children.Add(open);
            rows.Children.Add(more);
        }
        Inside = rows;
        Activated += (_, _) => _request.Focus();
        PreviewKeyDown += MoveByArrows;
    }

    private Button Row(string action) =>
        Parts.Row(Jobs.Glyph(action), Jobs.Title(action), () => Choose(action));

    private Button CopiedRow(string glyph, string title, string action) => Parts.Row(glyph, title, () =>
    {
        if (!IsOpen) return;
        CopiedChosen?.Invoke(action, _request.Text.Trim());
        Leave();
    });

    private void Choose(string action, string? note = null)
    {
        if (!IsOpen) return;
        Chosen?.Invoke(action, note);
        Leave();
    }

    private Border Request(string hint)
    {
        var icon = Parts.Icon("Compose", 16);
        icon.Margin = new Thickness(0, 0, 5, 0);
        var send = Parts.Lit(Parts.Badge("Up", 18, "Accent"), 9, Ask, Text.Of("Your Request"));
        send.Visibility = Visibility.Hidden;
        _request.Tag = Text.Of(hint);
        System.Windows.Automation.AutomationProperties.SetName(_request, Text.Of("Your Request"));
        _request.TextChanged += (_, _) =>
            send.Visibility = _request.Text.Trim().Length > 0 ? Visibility.Visible : Visibility.Hidden;
        _request.KeyDown += (_, press) =>
        {
            if (press.Key != Key.Enter) return;
            press.Handled = true;
            Ask();
        };
        var line = Parts.Sides(_request, send);
        DockPanel.SetDock(icon, Dock.Left);
        line.Children.Insert(0, icon);
        var shape = new Border
        {
            Height = 32, CornerRadius = new CornerRadius(16), Padding = new Thickness(10, 0, 7, 0),
            Margin = new Thickness(16, 0, 16, 8), Child = line,
        };
        shape.SetResourceReference(Border.BackgroundProperty, "Fill");
        return shape;
    }

    /// <summary>With nothing typed, Return does the first thing.</summary>
    private void Ask()
    {
        var note = _request.Text.Trim();
        if (note.Length > 0) Choose("ask", note);
        else FirstRow?.RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent));
    }

    private Button? FirstRow => ((StackPanel)Inside!).Children.OfType<Button>().FirstOrDefault();

    private void MoveByArrows(object sender, KeyEventArgs press)
    {
        if (press.Key is not (Key.Up or Key.Down)) return;
        press.Handled = true;
        (Keyboard.FocusedElement as UIElement)?.MoveFocus(new TraversalRequest(
            press.Key == Key.Down ? FocusNavigationDirection.Next : FocusNavigationDirection.Previous));
    }
}

/// <summary>Other words for the selected ones; a click puts one in their place.</summary>
internal sealed class WordsPanel : FloatingPanel
{
    public WordsPanel(IEnumerable<string> words, Action<string> choose) : base(PanelSkin.Bubble, takesKeys: true)
    {
        var title = HintParts.Title("Lynk finds other words:");
        title.Margin = new Thickness(12, 3, 12, 5);
        var rows = Parts.Stack(title);
        (rows.Margin, rows.MinWidth, rows.MaxWidth) = (new Thickness(8), 150, 320);
        foreach (var word in words)
        {
            var row = Parts.Lit(Parts.Words(word, 13, FontWeights.Medium), 6, () => { choose(word); Leave(); });
            System.Windows.Automation.AutomationProperties.SetName(row, word);
            (row.Height, row.Padding) = (25, new Thickness(12, 0, 12, 0));
            row.HorizontalContentAlignment = HorizontalAlignment.Left;
            rows.Children.Add(row);
        }
        Inside = rows;
        // The arrow keys start at the first word; no word looks chosen before.
        PreviewKeyDown += (_, press) =>
        {
            if (press.Key != Key.Down || rows.IsKeyboardFocusWithin) return;
            press.Handled = true;
            rows.Children.OfType<Button>().FirstOrDefault()?.Focus();
        };
    }
}

/// <summary>How a reader would take the text (`ReaderView` of the core).</summary>
internal sealed class ReaderPanel : FloatingPanel
{
    public ReaderPanel(IEnumerable<Core.Line> view) : base(PanelSkin.Bubble, takesKeys: true)
    {
        var parts = new StackPanel { Width = 268, Margin = new Thickness(16, 16, 16, 4) };
        var name = HintParts.Title("Lynk reads it back:");
        name.Margin = new Thickness(0, 0, 0, 12);
        parts.Children.Add(name);
        foreach (var part in view)
        {
            var (title, glyph, color) = part.Name switch
            {
                "tone" => ("Tone", "Tone", Tiles.Purple),
                "takeaway" => ("What They Take from It", "Taken", Tiles.Green),
                "unclear" => ("What May Be Unclear", "Unclear", Tiles.Orange),
                _ => ("What Would Help", "Better", Tiles.Yellow),
            };
            var icon = new Glyph
            {
                Kind = glyph, Width = 16, Height = 16, Foreground = color, Margin = new Thickness(1, 2, 11, 0),
                VerticalAlignment = VerticalAlignment.Top,
            };
            DockPanel.SetDock(icon, Dock.Left);
            var words = Parts.Stack(Parts.Words(Text.Of(title), 11, color: "Soft"), Parts.Reading(part.Meaning));
            parts.Children.Add(new DockPanel { Margin = new Thickness(0, 0, 0, 12), Children = { icon, words } });
        }
        Inside = parts;
    }
}
