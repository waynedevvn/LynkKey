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
    /// <summary>Letters of the screen are small for the recognition: a picture up to these sizes is made three
    /// times or twice as large.</summary>
    private const int VerySmall = 1200, Small = 2000;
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
            var readings = new List<Core.PictureReading>();
            foreach (var engine in engines)
            {
                var result = await engine.RecognizeAsync(bitmap);
                readings.Add(new(engine.RecognizerLanguage.LanguageTag, [.. result.Lines.Select(Line)]));
            }
            var text = Core.PictureText(bitmap.PixelWidth, bitmap.PixelHeight, readings);
            return (text.Length > 0 ? Outcome.Read : Outcome.NoText, text);
        }
    }

    private static Core.PictureLine Line(OcrLine line)
    {
        var places = line.Words.Select(word => word.BoundingRect).ToArray();
        var (left, top) = (places.Min(place => place.Left), places.Min(place => place.Top));
        return new(
            [.. line.Words.Select(word => word.Text)], left, top,
            places.Max(place => place.Right) - left, places.Max(place => place.Bottom) - top);
    }

    /// <summary>In a size the recognition reads well, upright, in grey on white, with a margin. ClearType draws
    /// letters with coloured edges, which grey makes smooth ones.</summary>
    private static async Task<SoftwareBitmap> OpenAsync(byte[] picture)
    {
        using var stream = new MemoryStream(picture).AsRandomAccessStream();
        var decoder = await BitmapDecoder.CreateAsync(stream);
        double longer = Math.Max(decoder.PixelWidth, decoder.PixelHeight);
        var largest = Math.Min(Largest, (int)OcrEngine.MaxImageDimension - 2 * Margin);
        var scale = Math.Min(longer <= VerySmall ? 3 : longer <= Small ? 2 : 1, largest / longer);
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
                // The parts of a pixel count alike, as each is a third of its width to ClearType.
                var grey = (byte)Math.Min(255, (pixels[from] + pixels[from + 1] + pixels[from + 2]) / 3 + white);
                for (var part = 0; part < 3; part++) page[to + part] = grey;
                page[to + 3] = 255;
            }
        }
        return SoftwareBitmap.CreateCopyFromBuffer(page.AsBuffer(), BitmapPixelFormat.Bgra8, wide, high);
    }
}
