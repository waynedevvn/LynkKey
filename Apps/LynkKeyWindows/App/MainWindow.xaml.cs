using System.Diagnostics;
using System.IO;
using System.Text.Json.Nodes;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace LynkKey;

/// <summary>The one window, in the four tabs of the Mac app. It shows only what works on Windows.</summary>
public partial class MainWindow : Window
{
    private const string Example = "Em đã gữi báo cáo, chị sem giúp em nhé.";
    private const string Source = "https://github.com/waynedevvn/LynkKey";

    private readonly Core.Preset[] _presets = Core.Presets();
    private Settings _settings = Settings.Load();
    private bool _isFilling = true;
    /// <summary>The service the form is about; null for a new one.</summary>
    private JsonObject? _edited;

    public MainWindow()
    {
        InitializeComponent();
        UninstallButton.IsEnabled = Uninstaller() is not null;
        Tabs.Offer(
            (Text.Of("Home"), "home"), (Text.Of("Writing with AI"), "ai"), (Text.Of("Shortcuts"), "shortcuts"),
            (Text.Of("Advanced"), "advanced"));
        Method.Offer(("Telex", "telex"), ("VNI", "vni"), (Text.Of("Simple Telex"), "simpleTelex"));
        Tone.Offer(("hoà", "modern"), ("hòa", "classic"));
        foreach (var (name, value) in new[] {
            ("Off", "off"), ("f → ph, g → ng…", "consonantShortcuts"), ("Keep z, f, w, j", "allowZFWJ") })
            Consonants.Items.Add(new Choice(Text.Of(name), value));
        foreach (var preset in _presets) Preset.Items.Add(new Choice(preset.Name, preset.Address));
        Preset.Items.Add(new Choice(Text.Of("Other"), ""));
        VersionRow.Title = Build.Name;

        Tabs.SelectionChanged += (_, _) => ShowTab();
        Tabs.Value = "home";
        Fill();
        foreach (var part in new[] { Method, Tone }) part.SelectionChanged += (_, _) => Keep();
        Consonants.SelectionChanged += (_, _) => Keep();
        OfferTypefaces();
        Face.SelectionChanged += (_, _) =>
        {
            if (Face.SelectedItem is not string name) return;
            _settings.Typeface = name;
            _settings.Save();
            Typefaces.Use(name);
        };
        foreach (var part in new[] { Mistakes, NextWords, InChats, Refine, Anywhere, Restore, Free, Marks, OneIcon }) part.Click += (_, _) => Keep();
        foreach (var field in new[] { Voice, ChatName }) field.LostFocus += (_, _) => Keep();
        foreach (var field in ShortcutFields) field.Chosen = keys => KeepKeys(field.Job, keys);
        Try.TextChanged += (_, _) => { TryNote.Text = ""; ShowTry(); };
        Closing += (_, _) => Keep();
        PreviewKeyDown += (_, press) =>
        {
            if (press.Key != Key.Escape || !(Veil.IsVisible || _apps is not null)) return;
            press.Handled = true;
            if (_apps is null) CloseForm();
            else CloseApps();
        };
        FollowUpdates();
        // The panel of the icon changes the same settings, and Windows the list of keyboards.
        Activated += (_, _) => { if (!Veil.IsVisible && _apps is null && Palette.Forced is null) Fill(); };
    }

    /// <summary>For the pictures of the window (`Pictures`).</summary>
    internal static readonly string[] AllTabs = ["home", "ai", "shortcuts", "advanced"];

    internal void CloseWithoutSaving()
    {
        _isFilling = true;
        Close();
    }

    internal void Open(string tab) => Tabs.Value = tab;

