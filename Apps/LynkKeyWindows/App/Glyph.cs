using System.Globalization;
using System.Windows;
using System.Windows.Documents;
using System.Windows.Media;

namespace LynkKey;

/// <summary>Lynk Key's own icons, with the lines of the Mac app's (LynkGlyph.swift): one round stroke of
/// even weight in a 24-unit square, with one accent in the accent colour.</summary>
public sealed class Glyph : FrameworkElement
{
    public static readonly DependencyProperty KindProperty = DependencyProperty.Register(
        nameof(Kind), typeof(string), typeof(Glyph),
        new FrameworkPropertyMetadata("", FrameworkPropertyMetadataOptions.AffectsRender));
    public static readonly DependencyProperty AccentProperty = DependencyProperty.Register(
        nameof(Accent), typeof(Brush), typeof(Glyph),
        new FrameworkPropertyMetadata(null, FrameworkPropertyMetadataOptions.AffectsRender));
    public static readonly DependencyProperty WeightProperty = DependencyProperty.Register(
        nameof(Weight), typeof(double), typeof(Glyph),
        new FrameworkPropertyMetadata(2.0, FrameworkPropertyMetadataOptions.AffectsRender));
    public static readonly DependencyProperty ForegroundProperty =
        TextElement.ForegroundProperty.AddOwner(typeof(Glyph), new FrameworkPropertyMetadata(
            Brushes.Black, FrameworkPropertyMetadataOptions.Inherits | FrameworkPropertyMetadataOptions.AffectsRender));

    public string Kind { get => (string)GetValue(KindProperty); set => SetValue(KindProperty, value); }

    /// <summary>Of the accent; null for the colour of the rest, on a filled background.</summary>
    public Brush? Accent { get => (Brush?)GetValue(AccentProperty); set => SetValue(AccentProperty, value); }

    /// <summary>Of the stroke, in units.</summary>
    public double Weight { get => (double)GetValue(WeightProperty); set => SetValue(WeightProperty, value); }

    public Brush Foreground
    {
        get => (Brush)GetValue(ForegroundProperty);
        set => SetValue(ForegroundProperty, value);
    }

    private static readonly Dictionary<string, Geometry> Shapes = [];

    protected override void OnRender(DrawingContext drawing)
    {
        if (!Lines.TryGetValue(Kind, out var lines)) return;
        var scale = Math.Min(ActualWidth, ActualHeight) / 24;
        if (scale <= 0) return;
        drawing.PushTransform(new ScaleTransform(scale, scale));
        drawing.DrawGeometry(null, Pen(Foreground), Shape(lines.Main));
        drawing.DrawGeometry(null, Pen(Accent ?? Foreground), Shape(lines.Accent));
        drawing.Pop();
    }

    private Pen Pen(Brush brush) => new(brush, Weight)
    {
        StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round,
    };

    /// <summary>"M x y", "L x y" and "C x1 y1 x2 y2 x y" as in every path, "O x y r" (a circle) and
    /// "R x y w h r" (a rounded rectangle).</summary>
    private static Geometry Shape(string commands)
    {
        if (Shapes.TryGetValue(commands, out var known)) return known;
        var words = new Queue<string>(commands.Split([' '], StringSplitOptions.RemoveEmptyEntries));
        double number() => double.Parse(words.Dequeue(), CultureInfo.InvariantCulture);
        Point point() => new(number(), number());
        var all = new GeometryGroup();
        var path = new PathGeometry();
        PathFigure? figure = null;
        while (words.TryDequeue(out var command))
        {
            switch (command)
            {
                case "M":
                    figure = new PathFigure { StartPoint = point(), IsFilled = false };
                    path.Figures.Add(figure);
                    break;
                case "L": figure!.Segments.Add(new LineSegment(point(), true)); break;
                case "C": figure!.Segments.Add(new BezierSegment(point(), point(), point(), true)); break;
                case "O":
                    var center = point();
                    var radius = number();
                    all.Children.Add(new EllipseGeometry(center, radius, radius));
                    break;
                case "R":
                    var corner = point();
                    var size = new Size(number(), number());
                    var round = number();
                    all.Children.Add(new RectangleGeometry(new Rect(corner, size), round, round));
                    break;
            }
        }
        all.Children.Add(path);
        all.Freeze();
        return Shapes[commands] = all;
    }

