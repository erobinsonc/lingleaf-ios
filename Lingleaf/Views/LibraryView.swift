import Accessibility
import SwiftUI
import UniformTypeIdentifiers
import LingleafCore

/// Everything there is to read (SPEC S1, S13): the last opened book, the learner's own books, and the app's own
/// stories by level.
struct LibraryView: View {
    @Environment(AppModel.self) private var model
    @State private var importing = false
    @State private var message: String?
    @State private var bookToDelete: Book?

    /// The learner's own books shown before "See all": more would push the stories far down.
    private static let ownBooksShown = 3

    var body: some View {
        let state = model.state
        let ownBooks = state.ownBooks
        NavigationStack {
            List {
                Section { DailyGoalCard() }
                if let current = state.lastOpened {
                    Section(header: SectionHeader("Continue reading")) {
                        NavigationLink(value: current.id) { BookRow(book: current) }
                    }
                }
                if !ownBooks.isEmpty {
                    Section(header: SectionHeader("Your books")) {
                        ForEach(ownBooks.prefix(Self.ownBooksShown)) { bookLink($0) }
                        if ownBooks.count > Self.ownBooksShown {
                            NavigationLink(value: LibraryPage.ownBooks) { Text("See all · \(ownBooks.count)") }
                                .accessibilityIdentifier("library-see-all")
                        }
                    }
                }
                Section(header: SectionHeader("Our stories")) { stories(state) }
            }
            .navigationTitle("Library")
            .navigationDestination(for: String.self) { ReaderView(bookID: $0) }
            .navigationDestination(for: LibraryPage.self) { page in
                switch page {
                case .ownBooks: OwnBooksView(bookToDelete: $bookToDelete)
                case .removedStories: RemovedStoriesView()
                }
            }
            .toolbar {
                Button { importing = true } label: {
                    Label("Import a .txt file", systemImage: "plus")
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText]) { importFile($0) }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
        // On the stack, so it also shows over "See all".
        .modifier(DeleteBookDialog(book: $bookToDelete))
    }

    /// The level menu, the stories of that level in the order of the shelf, and what to do when they run out.
    @ViewBuilder
    private func stories(_ state: LibraryState) -> some View {
        let level = state.settings.storyLevel
        let stories = state.stories(level: level)
        Picker("Level", selection: Binding(get: { level }, set: { choose($0) })) {
            Text("All levels").tag(String?.none)
            ForEach(BundledStory.levels, id: \.self) { Text(verbatim: GrammarLabels.level($0)).tag(String?.some($0)) }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("library-level")
        ForEach(stories) { bookLink($0) }
        if stories.isEmpty {
            Text(level == nil ? "You removed all the stories." : "You removed the stories at this level.")
                .foregroundStyle(Brand.secondaryText)
        }
        Button { importing = true } label: {
            Label("Import your own book (.txt)", systemImage: "square.and.arrow.down")
        }
        .accessibilityIdentifier("library-import")
        if !state.removedStories.isEmpty {
            NavigationLink(value: LibraryPage.removedStories) { Text("Removed stories · \(state.removedStories.count)") }
                .accessibilityIdentifier("library-removed-stories")
        }
        // A row, not a footer (footers fail the Dynamic Type audit).
        Text(Credits.storiesNotice)
            .font(.footnote)
            .foregroundStyle(Brand.secondaryText)
    }

    private func bookLink(_ book: Book) -> some View {
        NavigationLink(value: book.id) { BookRow(book: book) }.deletable(book, isStory: model.state.isOwnStory(book), $bookToDelete)
    }

    /// The list below the menu changes without moving focus: say how many stories it has now.
    private func choose(_ level: String?) {
        model.library.updateSettings { $0.storyLevel = level }
        let count = model.state.stories(level: level).count
        AccessibilityNotification.Announcement(String(localized: "\(count) stories")).post()
    }

    private func importFile(_ result: Result<URL, Error>) {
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
            message = String(localized: "“\(book.title)” added to your library.")
        } catch {
            message = String(localized: "Couldn't import that file. Try a plain-text (.txt) English book.")
        }
    }
}
