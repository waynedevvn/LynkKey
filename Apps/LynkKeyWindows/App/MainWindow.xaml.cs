using System.Diagnostics;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Controls;

namespace LynkKey;

public partial class MainWindow : Window
{
    private sealed record Choice(string Name, string Value)
    {
        public override string ToString() => Name;
    }

    private static readonly string[] Examples = ["tooi yeeu tieengs Vieetj", "to6i ye6u tie6ng1 Vie6t5"];

    private readonly Core.Preset[] _presets = Core.Presets();
    private Settings _settings = Settings.Load();
    private bool _isFilling = true;

    public MainWindow()
    {
        InitializeComponent();
        Offer(Method, ("Telex", "telex"), ("Simple Telex", "simpleTelex"), ("VNI", "vni"));
        Offer(Tone, ("Modern", "modern"), ("Classic", "classic"));
        Offer(Consonants, ("Off", "off"), ("f → ph, g → ng…", "consonantShortcuts"), ("Keep z, f, w, j", "allowZFWJ"));
        foreach (var preset in _presets) Preset.Items.Add(new Choice(preset.Name, preset.Address));
        Preset.Items.Add(new Choice(Text.Of("Other"), ""));
        Preset.SelectedIndex = 0;
        Version.Text = $"Lynk Key {typeof(App).Assembly.GetName().Version?.ToString(3)}";
        Fill();
        foreach (var box in new[] { Method, Tone, Consonants }) box.SelectionChanged += (_, _) => Keep();
        foreach (var box in new[] { Refine, Restore, Free, Marks }) box.Click += (_, _) => Keep();
        Voice.LostFocus += (_, _) => Keep();
        Closing += (_, _) => Keep();
        // Written on the first run too, so that the text service has them.
        _settings.WriteOptions();
    }

    private static void Offer(ComboBox box, params (string Key, string Value)[] choices)
    {
        foreach (var (key, value) in choices) box.Items.Add(new Choice(Text.Of(key), value));
    }

    private static void Choose(ComboBox box, string value) =>
        box.SelectedItem = box.Items.OfType<Choice>().FirstOrDefault(one => one.Value == value);

    private static string Chosen(ComboBox box) => ((Choice)box.SelectedItem).Value;

    private void Fill()
    {
        _isFilling = true;
        Choose(Method, _settings.TypingMethod);
        Choose(Tone, _settings.TonePlacement);
        Choose(Consonants, _settings.Advanced);
        (Refine.IsChecked, Restore.IsChecked) = (_settings.AiRefine, _settings.AutoRestore);
        (Free.IsChecked, Marks.IsChecked) = (_settings.FreeMarking, _settings.AddMarks);
        Voice.Text = _settings.Voice;
        _isFilling = false;
        ShowExample();
        ShowService();
    }

    private void Keep()
    {
        if (_isFilling) return;
        _settings.TypingMethod = Chosen(Method);
        _settings.TonePlacement = Chosen(Tone);
        _settings.Advanced = Chosen(Consonants);
        (_settings.AiRefine, _settings.AutoRestore) = (Refine.IsChecked == true, Restore.IsChecked == true);
        (_settings.FreeMarking, _settings.AddMarks) = (Free.IsChecked == true, Marks.IsChecked == true);
        _settings.Voice = Voice.Text;
        _settings.Save();
        ShowExample();
    }

    /// <summary>From the engine itself (N5).</summary>
    private void ShowExample()
    {
        var keys = Examples[_settings.TypingMethod == "vni" ? 1 : 0];
        Example.Text = Text.Of("%@ gives %@.", keys, Core.Preview(_settings.Json, keys));
    }

    private void AddKeyboard(object sender, RoutedEventArgs e) =>
        KeyboardNote.Text = Text.Of(Keyboards.Add()
            ? "Lynk is in your keyboard list. Press Win + Space to choose it."
            : "Couldn’t Turn On Lynk");

    // MARK: - The AI service

    private void ShowService()
    {
        var service = _settings.Service;
        ServiceState.Text =
            service is null ? Text.Of("Add a Service") : Text.Of("Using %@", service["name"]!);
        Disconnect.Visibility = service is null ? Visibility.Collapsed : Visibility.Visible;
    }

    private Core.Preset? ChosenPreset => Preset.SelectedIndex < _presets.Length ? _presets[Preset.SelectedIndex] : null;

    private void ChoosePreset(object sender, SelectionChangedEventArgs e)
    {
        var preset = ChosenPreset;
        AddressRow.Visibility = preset is null ? Visibility.Visible : Visibility.Collapsed;
        KeyLinkText.Text = preset is null ? "" : Text.Of("Get a key from %@", preset.Name);
        ServiceNote.Text = preset is null ? "" : Text.Of("%@ gets the text you ask about.", preset.Name);
    }

    private void OpenKeyPage(object sender, RoutedEventArgs e)
    {
        if (ChosenPreset is { } preset)
            Process.Start(new ProcessStartInfo(preset.KeyPage) { UseShellExecute = true })?.Dispose();
    }

    private async void SaveService(object sender, RoutedEventArgs e)
    {
        var preset = ChosenPreset;
        var service = new JsonObject
        {
            ["id"] = _settings.Service?["id"]?.GetValue<string>() ?? Guid.NewGuid().ToString(),
            ["name"] = preset?.Name ?? Text.Of("My service"),
            ["address"] = preset?.Address ?? Address.Text,
            ["model"] = "",
        };
        Connect.IsEnabled = false;
        ServiceNote.Text = Text.Of("Working…");
        var (saved, problem) = await Core.SaveServiceAsync(service, ServiceKey.Password, preset?.Models ?? []);
        Connect.IsEnabled = true;
        ServiceNote.Text = problem ?? Text.Of("Saved");
        if (saved is null) return;
        ServiceKey.Clear();
        _settings.Use(saved);
        _settings.Save();
        ShowService();
    }

    private async void RemoveService(object sender, RoutedEventArgs e)
    {
        if (_settings.Service?["id"]?.GetValue<string>() is not { } id) return;
        _settings.Use(null);
        _settings.Save();
        ShowService();
        await Core.RemoveServiceAsync(id);
    }

    /// <summary>For the pictures of the window (`SelfCheck.Capture`).</summary>
    internal TabControl Tabs => (TabControl)Content;
}
