import LynkKeyEngine

// Types each line of the input as the app would, and prints what the field shows.
while let line = readLine() {
    var engine = VietEngine()
    var text: [Unicode.Scalar] = []
    for key in line.unicodeScalars {
        switch engine.handle(key) {
        case .passThrough:
            text.append(key)
        case .replace(let deleteCount, let insert):
            text.removeLast(deleteCount)
            text.append(contentsOf: insert)
        }
    }
    var shown = String.UnicodeScalarView()
    shown.append(contentsOf: text)
    print(String(shown))
}
