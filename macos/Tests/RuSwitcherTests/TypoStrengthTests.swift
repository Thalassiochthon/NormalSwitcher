import Testing
@testable import RuSwitcher

struct TypoStrengthTests {
    private func fix(_ word: String, _ guesses: [String], level: Int,
                     known: Set<String> = []) -> String? {
        let keys = word.map { TypedKey(keyCode: 0, shift: $0.isUppercase, caps: false) }
        let dictionary = Set(guesses)
        return TextFixes.fixTypo(keys: keys, typed: word, maxEdits: level, language: "ru",
                                 suggestions: { _ in guesses }, charFor: { _, _ in nil },
                                 isTypedWord: known.contains, isCandidateWord: dictionary.contains)
    }

    @Test func oneEditAndTheRequestedWord() {
        #expect(fix("Мозно", ["модно", "можно"], level: 1) == "Можно")
        #expect(fix("рботает", ["работает"], level: 1) == "работает")
        #expect(fix("рабтает", ["работает"], level: 1) == "работает")
        #expect(fix("рабоотает", ["работает"], level: 1) == "работает")
        #expect(fix("рабоатет", ["работает"], level: 1) == "работает")
    }

    @Test func sliderChangesTheMaximumDistance() {
        let target = ["автоисправление"]
        #expect(fix("автоиспрвлние", [], level: 2) == target.first)
        #expect(fix("автоспрвлние", [], level: 3) == target.first)
        #expect(fix("автоиспрвлние", target, level: 1) == nil)
        #expect(fix("автоиспрвлние", target, level: 2) == target.first)
        #expect(fix("автоспрвлние", target, level: 2) == nil)
        #expect(fix("автоспрвлние", target, level: 3) == target.first)
    }

    @Test func ambiguityAndProtectedWords() {
        #expect(fix("замек", ["замок", "замер"], level: 3) == nil)
        #expect(fix("мозно", ["можно"], level: 3, known: ["мозно"]) == nil)
        #expect(fix("МоЗно", ["можно"], level: 3) == nil)
        #expect(fix("бро", ["бюро"], level: 3) == nil)
        #expect(fix("заред", ["зарядка"], level: 3) == nil)
        #expect(fix("работает", ["работают"], level: 3, known: ["работает"]) == nil)
        #expect(fix("рабоотает", [], level: 3) == nil)
    }

    @Test func nearestCandidateWinsIndependentlyOfOrder() {
        for words in [["работает", "работал"], ["работал", "работает"]] {
            #expect(fix("рабтает", words, level: 2) == "работает")
        }
    }

    @Test func existingNeighborWorksWithoutSystemSuggestions() {
        let keys = Array(repeating: TypedKey(keyCode: 0, shift: false, caps: false), count: 7)
        #expect(TextFixes.fixTypo(keys: keys, typed: "тедефон",
            charFor: { code, _ in code == 1 ? "л" : nil },
            isTypedWord: { _ in false }, isCandidateWord: { $0 == "телефон" }) == "телефон")
    }
}
