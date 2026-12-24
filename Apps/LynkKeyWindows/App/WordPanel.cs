using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace LynkKey;

/// <summary>What a click on an underlined word shows: the right word to take, or to leave it (WordView.swift).
/// The app keeps the keyboard, so typing on closes it.</summary>
internal sealed class WordPanel : FloatingPanel
{
    public enum Act { Fix, FixAll, Ignore, Learn }

    /// <param name="others">How many more mistakes are shown.</param>
    public WordPanel(Core.Mistake mistake, int others, Action<Act> act) : base(PanelSkin.Bubble, takesKeys: false)
    {
        var kind = Parts.Words(Text.Of(mistake.IsSpelling ? "Spelling" : "Grammar or wrong word"), 11, color: "Soft");
        kind.Margin = new Thickness(20, 3, 20, 5);
        var title = HintParts.Title();
        title.Margin = new Thickness(20, 3, 20, 0);
        var after = mistake.After.Trim();
        var fix = row("Check", after.Length > 0 ? after : Text.Of("Remove"), Act.Fix);
        if (after.Length > 0) ((StackPanel)fix.Content).Children.OfType<TextBlock>().First().FontWeight = FontWeights.SemiBold;
        var rows = Parts.Stack(title, kind, fix, Parts.Line(new Thickness(20, 5, 20, 5)));
        if (others > 0) rows.Children.Add(row("CheckAll", Text.Of("Fix All"), Act.FixAll));
        rows.Children.Add(row("Close", Text.Of("Ignore"), Act.Ignore));
        if (mistake.IsSpelling) rows.Children.Add(row("Plus", Text.Of("Learn Word"), Act.Learn));
        (rows.Margin, rows.MinWidth, rows.MaxWidth) = (new Thickness(0, 8, 0, 8), 166, 420);
        Inside = rows;

        Button row(string glyph, string title, Act what) => Parts.Row(glyph, title, () =>
        {
            if (!IsOpen) return;
            act(what);
            Leave();
        });
    }
}

/// <summary>A mistake beside the caret, for an app that does not tell where its words are
/// (WritingHintView.swift).</summary>
internal sealed class MistakeHint : FloatingPanel
{
    private const int Longest = 28;

    public MistakeHint(Core.Mistake mistake, int others, Action open) : base(13, takesKeys: false)
    {
        var title = HintParts.Title();
        title.Margin = new Thickness(0, 0, 7, 0);
        var after = mistake.After.Trim();
        var wrong = Parts.Words(Short(mistake.Before.Trim()), 12, FontWeights.Medium, "Soft");
        wrong.TextDecorations = TextDecorations.Strikethrough;
        var arrow = Parts.Words("→", 12, color: "Soft");
        arrow.Margin = new Thickness(5, 0, 5, 0);
        var right = Parts.Words(after.Length > 0 ? Short(after) : Text.Of("Remove"), 12, FontWeights.Medium);
        var line = new StackPanel { Orientation = Orientation.Horizontal, Children = { title, wrong, arrow, right } };
        if (others > 0)
        {
            var more = Parts.Words($"+{others}", 12, color: "Soft");
            more.Margin = new Thickness(5, 0, 0, 0);
            line.Children.Add(more);
        }
        var button = Parts.Lit(line, 13, () => { if (IsOpen) open(); });
        System.Windows.Automation.AutomationProperties.SetName(button, $"{mistake.Before.Trim()} → {right.Text}");
        (button.Height, button.Padding) = (26, new Thickness(11, 0, 11, 0));
        Inside = button;
    }

    private static string Short(string text) => text.Length > Longest ? text[..(Longest - 1)] + "…" : text;
}

/// <summary>Waves under words of the app, as in Word: red for spelling, blue for grammar. Clicks go
/// through to the app.</summary>
internal sealed class Underlines : FloatingPanel
{
    /// <param name="Place">Of a word on one line, in pixels of the screen.</param>
    public readonly record struct Line(Rect Place, bool IsSpelling);

    private Underlines() : base(0, takesKeys: false) => (HasSkin, IsHitTestVisible) = (false, false);

    public static Underlines? Show(Line[] lines, bool isAnimated)
    {
        if (lines.Length == 0) return null;
        var all = lines.Aggregate(Rect.Empty, (all, line) => Rect.Union(all, line.Place));
        var scale = ScaleAt(all);
        all.Inflate(2 * scale, 4 * scale);
        var waves = new Waves([.. lines.Select(line => line with
        {
            Place = new Rect(
                (line.Place.X - all.X) / scale, (line.Place.Y - all.Y) / scale,
                line.Place.Width / scale, line.Place.Height / scale),
        })]) { Width = all.Width / scale, Height = all.Height / scale };
        var window = new Underlines { Inside = waves };
        window.Open(all, Standing.Over);
        if (isAnimated && !Palette.MovesLess)
            waves.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromSeconds(0.25)));
        return window;
    }

    private sealed class Waves(Line[] lines) : FrameworkElement
    {
        protected override void OnRender(DrawingContext drawing)
        {
            foreach (var line in lines)
            {
                var color = (line.IsSpelling, Palette.IsDark) switch
                {
                    (true, false) => Color.FromRgb(0xFF, 0x3B, 0x30),
                    (true, true) => Color.FromRgb(0xFF, 0x45, 0x3A),
                    (false, false) => Color.FromRgb(0x00, 0x7A, 0xFF),
                    (false, true) => Color.FromRgb(0x0A, 0x84, 0xFF),
                };
                drawing.DrawGeometry(
                    null, new Pen(new SolidColorBrush(color), 1.2)
                    {
                        StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round,
                    }, Wave(line.Place));
            }
        }

        private static PathGeometry Wave(Rect word)
        {
            const double half = 2.1, bend = 1.25 * 1.3;
            var middle = word.Bottom - 0.4;
            var wave = new PathFigure { StartPoint = new Point(word.Left, middle), IsFilled = false };
            var isUp = true;
            for (var x = word.Left; x < word.Right - 0.5; isUp = !isUp)
            {
                var next = Math.Min(x + half, word.Right);
                var y = middle + (isUp ? -bend : bend);
                wave.Segments.Add(new BezierSegment(
                    new Point(x + (next - x) * 0.35, y), new Point(x + (next - x) * 0.65, y), new Point(next, middle), true));
                x = next;
            }
            return new PathGeometry([wave]);
        }
    }
}
