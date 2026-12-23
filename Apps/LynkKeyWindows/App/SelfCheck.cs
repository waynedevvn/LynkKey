using System.IO;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace LynkKey;

/// <summary>What the build runs on the finished app: `LynkKey.exe --check`,
/// `--connect address key` and `--capture folder`.</summary>
internal static class SelfCheck
{
    /// <summary>Whether the core beside the app answers, and every text of the windows has both
    /// languages. Writes what is wrong to check.txt in the temporary folder.</summary>
    public static int Run()
    {
        var wrong = new List<string>();
        void Expect(string what, string expected, string found)
        {
            if (expected != found) wrong.Add($"{what}: \"{found}\", not \"{expected}\"");
        }
        try
        {
            var settings = Settings.Of("{}");
            Expect("method", "telex", settings.TypingMethod);
            Expect("Telex", "tôi yêu tiếng Việt", Core.Preview(settings.Json, "tooi yeeu tieengs Vieetj"));
            settings.TypingMethod = "vni";
            Expect("VNI", "tôi yêu tiếng Việt", Core.Preview(settings.Json, "to6i ye6u tie6ng1 Vie6t5"));
            Expect("options", "1", (Core.Options(settings.Json) & 3).ToString());
            Expect("presets", "True", (Core.Presets().Length > 3).ToString());
            var answer = Task.Run(
                () => Core.WriteAsync(settings.Json, "correct", "xin chao")).GetAwaiter().GetResult();
            Expect("no service", Text.Of("Add an AI service in Lynk Settings"), answer.Problem ?? "");
            foreach (var language in new[] { "en", "vi" })
            {
                Text.Language = language;
                _ = new MainWindow();
                _ = new WritingWindow(IntPtr.Zero, "a", false);
            }
            wrong.AddRange(Text.Missing.Select(key => $"no text for \"{key}\""));
        }
        catch (Exception error) { wrong.Add(error.ToString()); }
        File.WriteAllLines(Path.Combine(Path.GetTempPath(), "check.txt"), wrong);
        return wrong.Count == 0 ? 0 : 1;
    }

    /// <summary>Connects the service that check.ps1 plays, as the window does.</summary>
    public static int Connect(string address, string key)
    {
        var service = new JsonObject
        {
            ["id"] = Guid.NewGuid().ToString(), ["name"] = "Check", ["address"] = address, ["model"] = "",
        };
        var (saved, _) = Task.Run(() => Core.SaveServiceAsync(service, key, [])).GetAwaiter().GetResult();
        if (saved is null) return 1;
        var settings = Settings.Load();
        settings.Use(saved);
        settings.Save();
        return 0;
    }

    public static void Capture(string folder)
    {
        Directory.CreateDirectory(folder);
        foreach (var language in new[] { "vi", "en" })
        {
            Text.Language = language;
            var window = new MainWindow();
            window.Show();
            for (var tab = 0; tab < window.Tabs.Items.Count; tab++)
            {
                window.Tabs.SelectedIndex = tab;
                Save(window, Path.Combine(folder, $"settings-{tab + 1}-{language}.png"));
            }
            window.Close();
            var writing = new WritingWindow(IntPtr.Zero, "Tôi sem file rồi", false);
            writing.Show();
            Save(writing, Path.Combine(folder, $"writing-{language}.png"));
            writing.Close();
        }
    }

    private static void Save(Window window, string path)
    {
        // Lets the bindings, the layout and the fade-ins of the theme end.
        var frame = new System.Windows.Threading.DispatcherFrame();
        _ = Task.Delay(500).ContinueWith(_ => frame.Continue = false, TaskScheduler.Default);
        System.Windows.Threading.Dispatcher.PushFrame(frame);
        var content = (FrameworkElement)window.Content;
        var (width, height) = (content.ActualWidth + 40, content.ActualHeight + 40);
        const double scale = 2;
        var picture = new RenderTargetBitmap(
            (int)(width * scale), (int)(height * scale), 96 * scale, 96 * scale, PixelFormats.Pbgra32);
        var page = new DrawingVisual();
        using (var drawing = page.RenderOpen())
        {
            drawing.DrawRectangle(Brushes.White, null, new Rect(0, 0, width, height));
            drawing.DrawRectangle(
                new VisualBrush(content) { Stretch = Stretch.None }, null,
                new Rect(20, 20, content.ActualWidth, content.ActualHeight));
        }
        picture.Render(page);
        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(picture));
        using var file = File.Create(path);
        encoder.Save(file);
    }
}
