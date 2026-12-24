using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shell;

namespace LynkKey;

/// <summary>Over the settings page: the apps in which the AI service may read what is written without being
/// asked (ReadableAppsSheet in AITab.swift).</summary>
internal sealed class AppsSheet : Border
{
    private readonly List<string> _chosen;

    public event Action<string[]>? Changed;
    public event Action? Done;

    /// <param name="chosen">Come first, and stay in their place when switched off.</param>
    public AppsSheet(string service, string[] chosen, IEnumerable<OpenApps.App> open)
    {
        _chosen = [.. chosen];
        Background = new SolidColorBrush(Color.FromArgb(0x59, 0, 0, 0));
        WindowChrome.SetIsHitTestVisibleInChrome(this, true);

        var title = Parts.Words(Text.Of("Where %@ may read as I write", service), 13, FontWeights.SemiBold);
        title.Margin = new Thickness(10, 0, 10, 2);
        var note = new TextBlock
        {
            Text = Text.Of(
                "%@ gets the paragraph you write, the text around it and the app’s name, each time you pause.", service),
        };
        note.SetResourceReference(StyleProperty, "Detail");
        note.Margin = new Thickness(10, 0, 10, 10);

        var rows = new StackPanel();
        foreach (var app in chosen.Select(OpenApps.Find).Concat(open.Where(one => !chosen.Contains(one.Id))))
        {
            if (rows.Children.Count > 0)
            {
                var line = new Border();
                line.SetResourceReference(StyleProperty, "LineStyle");
                rows.Children.Add(line);
            }
            rows.Children.Add(Row(app));
        }
        var card = new Border
        {
            Child = new ScrollViewer { Content = rows, MaxHeight = 300, VerticalScrollBarVisibility = ScrollBarVisibility.Auto },
            Visibility = rows.Children.Count > 0 ? Visibility.Visible : Visibility.Collapsed,
        };
        card.SetResourceReference(StyleProperty, "CardStyle");

        var hint = Parts.Words(Text.Of("Open an app to see it here."), 12, color: "Soft");
        hint.Margin = new Thickness(10, 0, 0, 0);
        var done = new Button { Content = Text.Of("Done"), IsDefault = true };
        done.SetResourceReference(StyleProperty, "MainFoot");
        done.Click += (_, _) => Done?.Invoke();
        var foot = Parts.Sides(hint, done);
        foot.Margin = new Thickness(0, 18, 0, 0);

        var sheet = new Border
        {
            Width = 440, VerticalAlignment = VerticalAlignment.Center, CornerRadius = new CornerRadius(14),
            Padding = new Thickness(20), Child = Parts.Stack(title, note, card, foot),
        };
        sheet.SetResourceReference(BackgroundProperty, "Sheet");
        Child = sheet;
        Loaded += (_, _) => done.Focus();
    }

    private DockPanel Row(OpenApps.App app)
    {
        var icon = new Image { Source = app.Icon, Width = 24, Height = 24, Margin = new Thickness(0, 0, 10, 0) };
        DockPanel.SetDock(icon, Dock.Left);
        var name = Parts.Words(app.Name);
        name.Margin = new Thickness(0, 0, 10, 0);
        var may = new CheckBox { IsChecked = _chosen.Contains(app.Id), VerticalAlignment = VerticalAlignment.Center };
        AutomationProperties.SetName(may, app.Name);
        may.Click += (_, _) =>
        {
            _chosen.Remove(app.Id);
            if (may.IsChecked == true) _chosen.Add(app.Id);
            Changed?.Invoke([.. _chosen]);
        };
        var row = Parts.Sides(name, may);
        row.Children.Insert(0, icon);
        row.Margin = new Thickness(0, 8, 0, 8);
        return row;
    }
}
