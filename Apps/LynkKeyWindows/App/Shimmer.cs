using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;

namespace LynkKey;

/// <summary>A soft light that runs over the text the AI works on, and once more over the new text. It is
/// what the Mac app shows where the app does not tell its font; clicks go through it.</summary>
internal sealed class Shimmer : FloatingPanel
{
    private static readonly Color Purple = Color.FromRgb(0xAF, 0x52, 0xDE);

    private Shimmer() : base(0, takesKeys: false)
    {
        HasSkin = false;
        IsHitTestVisible = false;
    }

    /// <summary>Upwards again and again, until the answer comes.</summary>
    public static Shimmer? Wait(Rect text) => Run(text, isWaiting: true, [Purple, Colors.White, Purple]);

    /// <summary>Once downwards.</summary>
    public static void Reveal(Rect text) => Run(text, isWaiting: false,
    [
        Color.FromRgb(0x0A, 0x7A, 0xFF), Purple, Color.FromRgb(0xFF, 0x2D, 0x55),
        Color.FromRgb(0xFF, 0x95, 0x00), Color.FromRgb(0xFF, 0xCC, 0x00),
    ]);

    /// <summary>Null when nothing is to move.</summary>
    /// <param name="text">In pixels of the screen; empty when the app does not tell.</param>
    private static Shimmer? Run(Rect text, bool isWaiting, Color[] colors)
    {
        if (Palette.MovesLess || text.IsEmpty || text.Width < 4 || text.Height < 4) return null;
        var scale = ScaleAt(text);
        text.Inflate(12 * scale, 4 * scale);
        var (width, height) = (text.Width / scale, text.Height / scale);
        var tall = Math.Max(46, Math.Min(height * 0.9, 150));
        var stops = new GradientStopCollection { new(Clear(colors[0]), 0) };
        for (var index = 0; index < colors.Length; index++)
        {
            var color = colors[index];
            color.A = 61;
            stops.Add(new GradientStop(color, (index + 1.0) / (colors.Length + 1)));
        }
        stops.Add(new GradientStop(Clear(colors[^1]), 1));
        var move = new TranslateTransform(0, -tall);
        var band = new Rectangle
        {
            Width = width, Height = tall, RenderTransform = move,
            // The first colour leads.
            Fill = isWaiting
                ? new LinearGradientBrush(stops, new Point(0, 0), new Point(0, 1))
                : new LinearGradientBrush(stops, new Point(0, 1), new Point(0, 0)),
        };
        Canvas.SetTop(band, 0);
        var fade = Math.Min(0.25, 14 / width);
        var shimmer = new Shimmer();
        shimmer.Inside = new Canvas
        {
            Width = width, Height = height, ClipToBounds = true, Children = { band },
            OpacityMask = new LinearGradientBrush(
                [new(Colors.Transparent, 0), new(Colors.Black, fade), new(Colors.Black, 1 - fade), new(Colors.Transparent, 1)],
                new Point(0, 0), new Point(1, 0)),
        };
        shimmer.Open(text, Standing.Over);
        var (from, to) = isWaiting ? (height, -tall) : (-tall, height);
        var run = new DoubleAnimation(from, to, TimeSpan.FromSeconds(isWaiting ? 1.15 : 0.7));
        if (isWaiting) run.RepeatBehavior = RepeatBehavior.Forever;
        else run.Completed += (_, _) => shimmer.Close();
        move.BeginAnimation(TranslateTransform.YProperty, run);
        return shimmer;
    }

    private static Color Clear(Color color) => Color.FromArgb(0, color.R, color.G, color.B);
}
