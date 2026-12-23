// The C interface of LynkKeyTyping.dll, declared for the text service in
// Apps/LynkKeyWindows/TextService/Typing.h. One composer belongs to one thread of one app.

import LynkKeyEngine
import LynkKeyWindowsCore

private final class Box {
    var composer: WordComposer
    init(_ options: UInt32) {
        composer = WordComposer(options: PackedOptions(rawValue: options))
    }
}

private func box(_ pointer: UnsafeMutableRawPointer) -> Box {
    Unmanaged<Box>.fromOpaque(pointer).takeUnretainedValue()
}

/// The room for text the caller gives, in UTF-16 units.
private let room = 128

/// `numbers` gets: consumed, taken, whether there is text, ends, and the length of `text`.
private func write(
    _ edit: WordComposer.Edit, _ numbers: UnsafeMutablePointer<Int32>,
    _ text: UnsafeMutablePointer<UInt16>
) {
    var length = 0
    for scalar in edit.text ?? [] {
        for unit in UTF16.encode(scalar)! where length < room {
            text[length] = unit
            length += 1
        }
    }
    numbers[0] = edit.isConsumed ? 1 : 0
    numbers[1] = Int32(edit.taken)
    numbers[2] = edit.text == nil ? 0 : 1
    numbers[3] = edit.ends ? 1 : 0
    numbers[4] = Int32(length)
}

@_cdecl("lk_create")
public func create(_ options: UInt32) -> UnsafeMutableRawPointer {
    Unmanaged.passRetained(Box(options)).toOpaque()
}

@_cdecl("lk_destroy")
public func destroy(_ composer: UnsafeMutableRawPointer) {
    Unmanaged<Box>.fromOpaque(composer).release()
}

@_cdecl("lk_set_options")
public func setOptions(_ composer: UnsafeMutableRawPointer, _ options: UInt32) {
    box(composer).composer.options = PackedOptions(rawValue: options)
}

@_cdecl("lk_wants")
public func wants(_ composer: UnsafeMutableRawPointer, _ key: UInt32) -> Int32 {
    guard let key = Unicode.Scalar(key) else { return 0 }
    return box(composer).composer.wants(key) ? 1 : 0
}

@_cdecl("lk_wants_end")
public func wantsEnd(_ composer: UnsafeMutableRawPointer) -> Int32 {
    box(composer).composer.wantsEndOfWord ? 1 : 0
}

@_cdecl("lk_type")
public func type(
    _ composer: UnsafeMutableRawPointer, _ key: UInt32, _ before: UnsafePointer<UInt16>?,
    _ beforeLength: Int32, _ numbers: UnsafeMutablePointer<Int32>,
    _ text: UnsafeMutablePointer<UInt16>
) {
    guard let key = Unicode.Scalar(key) else {
        return write(box(composer).composer.leave(), numbers, text)
    }
    let units = UnsafeBufferPointer(start: before, count: before == nil ? 0 : Int(beforeLength))
    let edit = box(composer).composer.type(key) {
        Array(String(decoding: units, as: UTF16.self).unicodeScalars)
    }
    write(edit, numbers, text)
}

@_cdecl("lk_backspace")
public func backspace(
    _ composer: UnsafeMutableRawPointer, _ numbers: UnsafeMutablePointer<Int32>,
    _ text: UnsafeMutablePointer<UInt16>
) { write(box(composer).composer.backspace(), numbers, text) }

@_cdecl("lk_end_word")
public func endWord(
    _ composer: UnsafeMutableRawPointer, _ numbers: UnsafeMutablePointer<Int32>,
    _ text: UnsafeMutablePointer<UInt16>
) { write(box(composer).composer.endWord(), numbers, text) }

@_cdecl("lk_leave")
public func leave(
    _ composer: UnsafeMutableRawPointer, _ numbers: UnsafeMutablePointer<Int32>,
    _ text: UnsafeMutablePointer<UInt16>
) { write(box(composer).composer.leave(), numbers, text) }
