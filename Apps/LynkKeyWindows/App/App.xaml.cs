using System.Windows;
using Forms = System.Windows.Forms;

namespace LynkKey;

/// <summary>The settings window, the icon by the clock, and the shortcuts of D46 and D47. Typing
/// needs none of it: that is the text service, in every app.</summary>
public partial class App : Application
{
    private const string InstanceName = "LynkKey.App";

    private Mutex? _instance;
    private EventWaitHandle? _show;
    private Forms.NotifyIcon? _icon;
    private LanguageIcon? _language;
    private HotKeys? _hotKeys;
    private OtherInstance? _pictures;
    private MainWindow? _window;
    private Desk? _desk;
    private TrayPanel? _panel;
    /// <summary>A click on the icon first closes the panel, as the press takes the keyboard from it, and must not
    /// open it again when the button goes up, however long that takes.</summary>
    private DateTime _panelClosed;
    private bool _isClosedByIcon;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        Palette.Follow();
        if (e.Args is ["--check"])
        {
            Shutdown(SelfCheck.Run());
            return;
        }
        if (e.Args is ["--switch"])
        {
            Shutdown(SelfCheck.Switch());
            return;
        }
        if (e.Args is ["--keyboards"])
        {
            System.IO.File.WriteAllLines(
                System.IO.Path.Combine(System.IO.Path.GetTempPath(), "keyboards.txt"),
                [$"one icon {Settings.Load().OneIcon}, tells more {InputSources.HasOneThatTellsMore()}", .. InputSources.All()]);
            Shutdown();
            return;
        }
        if (e.Args is ["--language"])
        {
            Shutdown(InputSources.InFront() is { } front ? (int)front.Tongue : 9);
            return;
        }
        if (e.Args is ["--selected"])
        {
            Shutdown(SelfCheck.Selected());
            return;
        }
        if (e.Args is ["--picture-text", var file])
        {
            Shutdown(SelfCheck.PictureText(file));
            return;
        }
        if (e.Args is ["--field"])
        {
            Shutdown(SelfCheck.Field());
            return;
        }
        if (e.Args is ["--connect", var address, var key])
        {
            Shutdown(SelfCheck.Connect(address, key));
            return;
        }
        if (e.Args is ["--at-login", "on" or "off"])
        {
            LoginStart.Set(e.Args[1] == "on");
            Shutdown();
            return;
        }
        if (e.Args is ["--turn-on"] or ["--turn-off"])
        {
            if (e.Args is ["--turn-off"])
            {
                LoginStart.Set(false);
                SystemIndicator.GiveBack();
            }
            Shutdown((e.Args is ["--turn-on"] ? Keyboards.Add() : Keyboards.Remove()) ? 0 : 1);
            return;
        }
        if (e.Args is ["--forget"])
        {
            Shutdown(Settings.Forget() ? 0 : 1);
            return;
        }
        if (e.Args.Length > 1 && e.Args[0] == "--capture")
        {
            Pictures.Take(e.Args[1], [.. e.Args.Skip(2)]);
            Shutdown(0);
            return;
        }

        _instance = new Mutex(true, InstanceName, out var isFirst);
        _show = new EventWaitHandle(false, EventResetMode.AutoReset, InstanceName + ".Show");
        // From the menu of a picture in File Explorer.
        var picture = e.Args is ["--picture", var path] ? path : null;
        if (!isFirst)
        {
            if (picture is null) _show.Set();
            else OtherInstance.Send(picture);
            Shutdown();
            return;
        }
        ThreadPool.RegisterWaitForSingleObject(
            _show, (_, _) => Dispatcher.BeginInvoke(ShowSettings), null, Timeout.Infinite, false);