    private void ShowTab()
    {
        foreach (var (name, page) in new[] { ("home", Home), ("ai", AI), ("shortcuts", Shortcuts), ("advanced", More) })
        {
            var isShown = Tabs.Value == name;
            if (isShown && !page.IsVisible && IsLoaded && !Palette.MovesLess)
                page.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromSeconds(0.18)));
            page.Visibility = isShown ? Visibility.Visible : Visibility.Collapsed;
        }
    }

    private void Minimize(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;
    private void CloseWindow(object sender, RoutedEventArgs e) => Close();
    private void OpenAI(object sender, RoutedEventArgs e)
    {
        Open("ai");
        if (_settings.Service is null) ShowForm(null);
    }

    /// <summary>False when no browser takes the page.</summary>
    internal static bool Browse(string page)
    {
        try
        {
            Process.Start(new ProcessStartInfo(page) { UseShellExecute = true })?.Dispose();
            return true;
        }
        catch (System.ComponentModel.Win32Exception) { return false; }
    }

    /// <summary>The user wants an area of the screen translated; this window is out of its way.</summary>
    public event Action? ChoosesArea;

    private void ChooseArea(object sender, RoutedEventArgs e)
    {
        WindowState = WindowState.Minimized;
        ChoosesArea?.Invoke();
    }

    private void OpenSource(object sender, RoutedEventArgs e) => Browse(Source);
    /// <summary>It asks before it removes anything, and closes Lynk Key itself.</summary>
    private void Uninstall(object sender, RoutedEventArgs e)
    {
        if (Uninstaller() is { } file) Browse(file);
    }

    /// <summary>The one the installer left beside the app; null in a build that was not installed.</summary>
    internal static string? Uninstaller() =>
        Directory.EnumerateFiles(AppContext.BaseDirectory, "unins*.exe").Max();

    private void OpenReport(object sender, RoutedEventArgs e) => ReportWindow.Open();

    // MARK: - Updates (D7)

    /// <summary>The rows are there only in a build that updates itself (N5).</summary>
    private void FollowUpdates()
    {
        if (Updates.Shared is not { } updates) return;
        void show()
        {
            UpdateRow.Detail = Updates.LastCheckLine(updates.Choices.LastCheck, DateTime.Now);
            CheckUpdates.IsEnabled = !updates.IsBusy;
            AutomaticUpdates.IsChecked = updates.Choices.IsAutomatic;
            EarlyVersions.IsChecked = updates.Choices.GetsEarly != false;
            EarlyRow.Visibility = updates.Choices.StableExists ? Visibility.Visible : Visibility.Collapsed;
        }
        UpdateRows.Visibility = Visibility.Visible;
        CheckUpdates.Click += (_, _) => UpdateWindow.Check();
        AutomaticUpdates.Click += (_, _) => updates.Choices.IsAutomatic = AutomaticUpdates.IsChecked == true;
        EarlyVersions.Click += (_, _) => updates.Choices.GetsEarly = EarlyVersions.IsChecked == true;
        updates.Changed += show;
        Closed += (_, _) => updates.Changed -= show;
        show();
    }

    // MARK: - Settings

    internal void Fill(Settings? sample = null)
    {
        _isFilling = true;
        _settings = sample ?? Settings.Load();
        (Method.Value, Tone.Value) = (_settings.TypingMethod, _settings.TonePlacement);
        Consonants.SelectedItem = Consonants.Items.OfType<Choice>().FirstOrDefault(one => one.Value == _settings.Advanced);
        (Refine.IsChecked, Anywhere.IsChecked) = (_settings.AiRefine, _settings.OffersAnywhere);
        Mistakes.IsChecked = _settings.PointsOutMistakes;
        (Restore.IsChecked, Free.IsChecked, Marks.IsChecked) = (_settings.AutoRestore, _settings.FreeMarking, _settings.AddMarks);
        OneIcon.IsChecked = _settings.OneIcon;
        OneIconRow.Visibility = SystemIndicator.IsWindows11 ? Visibility.Visible : Visibility.Collapsed;
        (NextWords.IsChecked, InChats.IsChecked) = (_settings.SuggestNext, _settings.SuggestVersions);
        if (!Voice.IsKeyboardFocused) Voice.Text = _settings.Voice;
        if (!ChatName.IsKeyboardFocused) ChatName.Text = _settings.ChatName;
        TurnOnCard.Visibility = InputSources.IsOn() == false ? Visibility.Visible : Visibility.Collapsed;
        ShowLogin();
        _isFilling = false;
        ShowFree();
        ShowServices();
        ShowKeys();
        ShowTry();
        ShowWords();
    }

    private void Keep()
    {
        if (_isFilling) return;
        _settings.TypingMethod = Method.Value;
        _settings.TonePlacement = Tone.Value;
        _settings.Advanced = ((Choice)Consonants.SelectedItem).Value;
        (_settings.AiRefine, _settings.OffersAnywhere) = (Refine.IsChecked == true, Anywhere.IsChecked == true);
        (_settings.AutoRestore, _settings.FreeMarking) = (Restore.IsChecked == true, Free.IsChecked == true);
        (_settings.AddMarks, _settings.OneIcon) = (Marks.IsChecked == true, OneIcon.IsChecked == true);
        // Only when changed, as another version may have the two apart.
        if (_settings.PointsOutMistakes != (Mistakes.IsChecked == true)) _settings.PointsOutMistakes = Mistakes.IsChecked == true;
        (_settings.SuggestNext, _settings.SuggestVersions) = (NextWords.IsChecked == true, InChats.IsChecked == true);
        (_settings.Voice, _settings.ChatName) = (Voice.Text, ChatName.Text);
        _settings.Save();
        ShowFree();
        ShowReading();
    }

    private void ShowLogin()
    {
        (AtLogin.IsChecked, WindowAtLogin.IsChecked) = (LoginStart.IsOn, LoginStart.ShowsWindow);
        WindowAtLogin.IsEnabled = LoginStart.IsOn;
        WindowAtLogin.Opacity = LoginStart.IsOn ? 1 : 0.45;
    }

    private void KeepLogin(object sender, RoutedEventArgs e)
    {
        LoginStart.Set(AtLogin.IsChecked == true, WindowAtLogin.IsChecked == true);
        ShowLogin();
    }

    /// <summary>The one in use at once, the others when they are found.</summary>
    private async void OfferTypefaces()
    {
        var current = Typefaces.Current(_settings.Typeface);
        Face.Items.Add(current);
        Face.SelectedIndex = 0;
        var all = await Task.Run(Typefaces.All);
        // The one chosen stays where it is in the list, as taking it out would choose nothing.
        var place = Math.Max(Array.IndexOf(all, current), 0);
        for (var index = 0; index < all.Length; index++)
            if (all[index] != current) Face.Items.Insert(index < place ? index : Face.Items.Count, all[index]);
    }

    // MARK: - Shortcuts

    private ShortcutField[] ShortcutFields => [HelpKeys, TranslateKeys, AreaKeys];

    private void ShowKeys()
    {
        foreach (var field in ShortcutFields) field.Show(_settings.KeysFor(field.Job));
        RestoreKeys.Visibility = ShortcutFields.All(field => _settings.KeysFor(field.Job) == Standard.KeysFor(field.Job))
            ? Visibility.Collapsed : Visibility.Visible;
    }

    private static Settings Standard { get; } = Settings.Of("{}");

    /// <summary>Why `keys` cannot be those of `job`; null when they are now.</summary>
    private string? KeepKeys(string job, Shortcut? keys)
    {
        if (keys is not null)
        {
            if (!keys.IsFit) return Text.Of("Use Ctrl or Alt, and one more");
            if (ShortcutFields.Any(one => one.Job != job && _settings.KeysFor(one.Job)?.IsSame(keys) == true))
                return Text.Of("Already used above");
            if (!HotKeys.IsFree(keys)) return Text.Of("Used by another app");
        }
        _settings.SetKeys(job, keys);
        _settings.Save();
        ShowKeys();
        return null;
    }

    private void RestoreShortcuts(object sender, RoutedEventArgs e)
    {
        foreach (var field in ShortcutFields) _settings.SetKeys(field.Job, Standard.KeysFor(field.Job));
        _settings.Save();
        ShowKeys();
        HotKeys.Update();
    }

    private void ShowFree() => FreeRow.Detail =
        Text.Of("%@ gives %@.", _settings.TypingMethod == "vni" ? "tuong7" : "tuongw", "tương");

    private void AddKeyboard(object sender, RoutedEventArgs e)
    {
        var isAdded = Keyboards.Add();
        TurnOnRow.Detail = Text.Of(isAdded
            ? "Lynk is in your keyboard list. Press Win + Space to choose it." : "Couldn’t Turn On Lynk");
        if (isAdded) TurnOn.Visibility = Visibility.Collapsed;
    }

    // MARK: - Try it

    private bool _isCorrecting;

    private void ShowTry()
    {
        Correct.Content = Text.Of(Try.Text.Length == 0 ? "Try an Example" : "Correct");
        Correct.IsEnabled = !_isCorrecting;
        TryWorks.Visibility = _isCorrecting ? Visibility.Visible : Visibility.Collapsed;
    }

    private async void CorrectTry(object sender, RoutedEventArgs e)
    {
        if (Try.Text.Length == 0) Try.Text = Example;
        var before = Try.Text;
        _isCorrecting = true;
        ShowTry();
        var answer = await Core.WriteAsync(_settings.Json, "correct", before);
        _isCorrecting = false;
        if (answer.Text is { } after && Try.Text == before) Try.Text = after;
        ShowTry();
        TryNote.Text = answer.Problem
            ?? (answer.Changes is > 0 and var count ? Text.Of("%lld fixed", count) : Text.Of("No mistakes"));
    }

    // MARK: - The AI services

    private void ShowServices()
    {
        var used = _settings.Service;
        // Both ask the service; there is no AI on the PC itself.
        HintRows.Visibility = used is null ? Visibility.Collapsed : Visibility.Visible;
        ServiceRow.Title = used is null ? Text.Of("Add a Service") : Text.Of("Using %@", used["name"]!);
        ChangeService.Content = Text.Of(used is null ? "Connect" : "Change…");
        ServiceNote.Text = used is null
            ? Text.Of("Corrects, rewrites, translates and writes for you.")
            : Text.Of("%@ gets the text you ask about.", used["name"]!);
        ShowReading();
        Services.Children.Clear();
        foreach (var service in _settings.Services)
        {
            var isUsed = used is not null && Settings.Id(service) == Settings.Id(used);
            var check = Parts.Icon("Check", 13, null, 3.2);
            check.SetResourceReference(Glyph.ForegroundProperty, "Accent");
            check.Opacity = isUsed ? 1 : 0;
            check.Margin = new Thickness(0, 0, 9, 0);
            DockPanel.SetDock(check, Dock.Left);
            var name = service["name"]?.GetValue<string>() ?? "";
            var row = new SettingRow
            {
                Title = name, Detail = service["model"]?.GetValue<string>() ?? "", Kind = "Service", TileColor = Tiles.Indigo,
            };
            // The whole row chooses it.
            var choose = new Button { Content = new DockPanel { Children = { check, row } }, Tag = new CornerRadius(6) };
            choose.SetResourceReference(StyleProperty, "LitStyle");
            choose.SetResourceReference(ForegroundProperty, "Text");
            choose.HorizontalContentAlignment = HorizontalAlignment.Stretch;
            System.Windows.Automation.AutomationProperties.SetName(choose, name);
            choose.Click += (_, _) => { _settings.Use(service); _settings.Save(); ShowServices(); };
            var edit = new Button { Content = Text.Of("Edit…"), VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(12, 0, 0, 0) };
            edit.Click += (_, _) => ShowForm(service);
            Services.Children.Add(Parts.Sides(choose, edit));
            var line = new Border();
            line.SetResourceReference(StyleProperty, "LineStyle");
            Services.Children.Add(line);
        }
    }

    private void OpenForm(object sender, RoutedEventArgs e) => ShowForm(null);

    /// <summary>Address, key and model of a service. A known one fills in all but the key.</summary>
    internal void ShowForm(JsonObject? service)
    {
        Open("ai");
        _edited = service;
        FormTitle.Text = Text.Of(service is null ? "Add a Service" : "Edit Service");
        Connect.Content = Text.Of(service is null ? "Connect" : "Save");
        PresetRow.Visibility = service is null ? Visibility.Visible : Visibility.Collapsed;
        RemoveButton.Visibility = service is null ? Visibility.Collapsed : Visibility.Visible;
        FormProblem.Visibility = Visibility.Collapsed;
        ServiceKey.Clear();
        ShowKeyHint(this, new RoutedEventArgs());
        var address = service?["address"]?.GetValue<string>() ?? _presets[0].Address;
        var known = Array.FindIndex(_presets, one => one.Address == address);
        Preset.SelectedIndex = -1;
        Preset.SelectedIndex = known >= 0 ? known : _presets.Length;
        if (service is not null)
        {
            ServiceName.Text = service["name"]?.GetValue<string>() ?? "";
            Address.Text = address;
            Model.Text = service["model"]?.GetValue<string>() ?? "";
        }
        Veil.Visibility = Visibility.Visible;
        Page.IsEnabled = false;
        if (!Palette.MovesLess)
        {
            Veil.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromSeconds(0.16)));
            FormPlace.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(-26, 0, TimeSpan.FromSeconds(0.24)) { EasingFunction = new CubicEase() });
        }
        ServiceKey.Focus();
    }

    private void CloseForm()
    {
        Veil.Visibility = Visibility.Collapsed;
        Page.IsEnabled = true;
        ServiceKey.Clear();
    }

    private void CancelForm(object sender, RoutedEventArgs e) => CloseForm();

    private void ShowKeyHint(object sender, RoutedEventArgs e) => KeyHint.Text =
        ServiceKey.Password.Length > 0 ? "" : Text.Of(_edited is null ? "Paste it here" : "Saved");

    private Core.Preset? ChosenPreset =>
        Preset.SelectedIndex >= 0 && Preset.SelectedIndex < _presets.Length ? _presets[Preset.SelectedIndex] : null;

    private void ChoosePreset(object sender, SelectionChangedEventArgs e)
    {
        if (Preset.SelectedIndex < 0) return;
        var preset = ChosenPreset;
        NameRow.Visibility = preset is null ? Visibility.Visible : Visibility.Collapsed;
        ServiceName.Text = preset?.Name ?? "";
        Address.Text = preset?.Address ?? "";
        Model.Text = preset?.Models.FirstOrDefault() ?? "";
        KeyLink.Content = preset is null ? "" : Text.Of("Get a key from %@", preset.Name);
        KeyLink.Visibility = preset is null ? Visibility.Collapsed : Visibility.Visible;
    }

    private void OpenKeyPage(object sender, RoutedEventArgs e)
    {
        if (ChosenPreset is { } preset) Browse(preset.KeyPage);
    }

    private async void SaveService(object sender, RoutedEventArgs e)
    {
        var name = ServiceName.Text.Trim();
        var service = new JsonObject
        {
            ["id"] = _edited is null ? Guid.NewGuid().ToString() : Settings.Id(_edited),
            ["name"] = name.Length > 0 ? name : Text.Of("My service"),
            ["address"] = Address.Text.Trim(),
            ["model"] = Model.Text.Trim(),
        };
        (Connect.IsEnabled, FormWorks.Visibility, FormProblem.Visibility) = (false, Visibility.Visible, Visibility.Collapsed);
        var edited = _edited;
        var (saved, problem) = await Core.SaveServiceAsync(
            service, ServiceKey.Password.Length > 0 ? ServiceKey.Password : null, ChosenPreset?.Models ?? []);
        (Connect.IsEnabled, FormWorks.Visibility) = (true, Visibility.Collapsed);
        if (saved is null)
        {
            (FormProblemText.Text, FormProblem.Visibility) = (problem ?? "", Visibility.Visible);
            return;
        }
        _settings.Use(saved);
        _settings.Save();
        ShowServices();
        ShowTry();
        if (_edited == edited) CloseForm();
    }

    private async void RemoveService(object sender, RoutedEventArgs e)
    {
        if (_edited is not { } service) return;
        CloseForm();
        _settings.Remove(Settings.Id(service));
        _settings.Save();
        ShowServices();
        ShowTry();
        await Core.RemoveServiceAsync(Settings.Id(service));
    }
}
