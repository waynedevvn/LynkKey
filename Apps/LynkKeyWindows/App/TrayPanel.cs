using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;

namespace LynkKey;

/// <summary>What the icon by the clock opens: what is switched often, in large controls.</summary>
internal sealed class TrayPanel : FloatingPanel
{
    private const double Wide = 300;

    private readonly Settings _settings;

    public event Action? OpensSettings, ReadsArea, ReadsCopied, Quits;
    public event Action<Tongue>? Switched;

    /// <param name="sample">In place of the user's settings, for the pictures.</param>
    public TrayPanel(bool? isVietnamese, bool hasEnglish, Settings? sample = null) : base(24, takesKeys: true)
    {
        _settings = sample ?? Settings.Load();
        var languages = Pair(
            Tongue("V", "Tiếng Việt", isVietnamese == true, true, () => Switch(LynkKey.Tongue.Vietnamese, InputSources.UseVietnamese())),
            Tongue("E", "English", isVietnamese == false, hasEnglish, () => Switch(LynkKey.Tongue.English, InputSources.UseEnglish())));
        var method = new Segments { Height = 30, FontSize = 12, Corner = new CornerRadius(15), PillCorner = new CornerRadius(15) };
        method.SetResourceReference(BackgroundProperty, "Fill");
        method.SetResourceReference(Segments.PartColorProperty, "PanelText");
        method.PartPadding = new Thickness(4, 0, 4, 0);
        AutomationProperties.SetName(method, Text.Of("Typing method"));
        // Simple Telex is for few and is chosen in the settings; one who uses it still sees what is on.
        if (_settings.TypingMethod == "simpleTelex")
            method.Offer(("Telex", "telex"), ("VNI", "vni"), (Text.Of("Simple Telex"), "simpleTelex"));
        else method.Offer(("Telex", "telex"), ("VNI", "vni"));
        method.Value = _settings.TypingMethod;
        method.SelectionChanged += (_, _) => Keep(() => _settings.TypingMethod = method.Value);

        var switches = new System.Windows.Controls.Primitives.UniformGrid { Rows = 1 };
        switches.Children.Add(Round("Mistakes", "Mistakes", _settings.PointsOutMistakes, isOn => _settings.PointsOutMistakes = isOn));
        // Without a service there is nobody to ask for these two.
        if (_settings.Service is not null)
        {
            switches.Children.Add(Round("NextWords", "Next Words", _settings.SuggestNext, isOn => _settings.SuggestNext = isOn));
            switches.Children.Add(Round("Rewrite", "In Chats", _settings.SuggestVersions, isOn => _settings.SuggestVersions = isOn));
        }
        switches.Children.Add(Round("Selection", "Selection", _settings.AiRefine, isOn => _settings.AiRefine = isOn));
        switches.Children.Add(Round("Translate", "Translate", _settings.OffersAnywhere, isOn => _settings.OffersAnywhere = isOn));
        var group = new Border { CornerRadius = new CornerRadius(18), Padding = new Thickness(4, 12, 4, 12), Child = switches };
        group.SetResourceReference(Border.BackgroundProperty, "Fill");

        var translations = Pair(
            Translation("Area", "Translate Area", () => ReadsArea?.Invoke()),
            Translation("Copied", "Copied Text", () => ReadsCopied?.Invoke()));

        var service = _settings.Service?["name"]?.GetValue<string>();
        var chevron = Parts.Icon("Next", 11, null, 3);
        (chevron.Margin, chevron.Opacity) = (new Thickness(8, 0, 0, 0), 0.4);
        var right = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Children = { Parts.Words(Text.Of("Settings"), 13, FontWeights.Medium, "Soft"), chevron },
        };
        var line = Parts.Sides(Labelled("Service", service ?? Text.Of("Add AI…")), right);
        line.Width = Wide - 24 - 10 - 40 - 28;
        var settings = Capsule(line, 40, () => { OpensSettings?.Invoke(); Leave(); });
        AutomationProperties.SetName(settings, Text.Of("Lynk Settings…"));
        var quit = Capsule(Parts.Icon("Quit", 17, null), 40, () => Quits?.Invoke());
        quit.Width = 40;
        AutomationProperties.SetName(quit, Text.Of("Quit Lynk Key"));
        quit.ToolTip = Text.Of("Quit Lynk Key");
        quit.Margin = new Thickness(10, 0, 0, 0);

