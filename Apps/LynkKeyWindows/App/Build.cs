using System.Reflection;

namespace LynkKey;

/// <summary>Where updates come from and the public Ed25519 key they are signed with.</summary>
public sealed record UpdateSource(Uri Feed, byte[] Key)
{
    /// <summary>Null unless the feed is https and the key is one: an update that cannot be checked is none.</summary>
    public static UpdateSource? Of(string? feed, string? key)
    {
        var bytes = new byte[32];
        return Uri.TryCreate(feed?.Trim(), UriKind.Absolute, out var address) && address.Scheme == Uri.UriSchemeHttps
            && Convert.TryFromBase64String(key?.Trim() ?? "", bytes, out var count) && count == bytes.Length
            ? new UpdateSource(address, bytes) : null;
    }
}

/// <summary>What build.ps1 wrote into this build.</summary>
internal static class Build
{
    private static readonly Assembly App = typeof(Build).Assembly;

    /// <summary>As people read it: "0.1.0".</summary>
    public static string Version { get; } = App.GetName().Version?.ToString(3) ?? "";

    /// <summary>Grows with each build; updates are compared by it (D7).</summary>
    public static long Number { get; } = long.TryParse(Value("BuildNumber"), out var number) ? number : 0;

    /// <summary>Null in every build but a released one (D7).</summary>
    public static UpdateSource? Source { get; } = UpdateSource.Of(Value("UpdateFeed"), Value("UpdateKey"));

    private static string? Commit { get; } =
        App.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion.Split('+') is [_, { Length: >= 7 } commit, ..]
            ? commit[..7] : null;

    /// <summary>As the Mac app writes it (D25): a released build by its number, any other by its commit.</summary>
    public static string Name => Named(Source is null ? Commit : $"{Number}");

    /// <summary>For a report, which the commit helps most.</summary>
    public static string ReportName => Named(Source is null || Commit is null ? Commit : $"{Number}, {Commit}");

    private static string Named(string? inside) => $"Lynk Key {Version}" + (inside is null ? "" : $" ({inside})");

    private static string? Value(string name) =>
        App.GetCustomAttributes<AssemblyMetadataAttribute>().FirstOrDefault(one => one.Key == name)?.Value;
}
