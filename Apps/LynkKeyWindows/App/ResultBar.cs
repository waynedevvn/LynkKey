using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>A small bar by the text while it is worked on and once it is replaced: what happened, and
/// the one thing the user may want, the old text back.</summary>
internal sealed class ResultBar : FloatingPanel
{
    private static readonly Color Good = Color.FromRgb(0x34, 0xB2, 0x4A), Bad = Color.FromRgb(0xF0, 0x8A, 0x1A);

    private readonly DispatcherTimer _life = new();

    public event Action? Swaps, AsksAgain;
    public event Action<string>? Changes;
    /// <summary>The user closed it, or its time was over.</summary>
    public event Action? Ends;

    public ResultBar() : base(16, takesKeys: false)
    {
        _life.Tick += (_, _) => End();
        MouseEnter += (_, _) => _life.Stop();
        MouseLeave += (_, _) => { if (_life.Interval > TimeSpan.Zero && IsOpen) _life.Start(); };
        Closed += (_, _) => _life.Stop();
        Inside = new Border { Height = 32 };
    }

    private void End()
    {
        _life.Stop();
        Ends?.Invoke();
        Leave();
    }

    /// <param name="life">How long it stays with nothing done to it, in seconds; 0 for as long as it
    /// takes.</param>
    private void Show(FrameworkElement icon, string title, double life, params Button?[] buttons)
    {
        _life.Stop();
        _life.Interval = TimeSpan.FromSeconds(life);
        if (life > 0) _life.Start();
        icon.VerticalAlignment = VerticalAlignment.Center;
        icon.Margin = new Thickness(11, 0, 6, 0);
        var words = Parts.Words(title, 13, FontWeights.Medium);
        words.Margin = new Thickness(0, 0, 9, 0);
        words.MaxWidth = 420;
        System.Windows.Automation.AutomationProperties.SetLiveSetting(
            words, System.Windows.Automation.AutomationLiveSetting.Polite);
        var line = new StackPanel { Orientation = Orientation.Horizontal, Height = 32, Children = { icon, words } };
        foreach (var button in buttons)
        {
            if (button is null) continue;
            button.VerticalAlignment = VerticalAlignment.Center;
            button.Margin = new Thickness(0, 0, 4, 0);
            line.Children.Add(button);
        }
        var close = Parts.Close(End);
        close.Margin = new Thickness(0, 0, 5, 0);
        line.Children.Add(close);
        Inside = line;
    }

    public void ShowWorking() => Show(new Spinner(), Text.Of("Working…"), 0);

    /// <param name="fixes">How many places "correct" fixed; null for other actions.</param>
    /// <param name="isOriginal">The user's own text stands there again.</param>
    public void ShowDone(string action, int? fixes, IEnumerable<string> next, bool isOriginal)
    {
        FrameworkElement icon = isOriginal ? Parts.Icon("Undo", 15)
            : fixes is null ? Parts.Icon(Jobs.Glyph(action), 15) : Parts.Badge("Check", 15, Good);
        var title = isOriginal ? Text.Of("Original")
            : fixes is 0 ? Text.Of("No mistakes found")
            : fixes is { } count ? Text.Of("%lld fixed", count) : Jobs.Title(action);
        var buttons = new List<Button?>();
        if (!isOriginal) buttons.AddRange(next.Select(one => Small(Jobs.AsChange(one), () => Changes?.Invoke(one))));
        if (fixes is null && !isOriginal) buttons.Add(Again());
        if (fixes is not 0)
        {
            var swap = Small(Text.Of(isOriginal ? "Redo" : "Undo"), () => Swaps?.Invoke());
            swap.SetResourceReference(BackgroundProperty, "Fill");
            swap.FontWeight = FontWeights.Medium;
            buttons.Add(swap);
        }
        Show(icon, title, fixes is 0 ? 2 : 8, [.. buttons]);
    }

    public void ShowFailed(string problem) => Show(Parts.Badge("Mark", 15, Bad), problem, 8, Again());

    public void ShowNotice(string notice) => Show(Parts.Badge("Mark", 15, Bad), notice, 4);

    /// <summary>The next keys are the user's.</summary>
    public void ShowHint(string hint) => Show(Parts.Icon("Copied", 15), hint, 12);

    private Button Again()
    {
        var button = Parts.Lit(Parts.Icon("Rewrite", 15), 11, () => AsksAgain?.Invoke(), Text.Of("Try Again"));
        (button.Width, button.Height) = (24, 22);
        return button;
    }

    private static Button Small(string title, Action act)
    {
        var button = Parts.Lit(Parts.Words(title, 12), 11, act);
        System.Windows.Automation.AutomationProperties.SetName(button, title);
        (button.Height, button.Padding) = (22, new Thickness(9, 0, 9, 0));
        return button;
    }
}