        var all = Parts.Stack(languages, method, group, translations, Parts.Sides(settings, quit));
        foreach (var part in all.Children.OfType<FrameworkElement>().Skip(1)) part.Margin = new Thickness(0, 10, 0, 0);
        (all.Width, all.Margin) = (Wide - 24, new Thickness(12));
        Inside = all;
    }

    private bool Switch(Tongue tongue, bool isDone)
    {
        if (isDone) Switched?.Invoke(tongue);
        return isDone;
    }

    private void Keep(Action change)
    {
        change();
        _settings.Save();
    }

    private static System.Windows.Controls.Primitives.UniformGrid Row(params UIElement[] parts)
    {
        var row = new System.Windows.Controls.Primitives.UniformGrid { Rows = 1 };
        foreach (var part in parts) row.Children.Add(part);
        return row;
    }

    private static Grid Pair(UIElement left, UIElement right)
    {
        var pair = new Grid();
        pair.ColumnDefinitions.Add(new ColumnDefinition());
        pair.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(10) });
        pair.ColumnDefinitions.Add(new ColumnDefinition());
        Grid.SetColumn(right, 2);
        pair.Children.Add(left);
        pair.Children.Add(right);
        return pair;
    }

    private static StackPanel Labelled(string kind, string title)
    {
        var words = Parts.Words(title, 13, FontWeights.Medium);
        (words.Margin, words.MaxWidth) = (new Thickness(9, 0, 0, 0), 150);
        return new StackPanel { Orientation = Orientation.Horizontal, Children = { Parts.Icon(kind, 17), words } };
    }

    private Button Translation(string kind, string key, Action read)
    {
        var words = Parts.Words(Text.Of(key), 12.5, FontWeights.Medium);
        words.Margin = new Thickness(8, 0, 0, 0);
        var line = new StackPanel { Orientation = Orientation.Horizontal, Children = { Parts.Icon(kind, 17), words } };
        var button = Capsule(line, 42, () => { read(); Leave(); });
        AutomationProperties.SetName(button, Text.Of(key));
        return button;
    }

    private static Button Capsule(UIElement content, double height, Action act)
    {
        var button = Parts.Lit(content, height / 2, act);
        button.Height = height;
        button.SetResourceReference(BackgroundProperty, "Fill");
        return button;
    }

    /// <summary>A circle that is filled while it is on.</summary>
    private static Border Disc(double size, UIElement inside, bool isOn)
    {
        var disc = new Border { Width = size, Height = size, CornerRadius = new CornerRadius(size / 2), Child = inside };
        disc.SetResourceReference(Border.BackgroundProperty, isOn ? "Accent" : "Fill");
        return disc;
    }

    private readonly List<Action<string>> _languages = [];

    private Button Tongue(string letter, string name, bool isUsed, bool isThere, Func<bool> use)
    {
        var mark = Parts.Words(letter, 13, FontWeights.Bold);
        mark.HorizontalAlignment = HorizontalAlignment.Center;
        var disc = Disc(28, mark, isUsed);
        var words = Parts.Words(name, 13, FontWeights.SemiBold);
        words.Margin = new Thickness(9, 0, 0, 0);
        var button = Capsule(
            new StackPanel { Orientation = Orientation.Horizontal, Children = { disc, words } }, 48,
            () => { if (use()) foreach (var show in _languages) show(letter); });
        button.HorizontalContentAlignment = HorizontalAlignment.Left;
        (button.Padding, button.IsEnabled) = (new Thickness(10, 0, 10, 0), isThere);
        void paint(bool isOn)
        {
            disc.SetResourceReference(Border.BackgroundProperty, isOn ? "Accent" : "Fill");
            if (isOn) mark.Foreground = Brushes.White;
            else mark.SetResourceReference(TextBlock.ForegroundProperty, "Soft");
            AutomationProperties.SetName(button, name);
            AutomationProperties.SetItemStatus(button, isOn ? Text.Of("On") : Text.Of("Off"));
        }
        paint(isUsed);
        _languages.Add(chosen => paint(chosen == letter));
        return button;
    }

    private Button Round(string kind, string key, bool isOn, Action<bool> change)
    {
        var glyph = Parts.Icon(kind, 21, null);
        var disc = Disc(44, glyph, isOn);
        var words = Parts.Words(Text.Of(key), 11, FontWeights.Medium);
        (words.Margin, words.HorizontalAlignment) = (new Thickness(0, 6, 0, 0), HorizontalAlignment.Center);
        var button = new Button { Content = Parts.Stack(disc, words), HorizontalContentAlignment = HorizontalAlignment.Center };
        void paint()
        {
            disc.SetResourceReference(Border.BackgroundProperty, isOn ? "Accent" : "Fill");
            if (isOn) glyph.Foreground = Brushes.White;
            else glyph.SetResourceReference(Glyph.ForegroundProperty, "Soft");
            AutomationProperties.SetItemStatus(button, isOn ? Text.Of("On") : Text.Of("Off"));
        }
        button.SetResourceReference(StyleProperty, "LitStyle");
        button.Tag = new CornerRadius(12);
        AutomationProperties.SetName(button, Text.Of(key));
        button.Click += (_, _) =>
        {
            isOn = !isOn;
            Keep(() => change(isOn));
            paint();
        };
        paint();
        return button;
    }
}
