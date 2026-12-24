using System.Windows.Media;

namespace LynkKey;

/// <summary>The colours that tell the features apart: the system colours of the Mac app's tiles.</summary>
public static class Tiles
{
    public static Brush Purple { get; } = Of(0xC0, 0x3F, 0xD8);
    public static Brush Pink { get; } = Of(0xF0, 0x4A, 0x6E);
    public static Brush Orange { get; } = Of(0xF7, 0x8F, 0x1E);
    public static Brush Green { get; } = Of(0x4F, 0xBF, 0x5B);
    public static Brush Yellow { get; } = Of(0xE8, 0xB4, 0x0B);
    public static Brush Indigo { get; } = Of(0x5B, 0x57, 0xD9);
    public static Brush Blue { get; } = Of(0x3B, 0x82, 0xF6);
    public static Brush Teal { get; } = Of(0x2F, 0xB0, 0xBC);
    public static Brush Gray { get; } = Of(0x8E, 0x8E, 0x93);

    private static SolidColorBrush Of(byte red, byte green, byte blue)
    {
        var brush = new SolidColorBrush(Color.FromRgb(red, green, blue));
        brush.Freeze();
        return brush;
    }
}
