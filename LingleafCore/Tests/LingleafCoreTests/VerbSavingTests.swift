import XCTest
@testable import LingleafCore

/// "Save word" on a verb page and the word card's link to it (SPEC S24).
final class VerbSavingTests: XCTestCase {
    private let table = IrregularVerbs.shared
    private func verb(_ base: String) throws -> IrregularVerb { try XCTUnwrap(table.verb(base: base)) }
    private func library() -> Library { Library(storage: MemoryStorage()) }

    func testEveryVerbAndTwinSavesItsContextSentenceWithTheBaseMarked() {
        for verb in table.verbs {
            for senseIndex in verb.homonym == nil ? [0] : [0, 1] {
                let library = library()
                XCTAssertTrue(library.saveVerb(verb, senseIndex: senseIndex, targetLanguage: "es"), verb.base)
                guard let word = library.state.savedVerb(verb.base, senseIndex: senseIndex) else { return XCTFail(verb.base) }
                XCTAssertEqual(word.sense, senseIndex == 1 ? Sense.homonym : Sense.verb)
                XCTAssertFalse(word.translation.isEmpty, verb.base)
                XCTAssertFalse(word.contextTranslation(in: "es")?.isEmpty ?? true, verb.base)
                let marked = word.formRange.map { (word.context as NSString).substring(with: $0.nsRange).lowercased() }
                XCTAssertEqual(marked, verb.base, word.context)
                XCTAssertFalse(word.learned)
                XCTAssertGreaterThan(word.nextReview, Date(), "first reviewed tomorrow")
            }
        }
    }

