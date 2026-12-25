import LynkKeyEngine
import Testing

/// D28 × D23: only the cluster ươ loses the horn on u when o takes a circumflex; after
/// a lone-w "ư" the o is a letter.
@Suite("8c. ươ + o only on the ươ cluster")
struct HatOnHornedClusterTests {
    @Test(arguments: [
        Case("woo", "ươo"), Case("woo ", "woo "), Case("ngwoo", "ngươo"),
        Case("chwoon ", "chwoon "),
        Case("twon", "tươn"), Case("twon ", "twon "),
        Case("twono", "tuôn"),  // ươ (D35) + o → uô (D28)
    ])
    func loneWThenO(_ c: Case) { expectTyped(c.keys, c.expected) }

    @Test(arguments: [Case("u7o6", "uô"), Case("u7on6", "uôn")])  // D35 uơ, then D28
    func loneHornVNI(_ c: Case) { expectTyped(c.keys, c.expected, vni) }
}
