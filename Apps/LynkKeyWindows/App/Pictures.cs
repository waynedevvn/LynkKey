using System.IO;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using Path = System.IO.Path;
using System.Windows.Threading;

namespace LynkKey;

/// <summary>`LynkKey.exe --capture folder`: pictures of every tab and panel for a person to look at, taken
/// from the screen, over a page of its own. The texts are made up; nothing is read, sent or kept.</summary>
internal static class Pictures
{
    private const string Sentence = "Em đã gữi báo cáo, chị sem giúp em nhé.";

    private static readonly JsonObject DeepSeek = new()
    {
        ["id"] = "a", ["name"] = "DeepSeek", ["address"] = "https://api.deepseek.com", ["model"] = "deepseek-flash",
    };

    /// <param name="kinds">As in `light-vi`; all when empty.</param>
    public static void Take(string folder, string[] kinds)
    {
        Directory.CreateDirectory(folder);
        LanguageIcon.Save(Path.Combine(folder, "icon-language.png"));
        foreach (var (isDark, language) in new[] { (false, "vi"), (true, "vi"), (false, "en") })
        {
            var kind = $"{(isDark ? "dark" : "light")}-{language}";
            if (kinds.Length > 0 && !kinds.Contains(kind)) continue;
            Palette.Forced = isDark;
            Palette.Use();
            Text.Language = language;
            var page = Page(isDark, out var place);
            Tabs(name => Path.Combine(folder, $"settings-{name}-{kind}.png"));
            Windows(name => Path.Combine(folder, $"window-{name}-{kind}.png"));
            if (language == "vi") Panels(place, name => Path.Combine(folder, $"panel-{name}-{kind}.png"));
            page.Close();
        }
    }

