using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Net.Http;
using System.Xml;
using Microsoft.Win32;
using Org.BouncyCastle.Math.EC.Rfc8032;

namespace LynkKey;

/// <summary>Why there is no update; the message is a key of the catalog.</summary>
public sealed class UpdateException(string message) : Exception(message)
{
    public const string Unreachable = "Lynk can’t reach the update page. Check your connection and try again.";
    public const string Unreadable = "Lynk can’t read the update page. Try again later.";
    public const string Untrusted = "The downloaded file is not the one Lynk released, so it was not installed.";
    public const string Unsaved = "Lynk can’t save the update on this PC.";
    public const string Unfinished = "The installation did not finish.";
}

/// <summary>What the user chose about updates, and what the last feed said.</summary>
/// <param name="place">In the registry of the user; null to keep it in memory.</param>
public sealed class UpdateChoices(string? place)
{
    public const string Place = @"Software\Lynk Key\Updates";
    private readonly Dictionary<string, string?> _kept = [];

    private string? this[string name]
    {
        get
        {
            if (place is null) return _kept.TryGetValue(name, out var kept) ? kept : null;
            using var key = Registry.CurrentUser.OpenSubKey(place);
            return key?.GetValue(name) as string;
        }
        set
        {
            _kept[name] = value;
            if (place is null) return;
            using var key = Registry.CurrentUser.CreateSubKey(place);
            if (value is null) key.DeleteValue(name, false);
            else key.SetValue(name, value);
        }
    }

    private static string? Word(bool? choice) => choice switch { true => "yes", false => "no", null => null };

    public bool IsAutomatic { get => this["Automatic"] != "no"; set => this["Automatic"] = Word(value); }

    /// <summary>The Beta channel; null until the first feed decides (D7).</summary>
    public bool? GetsEarly
    {
        get => this["GetsEarly"] switch { "yes" => true, "no" => false, _ => null };
        set => this["GetsEarly"] = Word(value);
    }

    public bool StableExists { get => this["StableExists"] == "yes"; set => this["StableExists"] = Word(value); }

    /// <summary>The build that is not offered again unless the user asks.</summary>
    public long Skipped
    {
        get => long.TryParse(this["Skipped"], out var build) ? build : 0;
        set => this["Skipped"] = value.ToString(CultureInfo.InvariantCulture);
    }

    public DateTime? LastCheck
    {
        get => DateTime.TryParse(this["LastCheck"], CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out var time)
            ? time.ToLocalTime() : null;
        set => this["LastCheck"] = value?.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture);
    }
}

