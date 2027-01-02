import Accessibility
import SwiftUI
import LingleafCore

/// A tapped word, ready for the word card.
struct WordSelection: Identifiable {
    let id = UUID()
    /// The word as it appears in the text ("animals").
    let word: String
    let sentence: String
    /// Where the word is in `sentence`, to mark it on the card.
    var rangeInSentence: WordRange?
    /// Set when the word is a helper or modal verb ("did" in "did not go").
    var function: FunctionWord?
    /// The paragraph and range the word came from, to mark it in the reader.
    var paragraph = 0
    var range = WordRange(0, 0)
    /// The story's own sense for the word, when the book is a bundled story that has one (SPEC S19).
    var story: StorySenseHit?
    /// The story sense's group of words, where it is in `sentence`.
    var groupInSentence: WordRange?
    /// The id of the story the word is in, for a word saved from its own sense.
    var storyID: String?

    /// The verb group of a helper or modal verb ("did not go"), if there is one.
    var chunk: String? {
        function?.chunk.map { TextTools.substring(sentence, $0) }
    }
}

/// A paragraph ready for the reader: the linked text and the words in it being learned.
private struct MarkedParagraph {
    var text: AttributedString
    var learning: [LearningWord] = []
}

/// The words being learned in each paragraph, computed once per paragraph and set of learning
/// words. A class on purpose: filling it while the body runs changes no view state.
private final class LearningCache {
    private struct Entry {
        let text: String
        let learning: LearningIndex
        let ranges: Set<WordRange>
    }

    private var entries: [Int: Entry] = [:]

    func ranges(_ index: Int, _ text: String, _ learning: LearningIndex, compute: () -> Set<WordRange>) -> Set<WordRange> {
        if let entry = entries[index], entry.learning == learning, entry.text == text { return entry.ranges }
        let ranges = compute()
        entries[index] = Entry(text: text, learning: learning, ranges: ranges)
        return ranges
    }

    func clear() { entries = [:] }
}

/// A word being learned, located in its paragraph (for the VoiceOver rotor).
private struct LearningWord: Identifiable {
    let id: Int
    let word: String
    let range: Range<String.Index>
}

struct ReaderView: View {
    let bookID: String

    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The word card's height, so the card drops its half-height panel when full height.
    @State private var cardDetent: PresentationDetent = .medium
    /// The height that fits a word card whose sentence doesn't tell (its content and buttons); the
    /// card tells it as it measures itself, and its sheet opens at it.
    @State private var fittedHeight: CGFloat = ReaderView.defaultFittedHeight
    /// The height an ordinary card took once its sentence was complete (`CardHeight`); nil until then: half height.
    @State private var openingHeight: CGFloat?
    @State private var paragraphs: [String]?
    @State private var words: [[WordRange]] = []
    /// The senses of the story, when the book is a bundled story that has them (SPEC S19).
    @State private var storySenses: StorySenses?
    /// Each paragraph's words being learned, kept while the paragraph and the learning words stay
    /// the same: the body runs again on every step of reading aloud.
    @State private var learningCache = LearningCache()
    @State private var selection: WordSelection?
    @State private var position: Int?
    @State private var restored = false
    @State private var sessionStart: Date?
    /// "“beach” saved to Words" with Undo, after a word card button.
    @State private var undo: UndoMessage?
    /// The reader's visible height, to tell whether the half-height card covers the tapped word.
    @State private var viewportHeight: CGFloat = 0
    /// Reading aloud sentence by sentence (SPEC S6); made when the reader appears.
    @State private var reading: ReadAloudController?
    /// Paragraphs on screen, to start reading at the top of the screen and to follow the reading.
    @State private var visible = VisibleParagraphs()
    /// Whether the reader scrolls to follow the sentence being read; scrolling by hand stops it
    /// until that sentence is back on screen.
    @State private var following = true
    /// Counts the measures of what is on screen since the text came to rest (`restingPlace`); 0 while it moves.
    @State private var rests = 0
    /// Counts the presses of Play and Previous sentence, which bring the sentence back on screen.
    @State private var returns = 0
    /// When the bottom bar appears, VoiceOver moves to Pause: the button it was on is gone.
    @AccessibilityFocusState private var pauseFocused: Bool

