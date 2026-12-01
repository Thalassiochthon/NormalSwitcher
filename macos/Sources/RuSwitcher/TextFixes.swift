import Foundation

/// Правка текста на конце слова (3.5.0b): две заглавные, числа, опечатка соседней
/// клавишей. Чистые функции: словарь и раскладки приходят замыканиями — всё гоняется
/// на стенде (docs/tools/wordend-tests, docs/tools/autobench).
enum TextFixes {
    /// Цифровой ряд (keyCode): цифры во всех раскладках на одних клавишах.
    static let digitKeys: Set<UInt16> = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29]

    /// Буквенные ряды ANSI по keyCode. Ряды сдвинуты на полклавиши вправо, поэтому соседи
    /// клавиши i: тот же ряд i±1, ряд выше — i и i+1, ряд ниже — i−1 и i.
    static let rows: [[UInt16]] = [
        [12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30],   // Q W E R T Y U I O P [ ]
        [0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39],             // A S D F G H J K L ; '
        [6, 7, 8, 9, 11, 45, 46, 43, 47, 44],               // Z X C V B N M , . /
    ]

    static let neighbors: [UInt16: [UInt16]] = {
        var map: [UInt16: [UInt16]] = [:]
        for (r, row) in rows.enumerated() {
            for (i, code) in row.enumerated() {
                var n: [UInt16] = []
                func add(_ rr: Int, _ ii: Int) {
                    guard rr >= 0, rr < rows.count, ii >= 0, ii < rows[rr].count else { return }
                    n.append(rows[rr][ii])
                }
                add(r, i - 1); add(r, i + 1)
                add(r - 1, i); add(r - 1, i + 1)
                add(r + 1, i - 1); add(r + 1, i)
                map[code] = n
            }
        }
        return map
    }()

    /// «КОгда» → «Когда». Только буквы, длина ≥3, первые две заглавные, остальные
    /// строчные. isWord получает исправленную форму в нижнем регистре: без словарного
    /// подтверждения не трогаем — так целы IPv6, GHz, MHz.
    static func fixTwoCaps(_ word: String, isWord: (String) -> Bool) -> String? {
        let c = Array(word)
        guard c.count >= 3, c.allSatisfy({ $0.isLetter }),
              c[0].isUppercase, c[1].isUppercase,
              c[2...].allSatisfy({ $0.isLowercase }) else { return nil }
        // «IDs», «PCs», «CDs» — множественное число аббревиатуры, а не опечатка (ревью I1:
        // словарь принимает ids/pcs, и без этой проверки они становились «Ids», «Pcs»).
        if String(c[2...]) == "s" { return nil }
        let fixed = String(c[0]) + String(c[1...]).lowercased()
        return isWord(fixed.lowercased()) ? fixed : nil
    }

    /// «1ю8» → «1.8»: точка или запятая, набранные в нелатинской раскладке между цифрами.
    /// Слово целиком: цифра (разделитель цифра)+. Разделитель — клавиша, которая в текущей
    /// раскладке дала букву, а в другой раскладке пары (otherChar, без shift) — «.» или «,».
    /// Shift запрещён: Shift+цифра — это знаки.
    static func fixNumber(keys: [TypedKey], typed: String, otherChar: (UInt16) -> Character?) -> String? {
        let t = Array(typed)
        guard keys.count == t.count, keys.count >= 3,
              keys.allSatisfy({ !$0.shift && $0.char == nil }) else { return nil }
        var out = ""
        var sawSeparator = false
        for (i, k) in keys.enumerated() {
            if digitKeys.contains(k.keyCode) { out.append(t[i]); continue }
            guard i > 0, i < keys.count - 1,
                  digitKeys.contains(keys[i - 1].keyCode), digitKeys.contains(keys[i + 1].keyCode),
                  t[i].isLetter, let o = otherChar(k.keyCode), o == "." || o == "," else { return nil }
            out.append(o)
            sawSeparator = true
        }
        return sawSeparator ? out : nil
    }

    // Spell dictionaries differ across macOS versions, especially for compound
    // names used in our own interface. Supply these as ordinary candidates.
    private static let russianAppTerms: Set<String> = [
        "автоисправление", "автозамена", "автопереключение", "раскладка", "клавиатура",
    ]

    /// Try a known Russian typo, then a unique neighboring-key replacement. For other
    /// typos, compare local spelling suggestions within the selected edit budget.
    /// Оба замыкания получают слово в нижнем регистре. charFor(keyCode, shift) — символ
    /// клавиши в ТЕКУЩЕЙ раскладке. Регистр набранного сохраняется.
    static func fixTypo(keys: [TypedKey], typed: String,
                        maxEdits: Int = 1, language: String = "",
                        suggestions: (String) -> [String] = { _ in [] },
                        charFor: (UInt16, Bool) -> Character?,
                        isTypedWord: (String) -> Bool,
                        isCandidateWord: (String) -> Bool) -> String? {
        let t = Array(typed)
        guard keys.count == t.count, t.count >= 5,
              t.allSatisfy({ $0.isLetter }),
              keys.allSatisfy({ $0.char == nil && !$0.caps }),
              !t.dropFirst().contains(where: { $0.isUppercase }) else { return nil }
        let lower = typed.lowercased()
        let appTerms = language == "ru" ? russianAppTerms : []
        guard !appTerms.contains(lower), !isTypedWord(lower) else { return nil }
        // Both «можно» and «модно» can be reached from «мозно» by a neighboring
        // key. This explicit spelling pair takes precedence over that ambiguity.
        if language == "ru", lower == "мозно" {
            return t[0].isUppercase ? "Можно" : "можно"
        }
        var found: String?
        var seen = Set<String>()
        for i in 0..<keys.count {
            for n in neighbors[keys[i].keyCode] ?? [] {
                guard let ch = charFor(n, keys[i].shift), ch.isLetter else { continue }
                var cand = t
                cand[i] = ch
                let word = String(cand)
                let low = word.lowercased()
                guard seen.insert(low).inserted, isCandidateWord(low) else { continue }
                if found != nil { return nil }   // два варианта — неоднозначно, не трогаем
                found = word
            }
        }
        // Bound synchronous work on the keyboard event path. Short words are
        // especially ambiguous: allow two edits at six letters, three at nine.
        guard t.count <= 48 else { return found }
        let limit = min(3, max(1, maxEdits), t.count / 3)
        let guesses = suggestions(lower)
        guard guesses.count <= 64 else { return nil }
        let adjacent = found?.lowercased()
        var bestDistance = adjacent == nil ? limit + 1 : 1
        var best = adjacent
        for candidate in appTerms.union(guesses) where candidate != adjacent {
            guard candidate == candidate.lowercased(), candidate.allSatisfy({ $0.isLetter }),
                  abs(candidate.count - t.count) <= limit else { continue }
            let distance = editDistance(lower, candidate)
            guard distance > 0, distance <= limit, distance <= bestDistance,
                  appTerms.contains(candidate) || isCandidateWord(candidate) else { continue }
            if distance < bestDistance {
                best = candidate
                bestDistance = distance
            } else {
                best = nil
            }
        }
        guard let best else { return nil }
        return t[0].isUppercase ? best.prefix(1).uppercased() + best.dropFirst() : best
    }

    /// Optimal string alignment distance. An adjacent swap counts as one typo.
    static func editDistance(_ source: String, _ target: String) -> Int {
        let a = Array(source), b = Array(target)
        var previous = Array(0...b.count)
        var older = previous, current = previous
        for (i, ch) in a.enumerated() {
            current[0] = i + 1
            for (j, other) in b.enumerated() {
                current[j + 1] = min(current[j] + 1, previous[j + 1] + 1,
                                     previous[j] + (ch == other ? 0 : 1))
                if i > 0, j > 0, ch == b[j - 1], a[i - 1] == other {
                    current[j + 1] = min(current[j + 1], older[j - 1] + 1)
                }
            }
            swap(&older, &previous)
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
