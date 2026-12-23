// Reads the design canvas layout (canvas.json) for scripts/design/render-canvas.sh, which
// builds this file once with scripts/lib/swift-tool.sh.
//
//   canvas-index boards canvas.json   name<TAB>width<TAB>height<TAB>kind, every page but "archive";
//                                     kind is "page" for a board with "expand": "fill", else "fixed"
//   canvas-index readme canvas.json   docs/canvas/README.md (index by section)
//   canvas-index resize canvas.json name height [name height …]
//                                     the boards whose frame changes when each named board
//                                     takes its new height, as JSON {name: {"y", "h"}}
//
// Order: the canvas order.
// A board's section is the part of its title before " – " ("Cài đặt – bản tối" → "Cài đặt").
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let usage =
    "Cách dùng: canvas-index boards|readme canvas.json, hoặc canvas-index resize canvas.json tên chiều-cao…"

/// A JSON number as Python prints it: "762" for an integer, "762.5" for a fraction.
func number(_ value: Any?) -> String {
    guard let n = value as? NSNumber else { fail("canvas.json: kích thước không phải số") }
    return CFNumberIsFloatType(n) ? "\(n.doubleValue)" : "\(n.int64Value)"
}

/// (name, board) for every board outside the "archive" page, in canvas order.
func renderedBoards(_ path: String) -> [(String, [String: Any])] {
    guard let data = FileManager.default.contents(atPath: path) else {
        fail("Không đọc được \(path)")
    }
    guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
        let boards = root["boards"] as? [String: Any],
        let order = root["order"] as? [String]
    else { fail("\(path): thiếu \"boards\" hoặc \"order\"") }
    return order.compactMap { name in
        guard let board = boards[name] as? [String: Any] else {
            fail("\(path): \"order\" có \(name) nhưng \"boards\" không có")
        }
        return board["page"] as? String == "archive" ? nil : (name, board)
    }
}

func readme(_ path: String) {
    var sections: [(String, [(title: String, stem: String)])] = []
    for (name, board) in renderedBoards(path) {
        guard let title = board["title"] as? String else {
            fail("\(path): \(name) không có \"title\"")
        }
        let section = title.range(of: " – ").map { String(title[..<$0.lowerBound]) } ?? "Khác"
        let stem = name.hasSuffix(".dc.html") ? String(name.dropLast(".dc.html".count)) : name
        if let i = sections.firstIndex(where: { $0.0 == section }) {
            sections[i].1.append((title, stem))
        } else {
            sections.append((section, [(title, stem)]))
        }
    }
    print("# Bản chụp canvas thiết kế\n")
    print(
        "Ảnh chụp các artboard trên mọi trang của canvas mockup, để xem thiết kế đã duyệt mà "
            + "không cần mở canvas trên claude.ai. Canvas vẫn là nơi sửa thiết kế (`Apps/LynkKey/CLAUDE.md`); "
            + "thư mục này chỉ là bản chụp, sinh bằng `scripts/design/render-canvas.sh`, không sửa tay.\n"
    )
    print("- `*.png`: ảnh chụp từng artboard.")
    print(
        "- `src/*.dc.html`: nguồn của artboard (nội dung, câu chữ chính xác); đọc file này thay cho canvas."
    )
    print("- `canvas.json`: vị trí, kích thước và tiêu đề các artboard.\n")
    for (section, items) in sections {
        print("## \(section)\n")
        for item in items {
            print("- [\(item.title)](\(item.stem).png) · [nguồn](src/\(item.stem).dc.html)")
        }
        print()
    }
}

/// A board's frame on its canvas page.
struct Frame {
    var page: String
    var x: Int
    var y: Int
    var w: Int
    var h: Int
}

/// Frames in one canvas row sit this close at most; the page regions (desktop, dark, phone)
/// are further apart, so a row never reaches into the next region.
let rowGapLimit = 200

/// The boards in `name`'s row: same page and top edge, chained by gaps of at most `rowGapLimit`.
func row(of name: String, in frames: [String: Frame]) -> Set<String> {
    let start = frames[name]!
    let sameTop = frames.filter { $0.value.page == start.page && $0.value.y == start.y }
    var row: Set<String> = [name]
    var grew = true
    while grew {
        grew = false
        for (other, frame) in sameTop where !row.contains(other) {
            let touches = row.contains { member in
                let m = frames[member]!
                return frame.x <= m.x + m.w + rowGapLimit && m.x <= frame.x + frame.w + rowGapLimit
            }
            if touches {
                row.insert(other)
                grew = true
            }
        }
    }
    return row
}

/// Gives each named board its new height and moves everything under its row by how much the
/// row's bottom edge moved: the boards below that share the row's columns, and the rest of
/// their rows, so a state board beside its section stays level with it.
func resize(_ path: String, _ heights: [(String, Int)]) {
    guard let data = FileManager.default.contents(atPath: path),
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
        let boards = root["boards"] as? [String: [String: Any]]
    else { fail("\(path): thiếu \"boards\"") }
    var frames = boards.mapValues { board in
        Frame(
            page: board["page"] as? String ?? "", x: (board["x"] as? NSNumber)?.intValue ?? 0,
            y: (board["y"] as? NSNumber)?.intValue ?? 0,
            w: (board["w"] as? NSNumber)?.intValue ?? 0,
            h: (board["h"] as? NSNumber)?.intValue ?? 0)
    }
    let original = frames
    for (name, height) in heights {
        guard frames[name] != nil else { fail("\(path): không có \(name)") }
        let resizedRow = row(of: name, in: frames)
        let oldBottom = resizedRow.map { frames[$0]!.y + frames[$0]!.h }.max()!
        frames[name]!.h = height
        let delta = resizedRow.map { frames[$0]!.y + frames[$0]!.h }.max()! - oldBottom
        guard delta != 0 else { continue }
        let page = frames[name]!.page
        let left = resizedRow.map { frames[$0]!.x }.min()!
        let right = resizedRow.map { frames[$0]!.x + frames[$0]!.w }.max()!
        var moving = Set(
            frames.filter {
                $0.value.page == page && $0.value.y >= oldBottom
                    && $0.value.x < right && left < $0.value.x + $0.value.w
            }.keys)
        for member in moving { moving.formUnion(row(of: member, in: frames)) }
        for member in moving { frames[member]!.y += delta }
    }
    var changed: [String: [String: Int]] = [:]
    for (name, frame) in frames where frame.y != original[name]!.y || frame.h != original[name]!.h {
        changed[name] = ["y": frame.y, "h": frame.h]
    }
    let json = try! JSONSerialization.data(withJSONObject: changed, options: [.sortedKeys])
    print(String(decoding: json, as: UTF8.self))
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "resize" {
    let pairs = arguments.dropFirst(2)
    guard arguments.count >= 4, pairs.count % 2 == 0 else { fail(usage) }
    let values = Array(pairs)
    resize(
        arguments[1],
        stride(from: 0, to: values.count, by: 2).map { i in
            guard let height = Int(values[i + 1]) else {
                fail("Chiều cao không phải số: \(values[i + 1])")
            }
            return (values[i], height)
        })
    exit(0)
}
guard arguments.count == 2 else { fail(usage) }
switch arguments[0] {
case "boards":
    for (name, board) in renderedBoards(arguments[1]) {
        let kind = board["expand"] as? String == "fill" ? "page" : "fixed"
        print("\(name)\t\(number(board["w"]))\t\(number(board["h"]))\t\(kind)")
    }
case "readme":
    readme(arguments[1])
default:
    fail(usage)
}
