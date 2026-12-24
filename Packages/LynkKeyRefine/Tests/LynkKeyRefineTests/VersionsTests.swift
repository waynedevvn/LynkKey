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
        let person = "<@140465465147471070>"
        #expect(
            Versions.read("- \(person) xem nhé\n- Bạn xem nhé", of: "\(person) xem")
                == ["\(person) xem nhé"])
        #expect(Versions.read("I cannot help with that.", of: "a").isEmpty)
    }

    @Test("a short message with words left out is no other way to say it")
    func cut() {
        #expect(
            Versions.read("- hay đó\n- nghe được đó nha\n- nghe hay", of: "nghe hay đó")
                == ["nghe được đó nha"])
        let long = "mai em bận việc nhà nên em xin nghỉ"
        #expect(Versions.read("- mai em bận việc nhà", of: long) == ["mai em bận việc nhà"])
    }
}
