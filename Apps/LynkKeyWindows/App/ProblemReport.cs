namespace LynkKey;

/// <summary>What the report window holds and the GitHub issue it fills in (D8). The address carries
/// only what the window shows, as the window promises. After ProblemReport.swift of the Mac app,
/// whose fields and wording are of macOS.</summary>
public sealed record ProblemReport
{
    public const string Issues = "https://github.com/waynedevvn/LynkKey/issues";
    /// <summary>In .github/ISSUE_TEMPLATE.</summary>
    private const string Form = "windows-problem.yml";

    /// <summary>The longest address with the whole report in it: Windows hands a browser at most 2,081
    /// characters, fewer than GitHub reads.</summary>
    public const int MaxLength = 2000;

    /// <summary>"Problem", by the keys of the catalog.</summary>
    public static readonly string[] Kinds = ["Missing Text", "Repeated Text", "Wrong Marks", "Other"];

    public string App { get; init; } = "";
    public string? AppVersion { get; init; }
    public string Website { get; init; } = "";
    public string Kind { get; init; } = Kinds[0];
    public string Keys { get; init; } = "";
    public string Got { get; init; } = "";
    public string Expected { get; init; } = "";
    public string Windows { get; init; } = "";
    public string LynkKey { get; init; } = "";
    /// <summary>How the user types: the method, the tone marks, and what is not as at first.</summary>
    public string Typing { get; init; } = "";
    public string? Crashes { get; init; }

    public string Title => $"{App}: {Text.Of(Kind)}";

    private string AppLine => AppVersion is null ? App : $"{App} {AppVersion}";

    /// <summary>"Included": what the window adds to the words of the user.</summary>
    public string Included => string.Join(" · ", new[] { Windows, LynkKey, Typing, AppLine }.Where(one => one.Length > 0));

    /// <summary>What the issue gets, by the ids of its form.</summary>
    public IEnumerable<(string Id, string Value)> Fields => new[]
    {
        ("app", App), ("app-version", AppVersion ?? ""), ("website", Website.Trim()), ("problem", Text.Of(Kind)),
        ("keys", Keys), ("got", Got), ("expected", Expected), ("windows", Windows), ("lynkkey-version", LynkKey),
        ("settings", Typing), ("lynkkey-crashes", Crashes ?? ""),
    }.Where(one => one.Item2.Length > 0);

    /// <summary>The page to open, and what to put on the clipboard first when the address cannot carry it.</summary>
    public (string Address, string? Copied) Plan(int maxLength = MaxLength)
    {
        var whole = Address([("template", Form), ("title", Title), .. Fields]);
        if (whole.Length <= maxLength) return (whole, null);
        var prompt = Text.Of("Lynk copied this report to the clipboard because it is too long to prefill. Paste it here.");
        return (Address([("title", Title), ("body", prompt)]), Whole);
    }

    private static string Address(IEnumerable<(string Name, string Value)> query) =>
        $"{Issues}/new?" + string.Join("&", query.Select(one => $"{one.Name}={Uri.EscapeDataString(one.Value)}"));

    /// <summary>For "Copy Report": the title, then what the window shows under its labels.</summary>
    public string Whole
    {
        get
        {
            var lines = new[]
            {
                ("App", AppLine), ("Website", Website.Trim()), ("Problem", Text.Of(Kind)), ("Keys typed", Keys),
                ("Text that came out", Got), ("Correct text", Expected),
                ("Included", string.Join(" · ", new[] { Windows, LynkKey, Typing }.Where(one => one.Length > 0))),
                ("Lynk quit unexpectedly", Crashes ?? ""),
            };
            return string.Join(Environment.NewLine, [Title, "", .. lines
                .Where(line => line.Item2.Length > 0).Select(line => $"{Text.Of(line.Item1)}: {line.Item2}")]);
        }
    }
}
