using System.IO;
using System.Text.Json.Nodes;

namespace LynkKey;

/// <summary>What the build runs on the finished app: `LynkKey.exe --check` and
/// `--connect address key`.</summary>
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
            UpdateCheck.Run(Expect);
            Report(Expect);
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

    /// <summary>The address a report opens, against the form it fills in.</summary>
    private static void Report(Action<string, string, string> expect)
    {
        var report = new ProblemReport
        {
            App = "Notepad", AppVersion = "1", Website = " a.vn ", Keys = "a+b & c", Got = "ộ", Expected = "e", Windows = "w",
            LynkKey = "l", Typing = "t", Crashes = "c",
        };
        using var form = new StreamReader(typeof(SelfCheck).Assembly.GetManifestResourceStream("windows-problem.yml")!);
        var ids = form.ReadToEnd().Split('\n').Select(line => line.Trim()).Where(line => line.StartsWith("id: "));
        expect("ids of the issue form", string.Join(" ", ids.Select(line => line[4..])), string.Join(" ", report.Fields.Select(one => one.Id)));
        var (address, copied) = report.Plan();
        expect("report in the address", "True", (copied is null && address.Contains("&website=a.vn&")
            && address.Contains("&keys=a%2Bb%20%26%20c&got=%E1%BB%99&")).ToString());
        (address, copied) = (report with { Got = new string('ộ', 400) }).Plan();
        expect("report too long", "True", (copied!.Contains(new string('ộ', 400)) && address.Length < 700 && !address.Contains("template=")).ToString());
        expect("facts of this PC", "True", ReportFacts.Read().Windows.StartsWith("Windows").ToString());
    }

    /// <summary>Every panel once, for its texts and its parts.</summary>
    private static void Panels()
    {
        _ = new TrayPanel(null, false);
        string[] actions =
        [
            "correct", "clarify", "natural", "shorten", "formal", "friendly", "expand", "summarize", "keyPoints",
            "compose", "otherWords", "readerView", "english", "vietnamese",
        ];
        _ = new TextMenu(new Core.Offer(actions, actions, 2, Replies: true));
        _ = new TextMenu(new Core.Offer([], [], 0, Replies: true));
        _ = new TextMenu(new Core.Offer([], [], 0, TakesRequest: false));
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
            "Use Ctrl or Alt, and one more", "There is no copied text" })
            _ = Text.Of(text);
        foreach (var kind in new[] { "message", "menu", "listing", "article", "text" })
            _ = ReadingPanel.ToShow(new Core.Reading(kind, "a", ["a"], [new("a", "a", "1")], [new("a", "a", null)]));
        ReadingPanel.ToRead("{}", "").ShowProblems();
        foreach (var isOpened in new[] { false, true })
            new ReportWindow(Settings.Of("{}"), isOpened).Fill("a", new string('a', isOpened ? 1 : ProblemReport.MaxLength), "", isOpened);
        foreach (var kind in ProblemReport.Kinds) _ = Text.Of(kind);
        foreach (var text in new[] { "Once, on %@", "%lld times, last on %@", "Lynk copied this report to the clipboard because it is too long to prefill. Paste it here." }) _ = Text.Of(text);
        foreach (var days in new[] { 0, 1, 2 }) _ = Updates.LastCheckLine(DateTime.Now.AddDays(-days), DateTime.Now);
        _ = Updates.LastCheckLine(null, DateTime.Now);
        var window = new UpdateWindow(Pictures.SampleUpdates());
        window.ShowWork("Checking for updates…");
        window.ShowDownload(0.5);
        window.ShowInstalling();
        window.ShowNewest();
        window.ShowOffer(Pictures.SampleUpdate);
        foreach (var what in new[] { "Couldn’t check for updates", "The update was not installed" })
            foreach (var why in new[] { UpdateException.Unreachable, UpdateException.Unreadable, UpdateException.Untrusted, UpdateException.Unsaved, UpdateException.Unfinished })
                window.ShowProblem(what, new UpdateException(why), null);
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