/// <summary>Finds, downloads and checks updates (D7). Nothing is installed without the user.</summary>
/// <param name="current">The build that runs.</param>
/// <param name="handler">For the checks of this class, which have no network.</param>
/// <param name="product">The name and version inside a file; from Windows when null.</param>
public sealed class Updates(
    UpdateSource source, UpdateChoices choices, long current, string folder,
    HttpMessageHandler? handler = null, Func<string, (string? Name, string? Version)>? product = null)
{
    /// <summary>Null in a build that does not update itself.</summary>
    public static Updates? Shared { get; set; } = Build.Source is { } source
        ? new Updates(source, new UpdateChoices(UpdateChoices.Place), Build.Number, Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Lynk Key", "Update"))
        : null;

    private static readonly TimeSpan Patience = TimeSpan.FromSeconds(40);

    // It sends nothing about the user or the PC (D8). `Secure` refuses what came over http after a redirect.
    private readonly HttpClient _client = new(handler ?? new HttpClientHandler())
    {
        Timeout = Timeout.InfiniteTimeSpan, MaxResponseContentBufferSize = 4 << 20,
    };
    private DateTime? _lastTry;

    public UpdateChoices Choices => choices;
    public bool IsBusy { get; private set; }
    public event Action? Changed;

    /// <summary>At most once a day, and only if the user has not turned it off.</summary>
    public bool IsDue(DateTime now) => choices.IsAutomatic && !IsBusy
        && new[] { choices.LastCheck, _lastTry }.All(last => last is null || (now - last.Value).Duration() >= TimeSpan.FromDays(1));

    /// <summary>The update there is; null when this is the newest.</summary>
    /// <param name="isAsked">By the user, who then sees a skipped one too.</param>
    public async Task<Update?> CheckAsync(bool isAsked)
    {
        _lastTry = DateTime.Now;
        SetBusy(true);
        try
        {
            using var limit = new CancellationTokenSource(Patience);
            using var answer = Secure(await _client.GetAsync(source.Feed, limit.Token));
            var releases = UpdateFeed.Read(await answer.Content.ReadAsStringAsync(), Environment.OSVersion.Version);
            choices.StableExists = releases.Any(one => one.Channel is null);
            if (releases.Length > 0) choices.GetsEarly ??= !choices.StableExists;
            choices.LastCheck = DateTime.Now;
            var newest = UpdateFeed.Newest(releases, current, choices.GetsEarly == true);
            return !isAsked && newest?.Build == choices.Skipped ? null : newest;
        }
        catch (Exception error) when (error is HttpRequestException or OperationCanceledException or IOException)
        {
            throw new UpdateException(UpdateException.Unreachable);
        }
        catch (XmlException) { throw new UpdateException(UpdateException.Unreadable); }
        finally { SetBusy(false); }
    }

    private void SetBusy(bool isBusy)
    {
        IsBusy = isBusy;
        Changed?.Invoke();
    }

    /// <summary>The installer of `update`, checked; the caller lets go of it.</summary>
    /// <param name="progress">From 0 to 1.</param>
    public async Task<Installer> DownloadAsync(Update update, IProgress<double>? progress, CancellationToken stop)
    {
        var path = Download;
        SetBusy(true);
        try
        {
            Directory.CreateDirectory(folder);
            await FetchAsync(update, path, progress, stop);
            return await Task.Run(() => Installer.Checked(path, update, source.Key, current, product ?? ProductOf), stop);
        }
        catch (Exception error)
        {
            Remove(path);
            if (error is HttpRequestException) throw new UpdateException(UpdateException.Unreachable);
            if (error is IOException or UnauthorizedAccessException) throw new UpdateException(UpdateException.Unsaved);
            throw;
        }
        finally { SetBusy(false); }
    }

    /// <summary>Stops as soon as there is more than the feed said.</summary>
    private async Task FetchAsync(Update update, string path, IProgress<double>? progress, CancellationToken stop)
    {
        // For each part, so that a slow connection has the time it needs.
        using var limit = CancellationTokenSource.CreateLinkedTokenSource(stop);
        limit.CancelAfter(Patience);
        try
        {
            using var answer = Secure(await _client.GetAsync(update.File, HttpCompletionOption.ResponseHeadersRead, limit.Token));
            using var from = await answer.Content.ReadAsStreamAsync();
            // A read that waits for the server does not look at the token.
            using var cut = limit.Token.Register(answer.Dispose);
            using var to = new FileStream(path, FileMode.Create, FileAccess.Write, FileShare.None);
            var part = new byte[1 << 17];
            for (var total = 0L; ;)
            {
                limit.CancelAfter(Patience);
                var count = await from.ReadAsync(part, 0, part.Length, limit.Token);
                if (count == 0) break;
                total += count;
                if (total > update.Length) throw new UpdateException(UpdateException.Untrusted);
                await to.WriteAsync(part, 0, count, limit.Token);
                progress?.Report((double)total / update.Length);
            }
        }
        catch (Exception error) when (limit.IsCancellationRequested && error is not UpdateException)
        {
            stop.ThrowIfCancellationRequested();
            throw new UpdateException(UpdateException.Unreachable);
        }
        catch (System.Net.WebException) { throw new UpdateException(UpdateException.Unreachable); }
    }

    private static HttpResponseMessage Secure(HttpResponseMessage answer)
    {
        answer.EnsureSuccessStatusCode();
        if (answer.RequestMessage is { RequestUri.Scheme: not "https" }) throw new HttpRequestException("Not over https");
        return answer;
    }

    private string Download => Path.Combine(folder, "LynkKey-setup.exe");

    /// <summary>Deletes the installer of the last update; one that still runs goes the next time.</summary>
    public void Tidy() => Remove(Download);

    private static void Remove(string path)
    {
        try { File.Delete(path); }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException) { }
    }

    private static (string?, string?) ProductOf(string path)
    {
        var info = FileVersionInfo.GetVersionInfo(path);
        return (info.ProductName, info.ProductVersion);
    }

    // MARK: - In words

    /// <summary>"Last checked: today at 9:41", as the Mac app says it.</summary>
    public static string LastCheckLine(DateTime? last, DateTime now)
    {
        if (last is not { } time) return Text.Of("Not checked yet");
        var hour = time.ToString("t", CultureInfo.CurrentCulture);
        var when = time.Date == now.Date ? Text.Of("today at %@", hour)
            : time.Date == now.Date.AddDays(-1) ? Text.Of("yesterday at %@", hour)
            : Text.Of("%@ at %@", time.ToString("d", CultureInfo.CurrentCulture), hour);
        return Text.Of("Last checked: %@", when);
    }
}

