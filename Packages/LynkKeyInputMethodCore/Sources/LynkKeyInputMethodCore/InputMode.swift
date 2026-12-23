/// Lynk Key's input modes (D2): "….vi" types Vietnamese; "….en" gives every key to the app as a U.S.
/// keyboard does, and exists for the refine panel. Any other ID is Vietnamese (D18).
public enum InputMode {
    public static func passesKeys(_ id: String?) -> Bool { id?.hasSuffix(".en") == true }
}
