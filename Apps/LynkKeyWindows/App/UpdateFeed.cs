using System.IO;
using System.Net;
using System.Text.RegularExpressions;
using System.Xml;
using System.Xml.Linq;

namespace LynkKey;

/// <summary>One release in the feed.</summary>
/// <param name="Channel">"beta"; null for a stable release, which everyone sees (D7).</param>
/// <param name="Notes">Simple HTML, as compose-notes.sh writes it.</param>
public sealed record Update(
    long Build, string Version, string? Channel, Uri File, long Length, byte[] Signature, string Notes);

/// <summary>The feed: an appcast like that of the Mac app, of installers for Windows.</summary>
public static partial class UpdateFeed
{
    private static readonly XNamespace Sparkle = "http://www.andymatuschak.org/xml-namespaces/sparkle";

    /// <summary>Its releases, without those this app could not install: not for Windows or a newer one, without
    /// a signature, or not over https. Throws `XmlException` when it is no feed.</summary>
    public static Update[] Read(string xml, Version windows)
    {
        using var reader = XmlReader.Create(
            new StringReader(xml), new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null });
        var root = XDocument.Load(reader).Root;
        if (root?.Name != "rss") throw new XmlException("Not a feed");
        return [.. root.Descendants("item").Select(item => Release(item, windows)).OfType<Update>()];
    }

    private static Update? Release(XElement item, Version windows)
    {
        const long mostLength = 1L << 30;
        string? value(string name) => item.Element(Sparkle + name)?.Value.Trim() is { Length: > 0 } text ? text : null;
        var file = item.Element("enclosure");
        return file?.Attribute(Sparkle + "os")?.Value == "windows"
            && long.TryParse(value("version"), out var build)
            && value("shortVersionString") is { } version
            && Uri.TryCreate(file.Attribute("url")?.Value, UriKind.Absolute, out var address) && address.Scheme == Uri.UriSchemeHttps
            && long.TryParse(file.Attribute("length")?.Value, out var length) && length is > 0 and <= mostLength
            && Convert.BytesOfBase64(file.Attribute(Sparkle + "edSignature")?.Value) is { Length: 64 } signature
            && (!System.Version.TryParse(value("minimumSystemVersion"), out var least) || least <= windows)
            ? new Update(build, version, value("channel"), address, length, signature, item.Element("description")?.Value ?? "") : null;
    }

    /// <summary>The newest one after `current` that the channel of the user has.</summary>
    public static Update? Newest(IEnumerable<Update> releases, long current, bool getsEarly) => releases
        .Where(one => one.Build > current && (one.Channel is null || getsEarly && one.Channel == "beta"))
        .OrderByDescending(one => one.Build).FirstOrDefault();

    /// <summary>The headings and points of `notes`; plain text whatever the feed holds.</summary>
    public static IEnumerable<(bool IsHeading, string Text)> Lines(string notes)
    {
        var parts = Part().Matches(notes).Cast<Match>().ToArray();
        return parts.Length > 0
            ? parts.Select(part => (part.Groups[1].Value.StartsWith("h", StringComparison.Ordinal), Plain(part.Groups[2].Value)))
            : Plain(notes) is { Length: > 0 } text ? new[] { (false, text) } : [];
    }

    private static string Plain(string html) => WebUtility.HtmlDecode(Tag().Replace(html, "")).Trim();

    private static Regex Part() => PartPattern;
    private static readonly Regex PartPattern = new(@"<(h[1-6]|li|p)>(.*?)</\1>", RegexOptions.Singleline);
    private static Regex Tag() => TagPattern;
    private static readonly Regex TagPattern = new("<[^>]*>");
}