        // Written on the first run too, so that the text service has them.
        var settings = Settings.Load();
        settings.WriteOptions();
        Typefaces.Use(Typefaces.Current(settings.Typeface));
        Keyboards.RemoveSpares();
        AddIcon();
        _desk = new Desk();
        _desk.AddsService += AddService;
        _desk.ChatsTurnedOff += TurnChatsOff;
        _hotKeys = new HotKeys();
        _hotKeys.Add("help", () => { if (Settings.Load().AiRefine) _desk.OpenMenu(); });
        _hotKeys.Add("translate", () => _desk.Read());
        _hotKeys.Add("area", () => _desk.ReadArea());
        HotKeys.Update();
        _pictures = new OtherInstance(_desk.ReadPicture);
        if (picture is not null) _desk.ReadPicture(picture);
        else if (e.Args is not ["--background"]) ShowSettings();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        // Not a second start, which only tells the one that runs.
        if (_icon is not null) SystemIndicator.GiveBack();
        _icon?.Dispose();
        _language?.Dispose();
        _hotKeys?.Dispose();
        _pictures?.Dispose();
        _desk?.Dispose();
        base.OnExit(e);
    }

    private void AddIcon()
    {
        using var image = GetResourceStream(new Uri("pack://application:,,,/AppIcon.ico")).Stream;
        _icon = new Forms.NotifyIcon
        {
            Icon = new System.Drawing.Icon(image, Forms.SystemInformation.SmallIconSize),
            Text = "Lynk Key",
            Visible = true,
        };
        _icon.MouseUp += (_, _) => TogglePanel();
        _language = new LanguageIcon(_icon);
        // What the first opening would have to load and compile, while nobody waits.
        Dispatcher.BeginInvoke(System.Windows.Threading.DispatcherPriority.ApplicationIdle, () =>
        {
            var panel = new TrayPanel(null, InputSources.HasEnglish());
            panel.Warm();
            panel.Close();
        });
    }

    /// <summary>Where the pointer is on the icon: Windows does not tell the place of the icon itself.</summary>
    private void TogglePanel()
    {
        var isSameClick = DateTime.UtcNow - _panelClosed < TimeSpan.FromMilliseconds(_isClosedByIcon ? 3000 : 300);
        _isClosedByIcon = false;
        if (_panel is { IsOpen: true } || isSameClick)
        {
            _panel?.Leave();
            return;
        }
        bool? isVietnamese = _language?.Tongue switch
        {
            Tongue.Vietnamese => true, Tongue.English => false, _ => null,
        };
        var panel = new TrayPanel(isVietnamese, InputSources.HasEnglish());
        panel.OpensSettings += ShowSettings;
        panel.Switched += tongue => _language?.Show(tongue);
        panel.ReadsArea += () => _desk?.ReadArea(isCovered: true);
        var pointer = Forms.Cursor.Position;
        var place = new Rect(pointer.X, pointer.Y, 1, 1);
        panel.ReadsCopied += () => _desk?.ReadCopied(place);
        panel.Quits += Shutdown;
        panel.Leaves += () =>
        {
            _panelClosed = DateTime.UtcNow;
            var at = Forms.Cursor.Position;
            // By where it was opened: Windows 11 tells an old place once the icons beside it have moved.
            var near = 20 * FloatingPanel.ScaleAt(place);
            _isClosedByIcon = TrayIcon.IsButtonDown && Math.Abs(at.X - place.X) <= near && Math.Abs(at.Y - place.Y) <= near;
        };
        _panel = panel;
        panel.Open(place, Standing.Icon);
    }

    /// <summary>The user is writing somewhere else: says where to turn the suggestions on again.</summary>
    private void TurnChatsOff()
    {
        static void keep(bool isOn)
        {
            var settings = Settings.Load();
            settings.SuggestVersions = isOn;
            settings.Save();
        }
        keep(false);
        var notice = new ChatsAreOffPanel(() => keep(true));
        notice.Open(TrayIcon.PlaceOf(_icon), Standing.Icon);
        var life = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(7) };
        life.Tick += (_, _) => { life.Stop(); notice.Leave(); };
        life.Start();
    }

    private void AddService()
    {
        ShowSettings();
        _window?.ShowForm(null);
    }

    public void ShowSettings()
    {
        if (_window is null)
        {
            _window = new MainWindow();
            _window.ChoosesArea += () => _desk?.ReadArea(isCovered: true);
            _window.Closed += (_, _) => _window = null;
        }
        _window.Show();
        if (_window.WindowState == WindowState.Minimized) _window.WindowState = WindowState.Normal;
        _window.Activate();
        UpdateWindow.CheckIfDue();
    }
}
