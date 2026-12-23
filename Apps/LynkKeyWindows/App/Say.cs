using System.Windows.Markup;

namespace LynkKey;

/// <summary>A text of the interface in XAML: {l:Say Typing method}.</summary>
[MarkupExtensionReturnType(typeof(string))]
public sealed class Say(string key) : MarkupExtension
{
    [ConstructorArgument("key")]
    public string Key { get; set; } = key;

    public override object ProvideValue(IServiceProvider services) => Text.Of(Key);
}
