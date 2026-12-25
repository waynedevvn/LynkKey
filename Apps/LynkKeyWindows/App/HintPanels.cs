using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace LynkKey;

/// <summary>What the panels of the hints share; the measures are those of WritingHintView and VersionsView on the
/// Mac.</summary>
internal static class HintParts
{
    /// <summary>For a mistake.</summary>
    public static StackPanel Title(Core.Mistake mistake) =>
        Title(mistake.IsSpelling ? "Lynk tidies spelling:" : "Lynk refines wording:");

    /// <summary>Tells whose panel this is, and what Lynk does in it: it comes by itself, over another app.</summary>
    public static StackPanel Title(string words)
    {
        var mark = Mark();
        mark.Margin = new Thickness(0, 0, 5, 0);
        return new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Children = { mark, Parts.Words(Text.Of(words), 11.5, color: "Soft") },
        };
    }

    /// <summary>The app's icon, as small as a letter.</summary>
    public static Image Mark()
    {
        var mark = new Image
        {
            Source = Icon, Width = 15, Height = 15, VerticalAlignment = VerticalAlignment.Center, IsHitTestVisible = false,
        };
        RenderOptions.SetBitmapScalingMode(mark, BitmapScalingMode.HighQuality);
        return mark;
    }

    private static readonly BitmapFrame Icon = BitmapFrame.Create(new Uri("pack://application:,,,/AppIcon.ico"));

    /// <summary>The name of a key, drawn as one.</summary>
    public static Border Key(string name)
    {
        var words = Parts.Words(name, 10, FontWeights.SemiBold, "Soft");
        var cap = new Border
        {
            Height = 16, CornerRadius = new CornerRadius(4), Padding = new Thickness(5, 0, 5, 0), Child = words,
            VerticalAlignment = VerticalAlignment.Center,
        };
        cap.SetResourceReference(Border.BackgroundProperty, "Fill");
        return cap;
    }

    public static Button Round(string title, double height, bool isMain, Action act)
    {
        var button = Parts.Lit(Parts.Words(title, 12, FontWeights.Medium), height / 2, act);
        AutomationProperties.SetName(button, title);
        (button.Height, button.Padding) = (height, new Thickness(12, 0, 12, 0));
        button.SetResourceReference(Control.BackgroundProperty, isMain ? "ControlDown" : "Fill");
        return button;
    }

    public static TextBlock Wrapped(string text, double size, FontWeight weight, string? color = null)
    {
        var words = Parts.Words(text, size, weight, color);
        words.TextWrapping = TextWrapping.Wrap;
        return words;
    }
}

/// <summary>The words that may come next, by the caret; Tab or a click takes them.</summary>
internal sealed class NextWordsPanel : FloatingPanel
{
    /// <param name="hasTab">Tab is Lynk Key's while this is shown.</param>
    public NextWordsPanel(string words, bool hasTab, Action take) : base(13, takesKeys: false)
    {
        var title = HintParts.Title("Lynk suggests:");
        title.Margin = new Thickness(0, 0, 7, 0);
        var line = new StackPanel { Orientation = Orientation.Horizontal, Children = { title, Parts.Words(words) } };
        if (hasTab)
        {
            var key = HintParts.Key("Tab");
            key.Margin = new Thickness(7, 0, 0, 0);
            line.Children.Add(key);
        }
        var button = Parts.Lit(line, 13, take);
        (button.Height, button.Padding) = (26, new Thickness(11, 0, hasTab ? 6 : 11, 0));
        AutomationProperties.SetName(button, words);
        Inside = button;
    }
}

/// <summary>Better ways to say the message being written (D48). The one Tab takes is lit, the first at the start; ↑ and
/// ↓ light another, and a click takes any of them.</summary>
internal sealed class VersionsPanel : FloatingPanel
{
    private const double Corner = 16, Wide = 360;

    private readonly StackPanel _rows = new() { Margin = new Thickness(7, 7, 7, 4) };
    private readonly string[] _versions;
    private readonly bool _hasKeys;
    private readonly Action<string> _choose;