    func testAnotherTranslationLanguageKeepsNoSpanish() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "pt")
        let word = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertEqual(word.translation, "")
        XCTAssertNil(word.contextTranslation)
        XCTAssertEqual(library.wordsNeedingTranslation("pt").map(\.word), ["take"])
    }

    func testAVerbWithNoContextSentenceIsNotSaved() throws {
        let library = library()
        XCTAssertFalse(library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es", sentences: VerbSentences(verbs: [])))
        XCTAssertFalse(library.saveVerb(try verb("take"), senseIndex: 1, targetLanguage: "es"), "take has no twin")
        XCTAssertTrue(library.state.words.isEmpty)
    }

    func testTheTwoSensesOfLieAreSavedAndUndoneApart() throws {
        let library = library()
        let lie = try verb("lie")
        let start = library.state.words
        library.saveVerb(lie, senseIndex: 0, targetLanguage: "es")
        let one = library.state.words
        library.saveVerb(lie, senseIndex: 1, targetLanguage: "es")
        XCTAssertEqual(Set(library.state.words.map(\.id)), ["lie#verb", "lie#homonym"])
        library.undoChange(before: start, after: one)
        XCTAssertNil(library.state.savedVerb("lie", senseIndex: 0))
        XCTAssertNotNil(library.state.savedVerb("lie", senseIndex: 1))
    }

    private func save(_ word: String, in sentence: String, translation: String, learned: Bool = false, to library: Library) {
        library.saveWord(
            word, learned: learned, translation: translation, translationLanguage: "es", context: sentence, source: "A book",
            form: word, formRange: range(of: word, in: sentence)
        )
    }

    private func range(of word: String, in sentence: String) -> WordRange? {
        TextTools.wordRanges(sentence).first { TextTools.normalize((sentence as NSString).substring(with: $0.nsRange)) == word }
    }

    /// The vectors of SPEC.md, "Base as a verb".
    func testASentenceLetsABaseBeTheVerbOrNot() throws {
        let verbs: [(String, [String])] = [
            ("take", ["I take the bus.", "The seat that I take is here.", "The children take turns.", "A quick take."]),
            ("run", ["They want to run.", "Run!", "The dogs run fast.", "She had run a shop.", "She has run a shop.", "We both run."]),
            ("drink", ["Please drink it.", "They sit and drink tea.", "I never drink coffee.", "He gave it to her. Drink it."]),
            ("break", ["Glasses break easily.", "Those mustn't break.", "These cannot break.", "How often did the lamps break?",
                       "Would it break again?", "Did the boy break it?", "Things that break are sad.", "I don’t break things."]),
            ("cut", ["The grass was cut today.", "He took the box and cut it.", "Liza cut out the leaves.", "The boy cut the rope."]),
            ("leave", ["Let the water leave slowly.", "They made her leave early.", "He let his feet leave the ground."]),
            ("feel", ["The day made her feel tired."]),
            ("fight", ["My brothers fight about everything."]), ("fall", ["It might simply fall."]),
            ("go", ["She did not let go.", "Never let go of it."]), ("build", ["They helped build a school."]),
            ("read", ["Thabo read it twice."]),
        ]
        let others: [(String, [String])] = [
            ("break", ["She needs a break from work.", "On break now.", "Coffee break ideas.", "They need more break time.",
                       "We took a well earned break.", "There was a line break.", "It was a lunch-break."]),
            ("drink", ["He took a long drink.", "A nice cold drink helps.", "Tom's drink is here.",
                       "One drink is enough."]),
            ("run", ["After his run he slept.", "It was a very long run."]), ("fall", ["They met in fall.", "It was a cool, steady fall."]),
            ("cut", ["The cut was deep."]), ("drive", ["It was a short drive.", "An hour's drive away.", "It is on the shared drive."]),
            ("mistake", ["That was my mistake.", "I made my worst mistake."]),
            ("sleep", ["He needs sleep."]), ("pay", ["They cut his pay."]),
            ("read", ["It was a good read."]), ("go", ["Have a go."]), ("deal", ["He had a great deal of time."]),
        ]
        for (cases, expected) in [(verbs, true), (others, false)] {
            for (word, texts) in cases {
                for text in texts {
                    XCTAssertEqual(table.mayBeVerb(in: text, at: try XCTUnwrap(range(of: word, in: text), text)), expected, text)
                }
            }
        }
        XCTAssertFalse(table.mayBeVerb(in: "Take it.", at: WordRange(1, 3)), "not a word of the text")
    }

    /// Our own sentences use each base as the verb: the rule may miss a few (then the word is saved apart), never many.
    func testTheRuleReadsTheVerbSentences() throws {
        var missed: [String] = []
        for entry in table.verbs.compactMap({ VerbSentences.shared.entry(base: $0.base) }) {
            for sentence in entry.sentences where sentence.form == entry.base {
                guard let range = VerbSentenceText.boldRange(of: sentence.form, in: sentence.en) else { continue }
                let place = NSRange(range, in: sentence.en)
                let isVerb = table.mayBeVerb(in: sentence.en, at: WordRange(place.location, place.location + place.length))
                if !isVerb { missed.append(sentence.en) }
            }
        }
        XCTAssertLessThanOrEqual(missed.count, 12, missed.joined(separator: "\n"))
    }

    /// The bundled stories, read by hand when the rule was written: what it reads as not the verb. A change of the rule, or a
    /// new story, shows here which places changed.
    func testTheRuleReadsTheStories() throws {
        let books = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Lingleaf/Resources/Books")
        var count = 0
        var excluded: [String] = []
        let files = try FileManager.default.contentsOfDirectory(at: books, includingPropertiesForKeys: nil)
        for file in files.sorted(by: { $0.path < $1.path }) where file.pathExtension == "txt" {
            for line in try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines) {
                let words = Words(line as NSString)
                for i in 0..<words.count where IrregularVerbs.nounBases.contains(words.token(i)) {
                    count += 1
                    if !table.mayBeVerb(words, i) { excluded.append((max(0, i - 3)...i).map(words.token).joined(separator: " ")) }
                }
            }
        }
        // Only six of them are the verb: "the whole class go", "let a meeting run", "let a jar stand", "let this leave my shop",
        // "his back hurt" and "So stand still".
        XCTAssertEqual(excluded.count, 77, "of \(count):\n" + excluded.joined(separator: "\n"))
    }

    func testTheReaderAndTheCardAgree() throws {
        let library = library()
        library.saveVerb(try verb("drink"), senseIndex: 0, targetLanguage: "es")
        let saved = try XCTUnwrap(library.state.savedVerb("drink", senseIndex: 0))
        let paragraph = "I gave the glass to her. Drink it. She took a long drink."
        XCTAssertEqual(TextTools.occurrences(of: saved, in: paragraph).count, 1, "the card has the sentence, the reader its paragraph")
    }

    /// "I take the bus" proves no sense: it is the verb saved from its page, and saving it again keeps its meaning.
    func testABaseReadWithoutASenseIsTheSavedVerb() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        let before = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertEqual(library.state.saved("take", sense: nil, mayBeVerb: true)?.id, "take#verb")
        save("take", in: "I take the bus.", translation: "otra cosa", learned: true, to: library)
        XCTAssertEqual(library.state.words.map(\.id), ["take#verb"])
        let known = try XCTUnwrap(library.state.words.first)
        XCTAssertTrue(known.learned)
        XCTAssertEqual([known.translation, known.context, known.source], [before.translation, before.context, before.source])
        save("take", in: "I take the bus.", translation: "otra cosa", to: library)
        XCTAssertEqual(library.state.words.first?.learned, false)
        XCTAssertEqual(library.state.words.first?.box, 0)
    }

    /// "a break" is not the saved verb "break": its own entry, its own meaning, and the verb doesn't mark it.
    func testANounSpelledLikeTheVerbIsItsOwnWord() throws {
        for verbFirst in [true, false] {
            let library = library()
            let sentence = "She needs a break from work."
            if verbFirst { library.saveVerb(try verb("break"), senseIndex: 0, targetLanguage: "es") }
            XCTAssertNil(library.state.saved("break", sense: nil))
            save("break", in: sentence, translation: "descanso", to: library)
            if !verbFirst {
                XCTAssertNil(library.state.savedVerb("break", senseIndex: 0), "the page doesn't say the verb is saved")
                library.saveVerb(try verb("break"), senseIndex: 0, targetLanguage: "es")
            }
            XCTAssertEqual(Set(library.state.words.map(\.id)), ["break", "break#verb"])
            XCTAssertEqual(library.state.word("break", sense: nil)?.translation, "descanso")
            let saved = try XCTUnwrap(library.state.savedVerb("break", senseIndex: 0))
            XCTAssertNotEqual(saved.translation, "descanso")
            XCTAssertEqual(library.state.displayName(saved), "to break")
            XCTAssertEqual(TextTools.occurrences(of: saved, in: sentence), [])
            XCTAssertEqual(TextTools.occurrences(of: saved, in: "Glasses break easily.").count, 1)
        }
    }

    func testABaseThatIsAlsoAnotherWordIsNotTakenForTheVerb() throws {
        let library = library()
        for base in ["lie", "wind"] {
            library.saveVerb(try verb(base), senseIndex: 0, targetLanguage: "es")
            XCTAssertNil(library.state.saved(base, sense: nil, mayBeVerb: true), base)
        }
        // A form saved with both readings is only itself.
        let meanings = [SavedMeaning(label: "", sense: Sense.verb, base: "take", text: "", language: nil)]
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        library.saveWord("take", learned: false, meanings: meanings)
        XCTAssertNotNil(library.state.word("take", sense: nil))
        XCTAssertNotNil(library.state.word("take", sense: Sense.verb))
    }

    /// Opened from the card of "took", the page saves the learner's own sentence, for that sense only.
    func testTheSentenceOfTheBookIsKeptForItsSense() throws {
        let library = library()
        let sentence = "The boy lied to his friend."
        let origin = VerbOrigin(sentence: sentence, translation: "El niño le mintió a su amigo.", form: "lied",
                                range: try XCTUnwrap(range(of: "lied", in: sentence)), source: "A book", senseIndex: 1)
        let lie = try verb("lie")
        library.saveVerb(lie, senseIndex: 0, targetLanguage: "es", origin: origin)
        library.saveVerb(lie, senseIndex: 1, targetLanguage: "es", origin: origin)
        let twin = try XCTUnwrap(library.state.savedVerb("lie", senseIndex: 1))
        XCTAssertEqual([twin.context, twin.form, twin.source], [sentence, "lied", "A book"])
        XCTAssertEqual(twin.contextTranslation(in: "es"), "El niño le mintió a su amigo.")
        let own = try XCTUnwrap(library.state.savedVerb("lie", senseIndex: 0))
        XCTAssertNotEqual(own.context, sentence)
        XCTAssertEqual(own.source, "")
    }

    /// Known since an old version, with no place in its sentence: its meaning may be the noun's, so the table's replaces it.
    func testAnOldKnownWordGetsTheVerbsMeaning() throws {
        for (language, expected) in [("es", table.tableMeaning(.verb, base: "break")), ("fr", "")] {
            let library = library()
            library.saveWord("break", learned: true, translation: "descanso", translationLanguage: "es", context: "A break.")
            library.saveVerb(try verb("break"), senseIndex: 0, targetLanguage: language)
            let saved = try XCTUnwrap(library.state.savedVerb("break", senseIndex: 0))
            XCTAssertEqual([saved.translation, saved.context], [expected, "A break."])
        }
    }

    /// A form saved unsure from a book, then saved from the page: our sentence is not that book's.
    func testAnotherSentenceDropsTheOldBook() throws {
        let library = library()
        library.saveWord("take", learned: false, translation: "x", context: "Take it.", source: "A book")
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        XCTAssertEqual(library.state.savedVerb("take", senseIndex: 0)?.source, "")
    }

    /// Undo stays only while nothing happened to the word: a review, "I know it" or another save ends it.
    func testUndoEndsWhenTheWordHasProgress() throws {
        let library = library()
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: nil)
        let saved = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        library.setTranslation("take", "tomar", language: "es", sense: Sense.verb)
        let translated = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertTrue(translated.hasSameProgress(as: saved), "a translation is no progress")
        library.answerReview("take", sense: Sense.verb, correct: true)
        XCTAssertFalse(try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0)).hasSameProgress(as: saved))
    }

    /// "I know it", then Save word on the page: the learner's sentence stays, its reviews start over.
    func testAKnownVerbIsSavedForReviewWithItsSentence() throws {
        let library = library()
        let sentence = "The boy took his bag."
        library.saveWord("take", learned: true, translation: "tomar", translationLanguage: "es", context: sentence, source: "A book",
                         sense: Sense.verb, form: "took", formRange: range(of: "took", in: sentence))
        library.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        let saved = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertFalse(saved.learned)
        XCTAssertEqual([saved.context, saved.source], [sentence, "A book"])
        // Known from a sentence that proves no sense: the same, and it becomes the verb.
        let other = self.library()
        save("take", in: "I take the bus.", translation: "tomar", learned: true, to: other)
        other.saveVerb(try verb("take"), senseIndex: 0, targetLanguage: "es")
        XCTAssertEqual(other.state.words.map(\.id), ["take#verb"])
        let kept = try XCTUnwrap(other.state.words.first)
        XCTAssertFalse(kept.learned)
        XCTAssertEqual([kept.context, kept.source], ["I take the bus.", "A book"])
    }

    /// A huge language in an edited settings or words file is dropped, not copied to every word.
    func testALanguageCodeIsBounded() {
        for code in ["es", "zh-Hans", "pt_BR"] { XCTAssertEqual(TranslationLanguages.bounded(code), code) }
        for code in ["", "e", "es es", "é1", "es-" + String(repeating: "a", count: 60)] {
            XCTAssertNil(TranslationLanguages.bounded(code), code)
        }
        var settings = Settings()
        settings.targetLanguage = "es-" + String(repeating: "a", count: 5_000_000)
        XCTAssertNil(settings.bounded().targetLanguage)
    }

    func testTheSavedSentenceIsSaidWithTheVerbsSound() throws {
        let library = library()
        for base in ["tear", "take"] { library.saveVerb(try verb(base), senseIndex: 0, targetLanguage: "es") }
        let tear = try XCTUnwrap(library.state.savedVerb("tear", senseIndex: 0))
        XCTAssertTrue(table.spokenContext(tear).contains("tare"), table.spokenContext(tear))
        let take = try XCTUnwrap(library.state.savedVerb("take", senseIndex: 0))
        XCTAssertEqual(table.spokenContext(take), take.context)
    }

    func testTheLabelSaysWhichSenseWillBeSaved() throws {
        let lie = try verb("lie")
        XCTAssertNil(table.saveLabel(try verb("take"), senseIndex: 0, spanish: true))
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 0, spanish: true), "to lie (estar acostado, tumbarse)")
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 1, spanish: true), "to lie (mentir)")
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 0, spanish: false), "to lie (recline)")
        XCTAssertEqual(table.saveLabel(lie, senseIndex: 1, spanish: false), "to lie (say what isn't true)")
        XCTAssertTrue(table.saveLabel(try verb("wind"), senseIndex: 0, spanish: false)?.hasPrefix("to wind") ?? false)
    }

    func testTheCardLinksOnlyFromAnIrregularFormUsedAsAVerb() {
        XCTAssertEqual(table.irregularForm("Took", base: "take", kind: .verb)?.verb.base, "take")
        XCTAssertEqual(table.irregularForm("lied", base: "lie", kind: .homonym)?.isTwin, true)
        XCTAssertNil(table.irregularForm("takes", base: "take", kind: .verb))
        XCTAssertNil(table.irregularForm("taking", base: "take", kind: .verb))
        XCTAssertNil(table.irregularForm("take", base: "take", kind: .verb))
        XCTAssertNil(table.irregularForm("left", base: "left", kind: .noun))
        XCTAssertNil(table.irregularForm("walked", base: "walk", kind: .verb))
    }

    func testTheCardLineMarksTheTappedForm() throws {
        func line(_ base: String, twin: Bool = false, _ tapped: String) throws -> String {
            IrregularVerbLine.pieces(try verb(base), isTwin: twin, tapped: tapped).map { $0.isTapped ? "[\($0.text)]" : $0.text }.joined()
        }
        XCTAssertEqual(try line("take", "Took"), "take · [took] · taken")
        XCTAssertEqual(try line("buy", "bought"), "buy · [bought] · [bought]")
        XCTAssertEqual(try line("learn", "learnt"), "learn · learned / [learnt] · learned / [learnt]")
        XCTAssertEqual(try line("lie", twin: true, "lied"), "lie · [lied] · [lied]")
    }
}
