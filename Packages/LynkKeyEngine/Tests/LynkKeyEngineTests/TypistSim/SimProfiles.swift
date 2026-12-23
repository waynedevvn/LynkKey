// Typist profiles for the simulator (TypistSimTests). Every number in a profile is an
// assumption until a sourced value from docs/internal/research/EditingTypedText.md,
// section 1, replaces it with its source in a comment; nothing else in the simulator
// holds numbers about people.

/// The order in which a typist puts the keys of a Vietnamese word (D28 (Đặt dấu tự do)).
enum SimOrder: Int, CaseIterable, Sendable {
    /// Modifier right after its vowel, tone after the last vowel, before the final
    /// consonants ("hoafng").
    case standard
    /// Modifier right after its vowel, tone key at the end of the word ("tieengs").
    case toneAtEnd
    /// Tone key right after the vowel that carries it ("tieesng", "hofa").
    case toneAfterVowel
    /// Base letters first, vowel modifiers at the end, then the tone ("tienges"). VNI also
    /// puts 9 for đ at the end; Telex keeps "dd" at the start.
    case modifierAtEnd

    var label: String {
        switch self {
        case .standard: "chuẩn"
        case .toneAtEnd: "dấu cuối từ"
        case .toneAfterVowel: "dấu sau nguyên âm"
        case .modifierAtEnd: "biến đổi cuối từ"
        }
    }
}

/// One mistake injected into a word.
enum SimError: Int, CaseIterable, Sendable {
    case missingTone, wrongTone, wrongModifier, adjacentKey, extraLetter, missingLetter
    case transposed, doubleTone

    var label: String {
        switch self {
        case .missingTone: "thiếu dấu thanh"
        case .wrongTone: "sai dấu thanh"
        case .wrongModifier: "sai dấu phụ (oo/ow)"
        case .adjacentKey: "gõ nhầm phím bên cạnh"
        case .extraLetter: "thừa chữ"
        case .missingLetter: "thiếu chữ"
        case .transposed: "đảo hai chữ"
        case .doubleTone: "lỡ gõ đúp phím dấu"
        }
    }

    /// Only letter mistakes happen on English and code words.
    var appliesToEnglish: Bool {
        switch self {
        case .adjacentKey, .extraLetter, .missingLetter, .transposed: true
        default: false
        }
    }
}

/// What the typist does about a mistake.
enum SimCorrection: Int, CaseIterable, Sendable {
    /// Notices inside the word and fixes it there (⌫ or a mark key, see `SimFixStyle`).
    case immediate
    /// Notices after the space, ⌫ back over it and fixes the word; needs the D20 read.
    case afterSpace
    /// Notices later or never, and leaves the mistake.
    case giveUp
    /// Notices inside the word, deletes the whole word and types it again.
    case retypeWord

    var label: String {
        switch self {
        case .immediate: "sửa ngay trong từ"
        case .afterSpace: "sửa sau dấu cách"
        case .giveUp: "bỏ qua"
        case .retypeWord: "xoá cả từ gõ lại"
        }
    }
}

/// How a typist fixes a word they are still in.
enum SimFixStyle: Int, CaseIterable, Sendable {
    /// Keeps the right letters and types the right mark key at the caret (D28: "hoc" + j).
    case markKeys
    /// Deletes back until everything on screen is right, then types the rest again.
    case backspaceToError

    var label: String {
        switch self {
        case .markKeys: "phím dấu tại chỗ"
        case .backspaceToError: "⌫ tới chỗ sai"
        }
    }
}

/// One simulated kind of typist. All weights are relative; percentages are 0–100.
struct SimProfile: Sendable {
    var name: String
    /// Share of each typing order, chosen per sentence (one person keeps one habit).
    var orders: [(SimOrder, Int)]
    /// Percentage of words that get one mistake.
    var errorPercent: Double
    /// Share of each mistake among the words that get one.
    var errors: [(SimError, Int)]
    /// Share of each reaction to a mistake.
    var corrections: [(SimCorrection, Int)]
    /// Percentage of in-word fixes made with mark keys rather than ⌫ to the mistake.
    var markKeysPercent: Int
    /// Percentage of letter mistakes noticed on the next key rather than at the word's end.
    var noticeAtOncePercent: Int
    /// Percentage of failed fixes after which the typist deletes and retypes the word.
    var retypeAfterDeadEndPercent: Int
    /// Percentage of fixes made from the keys the typist remembers typing rather than from
    /// the word on screen ("ddep␣⌫j" for a forgotten tone, though D4 shows "ddep").
    var byKeysPercent: Int = 50

    static let all: [SimProfile] = [.beginner, .ordinary, .skilled, .veryFast]

    static let beginner = SimProfile(
        name: "người mới",
        orders: [(.toneAfterVowel, 50), (.standard, 30), (.toneAtEnd, 20)],
        errorPercent: 15,
        errors: [
            (.missingTone, 20), (.wrongTone, 15), (.wrongModifier, 15), (.adjacentKey, 15),
            (.extraLetter, 10), (.missingLetter, 10), (.transposed, 5), (.doubleTone, 10),
        ],
        corrections: [(.immediate, 50), (.afterSpace, 20), (.giveUp, 15), (.retypeWord, 15)],
        markKeysPercent: 30,
        noticeAtOncePercent: 60,
        retypeAfterDeadEndPercent: 80,
        byKeysPercent: 50
    )

    static let ordinary = SimProfile(
        name: "bình thường",
        orders: [(.standard, 40), (.toneAtEnd, 40), (.toneAfterVowel, 15), (.modifierAtEnd, 5)],
        errorPercent: 8,
        errors: [
            (.missingTone, 15), (.wrongTone, 10), (.wrongModifier, 10), (.adjacentKey, 25),
            (.extraLetter, 15), (.missingLetter, 10), (.transposed, 10), (.doubleTone, 5),
        ],
        corrections: [(.immediate, 55), (.afterSpace, 20), (.giveUp, 15), (.retypeWord, 10)],
        markKeysPercent: 50,
        noticeAtOncePercent: 50,
        retypeAfterDeadEndPercent: 70,
        byKeysPercent: 50
    )

    static let skilled = SimProfile(
        name: "thạo",
        orders: [(.toneAtEnd, 60), (.standard, 20), (.modifierAtEnd, 20)],
        errorPercent: 4,
        errors: [
            (.missingTone, 10), (.wrongTone, 10), (.wrongModifier, 5), (.adjacentKey, 30),
            (.extraLetter, 15), (.missingLetter, 10), (.transposed, 15), (.doubleTone, 5),
        ],
        corrections: [(.immediate, 65), (.afterSpace, 20), (.giveUp, 5), (.retypeWord, 10)],
        markKeysPercent: 80,
        noticeAtOncePercent: 70,
        retypeAfterDeadEndPercent: 90,
        byKeysPercent: 50
    )

    static let veryFast = SimProfile(
        name: "rất nhanh",
        orders: [(.toneAtEnd, 60), (.modifierAtEnd, 30), (.standard, 10)],
        errorPercent: 10,
        errors: [
            (.missingTone, 10), (.wrongTone, 5), (.wrongModifier, 5), (.adjacentKey, 25),
            (.extraLetter, 15), (.missingLetter, 15), (.transposed, 20), (.doubleTone, 5),
        ],
        corrections: [(.immediate, 40), (.afterSpace, 30), (.giveUp, 20), (.retypeWord, 10)],
        markKeysPercent: 80,
        noticeAtOncePercent: 40,
        retypeAfterDeadEndPercent: 60,
        byKeysPercent: 50
    )
}
