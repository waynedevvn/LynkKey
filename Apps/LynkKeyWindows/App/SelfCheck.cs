using System.IO;
using System.Text.Json.Nodes;

namespace LynkKey;

/// <summary>What the build runs on the finished app, such as `LynkKey.exe --check`.</summary>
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
            Core.Answer write(string action, string text) =>
                Task.Run(() => Core.WriteAsync(settings.Json, action, text)).GetAwaiter().GetResult();
            Expect("spelling", "Tôi gửi chị", write("correct", "Tôi gữi chị").Text ?? "");
            var answer = write("clarify", "xin chao");
            Expect("no service", Text.Of("Add an AI service in Lynk Settings"), answer.Problem ?? "");
            // The typeface Lynk Key brings, or the Mac's own when it is installed.
            var family = (System.Windows.Media.FontFamily)System.Windows.Application.Current.FindResource("Font");
            new System.Windows.Media.Typeface(family, default, System.Windows.FontWeights.Medium, default)
                .TryGetGlyphTypeface(out var face);
            var name = face?.Win32FamilyNames.Values.FirstOrDefault() ?? "";
            Expect("typeface", "True", (name.StartsWith("Inter") || name.StartsWith("SF Pro")).ToString());
            Expect("place of the typeface", "pack", name.StartsWith("SF Pro") ? "pack" : face?.FontUri.Scheme ?? "");
            var other = Typefaces.All().FirstOrDefault(one => one != Typefaces.Own) ?? "none";
            new System.Windows.Media.Typeface(Typefaces.Family(other), default, default, default)
                .TryGetGlyphTypeface(out var chosen);
            Expect("another typeface", "True", (chosen?.FontUri.Scheme == "file").ToString());
            new System.Windows.Media.Typeface(Typefaces.Family(Typefaces.Own), default, default, default)
                .TryGetGlyphTypeface(out var own);
            Expect("own typeface", "pack", own?.FontUri.Scheme ?? "");
            foreach (var language in new[] { "en", "vi" })
            {
                Text.Language = language;
                _ = new MainWindow();
                Panels();
            }
            wrong.AddRange(Text.Missing.Select(key => $"no text for \"{key}\""));
        }
        catch (Exception error) { wrong.Add(error.ToString()); }
        File.WriteAllLines(Path.Combine(Path.GetTempPath(), "check.txt"), wrong);
        return wrong.Count == 0 ? 0 : 1;
    }

    /// <summary>`LynkKey.exe --switch`: changes to Vietnamese and to English as the panel of the icon
    /// does. Ends with 0, or with the step that failed.</summary>
    public static int Switch()
    {
        if (InputSources.IsOn() != true) return 1;
        if (!InputSources.UseVietnamese()) return 2;
        if (InputSources.IsVietnamese() != true) return 3;
        if (!InputSources.UseEnglish()) return 4;
        return InputSources.IsVietnamese() == false ? 0 : 5;
    }

    /// <summary>`LynkKey.exe --selected`: 0 when the app in front tells of selected text the user can
    /// change, 1 when it tells of none, 2 when the text is only read, 3 when it does not say.</summary>
    public static int Selected() =>
        Task.Run(() => SelectedText.FindAsync()).GetAwaiter().GetResult() is { } text
            ? text.IsWritten switch { true => 0, false => 2, null => 3 } : 1;

    /// <summary>`LynkKey.exe --picture-text file`: writes the text Windows reads in a picture to picture.txt in
    /// the temporary folder, after a line with the languages it can read. Ends with the outcome.</summary>
    public static int PictureText(string file)
    {
        var (outcome, text) = Task.Run(
            () => PictureReader.ReadAsync(() => File.ReadAllBytes(file))).GetAwaiter().GetResult();
        string languages;
        try { languages = string.Join(" ", PictureReader.Languages().Select(one => one.LanguageTag)); }
        catch (Exception error) { languages = error.ToString().ReplaceLineEndings(" "); }
        File.WriteAllLines(Path.Combine(Path.GetTempPath(), "picture.txt"), [languages, text]);
        return (int)outcome;
    }

    /// <summary>`LynkKey.exe --field`: 0 when the app in front tells of the field being written in. What it tells,
    /// but none of the text, goes to field.txt in the temporary folder.</summary>
    public static int Field()
    {
        var lines = Task.Run(async () =>
        {
            if (await WritingField.ReadAsync() is not { } field) return [$"{WritingField.AppInFront()} tells of no field"];
            var (pieces, _) = await ChatWindow.ReadAsync(field.Window, field.Frame, CancellationToken.None);
            return new[]
            {
                $"{field.App} ({field.AppName}), hints wanted: {Core.WantsHints(Settings.Load().Json, field.App)}",
                $"text {field.Text.Length}, caret {field.Caret}, before {field.Before.Length}, after {field.After.Length}",
                $"caret at {field.CaretPlace}, field {field.Frame}, stands: {await field.StandsAsync()}",
                $"{pieces.Length} texts above it",
            };
        }).GetAwaiter().GetResult();
        File.WriteAllLines(Path.Combine(Path.GetTempPath(), "field.txt"), lines);
        return lines.Length > 1 ? 0 : 1;
    }

    /// <summary>Every panel once, for its texts and its parts.</summary>
    private static void Panels()
    {
        _ = new TrayPanel(null, false);
        var connected = Settings.Of("{}");
        connected.Use(new JsonObject { ["id"] = "a", ["name"] = "a", ["address"] = "https://a.b", ["model"] = "a" });
        _ = new TrayPanel(null, false, connected);
        foreach (var hasKeys in new[] { true, false })
        {
            _ = new NextWordsPanel("a", hasKeys, () => { });
            _ = new VersionsPanel(["a", "b"], hasKeys, _ => { }, () => { }, () => { });
        }
        _ = new ChatQuestionPanel("a", "a", _ => { });
        _ = new ChatsAreOffPanel(() => { });
        string[] actions =
        [
            "correct", "clarify", "natural", "shorten", "formal", "friendly", "expand", "summarize", "keyPoints",
            "compose", "otherWords", "readerView", "english", "vietnamese",
        ];
        _ = new TextMenu(new Core.Offer(actions, actions, 2, Replies: true));
        _ = new TextMenu(new Core.Offer([], [], 0, Replies: true));
        _ = new TextMenu(new Core.Offer([], [], 0, TakesRequest: false));
        _ = new TextMenu(new Core.Offer(["correct"], [], 2, TakesRequest: false));
        _ = new WordPanel(new Core.Mistake(0, "a", "b", IsSpelling: true), 1, _ => { });
        _ = new WordPanel(new Core.Mistake(0, "a", "", IsSpelling: false), 0, _ => { });
        _ = new MistakeHint(new Core.Mistake(0, "a", "", IsSpelling: false), 1, () => { });
        _ = new AppsSheet("A", ["a.exe"], OpenApps.Now());
        _ = new WordsPanel(["a"], _ => { });
        _ = new ReaderPanel([new("tone", "a", null), new("takeaway", "a", null), new("unclear", "a", null), new("better", "a", null)]);
        _ = new SelectionButton(true, () => { });
        _ = new SelectionButton(false, () => { });
        var bar = new ResultBar();
        bar.ShowWorking();
        bar.ShowDone("correct", 0, [], false);
        bar.ShowDone("correct", 1, [], false);
        bar.ShowDone("clarify", null, ["shorten", "friendly", "formal", "keyPoints"], false);
        bar.ShowDone("clarify", null, [], true);
        bar.ShowNotice("a");
        foreach (var text in new[] { "Select the text first", "Ready. Press Ctrl+V to replace", "The text has changed", "Press keys…", "Off", "Already used above", "Used by another app",
            "Use Ctrl or Alt, and one more", "There is no copied text", "Where %@ may read as I write",
            "No app yet. Only your spelling is checked, on this PC.", "Remove “%@”" })
            _ = Text.Of(text);
        foreach (var kind in new[] { "message", "menu", "listing", "article", "text" })
            _ = ReadingPanel.ToShow(new Core.Reading(kind, "a", ["a"], [new("a", "a", "1")], [new("a", "a", null)]));
        ReadingPanel.ToRead("{}", "").ShowProblems();
        _ = ReadingPanel.OfNothing();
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
}
