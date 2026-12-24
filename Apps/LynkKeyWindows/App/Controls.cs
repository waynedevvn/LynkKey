using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>A title, a line below it, and a control level with the middle of both; with a tile when
/// `Kind` names a glyph.</summary>
public sealed class SettingRow : ContentControl
{
    public static readonly DependencyProperty TitleProperty = Text(nameof(Title));
    public static readonly DependencyProperty DetailProperty = Text(nameof(Detail));
    public static readonly DependencyProperty KindProperty = Text(nameof(Kind));
    public static readonly DependencyProperty TileColorProperty = DependencyProperty.Register(
        nameof(TileColor), typeof(Brush), typeof(SettingRow));

    private static DependencyProperty Text(string name) => DependencyProperty.Register(
        name, typeof(string), typeof(SettingRow), new PropertyMetadata(""));

    public string Title { get => (string)GetValue(TitleProperty); set => SetValue(TitleProperty, value); }
    public string Detail { get => (string)GetValue(DetailProperty); set => SetValue(DetailProperty, value); }
    public string Kind { get => (string)GetValue(KindProperty); set => SetValue(KindProperty, value); }
    public Brush? TileColor { get => (Brush?)GetValue(TileColorProperty); set => SetValue(TileColorProperty, value); }
}

/// <summary>One key of a shortcut.</summary>
public sealed class Keycap : ContentControl;

/// <summary>One of a few, side by side; the chosen one is a pill that slides to it.</summary>
public sealed class Segments : ListBox
{
    public static readonly DependencyProperty PillColorProperty = Of<Brush>(nameof(PillColor));
    public static readonly DependencyProperty PartColorProperty = Of<Brush>(nameof(PartColor));
    public static readonly DependencyProperty ChosenColorProperty = Of<Brush>(nameof(ChosenColor));
    public static readonly DependencyProperty PartPaddingProperty = Of<Thickness>(nameof(PartPadding));
    public static readonly DependencyProperty CornerProperty = Of<CornerRadius>(nameof(Corner));
    public static readonly DependencyProperty PillCornerProperty = DependencyProperty.Register(
        nameof(PillCorner), typeof(CornerRadius), typeof(Segments), new PropertyMetadata(new CornerRadius(6)));

    private static DependencyProperty Of<T>(string name) =>
        DependencyProperty.Register(name, typeof(T), typeof(Segments));

    public Brush PillColor { get => (Brush)GetValue(PillColorProperty); set => SetValue(PillColorProperty, value); }
    public Brush PartColor { get => (Brush)GetValue(PartColorProperty); set => SetValue(PartColorProperty, value); }
    public Brush ChosenColor { get => (Brush)GetValue(ChosenColorProperty); set => SetValue(ChosenColorProperty, value); }
    public Thickness PartPadding { get => (Thickness)GetValue(PartPaddingProperty); set => SetValue(PartPaddingProperty, value); }
    public CornerRadius Corner { get => (CornerRadius)GetValue(CornerProperty); set => SetValue(CornerProperty, value); }
    public CornerRadius PillCorner { get => (CornerRadius)GetValue(PillCornerProperty); set => SetValue(PillCornerProperty, value); }

    private readonly TranslateTransform _place = new();
    private FrameworkElement? _pill;
    private bool _isPlaced;

    public Segments() => LayoutUpdated += (_, _) => { if (!_isPlaced) Slide(false); };

    /// <summary>What the chosen one stands for.</summary>
    public string Value
    {
        get => (SelectedItem as Choice)?.Value ?? "";
        set => SelectedItem = Items.OfType<Choice>().FirstOrDefault(one => one.Value == value);
    }

    public void Offer(params (string Name, string Value)[] choices)
    {
        foreach (var (name, value) in choices) Items.Add(new Choice(name, value));
    }

    public override void OnApplyTemplate()
    {
        base.OnApplyTemplate();
        _pill = GetTemplateChild("Pill") as FrameworkElement;
        if (_pill is not null) _pill.RenderTransform = _place;
        _isPlaced = false;
    }

    protected override void OnSelectionChanged(SelectionChangedEventArgs e)
    {
        base.OnSelectionChanged(e);
        if (_isPlaced) Slide(!Palette.MovesLess);
    }

    protected override void OnRenderSizeChanged(SizeChangedInfo info)
    {
        base.OnRenderSizeChanged(info);
        Slide(false);
    }

    private void Slide(bool isAnimated)
    {
        if (_pill?.Parent is not FrameworkElement holder) return;
        if (SelectedIndex < 0) { _pill.Visibility = Visibility.Hidden; return; }
        if (ItemContainerGenerator.ContainerFromIndex(SelectedIndex) is not FrameworkElement part
            || part.ActualWidth == 0) return;
        _pill.Visibility = Visibility.Visible;
        var left = part.TranslatePoint(default, holder).X;
        if (isAnimated)
        {
            _place.BeginAnimation(TranslateTransform.XProperty, Move(left));
            _pill.BeginAnimation(WidthProperty, Move(part.ActualWidth, _pill.ActualWidth));
        }
        else
        {
            _place.BeginAnimation(TranslateTransform.XProperty, null);
            _pill.BeginAnimation(WidthProperty, null);
            (_place.X, _pill.Width) = (left, part.ActualWidth);
        }
        _isPlaced = true;
    }

    private static DoubleAnimation Move(double to, double? from = null) =>
        new() { From = from, To = to, Duration = TimeSpan.FromSeconds(0.25), EasingFunction = new CubicEase() };
}

/// <summary>A name shown and what it stands for.</summary>
public sealed record Choice(string Name, string Value)
{
    public override string ToString() => Name;
}

/// <summary>Eight spokes that fade in turn, as the system's on the Mac.</summary>
public sealed class Spinner : FrameworkElement
{
    public static readonly DependencyProperty ForegroundProperty =
        TextElement.ForegroundProperty.AddOwner(typeof(Spinner), new FrameworkPropertyMetadata(
            Brushes.Gray, FrameworkPropertyMetadataOptions.AffectsRender));

    public Brush Foreground { get => (Brush)GetValue(ForegroundProperty); set => SetValue(ForegroundProperty, value); }

    private readonly DispatcherTimer _timer = new() { Interval = TimeSpan.FromMilliseconds(90) };
    private int _step;

    public Spinner()
    {
        _timer.Tick += (_, _) => { _step++; InvalidateVisual(); };
        IsVisibleChanged += (_, _) => _timer.IsEnabled = IsVisible;
        Unloaded += (_, _) => _timer.Stop();
    }

    protected override void OnRender(DrawingContext drawing)
    {
        const int spokes = 8;
        var half = Math.Min(ActualWidth, ActualHeight) / 2;
        var pen = new Pen(Foreground, half * 0.26)
        {
            StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round,
        };
        for (var spoke = 0; spoke < spokes; spoke++)
        {
            var age = ((_step - spoke) % spokes + spokes) % spokes;
            var angle = spoke * 2 * Math.PI / spokes;
            var way = new Vector(Math.Sin(angle), -Math.Cos(angle));
            var middle = new Point(half, half);
            drawing.PushOpacity(1 - age * 0.105);
            drawing.DrawLine(pen, middle + way * half * 0.48, middle + way * half * 0.86);
            drawing.Pop();
        }
    }
}