    private var book: Book? { model.state.books.first { $0.id == bookID } }

    var body: some View {
        Group {
            if let paragraphs {
                if paragraphs.isEmpty {
                    NoTextView(reason: model.library.noTextReason(bookID), book: book)
                } else {
                    reader(paragraphs)
                }
            } else {
                ProgressView()
            }
        }
        .undoMessage($undo)
        .navigationTitle(book?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        // Once reading aloud starts, its controls sit at the bottom, in reach of the thumb (issue #33).
        .toolbar {
            if let reading, reading.current != nil { readAloudBar(reading) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let reading, reading.loop != nil {
                // Says how long the repeated stretch is.
                Text("Repeating \(reading.loopCount) sentences")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .modifier(BarBackground())
            }
        }
        .onChange(of: reading?.current == nil) { _, stopped in
            if !stopped { pauseFocused = true }
        }
        // VoiceOver hears the stretch grow.
        .onChange(of: reading?.loopCount) { _, count in
            guard let count, count > 0 else { return }
            AccessibilityNotification.Announcement(String(localized: "Repeating \(count) sentences")).post()
        }
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $selection) { selection in
            WordCardView(
                selection: selection, source: book?.title ?? "", fullHeight: cardDetent == .large,
                onReadFromHere: { readFrom(paragraph: selection.paragraph, offset: selection.range.start) },
                onFittedHeight: { height in
                    if abs(height - fittedHeight) > 1 { fittedHeight = height }
                },
                onEssentialsHeight: { openAtItsHeight(selection, essentials: $0) },
                onAction: { message in undo = message }
            )
            // With accessibility text sizes a half-height card shows almost nothing: full height. A word whose
            // sentence doesn't tell opens at the card's own height, its readings in view (SPEC S3).
            .presentationDetents(cardDetents(selection), selection: $cardDetent)
            // Each card starts from the default: the height measured for the last one may not fit this one.
            .onAppear {
                fittedHeight = Self.defaultFittedHeight
                openingHeight = nil
                cardDetent = openingDetent(selection, fitted: Self.defaultFittedHeight)
            }
            // The card measured itself again (a translation arrived): the sheet follows, unless it was dragged.
            .onChange(of: fittedHeight) { old, new in
                if cardDetent == .height(old) { cardDetent = .height(new) }
            }
            // The text grew to an accessibility size with the card open: full height is its only one.
            .onChange(of: dynamicTypeSize.isAccessibilitySize) { _, isLarge in
                if isLarge { cardDetent = .large }
            }
            .presentationDragIndicator(.visible)
        }
        .environment(\.openURL, OpenURLAction { url in
            handle(url)
            return .handled
        })
        .task {
            let loaded = model.library.openBook(bookID)
            words = loaded.map(TextTools.wordRanges)
            learningCache.clear()
            paragraphs = loaded
            storySenses = book.flatMap { model.storySenses(for: $0, paragraphs: loaded) }
        }
        .onAppear {
            startTimer()
            if reading == nil {
                let controller = ReadAloudController(speaker: model.speaker) { [model] in model.state.settings.speechRate }
                // Reading moves the saved position (SPEC S6).
                controller.onSentence = { [model, bookID] sentence in model.library.updateProgress(bookID, paragraph: sentence.paragraph) }
                reading = controller
            }
        }
        .onDisappear {
            stopTimer()
            reading?.pause()
            model.speaker.stop()
            model.library.flush()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                startTimer()
            } else {
                stopTimer()
                // No reading aloud without the text on screen.
                reading?.pause()
                // iOS can close the app from here without a word: the place reached is kept now, not only on leaving the book.
                model.library.flush()
            }
        }
        .onChange(of: position) { _, newValue in
            if restored, let newValue { model.library.updateProgress(bookID, paragraph: newValue) }
            // A jump with no animation (Reduce Motion) has no scroll phase.
            measureAtRest()
        }
    }

