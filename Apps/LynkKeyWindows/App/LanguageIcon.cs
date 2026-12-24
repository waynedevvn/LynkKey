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
    private readonly DispatcherTimer _glance = new() { Interval = TimeSpan.FromMilliseconds(80) };
    private (string? Letters, bool IsDark, int Size)? _shown;
    /// <summary>The settings, the keyboards and the place of the icon change seldom: every so many looks.</summary>
    private const int Seldom = 40;
    private int _looks;
    private bool _tells;
    private Front? _last;
    /// <summary>Of the two, the one Lynk Key is on the way to.</summary>
    private Tongue? _target;
    /// <summary>More than anyone has keyboards; an app that runs as an administrator takes no key from here.</summary>
    private const int MostSteps = 8;
    private int _steps;
    private IntPtr _steppedIn;
    private DateTime _nextStep;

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

    /// <summary>Chosen in the panel, which is in front and tells nothing itself.</summary>
    public void Show(Tongue tongue)
    {
        (Tongue, _last, _target) = (tongue, null, null);
        Draw();
    }

    private void Look()
    {
        if (InputSources.InFront() is { } now) Follow(now);
        if (_looks++ % Seldom == 0) _tells = SystemIndicator.Follow();
        Draw();
    }

    /// <summary>For the user there are two: English and the Vietnamese of Lynk Key. Windows may have more
    /// Vietnamese keyboards and stops at each; Lynk Key goes on from there to the one of the two that the user
    /// is on the way to. Nothing is taken off the user's list.</summary>
    private void Follow(Front now)
    {
        if (now.Window != _steppedIn) (_steppedIn, _steps, _target) = (now.Window, 0, null);
        if (now.Tongue == Tongue.Spare && _target is null && _steps == 0)
            _target = _last is { Tongue: Tongue.Vietnamese } last && last.Window == now.Window ? Tongue.English : Tongue.Vietnamese;
        if (_target is not { } target || now.Tongue == target)
        {
            if (now.Tongue != Tongue.Spare) (Tongue, _last, _steps) = (now.Tongue, now, 0);
            _target = null;
            return;
        }
        Tongue = target;
        // The user still holds the keys, or the app has not changed yet.
        if (IsAnyDown() || DateTime.UtcNow < _nextStep) return;
        if (_steps++ >= MostSteps)
        {
            _target = null;
            return;
        }
        _nextStep = DateTime.UtcNow + TimeSpan.FromMilliseconds(200);
        InputSources.Step();
    }

    [DllImport("user32.dll", ExactSpelling = true)]
    private static extern short GetAsyncKeyState(int key);

    /// <summary>Of Shift, Ctrl, Alt, the Windows keys and Space.</summary>
    private static bool IsAnyDown() => new[] { 0x10, 0x11, 0x12, 0x5B, 0x5C, 0x20 }.Any(key => GetAsyncKeyState(key) < 0);

    private void Draw()
    {
        var letters = !_tells ? null : Tongue switch
        {
            Tongue.Vietnamese => "V",
            Tongue.English => "E",
            _ => _last is { Language: var language } ? Short(language) : null,
        };
        var now = (letters, IsTaskbarDark, Forms.SystemInformation.SmallIconSize.Width);
        if (now == _shown) return;
        _shown = now;
        var old = _icon.Icon;
        _icon.Icon = letters is null ? _mark : Draw(letters, now.IsTaskbarDark, now.Width);
        _icon.Text = letters switch
        {
            "V" => "Lynk Key: Tiếng Việt",
            "E" => "Lynk Key: English",
            null => "Lynk Key",
            _ => $"Lynk Key: {letters}",
        };
        if (old != _mark) old?.Dispose();
    }

    /// <summary>"FR" of French.</summary>
    private static string? Short(int language)
    {
        try { return System.Globalization.CultureInfo.GetCultureInfo(language).TwoLetterISOLanguageName.ToUpperInvariant(); }
        catch (System.Globalization.CultureNotFoundException) { return null; }
    }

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
            letter, family, (int)System.Drawing.FontStyle.Bold, size * (letter.Length > 1 ? 0.62f : 0.86f), System.Drawing.PointF.Empty,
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

    /// <summary>The letters at the sizes of the taskbar, on its two colours, for the pictures.</summary>
    public static void Save(string path)
    {
        using var sheet = new System.Drawing.Bitmap(460, 112);
        using (var drawing = System.Drawing.Graphics.FromImage(sheet))
            foreach (var isDark in new[] { true, false })
            {
                var top = isDark ? 0 : 56;
                using var ground = new System.Drawing.SolidBrush(System.Drawing.ColorTranslator.FromHtml(isDark ? "#1C1C1C" : "#EEEEEE"));
                drawing.FillRectangle(ground, 0, top, sheet.Width, 56);
                var x = 16;
                foreach (var size in new[] { 16, 20, 24, 32 })
                    foreach (var letter in new[] { "V", "E", "FR" })
                    {
                        using var one = Picture(letter, isDark, size);
                        drawing.DrawImageUnscaled(one, x, top + (56 - size) / 2);
                        x += size + 12;
                    }
            }
        sheet.Save(path);
    }
}
