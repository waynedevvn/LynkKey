using ImageLockMode = System.Drawing.Imaging.ImageLockMode;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>The area of the screen the user draws with the pointer. A picture of each screen lies over it
/// meanwhile, so what is to be read stays as it was, open menus too.</summary>
internal sealed partial class ScreenArea : Window
{
    /// <summary>In pixels; less is a click, which draws nothing.</summary>
    private const int Smallest = 8;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetWindowPos(
        IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern uint GetMessagePos();

    /// <summary>Where the pointer was when the button changed. It may be far from there by the time Windows
    /// tells, and the area would lose an edge.</summary>
    private static System.Drawing.Point Pressed()
    {
        var place = GetMessagePos();
        // Two signed halves: a screen may be left of the first one or above it.
        return new((short)(place & 0xFFFF), (short)(place >> 16));
    }

    public sealed record Picked(byte[] Picture, Rect Place);

    /// <summary>Null when the user pressed Esc or the right button, or went to another app.</summary>
    public static async Task<Picked?> PickAsync()
    {
        var picked = new TaskCompletionSource<Picked?>();
        var pointer = Forms.Screen.FromPoint(Forms.Cursor.Position);
        // All are taken before the first one covers its screen.
        var areas = Forms.Screen.AllScreens.Select(screen => new ScreenArea(screen.Bounds, screen.Equals(pointer))).ToArray();
        foreach (var area in areas) area.Ends = found => picked.TrySetResult(found);
        // The one with the pointer comes last and has the keyboard.
        foreach (var area in areas.OrderBy(one => one._takesKeys)) area.Cover();
        var result = await picked.Task;
        foreach (var area in areas) area.Close();
        return result;
    }

    private readonly System.Drawing.Rectangle _screen;
    private readonly bool _takesKeys;
    private readonly BitmapSource _picture;
    private readonly Sheet _sheet;
    private System.Drawing.Point? _start;

    private Action<Picked?>? Ends { get; set; }

    /// <param name="screen">In pixels.</param>
    private ScreenArea(System.Drawing.Rectangle screen, bool takesKeys)
    {
        (_screen, _takesKeys, _picture) = (screen, takesKeys, Take(screen));
        (Title, WindowStyle, ResizeMode) = ("Lynk Key", WindowStyle.None, ResizeMode.NoResize);
        (Topmost, ShowInTaskbar, ShowActivated) = (true, false, takesKeys);
        (WindowStartupLocation, Cursor) = (WindowStartupLocation.Manual, Cursors.Cross);
        Content = _sheet = new Sheet(_picture);
        MouseLeftButtonDown += (_, _) =>
        {
            _start = Pressed();
            CaptureMouse();
        };
        MouseMove += (_, _) => { if (_start is not null) Show(Drawn(Forms.Cursor.Position)); };
        MouseLeftButtonUp += (_, _) => Finish();
        LostMouseCapture += (_, _) =>
        {
            _start = null;
            Show(Int32Rect.Empty);
        };
        // Up, not down: the app below would open its menu.
        MouseRightButtonUp += (_, _) => Ends?.Invoke(null);
        PreviewKeyDown += (_, press) => { if (press.Key == Key.Escape) Ends?.Invoke(null); };
        Deactivated += (_, _) => { if (!Selection.IsOwn(Selection.ForegroundApp())) Ends?.Invoke(null); };
    }

    /// <summary>One with `drawn` in it, in pixels of the first screen, for `Pictures`.</summary>
    internal static ScreenArea ToShow(Int32Rect drawn)
    {
        var area = new ScreenArea(Forms.Screen.PrimaryScreen!.Bounds, true);
        area.Cover();
        area.Show(drawn);
        return area;
    }

    private void Cover()
    {
        const int extended = -20;
        const long tool = 0x80, noActivate = 0x08000000;
        var window = new WindowInteropHelper(this).EnsureHandle();
        FloatingPanel.AddStyle(window, extended, tool | (_takesKeys ? 0 : noActivate));
        Place(window);
        Show();
        // Once more: on a screen of another scale Windows gives it another size.
        Place(window);
        if (_takesKeys) Activate();
    }

    private void Place(IntPtr window) => SetWindowPos(
        // Keeps its place among the windows and who is active.
        window, IntPtr.Zero, _screen.X, _screen.Y, _screen.Width, _screen.Height, 0x4 | 0x10);

    /// <summary>What is on `screen` now.</summary>
    private static BitmapSource Take(System.Drawing.Rectangle screen)
    {
        using var picture = new System.Drawing.Bitmap(screen.Width, screen.Height, System.Drawing.Imaging.PixelFormat.Format32bppRgb);
        using (var drawing = System.Drawing.Graphics.FromImage(picture))
        {
            // Windows gives no picture while it asks for a password; the area is then black.
            try { drawing.CopyFromScreen(screen.Location, default, screen.Size); }
            catch (System.ComponentModel.Win32Exception) { }
        }
        var bits = picture.LockBits(new(default, screen.Size), ImageLockMode.ReadOnly, picture.PixelFormat);
        try
        {
            var source = BitmapSource.Create(
                screen.Width, screen.Height, 96, 96, PixelFormats.Bgr32, null, bits.Scan0, bits.Stride * bits.Height, bits.Stride);
            source.Freeze();
            return source;
        }
        finally { picture.UnlockBits(bits); }
    }

    /// <summary>From where the button went down to `now`, in pixels of this screen.</summary>
    private Int32Rect Drawn(System.Drawing.Point now)
    {
        if (_start is not { } start) return Int32Rect.Empty;
        // The pixel under the pointer belongs to it.
        var drawn = System.Drawing.Rectangle.Intersect(_screen, System.Drawing.Rectangle.FromLTRB(
            Math.Min(start.X, now.X), Math.Min(start.Y, now.Y), Math.Max(start.X, now.X) + 1, Math.Max(start.Y, now.Y) + 1));
        return new(drawn.X - _screen.X, drawn.Y - _screen.Y, drawn.Width, drawn.Height);
    }

    private void Show(Int32Rect drawn) => _sheet.Drawn = drawn;

    private void Finish()
    {
        var drawn = Drawn(Pressed());
        ReleaseMouseCapture();
        if (drawn.Width < Smallest || drawn.Height < Smallest) return;
        Ends?.Invoke(new(
            Encoded(new CroppedBitmap(_picture, drawn)),
            new Rect(_screen.X + drawn.X, _screen.Y + drawn.Y, drawn.Width, drawn.Height)));
    }

    /// <summary>`picture` as a file, without its transparency, which apps fill in wrongly on the clipboard.</summary>
    public static byte[] Encoded(BitmapSource picture)
    {
        var file = new BmpBitmapEncoder { Frames = { BitmapFrame.Create(new FormatConvertedBitmap(picture, PixelFormats.Bgr24, null, 0)) } };
        using var stream = new MemoryStream();
        file.Save(stream);
        return stream.ToArray();
    }

    /// <summary>The picture of the screen, dark outside of what is drawn.</summary>
    private sealed class Sheet : FrameworkElement
    {
        private static readonly Brush Dark = Frozen(new SolidColorBrush(Color.FromArgb(0x66, 0, 0, 0)));
        private static readonly Pen Edge = Frozen(new Pen(Brushes.White, 1));

        private readonly BitmapSource _picture;
        private Int32Rect _drawn = Int32Rect.Empty;

        public Sheet(BitmapSource picture) => _picture = picture;

        public Int32Rect Drawn { set { _drawn = value; InvalidateVisual(); } }

        protected override void OnRender(DrawingContext to)
        {
            var all = new Rect(RenderSize);
            to.DrawImage(_picture, all);
            if (_drawn.IsEmpty || _drawn.Width == 0 || _drawn.Height == 0)
            {
                to.DrawRectangle(Dark, null, all);
                return;
            }
            var (across, down) = (all.Width / _picture.PixelWidth, all.Height / _picture.PixelHeight);
            var drawn = new Rect(_drawn.X * across, _drawn.Y * down, _drawn.Width * across, _drawn.Height * down);
            to.DrawGeometry(Dark, null, new CombinedGeometry(
                GeometryCombineMode.Exclude, new RectangleGeometry(all), new RectangleGeometry(drawn)));
            // Outside, so that it is not over a letter.
            drawn.Inflate(0.5, 0.5);
            to.DrawRectangle(null, Edge, drawn);
        }

        private static T Frozen<T>(T one) where T : Freezable
        {
            one.Freeze();
            return one;
        }
    }
}
