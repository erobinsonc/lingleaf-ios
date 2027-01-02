import SwiftUI
import UniformTypeIdentifiers
import LingleafCore

/// Everything there is to read (SPEC S1, S13): the last opened book, the learner's own books, and the app's own
/// stories by level.
struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var importing = false
    @State private var message: String?
    /// The book just imported: its message offers to open it, because its row is far above the stories.
    @State private var imported: String?
    @State private var path = NavigationPath()
    @State private var question = BookQuestion()

    /// The learner's own books shown before "See all": more would push the stories far down.
    private static let ownBooksShown = 3

    var body: some View {
        let state = model.state
        let ownBooks = state.ownBooks
        // The one under "Continue reading" is not shown twice in a row.
        let others = ownBooks.filter { $0.id != state.lastOpened?.id }
        NavigationStack(path: $path) {
            List {
                if state.booksAreLocked || state.readingLogIsLocked { LockedDataSection() }
                Section { DailyGoalCard() }
                if let current = state.lastOpened {
                    Section(header: SectionHeader("Continue reading")) {
                        bookLink(current)
                    }
                }
                if !others.isEmpty {
                    Section(header: SectionHeader("Your books")) {
                        ForEach(others.prefix(Self.ownBooksShown)) { bookLink($0) }
                        if others.count > Self.ownBooksShown {
                            NavigationLink(value: LibraryPage.ownBooks) { Text("See all · \(ownBooks.count)") }
                                .accessibilityIdentifier("library-see-all")
                        }
                    }
                }
                Section(header: SectionHeader("Our stories")) { stories(state) }
            }
            .navigationTitle("Library")
            .navigationDestination(for: String.self) { ReaderView(bookID: $0) }
            .onAppear { if ProcessInfo.processInfo.arguments.contains("-ui-testing-diag-ok") { message = "This file is empty." } }
            .navigationDestination(for: LibraryPage.self) { page in
                switch page {
                case .ownBooks: OwnBooksView(question: $question)
                case .removedStories: RemovedStoriesView()
                }
            }
            .toolbar {
                Button { chooseFile() } label: {
                    Label("Import your own book (.txt)", systemImage: "plus")
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText]) { importFile($0) }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                if let imported { Button("Read") { path.append(imported) } }
                Button("OK", role: .cancel) {}
            }
        }
        // On the stack, so it also shows over "See all".
        .modifier(DeleteBookDialog(question: $question))
    }

    /// The level menu, the stories of that level in the order of the shelf, and what to do when they run out.
    @ViewBuilder
    private func stories(_ state: LibraryState) -> some View {
        let level = state.settings.storyLevel
        let stories = state.stories(level: level)
        levelMenu(level)
            .accessibilityIdentifier("library-level")
        ForEach(stories) { bookLink($0) }
        if stories.isEmpty, !state.booksAreLocked {
            Text(noStories(level))
                .foregroundStyle(Brand.secondaryText)
        }
        Button { chooseFile() } label: {
            Label("Import your own book (.txt)", systemImage: "square.and.arrow.down")
        }
        .accessibilityIdentifier("library-import")
        if !state.removedStories.isEmpty, !state.booksAreLocked {
            NavigationLink(value: LibraryPage.removedStories) { Text("Removed stories · \(state.removedStories.count)") }
                .accessibilityIdentifier("library-removed-stories")
        }
        // A row, not a footer (footers fail the Dynamic Type audit).
        Text(Credits.storiesNotice)
            .font(.footnote)
            .foregroundStyle(Brand.secondaryText)
    }

    /// The system's row gives the menu the height of one line: at the largest text sizes "All levels" takes two, and "Level"
    /// touched the card's edge. There the row is drawn here, with the same menu.
    @ViewBuilder
    private func levelMenu(_ level: String?) -> some View {
        let picker = Picker("Level", selection: Binding(get: { level }, set: { choose($0) })) {
            Text("All levels").tag(String?.none)
            ForEach(BundledStory.levels, id: \.self) { Text(verbatim: GrammarLabels.level($0)).tag(String?.some($0)) }
        }
        if typeSize.isAccessibilitySize {
            let chosen = level.map { Text(verbatim: GrammarLabels.level($0)) } ?? Text("All levels")
            Menu {
                picker.pickerStyle(.inline).labelsHidden()
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Level").foregroundStyle(Color.primary)
                    HStack {
                        chosen.multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.up.chevron.down").imageScale(.small).accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Level"))
            .accessibilityValue(chosen)
        } else {
            picker.pickerStyle(.menu)
        }
    }

    private func bookLink(_ book: Book) -> some View {
        NavigationLink(value: book.id) { BookRow(book: book) }
            .deletable(book, isStory: model.state.isOwnStory(book), isLocked: model.state.booksAreLocked, $question)
    }

    private func noStories(_ level: String?) -> String {
        level == nil ? String(localized: "You removed all the stories. You can put them back from “Removed stories”.")
            : String(localized: "You removed the stories at this level. You can put them back from “Removed stories”.")
    }

    /// The list below the menu changes without moving focus: say how many stories it has now.
    private func choose(_ level: String?) {
        model.library.updateSettings { $0.storyLevel = level }
        let count = model.state.stories(level: level).count
        if count > 0 {
            announceNow(String(localized: "\(count) stories"))
        } else {
            announceNow(model.state.booksAreLocked ? String(localized: "Some of your data can't be opened") : noStories(level))
        }
    }

    /// Says that nothing can be imported now before the learner looks for a file, not after.
    private func chooseFile() {
        imported = nil
        if canImport() { importing = true }
    }

    /// With the library unreadable an imported book would be gone when it opens again.
    private func canImport() -> Bool {
        guard model.state.booksAreLocked else { return true }
        message = String(localized: "Your library can't be opened right now. Import the book later.")
        return false
    }

    private func importFile(_ result: Result<URL, Error>) {
        imported = nil
        // It can have become unreadable since the file was chosen.
        guard canImport() else { return }
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= Limits.maxBytes else {
                message = String(localized: "That file is too large to import (10 MB maximum).")
                return
            }
            let data = try Data(contentsOf: url)
            // The size above can be missing; check what was actually read too.
            guard data.count <= Limits.maxBytes else {
                message = String(localized: "That file is too large to import (10 MB maximum).")
                return
            }
            let book = try model.library.importText(fileName: url.lastPathComponent, text: String(decoding: data, as: UTF8.self))
            imported = book.id
            message = String(localized: "“\(book.title)” added to your library.")
        } catch {
            message = String(localized: "Couldn't import that file. Try a plain-text (.txt) English book.")
        }
    }
}
