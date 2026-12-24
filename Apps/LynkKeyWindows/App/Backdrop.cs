using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace LynkKey;

/// <summary>What stands behind a panel, blurred. Windows blurs only whole windows, square and at once,
/// so a panel that is round and grows out of a point takes a small picture of its screen just before
/// it opens. The picture stays in memory and goes with the panel.</summary>
public sealed partial class Backdrop
{
    /// <summary>Screen pixels to one of the picture: less than the blur shows.</summary>
    private const int Coarse = 8;
    private const int Halftone = 4, SourceCopy = 0x00CC0020;

    [StructLayout(LayoutKind.Sequential)]
    private struct BitmapHeader
    {
        public int Size, Width, Height;
        public short Planes, BitCount;
        public int Compression, SizeImage, XPerMeter, YPerMeter, Used, Important;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern IntPtr GetDC(IntPtr window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern int ReleaseDC(IntPtr window, IntPtr context);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern IntPtr CreateCompatibleDC(IntPtr context);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeleteDC(IntPtr context);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern IntPtr CreateDIBSection(
        IntPtr context, in BitmapHeader info, uint usage, out IntPtr bits, IntPtr section, uint offset);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern IntPtr SelectObject(IntPtr context, IntPtr one);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool DeleteObject(IntPtr one);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] private static extern int SetStretchBltMode(IntPtr context, int mode);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetBrushOrgEx(IntPtr context, int x, int y, IntPtr old);
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)] [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool StretchBlt(
        IntPtr to, int x, int y, int width, int height,
        IntPtr from, int fromX, int fromY, int fromWidth, int fromHeight, int operation);

    private readonly BitmapSource _picture;
    /// <summary>The screen, in pixels.</summary>
    private readonly Int32Rect _screen;

    private Backdrop(BitmapSource picture, Int32Rect screen) => (_picture, _screen) = (picture, screen);

    /// <summary>Null when the screen cannot be read.</summary>
    public static Backdrop? Take(Int32Rect screen, double scale)
    {
        var (width, height) = (Math.Max(1, screen.Width / Coarse), Math.Max(1, screen.Height / Coarse));
        var from = GetDC(IntPtr.Zero);
        if (from == IntPtr.Zero) return null;
        var to = CreateCompatibleDC(from);
        var info = new BitmapHeader
        {
            Size = Marshal.SizeOf<BitmapHeader>(), Width = width, Height = -height, Planes = 1, BitCount = 32,
        };
        var bitmap = CreateDIBSection(from, info, 0, out var bits, IntPtr.Zero, 0);
        try
        {
            if (bitmap == IntPtr.Zero) return null;
            var old = SelectObject(to, bitmap);
            _ = SetStretchBltMode(to, Halftone);
            SetBrushOrgEx(to, 0, 0, IntPtr.Zero);
            var isRead = StretchBlt(
                to, 0, 0, width, height, from, screen.X, screen.Y, screen.Width, screen.Height, SourceCopy);
            var pixels = new byte[width * height * 4];
            Marshal.Copy(bits, pixels, 0, pixels.Length);
            SelectObject(to, old);
            if (!isRead) return null;
            // Three passes of a plain average are as good as a Gaussian blur.
            var reach = Math.Max(1, (int)Math.Round(12 * scale / Coarse));
            for (var pass = 0; pass < 3; pass++)
            {
                pixels = Average(pixels, width, height, 4, width * 4, reach);
                pixels = Average(pixels, height, width, width * 4, 4, reach);
            }
            Enliven(pixels);
            var picture = BitmapSource.Create(
                width, height, 96, 96, PixelFormats.Bgr32, null, pixels, width * 4);
            picture.Freeze();
            return new Backdrop(picture, screen);
        }
        finally
        {
            if (bitmap != IntPtr.Zero) DeleteObject(bitmap);
            DeleteDC(to);
            _ = ReleaseDC(IntPtr.Zero, from);
        }
    }

    /// <summary>Each pixel becomes the average of its `reach` neighbours on both sides along a line.</summary>
    private static byte[] Average(byte[] from, int length, int lines, int step, int nextLine, int reach)
    {
        var to = new byte[from.Length];
        var count = 2 * reach + 1;
        for (var line = 0; line < lines; line++)
        {
            for (var part = 0; part < 3; part++)
            {
                var start = line * nextLine + part;
                int at(int index) => from[start + Math.Clamp(index, 0, length - 1) * step];
                var sum = 0;
                for (var index = -reach; index <= reach; index++) sum += at(index);
                for (var index = 0; index < length; index++)
                {
                    to[start + index * step] = (byte)(sum / count);
                    sum += at(index + reach + 1) - at(index - reach);
                }
            }
        }
        return to;
    }

    /// <summary>Blurred colours are dull; the materials of both systems bring them back.</summary>
    private static void Enliven(byte[] pixels)
    {
        for (var at = 0; at < pixels.Length; at += 4)
        {
            var gray = pixels[at] * 0.11 + pixels[at + 1] * 0.59 + pixels[at + 2] * 0.3;
            for (var part = 0; part < 3; part++)
                pixels[at + part] = (byte)Math.Clamp(gray + (pixels[at + part] - gray) * 1.7, 0, 255);
        }
    }

    /// <summary>The part behind `place`, in screen pixels.</summary>
    public Brush Behind(Rect place)
    {
        var brush = new ImageBrush(_picture)
        {
            ViewboxUnits = BrushMappingMode.Absolute, Stretch = Stretch.Fill,
            Viewbox = new Rect(
                (place.X - _screen.X) / Coarse, (place.Y - _screen.Y) / Coarse,
                Math.Max(1, place.Width / Coarse), Math.Max(1, place.Height / Coarse)),
        };
        RenderOptions.SetBitmapScalingMode(brush, BitmapScalingMode.Linear);
        return brush;
    }
}
