import Testing

@testable import LynkKeyRefine

@Suite("Other ways to say it (D48)")
struct VersionsTests {
    @Test("up to three, without the draft itself and without the same one twice")
    func reads() {
        let answer = """
            Đây ạ:
            - Mai em nghỉ nha
            - "Mai em xin nghỉ một hôm nha anh"
            - Mai em xin nghỉ một hôm nha, anh!
            - Mai cho em nghỉ nhé anh
            - Em nghỉ mai ạ
            - Bốn
            """
        #expect(
            Versions.read(answer, of: "mai em nghỉ nha ") == [
                "Mai em xin nghỉ một hôm nha anh", "Mai cho em nghỉ nhé anh", "Em nghỉ mai ạ",
            ])
        #expect(Versions.read("I cannot help with that.", of: "a").isEmpty)
    }
}