    private static readonly Dictionary<string, (string Main, string Accent)> Lines = new()
    {
        ["Mistakes"] = (
            "M 8 19 L 5 21 L 5 17.4 C 3.7 16.6 3 15.3 3 13.8 L 3 8 C 3 5.8 4.8 4 7 4 L 17 4 C 19.2 4 21 5.8 21 8 L 21 13.8 C 21 16.7 19.2 18 17 18 L 9.5 18",
            "M 8.5 11.2 L 11 13.6 L 15.6 8.6"),
        ["NextWords"] = (
            "M 7 4 L 7 20 M 4.5 4 L 9.5 4 M 4.5 20 L 9.5 20",
            "M 13 12 L 13.01 12 M 17 12 L 17.01 12 M 21 12 L 21.01 12"),
        ["Selection"] = (
            "M 4 6 L 11 6 M 4 12 L 13 12 M 4 18 L 17 18",
            "M 18 3 C 18.4 6 19.2 6.8 22 7.2 C 19.2 7.6 18.4 8.4 18 11.4 C 17.6 8.4 16.8 7.6 14 7.2 C 16.8 6.8 17.6 6 18 3"),
        ["Rewrite"] = (
            "M 20 12 C 20 16.4 16.4 20 12 20 C 8.6 20 5.7 17.9 4.6 15 M 4 12 C 4 7.6 7.6 4 12 4 C 14.9 4 17.4 5.5 18.8 7.8 M 19.4 4 L 19 8 L 15 7.8",
            "M 9.6 14.4 L 10 12.4 L 13.6 8.8 L 15.2 10.4 L 11.6 14 L 9.6 14.4"),
        ["Friendly"] = (
            "O 12 12 8.6 M 9 9.6 L 9.01 9.6 M 15 9.6 L 15.01 9.6",
            "M 8.4 13.6 C 9.4 16.6 14.6 16.6 15.6 13.6"),
        ["Formal"] = (
            "R 3.4 7.4 17.2 12 3 M 8.8 7.2 L 8.8 6 C 8.8 4.8 9.6 4 10.8 4 L 13.2 4 C 14.4 4 15.2 4.8 15.2 6 L 15.2 7.2",
            "M 3.8 12.6 C 8 14.6 16 14.6 20.2 12.6"),
        ["Natural"] = (
            "M 5 19 C 4 10 10 4.4 20 4.4 C 20.4 14 15 19.6 7.4 17.6",
            "M 5 19.6 C 7 15 10 12 14 10"),
        ["Concise"] = (
            "M 4 10.6 L 20 10.6 M 4 14.4 L 20 14.4",
            "M 9.6 4 L 12 6.6 L 14.4 4 M 9.6 21 L 12 18.4 L 14.4 21"),
        ["Expand"] = (
            "M 4 5 L 20 5 M 4 9.6 L 20 9.6 M 4 14.2 L 11 14.2",
            "M 17 13.4 L 17 20 M 14.2 17.4 L 17 20.2 L 19.8 17.4"),
        ["Summary"] = (
            "M 4 5 L 20 5 M 4 9 L 20 9 M 4 13 L 14 13",
            "M 4 19 L 20 19"),
        ["KeyPoints"] = (
            "M 10 6 L 20 6 M 10 12 L 20 12 M 10 18 L 20 18",
            "M 5 6 L 5.01 6 M 5 12 L 5.01 12 M 5 18 L 5.01 18"),
        ["Reply"] = (
            "M 11 18 L 9.6 18 L 6 20.6 L 6 17.6 C 4.6 17 4 15.8 4 14.2 L 4 8 C 4 5.8 5.8 4 8 4 L 16 4 C 18.2 4 20 5.8 20 8 L 20 10",
            "M 16.6 13 L 13.6 16 L 16.6 19 M 13.8 16 L 18 16 C 19.8 16 21 17.2 21 19"),
        ["More"] = (
            "O 12 12 8.6",
            "M 8.2 12 L 8.21 12 M 12 12 L 12.01 12 M 15.8 12 L 15.81 12"),
        ["Area"] = (
            "M 4 8.4 L 4 7 C 4 5.3 5.3 4 7 4 L 8.4 4 M 15.6 4 L 17 4 C 18.7 4 20 5.3 20 7 L 20 8.4 M 20 15.6 L 20 17 C 20 18.7 18.7 20 17 20 L 15.6 20 M 8.4 20 L 7 20 C 5.3 20 4 18.7 4 17 L 4 15.6",
            "M 8.4 10.2 L 15.6 10.2 M 8.4 14 L 13 14"),
        ["Copied"] = (
            "R 8.4 8.4 11.6 11.6 3",
            "M 5 15 C 4.3 14.6 4 14 4 13.200 L 4 7 C 4 5.3 5.3 4 7 4 L 13.200 4 C 14 4 14.6 4.3 15 5"),
        ["Compose"] = (
            "M 12 5 L 7.4 5 C 5.4 5 4 6.4 4 8.4 L 4 16.6 C 4 18.6 5.4 20 7.4 20 L 15.6 20 C 17.6 20 19 18.6 19 16.6 L 19 12",
            "M 10 14 L 10.6 11 L 18 3.6 L 20.4 6 L 13 13.4 L 10 14"),
        ["Reader"] = (
            "M 2.6 12 C 6.6 4.8 17.4 4.8 21.4 12 C 17.4 19.2 6.6 19.2 2.6 12",
            "O 12 12 2.8"),
        ["Translate"] = (
            "M 3 6 L 13 6 M 8 4 L 8 6 M 11 6 C 10 10 7 13 3.6 14.4 M 5.4 9 C 6.6 11.6 9 13.6 11.6 14.4",
            "M 12.4 20.4 L 16.6 10.6 L 20.8 20.4 M 14 17 L 19.2 17"),
        ["OtherWords"] = (
            "M 4 8.4 L 19.4 8.4 M 16 5 L 19.6 8.4 L 16 11.8",
            "M 20 15.8 L 4.6 15.8 M 8 12.4 L 4.4 15.8 L 8 19.2"),
        ["Key"] = (
            "O 8 15.6 4.4 M 11.2 12.4 L 19.6 4",
            "M 16 7.6 L 19 10.6"),
        ["Address"] = (
            "M 10 14 C 8 12 8 9.6 9.8 7.8 L 12.6 5 C 14.4 3.2 17 3.2 18.8 5 C 20.6 6.8 20.6 9.4 18.8 11.2 L 17.4 12.6",
            "M 14 10 C 16 12 16 14.4 14.2 16.2 L 11.4 19 C 9.6 20.8 7 20.8 5.2 19 C 3.4 17.2 3.4 14.6 5.2 12.8 L 6.6 11.4"),
        ["Model"] = (
            "M 12 3 L 20 7.4 L 20 16.6 L 12 21 L 4 16.6 L 4 7.4 L 12 3",
            "M 4.4 7.6 L 12 11.8 L 19.6 7.6 M 12 11.8 L 12 20.6"),
        ["Service"] = (
            "M 13 3 L 5 13.4 L 11.4 13.4",
            "M 11.4 13.4 L 11 21 L 19 10.6 L 12.6 10.6"),
        ["Person"] = (
            "O 10 8 4 M 3 20 C 3.6 15.6 6.4 14 10 14 C 12 14 13.8 14.5 15 15.6",
            "M 17 5 L 17 8 M 20.6 5 L 20.6 8"),
        ["Words"] = (
            "M 12 6.6 C 9.6 5 6.6 4.6 3.6 5 L 3.6 18 C 6.6 17.6 9.6 18 12 19.6 C 14.4 18 17.4 17.6 20.4 18 L 20.4 5 C 17.4 4.6 14.4 5 12 6.6",
            "M 12 6.6 L 12 19.4"),
        ["Home"] = (
            "R 2.8 6 18.4 12 3 M 8 14.6 L 16 14.6",
            "M 7 10 L 7.01 10 M 12 10 L 12.01 10 M 17 10 L 17.01 10"),
        ["Advanced"] = (
            "M 4 7.6 L 11 7.6 M 17.4 7.6 L 20 7.6 M 4 16.4 L 6.6 16.4 M 13 16.4 L 20 16.4",
            "O 14.2 7.6 2.8 O 9.8 16.4 2.8"),
        // In place of the system's symbols on the Mac.
        ["Close"] = ("M 6 6 L 18 18 M 18 6 L 6 18", ""),
        ["Next"] = ("M 9 5 L 16 12 L 9 19", ""),
        ["Choices"] = ("M 6 9 L 12 3 L 18 9 M 6 15 L 12 21 L 18 15", ""),
        ["Minimize"] = ("M 5 12 L 19 12", ""),
        ["Up"] = ("M 12 19 L 12 5.5 M 6 11.4 L 12 5.4 L 18 11.4", ""),
        ["Check"] = ("M 5 12.6 L 10 17.4 L 19 7", ""),
        ["Plus"] = ("", "M 12 5 L 12 19 M 5 12 L 19 12"),
        ["CheckAll"] = ("M 4 6 L 20 6 M 4 11.4 L 14 11.4 M 4 16.8 L 9 16.8", "M 13 17 L 16 20 L 21 13.6"),
        ["Mark"] = ("M 12 5 L 12 13.4 M 12 18.6 L 12.01 18.6", ""),
        ["Undo"] = ("M 5 9 L 14 9 C 17.4 9 20 11.4 20 14.4 C 20 17.4 17.4 19.8 14 19.8 L 9 19.8", "M 9 4.6 L 4.6 9 L 9 13.4"),
        ["Redo"] = ("M 19 9 L 10 9 C 6.6 9 4 11.4 4 14.4 C 4 17.4 6.6 19.8 10 19.8 L 15 19.8", "M 15 4.6 L 19.4 9 L 15 13.4"),
        ["Again"] = ("M 19.6 12 C 19.6 16.4 16.2 19.8 12 19.8 C 7.8 19.8 4.4 16.4 4.4 12 C 4.4 7.6 7.8 4.2 12 4.2 C 14.8 4.2 17.2 5.6 18.6 7.8", "M 19.4 3.6 L 19.4 8.4 L 14.6 8.4"),
        ["Copy"] = ("R 8.6 8.6 11.4 11.4 2.6 M 5.4 15.4 C 4.4 15.2 4 14.4 4 13.4 L 4 6.6 C 4 5 5 4 6.6 4 L 13.4 4 C 14.4 4 15.2 4.4 15.4 5.4", ""),
        ["Quit"] = ("M 7.4 6.4 C 5.4 7.8 4 10.2 4 12.8 C 4 17.2 7.6 20.8 12 20.8 C 16.4 20.8 20 17.2 20 12.8 C 20 10.2 18.6 7.8 16.6 6.4", "M 12 3 L 12 11"),
        ["BellOff"] = (
            "M 6.6 10 C 6.6 6.6 8.8 4.4 12 4.4 C 15.2 4.4 17.4 6.6 17.4 10 C 17.4 13.6 19 14.8 19 16.4 L 5 16.4 C 5 14.8 6.6 13.6 6.6 10 "
            + "M 10.2 19.8 C 11 20.6 13 20.6 13.8 19.8 M 4 4 L 20 20.4", ""),
        ["Tone"] = ("M 4 10 L 4 14 M 8 7 L 8 17 M 16 7 L 16 17 M 20 10 L 20 14", "M 12 4 L 12 20"),
        ["Unclear"] = ("O 12 12 8.6", "M 9.6 9.8 C 9.8 6.8 14.4 7 14.4 10 C 14.4 11.8 12 12 12 13.8 M 12 16.8 L 12.01 16.8"),
        ["Taken"] = ("O 12 12 8.6", "M 8.4 12.4 L 11 15 L 15.6 9.4"),
        ["Better"] = ("M 9 17 C 9 14.6 6 13.4 6 9.4 C 6 6 8.6 3.6 12 3.6 C 15.4 3.6 18 6 18 9.4 C 18 13.4 15 14.6 15 17 L 9 17", "M 10 20.6 L 14 20.6"),
    };
}
