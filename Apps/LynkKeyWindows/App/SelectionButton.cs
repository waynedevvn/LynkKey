using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Shapes;

namespace LynkKey;

/// <summary>The round button beside text the user has just selected.</summary>
internal sealed class SelectionButton : FloatingPanel
{
    private const double Size = 26;

    /// <param name="isWritten">In text the user writes; else it is only read.</param>
    public SelectionButton(bool isWritten, Action act) : base(Size / 2, takesKeys: false)
    {
        var disc = new Ellipse
        {
            Stroke = new SolidColorBrush(Color.FromArgb(77, 255, 255, 255)),
            Effect = new DropShadowEffect { BlurRadius = 7, ShadowDepth = 1, Direction = 270, Opacity = 0.35 },
        };
        disc.SetResourceReference(Shape.FillProperty, "Accent");
        FrameworkElement mark = isWritten
            ? new Path
            {
                // Two four-pointed stars.
                Data = Geometry.Parse(
                    "M 10 4 C 10.7 9 12 10.3 17 11 C 12 11.7 10.7 13 10 18 C 9.3 13 8 11.7 3 11 C 8 10.3 9.3 9 10 4 Z "
                    + "M 18 14 C 18.3 16.6 18.9 17.2 21.4 17.5 C 18.9 17.8 18.3 18.4 18 21 C 17.7 18.4 17.1 17.8 14.6 17.5 C 17.1 17.2 17.7 16.6 18 14 Z"),
                Fill = Brushes.White, Stretch = Stretch.Uniform, Width = 15, Height = 15,
            }
            : new Glyph { Kind = "Translate", Foreground = Brushes.White, Weight = 2.4, Width = 15, Height = 15 };
        var name = Text.Of(isWritten ? "Help with selected text" : "Translate what I select");
        var light = new Ellipse { Fill = Brushes.White, Opacity = 0 };
        var button = Parts.Lit(new Grid { Width = Size, Height = Size, Children = { disc, light, mark } }, Size / 2, act, name);
        button.MouseEnter += (_, _) => light.Opacity = 0.16;
        button.MouseLeave += (_, _) => light.Opacity = 0;
        Inside = button;
        HasSkin = false;
    }
}
