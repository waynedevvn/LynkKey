using System.IO;
using System.Runtime.InteropServices.WindowsRuntime;
using Windows.Globalization;
using Windows.Graphics.Imaging;
using Windows.Media.Ocr;
using Windows.System.UserProfile;

namespace LynkKey;

/// <summary>The text in a picture, read by Windows on this PC: the picture is sent nowhere (D47).</summary>
internal static class PictureReader
{
    public enum Outcome
    {
        Read,
        NoText,
        /// <summary>This PC has text recognition for no language.</summary>
        NoLanguage,
        /// <summary>The bytes are no picture that Windows can open.</summary>
        NoPicture,
    }

    /// <summary>Around the text, as letters at the edge are not found.</summary>
    private const int Margin = 24;
    /// <summary>Of the longer side in pixels: more takes longer and reads no better.</summary>
    private const int Largest = 4000;
    /// <summary>Letters of the screen are small for the recognition; a picture up to this size is doubled.</summary>
    private const int Small = 2000;
    /// <summary>Each language takes one more reading.</summary>
    private const int MostLanguages = 6;
    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(30);

    /// <param name="picture">Gets a file of any kind that Windows opens; may take its time.</param>
    public static async Task<(Outcome Outcome, string Text)> ReadAsync(Func<byte[]> picture)
    {
        try
        {
            return await Task.Run(() => FindAsync(picture)).WaitAsync(Patience);
        }
        // Codecs and recognizers are parts that others make.
        catch (Exception) { return (Outcome.NoText, ""); }
    }

    /// <summary>The languages this PC can read, those of the user first.</summary>
    public static Language[] Languages()
    {
        string[] wanted = [.. GlobalizationPreferences.Languages.Select(Family), "en"];
        // Chinese has two scripts; regions of other languages read alike.
        return [.. OcrEngine.AvailableRecognizerLanguages
            .OrderBy(one => Array.IndexOf(wanted, Family(one.LanguageTag)) is var place and >= 0 ? place : wanted.Length)
            .DistinctBy(one => Family(one.LanguageTag) is "zh" ? one.LanguageTag : Family(one.LanguageTag))
            .Take(MostLanguages)];
    }

    private static string Family(string tag) => tag.Split('-')[0].ToLowerInvariant();

    private static async Task<(Outcome, string)> FindAsync(Func<byte[]> picture)
    {
        var engines = Languages().Select(OcrEngine.TryCreateFromLanguage).OfType<OcrEngine>().ToArray();
        if (engines.Length == 0) return (Outcome.NoLanguage, "");
        SoftwareBitmap bitmap;
        try { bitmap = await OpenAsync(picture()); }
        catch (Exception) { return (Outcome.NoPicture, ""); }
        using (bitmap)
        {
            var pixels = new byte[bitmap.PixelWidth * bitmap.PixelHeight * 4];
            bitmap.CopyToBuffer(pixels.AsBuffer());
            var readings = new List<Core.PictureReading>();
            foreach (var engine in engines)
            {
                var result = await engine.RecognizeAsync(bitmap);
                readings.Add(new(engine.RecognizerLanguage.LanguageTag, [.. result.Lines.Select(line => Line(line, pixels, bitmap.PixelWidth))]));
            }
            var text = Core.PictureText(bitmap.PixelWidth, bitmap.PixelHeight, readings);
            return (text.Length > 0 ? Outcome.Read : Outcome.NoText, text);
        }
    }

    private static Core.PictureLine Line(OcrLine line, byte[] pixels, int width)
    {
        var places = line.Words.Select(word => word.BoundingRect).ToArray();
        var (left, top) = (places.Min(place => place.Left), places.Min(place => place.Top));
        return new(
            [.. line.Words.Select(word => word.Text)], left, top,
            places.Max(place => place.Right) - left, places.Max(place => place.Bottom) - top)
        {
            // Only what may be an icon is looked at.
            Lead = line.Words[0].Text.Length <= 2 ? Look(places.Take(1)) : null,
            Rest = line.Words[0].Text.Length <= 2 && places.Length > 1 ? Look(places.Skip(1)) : null,
        };

        Core.PictureLook Look(IEnumerable<Windows.Foundation.Rect> words)
        {
            var (coloured, count, shades) = (0, 0, new int[256]);
            foreach (var word in words)
                for (var row = Math.Max(0, (int)word.Top); row < Math.Min(pixels.Length / 4 / width, word.Bottom); row++)
                    for (var column = Math.Max(0, (int)word.Left); column < Math.Min(width, word.Right); column++)
                    {
                        var at = (row * width + column) * 4;
                        var (blue, green, red) = (pixels[at], pixels[at + 1], pixels[at + 2]);
                        if (Math.Max(blue, Math.Max(green, red)) - Math.Min(blue, Math.Min(green, red)) > 60) coloured++;
                        shades[green]++;
                        count++;
                    }
            if (count == 0) return new(0, 0);
            var (darkest, lightest) = (Array.FindIndex(shades, one => one > 0), Array.FindLastIndex(shades, one => one > 0));
            var edge = (lightest - darkest) / 5;
            var shaded = edge == 0 ? 0 : shades.Skip(darkest + edge).Take(lightest - darkest - 2 * edge + 1).Sum();
            return new((double)coloured / count, (double)shaded / count);
        }
    }

    /// <summary>In a size the recognition reads well, upright, on white, with a margin.</summary>
    private static async Task<SoftwareBitmap> OpenAsync(byte[] picture)
    {
        using var stream = new MemoryStream(picture).AsRandomAccessStream();
        var decoder = await BitmapDecoder.CreateAsync(stream);
        double longer = Math.Max(decoder.PixelWidth, decoder.PixelHeight);
        var largest = Math.Min(Largest, (int)OcrEngine.MaxImageDimension - 2 * Margin);
        var scale = Math.Min(longer <= Small ? 2 : 1, largest / longer);
        using var bitmap = await decoder.GetSoftwareBitmapAsync(
            BitmapPixelFormat.Bgra8, BitmapAlphaMode.Premultiplied,
            new BitmapTransform
            {
                ScaledWidth = (uint)Math.Max(1, decoder.PixelWidth * scale),
                ScaledHeight = (uint)Math.Max(1, decoder.PixelHeight * scale),
                InterpolationMode = BitmapInterpolationMode.Fant,
            },
            ExifOrientationMode.RespectExifOrientation, ColorManagementMode.DoNotColorManage);
        var (width, height) = (bitmap.PixelWidth, bitmap.PixelHeight);
        var pixels = new byte[width * height * 4];
        bitmap.CopyToBuffer(pixels.AsBuffer());
        var (wide, high) = (width + 2 * Margin, height + 2 * Margin);
        var page = new byte[wide * high * 4];
        // The margin is in the colour of the corner, as an edge around the text reads as a letter.
        for (var row = 0; row < high; row++)
        {
            for (var column = 0; column < wide; column++)
            {
                var isInside = row >= Margin && row < Margin + height && column >= Margin && column < Margin + width;
                var from = isInside ? ((row - Margin) * width + column - Margin) * 4 : 0;
                var to = (row * wide + column) * 4;
                var white = 255 - pixels[from + 3];
                for (var part = 0; part < 3; part++) page[to + part] = (byte)Math.Min(255, pixels[from + part] + white);
                page[to + 3] = 255;
            }
        }
        return SoftwareBitmap.CreateCopyFromBuffer(page.AsBuffer(), BitmapPixelFormat.Bgra8, wide, high);
    }
}
