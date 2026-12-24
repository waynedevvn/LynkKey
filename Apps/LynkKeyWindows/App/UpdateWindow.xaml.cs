using System.Windows;
using System.Windows.Controls;

namespace LynkKey;

/// <summary>What Sparkle's windows do on the Mac: tells whether there is an update, and installs it when the
/// user says so (D7).</summary>
public partial class UpdateWindow : PlainWindow
{
    private static UpdateWindow? _open;

    private readonly Updates _updates;
    private readonly CancellationTokenSource _stop = new();
    private Update? _update;
    private Func<Task>? _act;

    internal UpdateWindow(Updates updates)
    {
        InitializeComponent();
        _updates = updates;
        Closed += (_, _) => _stop.Cancel();
    }

    /// <summary>The user asks, and is told whatever the answer is.</summary>
    public static async void Check()
    {
        if (_open is { } open) { open.Front(); return; }
        if (Updates.Shared is not { IsBusy: false } updates) return;
        await Opened(updates).CheckAsync();
    }

    /// <summary>When Lynk Key is opened: shows itself only for an update.</summary>
    public static async void CheckIfDue()
    {
        if (_open is not null || Updates.Shared is not { } updates) return;
        updates.Tidy();
        if (!updates.IsDue(DateTime.Now)) return;
        try
        {
            if (await updates.CheckAsync(false) is { } update && _open is null) Opened(updates).ShowOffer(update);
        }
        catch (UpdateException) { }
    }

    private static UpdateWindow Opened(Updates updates)
    {
        var window = new UpdateWindow(updates);
        window.Closed += (_, _) => _open = null;
        _open = window;
        window.ShowWork("Checking for updates…");
        window.Front();
        return window;
    }

    private async Task CheckAsync()
    {
        ShowWork("Checking for updates…");
        try
        {
            if (await _updates.CheckAsync(true) is { } update) ShowOffer(update);
            else ShowNewest();
        }
        catch (UpdateException error) { ShowProblem("Couldn’t check for updates", error, CheckAsync); }
    }

    private async Task InstallAsync()
    {
        if (_update is not { } update) return;
        ShowWork("Downloading…");
        (Progress.Value, Progress.Visibility) = (0, Visibility.Visible);
        try
        {
            using var installer = await _updates.DownloadAsync(
                update, new Progress<double>(share => Progress.Value = share), _stop.Token);
            ShowInstalling();
            await installer.RunAsync();
            Close();
        }
        catch (OperationCanceledException) { }
        catch (UpdateException error) { ShowProblem("The update was not installed", error, InstallAsync); }
    }

    // MARK: - States

    private void Show(string heading, string detail, string leaving, string? act, Func<Task>? run)
    {
        (Heading.Text, Detail.Text) = (heading, detail);
        Detail.Visibility = detail.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        Leaving.Content = Text.Of(leaving);
        Act.Content = act is null ? "" : Text.Of(act);
        Act.Visibility = act is null ? Visibility.Collapsed : Visibility.Visible;
        _act = run;
        NotesCard.Visibility = Skip.Visibility = Progress.Visibility = Works.Visibility = Visibility.Collapsed;
        Leaving.Visibility = Visibility.Visible;
    }

    internal void ShowWork(string what)
    {
        Show(Text.Of(what), "", "Cancel", null, null);
        Works.Visibility = Visibility.Visible;
    }

    internal void ShowDownload(double share)
    {
        ShowWork("Downloading…");
        (Progress.Value, Progress.Visibility) = (share, Visibility.Visible);
    }

    /// <summary>From here on Windows asks, so there is no button to stop it.</summary>
    internal void ShowInstalling()
    {
        ShowWork("Installing…");
        Leaving.Visibility = Visibility.Collapsed;
    }

    internal void ShowNewest() =>
        Show(Text.Of("You have the newest version"), Build.Name, "Close", null, null);

    internal void ShowProblem(string what, UpdateException error, Func<Task>? again) =>
        Show(Text.Of(what), Text.Of(error.Message), "Close", "Try Again", again);

    internal void ShowOffer(Update update)
    {
        _update = update;
        Show(
            Text.Of("A new version of Lynk Key is out"),
            Text.Of("Version %@ (%lld). You have %@ (%lld). Windows asks before it installs, then Lynk Key opens again.",
                update.Version, update.Build, Build.Version, Build.Number),
            "Later", "Install Update", InstallAsync);
        Skip.Visibility = Visibility.Visible;
        Notes.Children.Clear();
        foreach (var (isHeading, text) in UpdateFeed.Lines(update.Notes))
        {
            var line = Parts.Words(text, 12.5, isHeading ? FontWeights.SemiBold : null);
            (line.TextWrapping, line.Margin) = (TextWrapping.Wrap, new Thickness(0, isHeading && Notes.Children.Count > 0 ? 12 : 0, 0, 5));
            if (isHeading) { Notes.Children.Add(line); continue; }
            var point = Parts.Words("•  ", 12.5);
            point.VerticalAlignment = VerticalAlignment.Top;
            DockPanel.SetDock(point, Dock.Left);
            Notes.Children.Add(new DockPanel { Children = { point, line } });
        }
        NotesCard.Visibility = Notes.Children.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    // MARK: - Buttons

    private async void Go(object sender, RoutedEventArgs e) => await (_act?.Invoke() ?? Task.CompletedTask);
    private void End(object sender, RoutedEventArgs e) => Close();

    private void SkipUpdate(object sender, RoutedEventArgs e)
    {
        if (_update is { } update) _updates.Choices.Skipped = update.Build;
        Close();
    }
}
