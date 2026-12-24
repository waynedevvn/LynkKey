using System.IO;
using System.Net;
using System.Net.Http;
using System.Text;
using Org.BouncyCastle.Math.EC.Rfc8032;
using Org.BouncyCastle.Security;

namespace LynkKey;

/// <summary>Part of `LynkKey.exe --check`: updates against a made-up feed, with a key of its own and no network
/// (D7). What must never be installed is refused, each for its reason.</summary>
internal static class UpdateCheck
{
    private const long Current = 100;
    private const string Feed = "https://updates.test/windows-appcast.xml", Address = "https://updates.test/setup.exe";

    /// <summary>The made-up site, and what it was asked.</summary>
    private sealed class Site : HttpMessageHandler
    {
        public Dictionary<string, byte[]> Pages { get; } = [];
        public List<string> Asked { get; } = [];
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken stop)
        {
            var address = request.RequestUri!.ToString();
            Asked.Add($"{address} {request.Headers}".Trim());
            return Task.FromResult(Pages.TryGetValue(address, out var page)
                ? new HttpResponseMessage(HttpStatusCode.OK) { Content = new ByteArrayContent(page) }
                : new HttpResponseMessage(HttpStatusCode.NotFound));
        }
    }

    private static string Item(
        long build, byte[] signature, long length, string address = Address, string? channel = "beta", string more = "", string system = "windows") =>
        $"""
        <item>{(channel is null ? "" : $"<sparkle:channel>{channel}</sparkle:channel>")}<sparkle:version>{build}</sparkle:version>
        <sparkle:shortVersionString>0.2.0</sparkle:shortVersionString>{more}<description><![CDATA[<h3>Có gì mới</h3><ul><li>A &amp; <b>B</b></li></ul>]]></description>
        <enclosure url="{address}" length="{length}" sparkle:os="{system}" sparkle:edSignature="{Convert.ToBase64String(signature)}"/></item>
        """;

    private static string Whole(params string[] items) =>
        $"""<?xml version="1.0"?><rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0"><channel>{string.Concat(items)}</channel></rss>""";

    public static void Run(Action<string, string, string> expect)
    {
        var folder = Directory.CreateDirectory(Path.Combine(Path.GetTempPath(), "LynkKey-" + Guid.NewGuid())).FullName;
        try { Task.Run(() => RunAsync(expect, folder)).GetAwaiter().GetResult(); }
        finally { Directory.Delete(folder, true); }
    }

    private static async Task RunAsync(Action<string, string, string> expect, string folder)
    {
        var secret = new byte[32];
        Ed25519.GeneratePrivateKey(new SecureRandom(), secret);
        var key = new byte[32];
        Ed25519.GeneratePublicKey(secret, 0, key, 0);
        byte[] signed(byte[] file)
        {
            var signature = new byte[64];
            Ed25519.Sign(secret, 0, file, 0, file.Length, signature, 0);
            return signature;
        }
        var file = Encoding.UTF8.GetBytes(string.Concat(Enumerable.Repeat("installer ", 50_000)));
        var good = signed(file);
        var choices = new UpdateChoices(null);
        var (site, inside) = (new Site(), "0.2.0.110");
        var source = UpdateSource.Of(Feed, Convert.ToBase64String(key))!;
        var updates = new Updates(source, choices, Current, folder, site, _ => ("Lynk Key ", inside + " "));

        async Task<string> check(string feed, bool isAsked = true)
        {
            site.Pages[Feed] = Encoding.UTF8.GetBytes(feed);
            try { return (await updates.CheckAsync(isAsked))?.Build.ToString() ?? "none"; }
            catch (UpdateException error) { return error.Message; }
        }
        async Task<string> download(byte[] served, Update update)
        {
            site.Pages[Address] = served;
            try
            {
                using var installer = await updates.DownloadAsync(update, null, default);
                // Held against a change until it is installed.
                try { File.WriteAllText(Directory.GetFiles(folder).Single(), "changed"); }
                catch (IOException) { return "ready"; }
                return "not held";
            }
            catch (UpdateException error) { return error.Message + (Directory.GetFiles(folder).Length > 0 ? " (left there)" : ""); }
        }

        // Which build updates itself.
        var text = Convert.ToBase64String(key);
        foreach (var (feed, word) in new[] { (null, null), (Feed, null), (Feed, ""), (Feed, "AAAA"), (Feed, "no key"), ("", text), ("http://updates.test/a.xml", text) })
            expect($"no updates from \"{feed}\" with \"{word}\"", "True", (UpdateSource.Of(feed, word) is null).ToString());

        // The feed: channels, order, and what is left out.
        expect("due at first", "True", updates.IsDue(DateTime.Now).ToString());
        expect("unreadable feed", UpdateException.Unreadable, await check("<html>"));
        expect("other page", UpdateException.Unreadable, await check("<html/>"));
        expect("feed with entities", UpdateException.Unreadable, await check("<!DOCTYPE rss [<!ENTITY a \"b\">]>" + "<rss>&a;</rss>"));
        expect("channel undecided", "", choices.GetsEarly.ToString() ?? "");
        expect("empty feed", "none", await check(Whole()));
        expect("channel of a feed with betas", "110", await check(Whole(Item(90, good, file.Length), Item(110, good, file.Length), Item(105, good, file.Length))));
        expect("gets early versions", "True", choices.GetsEarly.ToString() ?? "");
        expect("not due again", "False", updates.IsDue(DateTime.Now).ToString());
        expect("due the next day", "True", updates.IsDue(DateTime.Now.AddDays(1.01)).ToString());
        choices.IsAutomatic = false;
        expect("never due when off", "False", updates.IsDue(DateTime.Now.AddDays(9)).ToString());
        expect("same build", "none", await check(Whole(Item(Current, good, file.Length))));
        expect("older build", "none", await check(Whole(Item(99, good, file.Length))));
        expect("http", "none", await check(Whole(Item(110, good, file.Length, "http://updates.test/setup.exe"))));
        expect("a file", "none", await check(Whole(Item(110, good, file.Length, "file:///C:/setup.exe"))));
        expect("no signature", "none", await check(Whole(Item(110, [], file.Length))));
        expect("for the Mac", "none", await check(Whole(Item(110, good, file.Length, system: "macos"))));
        expect("for a later Windows", "none", await check(Whole(Item(110, good, file.Length, more: "<sparkle:minimumSystemVersion>99.0</sparkle:minimumSystemVersion>"))));
        expect("another channel", "none", await check(Whole(Item(110, good, file.Length, channel: "test"))));
        var both = Whole(Item(120, good, file.Length), Item(110, good, file.Length, channel: null));
        expect("beta of both", "120", await check(both));
        choices.GetsEarly = false;
        expect("stable of both", "110", await check(both));
        choices.Skipped = 110;
        expect("skipped", "none", await check(both, isAsked: false));
        expect("skipped but asked", "110", await check(both));
        var fresh = new Updates(source, new UpdateChoices(null), Current, folder, site);
        await fresh.CheckAsync(true);
        expect("channel once there is a stable release", "False", fresh.Choices.GetsEarly.ToString() ?? "");
        site.Pages.Clear();
        expect("no feed", UpdateException.Unreachable, await Failure(() => updates.CheckAsync(true)));
        expect("nothing told of the user", Feed, string.Join(" ", site.Asked.Distinct()));

        // The file.
        var update = UpdateFeed.Read(Whole(Item(110, good, file.Length)), new Version(10, 0)).Single();
        expect("right file", "ready", await download(file, update));
        updates.Tidy();
        expect("files left after an update", "0", Directory.GetFiles(folder).Length.ToString());
        var tampered = (byte[])file.Clone();
        tampered[^1] ^= 1;
        expect("one bit changed", UpdateException.Untrusted, await download(tampered, update));
        expect("cut short", UpdateException.Untrusted, await download([.. file.Take(file.Length - 1)], update));
        expect("longer", UpdateException.Untrusted, await download([.. file, 0], update));
        expect("empty", UpdateException.Untrusted, await download([], update));
        var other = new byte[64];
        Ed25519.Sign(key, 0, file, 0, file.Length, other, 0);
        expect("signed with another key", UpdateException.Untrusted, await download(file, update with { Signature = other }));
        expect("no such file", UpdateException.Unreachable, await download(file, update with { File = new Uri("https://updates.test/none") }));
        foreach (var version in new[] { "0.1.0.90", "0.1.0.100", "0.2.0.111", "0.2.0", "" })
        {
            inside = version;
            expect($"\"{version}\" given out as 110", UpdateException.Untrusted, await download(file, update));
        }
        inside = "0.2.0.90";
        expect("an old one under its own number", UpdateException.Untrusted, await download(file, update with { Build = 90 }));
        var stranger = new Updates(source, choices, Current, folder, site, _ => ("Another app", "0.2.0.110"));
        site.Pages[Address] = file;
        expect("another product", UpdateException.Untrusted, await Failure(() => stranger.DownloadAsync(update, null, default)));

        expect("notes", "True:Có gì mới|False:A & B", string.Join("|", UpdateFeed.Lines(update.Notes).Select(line => $"{line.IsHeading}:{line.Text}")));
    }

    private static async Task<string> Failure<T>(Func<Task<T>> work)
    {
        try { return $"{await work()}"; }
        catch (UpdateException error) { return error.Message; }
    }
}
