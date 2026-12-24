using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Animation;

namespace LynkKey;

/// <summary>Where the AI service may read while the user writes, and the words that are never mistakes.</summary>
public partial class MainWindow
{
    private AppsSheet? _apps;

    // MARK: - Where the service may read

    private void ShowReading()
    {
        var service = _settings.Service?["name"]?.GetValue<string>();
        ReadingCard.Visibility = service is null || !_settings.ReadsWhileWriting ? Visibility.Collapsed : Visibility.Visible;
        if (service is null) return;
        ReadingRow.Title = Text.Of("Where %@ may read as I write", service);
        var chosen = _settings.AiApps;
        ReadingRow.Detail = chosen.Length == 0
            ? Text.Of("No app yet. Only your spelling is checked, on this PC.")
            : string.Join(", ", chosen.Select(app => OpenApps.Find(app).Name));
    }

    private void ChooseApps(object sender, RoutedEventArgs e) => ShowApps(OpenApps.Now());

    internal void ShowApps(IEnumerable<OpenApps.App> open)
    {
        if (_settings.Service?["name"]?.GetValue<string>() is not { } service) return;
        Open("ai");
        _apps = new AppsSheet(service, _settings.AiApps, open);
        _apps.Changed += chosen =>
        {
            _settings.AiApps = chosen;
            _settings.Save();
            ShowReading();
        };
        _apps.Done += CloseApps;
        All.Children.Add(_apps);
        Page.IsEnabled = false;
        if (!Palette.MovesLess)
            _apps.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromSeconds(0.16)));
    }

    internal void CloseApps()
    {
        All.Children.Remove(_apps);
        _apps = null;
        Page.IsEnabled = true;
    }

    // MARK: - Words that are never mistakes

    private void ShowWords()
    {
        OwnWords.Children.Clear();
        foreach (var word in _settings.OwnWords)
        {
            var close = Parts.Icon("Close", 8, "Soft", 3);
            close.SetResourceReference(Glyph.ForegroundProperty, "Soft");
            close.Margin = new Thickness(6, 1, 0, 0);
            var chip = new Button
            {
                Content = new StackPanel { Orientation = Orientation.Horizontal, Children = { Parts.Words(word), close } },
                Padding = new Thickness(9, 0, 9, 0), Margin = new Thickness(0, 0, 6, 6),
            };
            AutomationProperties.SetName(chip, Text.Of("Remove “%@”", word));
            chip.Click += (_, _) => KeepWords([.. _settings.OwnWords.Where(one => one != word)]);
            OwnWords.Children.Add(chip);
        }
        WordsLine.Visibility = WordsBox.Visibility = OwnWords.Children.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    private void KeepWords(string[] words)
    {
        _settings.OwnWords = words;
        _settings.Save();
        ShowWords();
    }

    private void LearnWord(object sender, KeyEventArgs press)
    {
        if (press.Key != Key.Enter) return;
        press.Handled = true;
        _settings.Learn(NewWord.Text);
        NewWord.Clear();
        KeepWords(_settings.OwnWords);
    }
}
