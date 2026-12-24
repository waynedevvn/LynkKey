using System.Windows;
using System.Windows.Controls;

namespace LynkKey;

/// <summary>"Report a Typing Problem": one window, its draft in memory only. It sends nothing itself: the
/// user reads the page it fills in on GitHub and sends that (D8).</summary>
public partial class ReportWindow : PlainWindow
{
    private static ReportWindow? _open;

    private readonly Settings _settings;
    private readonly bool? _isOn;
    private ReportFacts? _facts;
    private bool _isOpened, _isDiscarded;

    /// <summary>Opens it, or brings the open one to the front.</summary>
    public static async void Open()
    {
        if (_open is { } open) { open.Front(); return; }
        _open = new ReportWindow(Settings.Load(), InputSources.IsOn());
        _open.Closed += (_, _) => _open = null;
        _open.Front();
        var window = _open;
        window.Show(await Task.Run(ReportFacts.Read));
    }

    internal ReportWindow(Settings settings, bool? isOn)
    {
        InitializeComponent();
        (_settings, _isOn) = (settings, isOn);
        Kind.Offer([.. ProblemReport.Kinds.Select(kind => (Text.Of(kind), kind))]);
        Kind.Value = ProblemReport.Kinds[0];
        foreach (var box in Boxes) box.TextChanged += (_, _) => Change();
        Kind.SelectionChanged += (_, _) => Change();
        Apps.SelectionChanged += (_, _) => Change();
        SendsCrashes.Click += (_, _) => Change();
        Closing += (_, closing) =>
        {
            if (_isDiscarded || _isOpened || Boxes.All(box => string.IsNullOrWhiteSpace(box.Text))) return;
            closing.Cancel = true;
            Ask(true);
        };
        Change();
    }

    private TextBox[] Boxes => [Website, Keys, Got, Expected];

    internal void Show(ReportFacts facts)
    {
        _facts = facts;
        foreach (var app in facts.Apps) Apps.Items.Add(new Choice(app.Name, app.Path));
        Apps.SelectedItem = Apps.Items.OfType<Choice>().FirstOrDefault(one => one.Value == facts.Last?.Path);
        CrashRow.Detail = facts.Crashes ?? "";
        CrashPart.Visibility = facts.Crashes is null ? Visibility.Collapsed : Visibility.Visible;
        Change();
    }

    private ProblemReport Report
    {
        get
        {
            var app = _facts?.Apps.FirstOrDefault(one => one.Path == (Apps.SelectedItem as Choice)?.Value);
            return new ProblemReport
            {
                App = app?.Name ?? "", AppVersion = app?.Version, Website = Website.Text, Kind = Kind.Value, Keys = Keys.Text,
                Got = Got.Text, Expected = Expected.Text, Windows = _facts?.Windows ?? "", LynkKey = Build.ReportName,
                Typing = ReportFacts.Typing(_settings, _isOn), Crashes = SendsCrashes.IsChecked == true ? _facts?.Crashes : null,
            };
        }
    }

    /// <summary>A change after the page was opened makes this a report not sent yet.</summary>
    private void Change()
    {
        _isOpened = false;
        ShowState();
    }

    private void ShowState()
    {
        var report = Report;
        var isLong = report.Plan().Copied is not null;
        Included.Text = Text.Of("%@: %@. Only what’s shown in this window is sent.", Text.Of("Included"), report.Included);
        (CopyReport.IsEnabled, SendReport.IsEnabled) = (_facts is not null, report.App.Length > 0);
        SendReport.Content = Text.Of(isLong ? "Copy Report and Open GitHub" : "Open on GitHub");
        SendReport.Visibility = _isOpened ? Visibility.Collapsed : Visibility.Visible;
        Again.Visibility = Done.Visibility = _isOpened ? Visibility.Visible : Visibility.Collapsed;
        Status.Visibility = _isOpened || isLong ? Visibility.Visible : Visibility.Collapsed;
        StatusSign.Kind = _isOpened ? "Taken" : "Mark";
        StatusSign.Foreground = _isOpened ? Tiles.Green : Tiles.Orange;
        StatusText.Text = _isOpened
            ? Text.Of("Opened the report page on GitHub. This window keeps what you wrote until you close it.")
            : Text.Of("This report is too long for GitHub to fill in. When opening GitHub, Lynk copies the whole report to the clipboard, replacing what’s there, so you can paste it into the report page.");
    }

    /// <summary>For the pictures: made up, and as after opening the page.</summary>
    internal void Fill(string keys, string got, string expected, bool isOpened)
    {
        (Keys.Text, Got.Text, Expected.Text) = (keys, got, expected);
        _isOpened = isOpened;
        ShowState();
    }

    internal void Ask(bool asks)
    {
        Veil.Visibility = asks ? Visibility.Visible : Visibility.Collapsed;
        Page.IsEnabled = !asks;
        if (asks) KeepWriting.Focus();
    }

    protected override bool Leave()
    {
        if (!Veil.IsVisible) return false;
        Ask(false);
        return true;
    }

    private void Copy(object sender, RoutedEventArgs e) => Selection.Copy(Report.Whole);

    private void Send(object sender, RoutedEventArgs e)
    {
        var (address, copied) = Report.Plan();
        if (copied is not null && !Selection.Copy(copied)) return;
        _isOpened = MainWindow.Browse(address);
        ShowState();
    }

    private void OpenIssues(object sender, RoutedEventArgs e) => MainWindow.Browse(ProblemReport.Issues + "?q=is%3Aissue");
    private void End(object sender, RoutedEventArgs e) => Close();
    private void Keep(object sender, RoutedEventArgs e) => Ask(false);

    internal void Discard(object? sender = null, RoutedEventArgs? e = null)
    {
        _isDiscarded = true;
        Close();
    }
}