    /// <param name="skip">Nothing more for this message.</param>
    /// <param name="turnOff">Nothing more in any chat.</param>
    public VersionsPanel(
        string[] versions, int chosen, bool hasKeys, bool hasArrows, Action<string> choose, Action skip, Action turnOff)
        : base(Corner, takesKeys: false)
    {
        (_versions, _hasKeys, _choose) = (versions, hasKeys, choose);
        Light(chosen);
        var bell = Parts.Icon("BellOff", 12, null);
        bell.SetResourceReference(Glyph.ForegroundProperty, "Soft");
        var left = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Children = { Quiet(hasKeys ? HintParts.Key("Esc") : null, Text.Of("Skip"), skip) },
        };
        if (hasArrows)
        {
            var arrows = HintParts.Key("↑↓");
            arrows.Margin = new Thickness(8, 0, 6, 0);
            left.Children.Add(arrows);
            left.Children.Add(Parts.Words(Text.Of("Choose"), 11.5, color: "Soft"));
        }
        var foot = Parts.Sides(left, Quiet(bell, Text.Of("Turn Off"), turnOff));
        foot.Margin = new Thickness(7, 5, 7, 5);
        var title = HintParts.Title("Lynk polishes:");
        title.Margin = new Thickness(18, 11, 18, 0);
        var all = Parts.Stack(title, _rows, Parts.Line(default), foot);
        all.Width = Wide;
        Inside = all;
    }

    /// <summary>Marks the one that Tab takes.</summary>
    public void Light(int chosen)
    {
        _rows.Children.Clear();
        for (var index = 0; index < _versions.Length; index++)
        {
            if (index > 0) _rows.Children.Add(Parts.Line(new Thickness(11, 0, 11, 3)));
            var row = Row(_versions[index], index == chosen, _hasKeys, _choose);
            row.Margin = new Thickness(0, 0, 0, 3);
            _rows.Children.Add(row);
        }
    }

    private static Grid Row(string version, bool isChosen, bool hasKeys, Action<string> choose)
    {
        const double line = 19;
        var words = HintParts.Wrapped(version, 13.5, isChosen ? FontWeights.Medium : FontWeights.Normal);
        (words.LineHeight, words.MaxHeight) = (line, 4 * line);
        FrameworkElement content = words;
        if (isChosen && hasKeys)
        {
            var key = HintParts.Key("Tab");
            (key.Margin, key.VerticalAlignment) = (new Thickness(10, 2, 0, 0), VerticalAlignment.Top);
            content = Parts.Sides(words, key);
        }
        var button = Parts.Lit(content, Corner - 7, () => choose(version));
        (button.Padding, button.HorizontalContentAlignment) = (new Thickness(11, 8, 11, 8), HorizontalAlignment.Stretch);
        AutomationProperties.SetName(button, version);
        var row = new Grid();
        if (isChosen)
        {
            var light = new Border { CornerRadius = new CornerRadius(Corner - 7), Opacity = 0.2 };
            light.SetResourceReference(Border.BackgroundProperty, "Accent");
            row.Children.Add(light);
        }
        row.Children.Add(button);
        return row;
    }

    /// <summary>What is wanted less often than the versions, and looks it.</summary>
    private static Button Quiet(FrameworkElement? icon, string title, Action act)
    {
        var words = Parts.Words(title, 11.5, color: "Soft");
        var line = new StackPanel { Orientation = Orientation.Horizontal };
        if (icon is not null)
        {
            icon.Margin = new Thickness(0, 0, 6, 0);
            line.Children.Add(icon);
        }
        line.Children.Add(words);
        var button = Parts.Lit(line, 7, act);
        (button.Height, button.Padding, button.HorizontalAlignment) = (24, new Thickness(8, 0, 8, 0), HorizontalAlignment.Left);
        AutomationProperties.SetName(button, title);
        return button;
    }
}

/// <summary>Asked once in each chat app, before anything there is read by itself (D48).</summary>
internal sealed class ChatQuestionPanel : FloatingPanel
{
    public ChatQuestionPanel(string app, string service, Action<bool> answer) : base(14, takesKeys: false)
    {
        var note = HintParts.Wrapped(
            Text.Of("When you pause, your message and the chat above go to %@.", service), 12, FontWeights.Normal, "Soft");
        note.Margin = new Thickness(0, 3, 0, 10);
        var no = HintParts.Round(Text.Of("No"), 24, isMain: false, () => answer(false));
        no.Margin = new Thickness(0, 0, 6, 0);
        var buttons = new StackPanel
        {
            Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right,
            Children = { no, HintParts.Round(Text.Of("Turn On"), 24, isMain: true, () => answer(true)) },
        };
        var mark = HintParts.Mark();
        (mark.Margin, mark.VerticalAlignment) = (new Thickness(0, 1, 6, 0), VerticalAlignment.Top);
        DockPanel.SetDock(mark, Dock.Left);
        var title = new DockPanel
        {
            Children = { mark, HintParts.Wrapped(Text.Of("Suggest better ways to say it in %@?", app), 13, FontWeights.SemiBold) },
        };
        var all = Parts.Stack(title, note, buttons);
        (all.Width, all.Margin) = (292, new Thickness(14));
        Inside = all;
    }
}

/// <summary>At the icon by the clock, once the user has turned the suggestions off where they appear: the way
/// back.</summary>
internal sealed class ChatsAreOffPanel : FloatingPanel
{
    public ChatsAreOffPanel(Action turnOn) : base(18, takesKeys: false)
    {
        var bell = Parts.Icon("BellOff", 17, null);
        bell.SetResourceReference(Glyph.ForegroundProperty, "Soft");
        var disc = new Border { Width = 32, Height = 32, CornerRadius = new CornerRadius(16), Child = bell };
        disc.SetResourceReference(Border.BackgroundProperty, "Fill");
        // Windows may keep the icon in its drawer, so nothing is said of clicking it.
        var detail = Parts.Words(Text.Of("Turn them on in Lynk Key."), 11.5, color: "Soft");
        detail.Margin = new Thickness(0, 2, 0, 0);
        var words = Parts.Stack(Parts.Words(Text.Of("Chat suggestions are off"), 13, FontWeights.SemiBold), detail);
        words.Margin = new Thickness(11, 0, 11, 0);
        var button = HintParts.Round(Text.Of("Turn On"), 26, isMain: false, () => { turnOn(); Leave(); });
        button.VerticalAlignment = VerticalAlignment.Center;
        Inside = new StackPanel
        {
            Orientation = Orientation.Horizontal, Margin = new Thickness(13, 12, 14, 12), Children = { disc, words, button },
        };
    }
}
