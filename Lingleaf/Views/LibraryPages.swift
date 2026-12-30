import Accessibility
import SwiftUI
import LingleafCore

/// The pages the Library opens besides a book.
enum LibraryPage: Hashable { case ownBooks, removedStories }

/// "See all": every book of the learner's, the last opened or added first.
struct OwnBooksView: View {
    @Environment(AppModel.self) private var model
    @Binding var bookToDelete: Book?

    var body: some View {
        List(model.state.ownBooks) { book in
            NavigationLink(value: book.id) { BookRow(book: book) }.deletable(book, $bookToDelete)
        }
        .navigationTitle("Your books")
    }
}

/// The app's own stories the learner removed, each with a button that puts it back at their place in it (SPEC S9).
struct RemovedStoriesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let removed = model.state.removedStories
        List {
            ForEach(removed, id: \.resource) { row($0) }
            if removed.isEmpty {
                Text("All our stories are in your library.").foregroundStyle(Brand.secondaryText)
            }
        }
        .navigationTitle("Removed stories")
    }

    private func row(_ story: ShelfStory) -> some View {
        // Beside the title the button would leave it a few letters a line at the largest text sizes.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            if !typeSize.isAccessibilitySize { BookCover(title: story.title) }
            VStack(alignment: .leading, spacing: 4) {
                Text(story.title).font(.headline)
                HStack(spacing: 6) {
                    LevelBadge(level: story.level)
                    LevelName(level: story.level)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Put back") {
                guard model.restoreStory(story) != nil else { return }
                AccessibilityNotification.Announcement(String(localized: "“\(story.title)” is in your library.")).post()
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(Text("Put back \(story.title)"))
        }
        .padding(.vertical, 4)
    }
}

extension View {
    /// Swipe to delete a book of the learner's, or to remove a story of the app: `DeleteBookDialog` asks first.
    func deletable(_ book: Book, _ bookToDelete: Binding<Book?>) -> some View {
        swipeActions {
            Button(BundledStory.shelfStory(for: book) == nil ? "Delete" : "Remove", role: .destructive) { bookToDelete.wrappedValue = book }
        }
    }
}

/// Asks before a book leaves the library, and says what can't be undone.
struct DeleteBookDialog: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var book: Book?

    func body(content: Content) -> some View {
        content.confirmationDialog(
            isStory ? "Remove story?" : "Delete book?",
            isPresented: Binding(get: { book != nil }, set: { if !$0 { book = nil } }),
            titleVisibility: .visible,
            presenting: book
        ) { book in
            Button(isStory ? "Remove" : "Delete", role: .destructive) { model.library.deleteBook(book.id) }
        } message: { book in
            if isStory {
                // swiftlint:disable:next line_length
                Text("“\(book.title)” will leave your library. You can put it back from “Removed stories”. Your place and your saved words stay.")
            } else if book.gutenbergID != nil {
                Text("“\(book.title)” will be deleted. You can't download it again in Lingleaf. Your saved words stay.")
            } else {
                Text("“\(book.title)” will be removed from your library. Your saved words stay.")
            }
        }
    }

    private var isStory: Bool { book.map { BundledStory.shelfStory(for: $0) != nil } ?? false }
}