    private func reader(_ paragraphs: [String]) -> some View {
        let fontSize = model.state.settings.fontSize
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: fontSize * 0.9) {
                    ForEach(paragraphs.indices, id: \.self) { index in
                        let paragraph = marked(index, paragraphs[index])
                        Text(paragraph.text)
                            .font(readingFont(size: fontSize))
                            .lineSpacing(fontSize * 0.35)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tint(.primary)
                            // Each word being learned, announced as "<word>, learning".
                            .accessibilityRotor(Text("Learning words")) {
                                ForEach(paragraph.learning) { word in
                                    AccessibilityRotorEntry(Text("\(word.word), learning"), textRange: word.range)
                                }
                            }
                            .background { voicePlace(index, paragraphs[index], proxy) }
                            .background { restingPlace(index, paragraphs[index], proxy) }
                            .background {
                                // Measured once, when a word of this paragraph is tapped.
                                if let selected = selection, selected.paragraph == index {
                                    GeometryReader { geometry in
                                        Color.clear.onAppear {
                                            reveal(selected, in: geometry.frame(in: .named(Self.readerSpace)), text: paragraphs[index], proxy: proxy)
                                        }
                                    }
                                }
                            }
                            // A repeated stretch also gets a bar at the side, not only a fill.
                            .overlay(alignment: .leading) {
                                if let loop = reading?.loop, (loop.first.paragraph...loop.last.paragraph).contains(index) {
                                    Capsule().fill(Brand.secondaryText).frame(width: 3).offset(x: -10).accessibilityHidden(true)
                                }
                            }
                            .id(index)
                            // Near the screen, as the lazy stack prepares it (not `onScrollVisibilityChange`, which with
                            // `scrollPosition(id:)` kept the app busy after a flick).
                            .onAppear { visible.indices.insert(index) }
                            .onDisappear { visible.indices.remove(index) }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollPosition(id: $position, anchor: .top)
            // Scrolling by hand while reading aloud: stop following until the sentence is back.
            .onScrollPhaseChange { _, phase in scrolled(phase, proxy) }
            // The next sentence is in a paragraph off screen: bring it into view.
            .onChange(of: reading?.current?.paragraph) { _, paragraph in
                guard let paragraph, following, !visible.indices.contains(paragraph) else { return }
                jump(to: paragraph, proxy)
            }
            // Play, with the paused sentence's paragraph far from the screen; a near one does it itself (`voicePlace`).
            .onChange(of: returns) {
                guard let paragraph = reading?.current?.paragraph, !visible.indices.contains(paragraph) else { return }
                jump(to: paragraph, proxy)
            }
            .coordinateSpace(.named(Self.readerSpace))
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                viewportHeight = size.height
                measureAtRest()
            }
            // The text moved with no scroll.
            .onChange(of: fontSize) { measureAtRest() }
            .onChange(of: dynamicTypeSize) { measureAtRest() }
            .safeAreaInset(edge: .top, spacing: 0) {
                ProgressView(value: book?.progress ?? 0)
                    .accessibilityLabel(Text("Reading progress"))
                    .accessibilityValue(Text(book?.progress ?? 0, format: .percent.precision(.fractionLength(0))))
            }
            .onAppear {
                proxy.scrollTo(min(book?.progressParagraph ?? 0, paragraphs.count - 1), anchor: .top)
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    restored = true
                    measureAtRest()
                }
            }
        }
    }

    private static let readerSpace = "reader"

    private var linePlace: LinePlace {
        LinePlace(line: UIFontMetrics(forTextStyle: .body).scaledValue(for: model.state.settings.fontSize), height: viewportHeight)
    }

    /// Behind the paragraph being read: each new sentence scrolls if it left the screen, and so does Play.
    @ViewBuilder
    private func voicePlace(_ index: Int, _ text: String, _ proxy: ScrollViewProxy) -> some View {
        if let current = reading?.current, current.paragraph == index {
            GeometryReader { geometry in
                Color.clear
                    .onChange(of: current, initial: true) {
                        follow(current, in: geometry.frame(in: .named(Self.readerSpace)), text: text, proxy: proxy)
                    }
                    .onChange(of: returns) {
                        follow(current, in: geometry.frame(in: .named(Self.readerSpace)), text: text, proxy: proxy)
                    }
            }
        }
    }

    /// Measured once each time the text comes to rest, never while it moves: a measure of every paragraph during the scroll
    /// (`onGeometryChange`), with `scrollPosition(id:)`, kept the app busy for good after a swipe.
    @ViewBuilder
    private func restingPlace(_ index: Int, _ text: String, _ proxy: ScrollViewProxy) -> some View {
        if rests > 0 {
            GeometryReader { geometry in
                Color.clear
                    .onChange(of: rests, initial: true) {
                        rested(index, in: geometry.frame(in: .named(Self.readerSpace)), text: text, proxy: proxy)
                    }
                    // The voice moves the text with no animation under Reduce Motion, and then no scroll comes to rest.
                    .onChange(of: reading?.current) {
                        rested(index, in: geometry.frame(in: .named(Self.readerSpace)), text: text, proxy: proxy)
                    }
            }
        }
    }

    private func scrolled(_ phase: ScrollPhase, _ proxy: ScrollViewProxy) {
        if phase == .interacting {
            following = false
            visible.owesSentence = false
        }
        switch phase {
        case .interacting, .decelerating, .animating:
            visible.isMoving = true
            // No row keeps its measure while the text moves.
            if rests > 0 { rests = 0 }
        case .idle where visible.isMoving:
            visible.isMoving = false
            // Play during a flick, and the flick took the sentence's paragraph away: no row is left to bring it back. Once.
            if visible.owesSentence, selection == nil, let current = reading?.current, visible.settled != current,
               !visible.indices.contains(current.paragraph) {
                jump(to: current.paragraph, proxy)
                visible.settled = current
            } else {
                measureAtRest()
            }
        default: // A finger on the screen that hasn't moved the text.
            break
        }
    }

    private func measureAtRest() {
        if restored, !visible.isMoving { rests += 1 }
    }

    private func rested(_ index: Int, in frame: CGRect, text: String, proxy: ScrollViewProxy) {
        guard !visible.isMoving else { return }
        // How much has been read follows the furthest paragraph seen, the last one included (the resume place is the top one,
        // which is never the last). Its first line in view: the lazy stack also prepares paragraphs below the screen, and a
        // short story said 100% as it opened.
        if linePlace.isSeen(frame) { model.library.markSeen(bookID, paragraph: index) }
        guard let current = reading?.current, current.paragraph == index else { return }
        if linePlace.isInView(frame, at: current.fraction(of: text)) {
            // After a scroll by hand: follow it again.
            following = true
            visible.owesSentence = false
        } else if following, visible.owesSentence, selection == nil {
            // A jump stops at the start of the paragraph, and this sentence is further down. Never when it isn't owed, or
            // under a card: the text moved up to show a tapped word (`reveal`) came down again behind its card.
            visible.owesSentence = false
            visible.settled = current
            follow(current, in: frame, text: text, proxy: proxy)
        }
    }

    /// Scrolls to a paragraph that may not be prepared. By `position`, never by the proxy: the proxy leaves `position` on the
    /// old paragraph, and the next redraw took the text back there. That old paragraph can be the one to go to (the text
    /// followed the voice from it, by the proxy): setting it again moves nothing, and there the proxy is right.
    private func jump(to paragraph: Int, _ proxy: ScrollViewProxy) {
        Diag.log("JUMP \(paragraph) position=\(String(describing: position)) reduce=\(reduceMotion)")
        visible.owesSentence = true
        visible.settled = nil
        withAnimation(reduceMotion ? nil : .default) {
            if position == paragraph { proxy.scrollTo(paragraph, anchor: .top) } else { position = paragraph }
        }
        // With no animation there is no scroll phase, and here no change of `position` either.
        if reduceMotion { measureAtRest() }
    }

    /// Keeps the sentence being read on screen: when it starts below 85 % of the visible
    /// height or above the top, scroll it to the upper third (estimated from its offset, as in
    /// `reveal`). Not while the reader is scrolled away by hand.
    private func follow(_ sentence: SentencePosition, in frame: CGRect, text: String, proxy: ScrollViewProxy) {
        guard viewportHeight > 0, !text.isEmpty else { return }
        let fraction = sentence.fraction(of: text)
        // While the text moves its place is not the final one: `rested` looks again.
        guard !visible.isMoving else {
            if following, visible.settled != sentence { visible.owesSentence = true }
            return
        }
        // Scrolled by hand before, and the voice is back on the screen.
        if linePlace.isInView(frame, at: fraction) {
            following = true
            visible.owesSentence = false
        }
        guard following else { return }
        let sentenceY = frame.minY + frame.height * fraction
        guard sentenceY > viewportHeight * 0.85 || sentenceY < 0 else { return }
        let target = viewportHeight / 3 - frame.height * fraction
        let difference = viewportHeight - frame.height
        let anchor = abs(difference) < 1 ? UnitPoint.top : UnitPoint(x: 0, y: target / difference)
        withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(sentence.paragraph, anchor: anchor) }
    }

    /// Previous sentence · Pause/Play · Repeat sentence, while reading aloud or paused (SPEC S6).
    /// While repeating, Previous sentence adds one sentence to the stretch.
    @ToolbarContentBuilder
    private func readAloudBar(_ reading: ReadAloudController) -> some ToolbarContent {
        let repeating = reading.loop != nil
        ToolbarItemGroup(placement: .bottomBar) {
            Spacer()
            Button {
                following = true
                reading.previous()
                bringSentenceBack()
            } label: {
                Label(repeating ? LocalizedStringKey("Add previous sentence") : "Previous sentence", systemImage: "backward.end")
            }
            Button {
                if reading.isReading {
                    reading.pause()
                } else {
                    following = true
                    reading.play()
                    bringSentenceBack()
                }
            } label: {
                if reading.isReading {
                    Label("Pause", systemImage: "pause.fill")
                } else {
                    Label("Play", systemImage: "play.fill")
                }
            }
            .accessibilityFocused($pauseFocused)
            // A system toggle: VoiceOver says whether it is on.
            Toggle(isOn: Binding(get: { reading.loop != nil }, set: { _ in reading.toggleRepeat() })) {
                Label("Repeat sentence", systemImage: "repeat.1")
            }
            .toggleStyle(.button)
            Spacer()
        }
    }

    /// Starts reading aloud at the sentence holding `offset` of paragraph `paragraph`.
    private func readFrom(paragraph: Int, offset: Int) {
        guard let paragraphs, let start = ReadAloud.start(paragraphs, paragraph, offset: offset) else { return }
        following = true
        reading?.read(paragraphs, from: start)
        // The same sentence as before, paused, is no new one: nothing else would bring it back.
        bringSentenceBack()
    }

    /// The learner asked for the voice: its sentence comes back on screen, now or when the text comes to rest.
    private func bringSentenceBack() {
        visible.owesSentence = true
        visible.settled = nil
        returns += 1
    }

    /// The card covers up to 70 % of the reader (`CardHeight`): when the tapped word is
    /// there, scroll so it sits near the top. Its height in the paragraph is estimated from
    /// its offset. A full-height card (accessibility text sizes) covers it anyway.
    private func reveal(_ selected: WordSelection, in frame: CGRect, text: String, proxy: ScrollViewProxy) {
        let length = (text as NSString).length
        guard !dynamicTypeSize.isAccessibilitySize, viewportHeight > 0, length > 0 else { return }
        let fraction = CGFloat(selected.range.start) / CGFloat(length)
        let wordY = frame.minY + frame.height * fraction
        // The card of a word whose sentence doesn't tell shows both readings whole: it is taller (SPEC S17).
        let tall = isUnsureCard(selected)
        let lowest = CardHeight.lowestWord(reader: viewportHeight, textSize: model.state.settings.fontSize, tall: tall)
        guard wordY > lowest || wordY < 0 else { return }
        // `scrollTo` lines up the same unit point of the paragraph and of the viewport;
        // this one puts the word near the top (`CardHeight.wordPlace`).
        let target = CardHeight.wordPlace(reader: viewportHeight, tall: tall) - frame.height * fraction
        let difference = viewportHeight - frame.height
        let anchor = abs(difference) < 1 ? UnitPoint.top : UnitPoint(x: 0, y: target / difference)
        withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(selected.paragraph, anchor: anchor) }
    }

    /// The sentences of paragraph `index` to highlight: the repeated stretch when repeating,
    /// else the sentence being read.
    private func highlighted(_ index: Int, _ text: String) -> [WordRange] {
        guard let loop = reading?.loop else {
            return reading?.current.flatMap { $0.paragraph == index ? [$0.range] : nil } ?? []
        }
        guard (loop.first.paragraph...loop.last.paragraph).contains(index) else { return [] }
        return ReadAloud.sentences(text).filter { range in
            (index > loop.first.paragraph || range.start >= loop.first.range.start)
                && (index < loop.last.paragraph || range.end <= loop.last.range.end)
        }
    }

    /// Every word is a link (`lingleaf://word?p=…&o=…&e=…`); words being learned are underlined
    /// (dark amber in light mode, the yellow marker in dark mode) on a light yellow tint.
    private func marked(_ index: Int, _ text: String) -> MarkedParagraph {
        var attributed = AttributedString(text)
        var learning: [LearningWord] = []
        var learningRanges = learningCache.ranges(index, text, model.state.learningIndex) {
            model.learningRanges(text, words[index])
        }
        // A word saved from a story's own sense marks, in that story, only the places with the same sense (S19).
        if let storySenses {
            learningRanges = storySenses.underlines(
                paragraph: index, generic: learningRanges, words: words[index], saved: model.state.words)
        }
        for range in words[index] {
            guard let stringRange = Range(range.nsRange, in: text),
                  let attributedRange = Range(stringRange, in: attributed) else { continue }
            var components = URLComponents()
            components.scheme = "lingleaf"
            components.host = "word"
            components.queryItems = [
                URLQueryItem(name: "p", value: String(index)),
                URLQueryItem(name: "o", value: String(range.start)),
                URLQueryItem(name: "e", value: String(range.end)),
            ]
            attributed[attributedRange].link = components.url
            let word = String(text[stringRange])
            if let selected = selection, selected.paragraph == index, selected.range == range {
                // The word the card is about: solid marker with black text (≈13:1 in both modes),
                // distinct from the learning underline. Not a link meanwhile, or the link tint
                // would replace the black (the card is open over the reader anyway).
                attributed[attributedRange].link = nil
                attributed[attributedRange].backgroundColor = Brand.marker
                attributed[attributedRange].foregroundColor = .black
                attributed[attributedRange].accessibilityTextCustom = [String(localized: "Selected")]
            } else if learningRanges.contains(range) {
                attributed[attributedRange].underlineStyle = Text.LineStyle(pattern: .solid, color: Brand.markerLine)
                attributed[attributedRange].backgroundColor = Brand.marker.opacity(0.18)
                // Assistive technologies describe custom text attributes alongside the text.
                attributed[attributedRange].accessibilityTextCustom = [String(localized: "Learning")]
                learning.append(LearningWord(id: range.start, word: word, range: stringRange))
            }
        }
        // The sentences being read or repeated, on a neutral fill (yellow marks words being learned).
        for range in highlighted(index, text) {
            guard let stringRange = Range(range.nsRange, in: text), let sentence = Range(stringRange, in: attributed) else { continue }
            for run in attributed[sentence].runs where run.backgroundColor == nil {
                attributed[run.range].backgroundColor = Brand.reading
            }
        }
        return MarkedParagraph(text: attributed, learning: learning)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if reading?.current == nil {
                Button {
                    // From the top of the screen; once started, the bar at the bottom has the controls.
                    if let paragraphs, !paragraphs.isEmpty {
                        readFrom(paragraph: min(position ?? book?.progressParagraph ?? 0, paragraphs.count - 1), offset: 0)
                    }
                } label: {
                    Label { Text("Read aloud") } icon: { inkIcon("speaker.wave.2") }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
            }
            Menu {
                Button("Larger text", systemImage: "plus.magnifyingglass") {
                    model.library.updateSettings { $0.fontSize = min($0.fontSize + 2, 34) }
                }
                Button("Smaller text", systemImage: "minus.magnifyingglass") {
                    model.library.updateSettings { $0.fontSize = max($0.fontSize - 2, 14) }
                }
            } label: {
                Label { Text("Text size") } icon: { inkIcon("textformat.size") }
            }
            .labelStyle(.iconOnly)
            .menuStyle(.button)
            .buttonStyle(.plain)
        }
    }

    /// The default toolbar grey measured 2.75:1 and toolbar tint was lost after the word
    /// sheet closed, so these items use the plain style and colour the glyph themselves.
    private func inkIcon(_ name: String) -> some View {
        Image(systemName: name)
            .foregroundStyle(Brand.ink)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }

    private func handle(_ url: URL) {
        guard url.scheme == "lingleaf",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let index = items.first(where: { $0.name == "p" })?.value.flatMap(Int.init),
              let start = items.first(where: { $0.name == "o" })?.value.flatMap(Int.init),
              let end = items.first(where: { $0.name == "e" })?.value.flatMap(Int.init),
              let paragraphs, paragraphs.indices.contains(index),
              0 <= start, start < end, end <= (paragraphs[index] as NSString).length
        else { return }
        // Tapping a word pauses reading aloud: its card has its own Listen.
        reading?.pause()
        let paragraph = paragraphs[index]
        let sentenceRange = TextTools.sentenceRangeAt(paragraph, start)
        let sentence = TextTools.substring(paragraph, sentenceRange)
        let inSentence = WordRange(start - sentenceRange.start, end - sentenceRange.start)
        let valid = sentenceRange.start <= start && end <= sentenceRange.end
        // The story's own sense, if it has one for this word, comes before every general rule.
        let story = storySenses?.hit(paragraph: index, range: WordRange(start, end))
        let group = story?.group?.range
        // From here the tapped word rules where the text is (`reveal`).
        visible.owesSentence = false
        selection = WordSelection(
            word: TextTools.substring(paragraph, WordRange(start, end)),
            sentence: sentence,
            rangeInSentence: valid ? inSentence : nil,
            function: valid && story == nil ? FunctionWords.analyze(sentence, inSentence) : nil,
            paragraph: index,
            range: WordRange(start, end),
            story: story,
            groupInSentence: group.flatMap { span -> WordRange? in
                sentenceRange.start <= span.start && span.end <= sentenceRange.end
                    ? WordRange(span.start - sentenceRange.start, span.end - sentenceRange.start) : nil
            },
            storyID: story == nil ? nil : storySenses?.story
        )
    }

    /// The sentence doesn't tell which of two readings the word is (SPEC S3).
    private func isUnsureCard(_ selection: WordSelection) -> Bool {
        guard selection.function == nil, selection.story == nil, let range = selection.rangeInSentence else { return false }
        return IrregularVerbs.shared.choices(in: selection.sentence, at: range).count == 2
    }

    private func cardDetents(_ selection: WordSelection) -> Set<PresentationDetent> {
        if dynamicTypeSize.isAccessibilitySize { return [.large] }
        if isUnsureCard(selection) { return [.height(fittedHeight), .large] }
        return openingHeight.map { [.height($0), .large] } ?? [.medium, .large]
    }

    /// An ordinary card stands at the height that shows "Read from here" whole (SPEC S3), and follows it when its content
    /// changes (the IPA came late, another language). One that the learner dragged to full height stays there.
    private func openAtItsHeight(_ selection: WordSelection, essentials: CGFloat) {
        guard !isUnsureCard(selection), let height = CardHeight.opening(essentials: essentials, reader: viewportHeight),
              abs(height - (openingHeight ?? 0)) > 1 else { return }
        let wasDragged = cardDetent == .large
        openingHeight = height
        if !wasDragged { cardDetent = .height(height) }
    }

    static let defaultFittedHeight: CGFloat = 480

    private func openingDetent(_ selection: WordSelection, fitted: CGFloat) -> PresentationDetent {
        if dynamicTypeSize.isAccessibilitySize { return .large }
        return isUnsureCard(selection) ? .height(fitted) : .medium
    }

    private func startTimer() {
        if sessionStart == nil { sessionStart = .now }
    }

    private func stopTimer() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        model.library.addReadingTime(Int(Date.now.timeIntervalSince(start)))
    }
}