/// <summary>A downloaded installer that is the one released. It stays open, so that no other program
/// changes the file between the check and the start.</summary>
public sealed class Installer : IDisposable
{
    private readonly string _path;
    private readonly FileStream _file;

    private Installer(string path, FileStream file) => (_path, _file) = (path, file);

    /// <summary>Throws `UpdateException` unless the file is signed with `key`, is Lynk Key, and holds the very build
    /// that `update` promises, newer than `current`. The feed is not signed: an old installer under a new number
    /// shows only in the version inside it.</summary>
    public static Installer Checked(
        string path, Update update, byte[] key, long current, Func<string, (string? Name, string? Version)> product)
    {
        var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read);
        try
        {
            if (file.Length != update.Length) throw new UpdateException(UpdateException.Untrusted);
            var bytes = new byte[file.Length];
            for (var read = 0; read < bytes.Length;)
                read += file.Read(bytes, read, bytes.Length - read) is > 0 and var count ? count : throw new EndOfStreamException();
            if (!Ed25519.Verify(update.Signature, 0, key, 0, bytes, 0, bytes.Length)) throw new UpdateException(UpdateException.Untrusted);
            var (name, version) = product(path);
            if (name?.Trim() != "Lynk Key" || BuildIn(version) is not { } build || build != update.Build || build <= current)
                throw new UpdateException(UpdateException.Untrusted);
            return new Installer(path, file);
        }
        catch
        {
            file.Dispose();
            throw;
        }
    }

    /// <summary>The 13320 of "0.1.0.13320", which LynkKey.iss writes.</summary>
    private static long? BuildIn(string? version) =>
        version?.Trim().Split('.') is [_, _, _, var build] && long.TryParse(build, out var number) ? number : null;

    /// <summary>Installs it, after Windows asked the user. The installer closes this app and opens the new one; an app
    /// that is still here to see it end mostly sees a refusal.</summary>
    public async Task RunAsync()
    {
        try
        {
            // Not "runas": only an installer that was started without rights can open Lynk Key without them.
            using var setup = Process.Start(new ProcessStartInfo(_path, "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /UPDATE=1")
            {
                UseShellExecute = true,
            });
            if (setup is not null) await Task.Run(setup.WaitForExit);
            if (setup?.ExitCode == 0) return;
        }
        catch (System.ComponentModel.Win32Exception) { }
        throw new UpdateException(UpdateException.Unfinished);
    }

    public void Dispose() => _file.Dispose();
}
