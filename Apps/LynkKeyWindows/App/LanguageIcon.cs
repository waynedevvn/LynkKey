using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Threading;
using Microsoft.Win32;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>Keeps the icon by the clock on the language in use, as on the Mac (D2): V, E, or the mark of the
/// app while another keyboard is, or while Windows tells the language beside it.</summary>
internal sealed partial class LanguageIcon : IDisposable
{
    private readonly Forms.NotifyIcon _icon;
    private readonly System.Drawing.Icon _mark;
    // Windows tells no other process of a change of the language.
    private readonly DispatcherTimer _glance = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private (Tongue Tongue, bool IsDark, int Size)? _shown;
    /// <summary>The settings, the keyboards and the place of the icon change seldom: every so many looks.</summary>
    private const int Seldom = 12;
    private int _looks;
    private bool _tells;

    /// <summary>Of the app the user is in; what it was while the taskbar or Lynk Key itself is in front.</summary>
    public Tongue Tongue { get; private set; } = Tongue.Other;

    public LanguageIcon(Forms.NotifyIcon icon)
    {
        (_icon, _mark) = (icon, icon.Icon!);
        _glance.Tick += (_, _) => Look();
        _glance.Start();
        Look();
    }

    public void Dispose()
    {
        _glance.Stop();
        _mark.Dispose();
    }

    private void Look()
    {
        Tongue = InputSources.InFront() ?? Tongue;
        if (_looks++ % Seldom == 0) _tells = SystemIndicator.Follow();
        var now = (_tells ? Tongue : Tongue.Other, IsTaskbarDark, Forms.SystemInformation.SmallIconSize.Width);
        if (now == _shown) return;
        _shown = now;
        var old = _icon.Icon;
        _icon.Icon = Letter(now.Item1) is { } letter ? Draw(letter, now.IsTaskbarDark, now.Width) : _mark;
        _icon.Text = now.Item1 switch
        {
            Tongue.Vietnamese => "Lynk Key: Tiếng Việt",
            Tongue.English => "Lynk Key: English",
            _ => "Lynk Key",
        };
        if (old != _mark) old?.Dispose();
    }

    private static string? Letter(Tongue tongue) =>
        tongue switch { Tongue.Vietnamese => "V", Tongue.English => "E", _ => null };

    // Not the setting of the apps: the taskbar has its own.
    private static bool IsTaskbarDark => Registry.GetValue(
        @"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
        "SystemUsesLightTheme", 0) is not 1;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DestroyIcon(IntPtr icon);

    private static System.Drawing.Icon Draw(string letter, bool isDark, int size)
    {
        using var picture = Picture(letter, isDark, size);
        var handle = picture.GetHicon();
        try
        {
            // A copy of its own: the one of the handle does not outlive it.
            using var icon = System.Drawing.Icon.FromHandle(handle);
            return (System.Drawing.Icon)icon.Clone();
        }
        finally { DestroyIcon(handle); }
    }

    /// <summary>A letter cut out of a key.</summary>
    public static System.Drawing.Bitmap Picture(string letter, bool isDark, int size)
    {
        var picture = new System.Drawing.Bitmap(size, size, PixelFormat.Format32bppArgb);
        using var drawing = System.Drawing.Graphics.FromImage(picture);
        drawing.SmoothingMode = SmoothingMode.AntiAlias;
        drawing.PixelOffsetMode = PixelOffsetMode.HighQuality;
        using var text = new GraphicsPath();
        using var family = new System.Drawing.FontFamily("Segoe UI");
        text.AddString(
            letter, family, (int)System.Drawing.FontStyle.Bold, size * 0.86f, System.Drawing.PointF.Empty,
            System.Drawing.StringFormat.GenericTypographic);
        var box = text.GetBounds();
        using (var middle = new Matrix())
        {
            middle.Translate((size - box.Width) / 2 - box.X, (size - box.Height) / 2 - box.Y);
            text.Transform(middle);
        }
        using var key = new GraphicsPath(FillMode.Alternate);
        var corner = size * 0.5f;
        key.AddArc(0, 0, corner, corner, 180, 90);
        key.AddArc(size - corner, 0, corner, corner, 270, 90);
        key.AddArc(size - corner, size - corner, corner, corner, 0, 90);
        key.AddArc(0, size - corner, corner, corner, 90, 90);
        key.CloseFigure();
        key.AddPath(text, false);
        using var ink = new System.Drawing.SolidBrush(isDark ? System.Drawing.Color.White : System.Drawing.Color.Black);
        drawing.FillPath(ink, key);
        return picture;
    }

    /// <summary>Both letters at the sizes of the taskbar, on its two colours, for the pictures.</summary>
    public static void Save(string path)
    {
        using var sheet = new System.Drawing.Bitmap(320, 112);
        using (var drawing = System.Drawing.Graphics.FromImage(sheet))
            foreach (var isDark in new[] { true, false })
            {
                var top = isDark ? 0 : 56;
                using var ground = new System.Drawing.SolidBrush(System.Drawing.ColorTranslator.FromHtml(isDark ? "#1C1C1C" : "#EEEEEE"));
                drawing.FillRectangle(ground, 0, top, sheet.Width, 56);
                var x = 16;
                foreach (var size in new[] { 16, 20, 24, 32 })
                    foreach (var letter in new[] { "V", "E" })
                    {
                        using var one = Picture(letter, isDark, size);
                        drawing.DrawImageUnscaled(one, x, top + (56 - size) / 2);
                        x += size + 12;
                    }
            }
        sheet.Save(path);
    }
}
