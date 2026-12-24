using System.Windows;
using System.Windows.Media;
using Microsoft.Win32;
using Windows.UI.ViewManagement;

namespace LynkKey;

/// <summary>The colours of the windows and panels, light or dark as Windows is. XAML takes them by name,
/// so that all of it follows when the user changes Windows.</summary>
public static class Palette
{
    /// <summary>Set for the pictures of the windows; else null.</summary>
    public static bool? Forced { get; set; }

    public static bool IsDark => Forced ?? Registry.GetValue(
        @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
        "AppsUseLightTheme", 1) is 0;

    /// <summary>Windows is set to move less.</summary>
    public static bool MovesLess => !SystemParameters.ClientAreaAnimation;

    public static event Action? Changed;

    public static void Follow()
    {
        Use();
        SystemEvents.UserPreferenceChanged += (_, _) => Application.Current?.Dispatcher.BeginInvoke(Use);
    }

    public static void Use()
    {
        var dark = IsDark;
        var accent = Accent(dark);
        var ink = dark ? Colors.White : Colors.Black;
        Set("Page", dark ? Color.FromRgb(0x23, 0x23, 0x23) : Colors.White);
        Set("Text", ink, dark ? 0.84 : 0.85);
        Set("Soft", ink, dark ? 0.55 : 0.5);
        Set("Faint", ink, 0.3);
        Set("Card", ink, dark ? 0.035 : 0.034);
        Set("Line", ink, dark ? 0.08 : 0.07);
        Set("Control", ink, dark ? 0.1 : 0.09);
        Set("ControlOver", ink, dark ? 0.15 : 0.13);
        Set("ControlDown", ink, dark ? 0.2 : 0.18);
        Set("TabBar", dark ? Color.FromRgb(0x17, 0x17, 0x17) : Color.FromRgb(0xF5, 0xF5, 0xF5));
        Set("TabBarEdge", ink, dark ? 0.1 : 0.03);
        Set("Accent", accent);
        Set("Selected", accent, 0.35);
        Set("Knob", dark ? Color.FromRgb(0xE4, 0xEC, 0xFA) : Colors.White);
        Set("Sheet", dark ? Color.FromRgb(0x2A, 0x2A, 0x2A) : Colors.White);
        // Of the panels, which stand on a blurred picture of what is behind them.
        Set("PanelText", ink, dark ? 0.9 : 0.87);
        Set("Toast", dark ? Color.FromRgb(0x3A, 0x3A, 0x3C) : Colors.White);
        Set("PanelLine", ink, dark ? 0.16 : 0.13);
        Set("PanelShade", dark ? Color.FromRgb(0x1E, 0x1E, 0x1E) : Colors.White, dark ? 0.76 : 0.72);
        Set("PanelEdge", Colors.Black, dark ? 0.7 : 0.2);
        Set("Fill", ink, dark ? 0.1 : 0.075);
        Set("Lit", ink, 0.05);
        Set("LitDown", ink, 0.1);
        double[] rim = dark ? [0.42, 0.16, 0.28] : [0.95, 0.5, 0.8];
        Put("PanelRim", new LinearGradientBrush(
            [new(White(rim[0]), 0), new(White(rim[1]), 0.5), new(White(rim[2]), 1)],
            new Point(0, 0), new Point(1, 1)));
        Changed?.Invoke();
    }

    private static Color White(double share) => Color.FromScRgb((float)share, 1, 1, 1);

    /// <summary>The one of Windows; its lighter shade on dark, as Windows itself uses there.</summary>
    private static Color Accent(bool isDark)
    {
        var accent = Forced is null
            ? isDark ? OfWindows(UIColorType.AccentLight1) : OfWindows(UIColorType.Accent)
            : isDark ? Color.FromRgb(0x10, 0x7D, 0xFF) : Color.FromRgb(0x09, 0x76, 0xF9);
        return accent.A == 0 ? Color.FromRgb(0x09, 0x76, 0xF9) : accent;
    }

    private static Color OfWindows(UIColorType kind)
    {
        try
        {
            var color = new UISettings().GetColorValue(kind);
            return Color.FromArgb(color.A, color.R, color.G, color.B);
        }
        catch (Exception) { return default; }
    }

    private static void Set(string name, Color color, double share = 1)
    {
        color.A = (byte)Math.Round(255 * share);
        Put(name, new SolidColorBrush(color));
    }

    private static void Put(string name, Brush brush)
    {
        brush.Freeze();
        Application.Current.Resources[name] = brush;
    }
}
