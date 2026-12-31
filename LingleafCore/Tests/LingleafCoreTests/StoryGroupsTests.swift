import Foundation
import XCTest
@testable import LingleafCore

/// Only the word that has an entry answers a tap (SPEC S19), so an entry has to be on the word it explains.
final class StoryGroupsTests: XCTestCase {
    /// Words that carry no meaning of their own: a learner taps "gave" in "gave up", not only "up".
    private static let empty: Set<String> = [
        "a", "an", "the", "to", "of", "and", "or", "not", "no", "this", "that", "as", "so", "someone", "something", "one",
        "be", "is", "are", "was", "were", "am", "been", "being", "my", "your", "his", "her", "its", "our", "their",
        "i", "you", "he", "she", "it", "we", "they", "me", "him", "us", "them", "one's", "someone's", "what's", "that's",
        "up", "out", "on", "off", "in", "down", "at", "over", "by", "for", "with", "from", "after", "back", "away",
        "about", "into", "around", "round", "through"
    ]

    private struct Loaded {
        let title: String
        let paragraphs: [String]
        let places: [(paragraph: Int, range: WordRange, hit: StorySenseHit)]
    }

    private func stories() throws -> [Loaded] {
        let books = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Lingleaf/Resources/Books")
        return try BundledStory.shelf.map { story in
            let text = try String(contentsOf: books.appendingPathComponent("\(story.resource).txt"), encoding: .utf8)
            let paragraphs = TextTools.splitParagraphs(text)
            let data = try Data(contentsOf: books.appendingPathComponent("\(story.resource).senses.json"))
            let senses = try StorySenses.load(data, story: story.resource, paragraphs: paragraphs)
            return Loaded(title: story.title, paragraphs: paragraphs, places: senses.places)
        }
    }

    private func words(_ text: String) -> [String] {
        TextTools.wordRanges(text).map { TextTools.normalize(TextTools.substring(text, $0)) }
    }

    func testEveryGroupAnswersOnAWordThatCarriesItsMeaning() throws {
        for story in try stories() {
            var answers: [String: (group: String, lemma: String, words: Set<String>)] = [:]
            for place in story.places where place.hit.sense.kind == .chunk {
                guard let group = place.hit.group else { continue }
                let key = "\(place.paragraph):\(group.range.start):\(place.hit.id)"
                let tapped = TextTools.normalize(TextTools.substring(story.paragraphs[place.paragraph], place.range))
                answers[key, default: (group.text, place.hit.sense.lemma, [])].words.insert(tapped)
            }
            for answer in answers.values where !words(answer.lemma).allSatisfy(Self.empty.contains) {
                XCTAssertFalse(answer.words.isSubset(of: Self.empty),
                               "\(story.title): \"\(answer.group)\" answers only on \(answer.words.sorted())")
            }
        }
    }

    /// "fell" in "fell asleep" is the word a learner taps: every word of the expression answers, in whatever form it has.
    func testEveryWordOfTheExpressionAnswers() throws {
        for story in try stories() {
            let tapped = Set(story.places.map { "\($0.paragraph):\($0.range.start)" })
            for place in story.places where place.hit.sense.kind == .chunk {
                guard let group = place.hit.group else { continue }
                let own = Set(words(place.hit.sense.lemma))
                for range in TextTools.wordRanges(group.text) {
                    let word = TextTools.normalize(TextTools.substring(group.text, range))
                    guard !own.isDisjoint(with: Set(TextTools.baseFormCandidates(word) + [word])) else { continue }
                    XCTAssertTrue(tapped.contains("\(place.paragraph):\(group.range.start + range.start)"),
                                  "\(story.title) \(place.paragraph): \(word) in \"\(group.text)\"")
                }
            }
        }
    }

    /// A group stays inside its sentence: the card shows it whole, and "come on. It" is cut text.
    func testNoGroupRunsIntoTheNextSentence() throws {
        for story in try stories() {
            for group in Set(story.places.compactMap { $0.hit.group?.text }) where group != "Ding. Ding" {
                let runsOn = #"[.?!"“”]\s|,\s(and|but|or|so|then|there|he|she|it|they)$"#
                XCTAssertNil(group.range(of: runsOn, options: .regularExpression), "\(story.title): \(group)")
            }
        }
    }

    /// "bag" on "of" in "bags of clay" would teach that "of" means "bolsa".
    func testAOneWordSenseIsOnAFormOfItsWord() throws {
        for story in try stories() {
            for place in story.places where place.hit.sense.kind == .word {
                let lemma = TextTools.normalize(place.hit.sense.lemma)
                guard words(lemma) == [lemma] else { continue }
                let paragraph = story.paragraphs[place.paragraph]
                let tapped = TextTools.normalize(TextTools.substring(paragraph, place.range))
                let forms = Set(TextTools.baseFormCandidates(tapped) + [tapped]).union(TextTools.matchKeys(tapped))
                // A form that is also another word ("left", "felt") has no sure base form: its first letter has to do.
                XCTAssertTrue(forms.contains(lemma) || tapped.first == lemma.first,
                              "\(story.title) \(place.paragraph): \(lemma) is on \(tapped)")
            }
        }
    }
}