    /// <summary>Lets the layout and the motion come to rest.</summary>
    private static void Wait(double seconds)
    {
        var frame = new DispatcherFrame();
        var timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(seconds) };
        timer.Tick += (_, _) => { timer.Stop(); frame.Continue = false; };
        timer.Start();
        Dispatcher.PushFrame(frame);
    }

    /// <summary>`place` with `around` it, in pixels of the screen.</summary>
    private static void Save(Rect place, double around, string path)
    {
        place.Inflate(around, around);
        place.Intersect(new Rect(0, 0, SystemParameters.PrimaryScreenWidth * Scale, SystemParameters.PrimaryScreenHeight * Scale));
        using var picture = new System.Drawing.Bitmap((int)place.Width, (int)place.Height);
        using (var drawing = System.Drawing.Graphics.FromImage(picture))
            drawing.CopyFromScreen((int)place.X, (int)place.Y, 0, 0, picture.Size);
        picture.Save(path);
    }

    private static double Scale { get; } = FloatingPanel.ScaleAt(new Rect(1, 1, 1, 1));

    private static void Tabs(Func<string, string> path)
    {
        var settings = Settings.Of("{}");
        var window = new MainWindow { Topmost = true };
        window.Show();
        void save(string name)
        {
            Wait(0.5);
            Save(new Rect(window.Left * Scale, window.Top * Scale, window.ActualWidth * Scale, window.ActualHeight * Scale), 24, path(name));
        }
        window.Fill(settings);
        save("home-new");
        settings.Use(DeepSeek);
        (settings.SuggestNext, settings.SuggestVersions) = (true, true);
        settings.AiApps = ["notepad.exe", "winword.exe"];
        settings.OwnWords = ["Lynk Key", "Đắk Lắk", "GitHub"];
        window.Fill(settings);
        foreach (var tab in MainWindow.AllTabs)
        {
            window.Open(tab);
            save(tab);
        }
        window.Open("shortcuts");
        window.HelpKeys.Start();
        save("shortcuts-new");
        window.ShowApps([new("notepad.exe", "Notepad", null), new("outlook.exe", "Outlook", null), new("slack.exe", "Slack", null)]);
        save("apps");
        window.CloseApps();
        window.ShowForm(null);
        save("service");
        window.CloseWithoutSaving();
    }

    /// <summary>Updates as in a released build, which this one need not be.</summary>
    internal static Updates SampleUpdates()
    {
        var updates = new Updates(new UpdateSource(new Uri("https://localhost/"), []), new UpdateChoices(null), 0, "");
        updates.Choices.StableExists = true;
        updates.Choices.LastCheck = DateTime.Today.AddHours(9.7);
        return updates;
    }

    internal static readonly Update SampleUpdate = new(13320, "0.2.0", "beta", new Uri("https://localhost/"), 1, [],
        "<h3>Có gì mới</h3><ul><li>Báo lỗi ngay trong Lynk Key.</li><li>Bôi đen ở dòng trống để viết mới, hoặc làm việc trên chữ vừa sao chép.</li></ul>"
        + "<h3>What's new</h3><ul><li>Report a problem from Lynk Key.</li><li>Write on a blank line, or work on the text you copied.</li></ul>");

    /// <summary>The windows beside the settings, and the rows that lead to them.</summary>
    private static void Windows(Func<string, string> path)
    {
        void save(Window window, string name)
        {
            window.Topmost = true;
            window.Show();
            Wait(0.5);
            Save(new Rect(window.Left * Scale, window.Top * Scale, window.ActualWidth * Scale, window.ActualHeight * Scale), 24, path(name));
        }
        var own = Updates.Shared;
        Updates.Shared = SampleUpdates();
        var settings = new MainWindow();
        settings.Fill(Settings.Of("{}"));
        settings.Open("advanced");
        save(settings, "released");
        settings.CloseWithoutSaving();
        var update = new UpdateWindow(Updates.Shared);
        update.ShowOffer(SampleUpdate);
        save(update, "update");
        update.ShowDownload(0.4);
        save(update, "update-download");
        update.ShowProblem("The update was not installed", new UpdateException(UpdateException.Untrusted), null);
        save(update, "update-refused");
        update.ShowNewest();
        save(update, "update-newest");
        update.Close();
        Updates.Shared = own;

        var notepad = new ReportedApp("Notepad", "11.2409.9.0", "");
        var report = new ReportWindow(Settings.Of("{}"), true);
        report.Show(new ReportFacts("Windows 11 24H2 (26100.2314)", [notepad], notepad,
            Text.Of("Once, on %@", Text.Of("%@ at %@", "10/12", "14:02")) + " · 0xc0000005, LynkKeyTextService.dll"));
        save(report, "report");
        report.Fill("tieengs Vieetj", "tieng Việt", "tiếng Việt", true);
        save(report, "report-opened");
        report.Fill("tieengs Vieetj", new string('ộ', 400), "tiếng Việt", false);
        report.Ask(true);
        save(report, "report-discard");
        report.Discard();
    }

    private static void Panels(Rect place, Func<string, string> path)
    {
        void show(FloatingPanel panel, Standing standing, params string[] names)
        {
            panel.Open(standing == Standing.Icon ? new Rect(1000, 700, 1, 1) : place, standing);
            Wait(0.7);
            Save(panel.Stands, 60, path(names[0]));
        }
        void end(FloatingPanel panel)
        {
            panel.Leave();
            Wait(0.3);
        }

        var tray = new TrayPanel(true, true);
        show(tray, Standing.Icon, "tray");
        end(tray);
        var settings = Settings.Of("{}");
        settings.Use(DeepSeek);
        var connected = new TrayPanel(true, true, settings);
        show(connected, Standing.Icon, "tray-service");
        end(connected);
        var next = new NextWordsPanel("trước thứ Sáu", true, () => { });
        show(next, Standing.Caret, "next-words");
        end(next);
        var versions = new VersionsPanel(
            [
                "Em gửi báo cáo rồi, chị xem giúp em nhé.", "Báo cáo em gửi rồi ạ, chị xem giúp em.",
                "Dạ em vừa gửi báo cáo rồi ạ. Khi nào rảnh chị xem qua giúp em nhé, có chỗ nào chưa ổn chị nhắn em sửa ngay.",
            ], 1, true, true, _ => { }, () => { }, () => { });
        show(versions, Standing.Caret, "versions");
        end(versions);
        var question = new ChatQuestionPanel("Zalo", "DeepSeek", _ => { });
        show(question, Standing.Caret, "chat-question");
        end(question);
        var chatsAreOff = new ChatsAreOffPanel(() => { });
        show(chatsAreOff, Standing.Icon, "chats-off");
        end(chatsAreOff);
        foreach (var isWritten in new[] { true, false })
        {
            var button = new SelectionButton(isWritten, () => { });
            show(button, Standing.Corner, isWritten ? "button" : "button-read");
            end(button);
        }
        var offer = new Core.Offer(
            ["correct", "clarify", "english"], ["natural", "expand", "summarize", "keyPoints", "compose", "readerView"], 9, Replies: true);
        var menu = new TextMenu(offer);
        // How it grows, in five moments.
        menu.Open(place, Standing.Bubble);
        for (var moment = 1; moment <= 5; moment++)
        {
            Save(new Rect(place.X - 60, place.Y - 20, 330, 300), 0, path($"motion-{moment}"));
            Wait(0.03);
        }
        Wait(0.5);
        Save(menu.Stands, 60, path("menu"));
        menu.ShowMore();
        Wait(0.3);
        Save(menu.Stands, 60, path("menu-more"));
        end(menu);
        var blank = new TextMenu(new Core.Offer([], [], 0, Replies: true));
        show(blank, Standing.Bubble, "menu-blank");
        end(blank);
        var plain = new TextMenu(new Core.Offer([], [], 0, TakesRequest: false));
        show(plain, Standing.Bubble, "menu-new");
        end(plain);
        var spelling = new TextMenu(new Core.Offer(["correct"], [], 9, TakesRequest: false));
        show(spelling, Standing.Bubble, "menu-spelling");
        end(spelling);

        Rect word(string wrong)
        {
            double wide(string text)
            {
                var part = new TextBlock { Text = text, FontSize = 17 };
                part.SetResourceReference(TextBlock.FontFamilyProperty, "Font");
                part.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
                return part.DesiredSize.Width * Scale;
            }
            return new Rect(place.X + wide(Sentence[..Sentence.IndexOf(wrong, StringComparison.Ordinal)] + "|") - wide("|"), place.Y, wide(wrong), place.Height);
        }
        var lines = Underlines.Show([new(word("gữi"), true), new(word("sem"), true), new(word("báo cáo"), false)], isAnimated: false);
        Wait(0.3);
        Save(place, 20, path("underlines"));
        void about(FloatingPanel panel, string name)
        {
            panel.Open(word("gữi"), Standing.Bubble);
            Wait(0.7);
            Save(panel.Stands, 60, path(name));
            end(panel);
        }
        about(new WordPanel(new Core.Mistake(6, "gữi", "gửi", IsSpelling: true), 2, _ => { }), "word");
        lines?.Close();
        var hint = new MistakeHint(new Core.Mistake(6, "gữi", "gửi", IsSpelling: true), 1, () => { });
        show(hint, Standing.Bar, "mistake");
        end(hint);

        var bar = new ResultBar();
        bar.ShowWorking();
        var shimmer = Shimmer.Wait(place);
        show(bar, Standing.Bar, "working");
        shimmer?.Close();
        void save(string name)
        {
            Wait(0.3);
            Save(bar.Stands, 60, path(name));
        }
        bar.ShowDone("correct", 2, [], false);
        save("fixed");
        bar.ShowDone("clarify", null, ["shorten", "friendly", "formal"], false);
        save("better");
        bar.ShowDone("clarify", null, [], true);
        save("original");
        bar.ShowFailed(Text.Of("No connection"));
        save("failed");
        end(bar);
        var paste = ReadingPanel.ToPaste(Jobs.Title("clarify"), "Em gửi báo cáo rồi, chị xem giúp em trước thứ Sáu nhé.");
        show(paste, Standing.Bar, "paste");
        end(paste);

        var words = new WordsPanel(["hỗ trợ", "xem qua", "góp ý", "kiểm tra"], _ => { });
        show(words, Standing.Bubble, "words");
        end(words);
        var reader = new ReaderPanel(
        [
            new("tone", "Lịch sự, hơi vội", null), new("takeaway", "Bạn đã gửi báo cáo và cần chị xem", null),
            new("unclear", "Cần xem trước lúc nào", null), new("better", "Ghi rõ hạn chót", null),
        ]);
        show(reader, Standing.Bubble, "reader");
        end(reader);
        var reading = ReadingPanel.ToShow(new Core.Reading(
            "message", "Chào bạn, bản thiết kế đã xong. Bạn xem giúp mình trước thứ Sáu nhé?",
            ["Bản thiết kế đã xong", "Cần bạn xem trước thứ Sáu"], [], [new("EOD", "cuối ngày làm việc", null)]));
        show(reading, Standing.Bar, "reading");
        end(reading);
        var chat = ReadingPanel.ToShow(new Core.Reading("message", "", [], [], [])
        {
            Messages = [
                new("Mai Anh", "Lịch họp tuần này\n\nThứ Ba, 9:00\nhttps://example.com/hop\n\nThứ Năm, 14:00\nPhòng lớn, tầng 3", null),
                new("Tom", "Mình đến trễ 10 phút nhé, đường đông quá.", null),
                new("今天也没睡醒", "Ai có bản ghi âm buổi trước không?", null)],
        });
        show(chat, Standing.Bar, "reading-chat");
        end(chat);
        var lack = ReadingPanel.WithoutLanguage();
        show(lack, Standing.Bar, "reading-no-language");
        end(lack);
        var area = place;
        area.Inflate(40, 60);
        var screen = ScreenArea.ToShow(new Int32Rect((int)area.X, (int)area.Y, (int)area.Width, (int)area.Height));
        Wait(0.4);
        Save(area, 160, path("area"));
        screen.Close();
    }

    /// <summary>A page of text and colour, for the panels to blur.</summary>
    private static Window Page(bool isDark, out Rect place)
    {
        var words = new TextBlock
        {
            Text = Sentence, FontSize = 17, Foreground = isDark ? Brushes.White : Brushes.Black,
            Background = new SolidColorBrush(Color.FromArgb(70, 0x3B, 0x82, 0xFF)),
        };
        Canvas.SetLeft(words, 480);
        Canvas.SetTop(words, 200);
        var canvas = new Canvas { Children = { words } };
        var colors = new[] { Color.FromRgb(0x0A, 0x7A, 0xFF), Color.FromRgb(0xFF, 0x95, 0), Color.FromRgb(0x34, 0xC7, 0x59), Color.FromRgb(0xFF, 0x2D, 0x55) };
        for (var index = 0; index < 8; index++)
        {
            var block = new Rectangle { Width = 150, Height = 150, RadiusX = 16, RadiusY = 16, Fill = new SolidColorBrush(colors[index % 4]) };
            Canvas.SetLeft(block, 400 + index % 4 * 180);
            Canvas.SetTop(block, index < 4 ? 270 : 450);
            canvas.Children.Add(block);
        }
        var page = new Window
        {
            WindowStyle = WindowStyle.None, ResizeMode = ResizeMode.NoResize, ShowInTaskbar = false, Left = 0, Top = 0,
            Width = SystemParameters.PrimaryScreenWidth, Height = SystemParameters.PrimaryScreenHeight, Content = canvas,
            Background = new SolidColorBrush(isDark ? Color.FromRgb(0x20, 0x20, 0x22) : Color.FromRgb(0xF6, 0xF6, 0xF8)),
        };
        page.SetResourceReference(Control.FontFamilyProperty, "Font");
        page.Show();
        Wait(0.4);
        var corner = words.PointToScreen(default);
        place = new Rect(corner.X, corner.Y, words.ActualWidth * Scale, words.ActualHeight * Scale);
        return page;
    }
}