/// Behind the line above the bottom bar: glass on iOS 26, like the bar; the bar material before.
private struct BarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: Capsule()).padding(.horizontal, 16)
        } else {
            content.background(.bar)
        }
    }
}

/// Whether a line of a paragraph is on screen, from the paragraph's frame in the reader.
private struct LinePlace: Sendable {
    /// The height of a line of text, and the reader's.
    let line: CGFloat
    let height: CGFloat

    /// The paragraph's first line is on screen or above it.
    nonisolated func isSeen(_ frame: CGRect) -> Bool { frame.minY + line <= height }

    /// The line at `fraction` of the paragraph's height is on screen, half of it at least (`fraction` is an estimate).
    nonisolated func isInView(_ frame: CGRect, at fraction: CGFloat) -> Bool {
        let top = frame.minY + frame.height * fraction
        return top + line / 2 >= 0 && top + line <= height
    }
}

extension SentencePosition {
    /// How far down its paragraph the sentence starts, estimated from its offset in the text.
    fileprivate func fraction(of text: String) -> CGFloat {
        CGFloat(range.start) / CGFloat(max((text as NSString).length, 1))
    }
}

/// The paragraphs on screen or about to be, read only when reading aloud has to bring the next sentence into view.
/// A class on purpose: as `@State` every visibility change during a scroll re-ran the whole reader, and with
/// `scrollPosition(id:)` a fast flick left the app busy for minutes (XCUITest never saw it idle; found by
/// switching each scroll feature off in turn on CI).
final class VisibleParagraphs {
    var indices: Set<Int> = []
    /// The sentence being read has yet to be brought on screen, when the text comes to rest: after a jump to its paragraph,
    /// "Play" or "Previous sentence", or a sentence that began while the text moved.
    var owesSentence = false
    /// The sentence `rested` last moved the text for: once each, so a wrong estimate can't scroll for ever, not even if the
    /// lazy stack makes its row again during that scroll.
    var settled: SentencePosition?
    /// The text is moving, by hand or by itself.
    var isMoving = false
}
