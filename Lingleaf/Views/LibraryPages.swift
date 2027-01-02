import Accessibility
import SwiftUI
import LingleafCore

/// The pages the Library opens besides a book.
enum LibraryPage: Hashable { case ownBooks, removedStories }

/// "See all": every book of the learner's, the last opened or added first.
struct OwnBooksView: View {
    @Environment(AppModel.self) private var model
    @Binding var question: BookQuestion

    var body: some View {
        let books = model.state.ownBooks
        List {
            ForEach(books) { book in
                NavigationLink(value: book.id) { BookRow(book: book) }
                    .deletable(book, isStory: model.state.isOwnStory(book), isLocked: model.state.booksAreLocked, $question)
            }
            if books.isEmpty, !model.state.booksAreLocked {
                Text("You have no books of your own. You can import one (.txt) from the Library.").foregroundStyle(Brand.secondaryText)
            }
        }
        .navigationTitle("Your books")
    }
}

/// The app's own stories the learner removed, each with a button that puts it back at their place in it (SPEC S9).
struct RemovedStoriesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The row a screen reader goes to when the one it was on is put back (`nothingLeft`: the page's last line).
    @AccessibilityFocusState private var focused: String?

    /// The story whose text could not be read; kept while its alert closes.
    @State private var failed = ""
    @State private var hasFailed = false

    private static let nothingLeft = "nothing-left"

    var body: some View {
        let removed = model.state.removedStories
        List {
            ForEach(removed, id: \.resource) { row($0) }
            if removed.isEmpty {
                Text("All our stories are in your library.").foregroundStyle(Brand.secondaryText)
                    .accessibilityFocused($focused, equals: Self.nothingLeft)
            }
        }
        .navigationTitle("Removed stories")
        // A large title is one line, cut at the largest text sizes ("Removed st…").
        .navigationBarTitleDisplayMode(typeSize.isAccessibilitySize ? .inline : .automatic)
        .alert("“\(failed)” can't be put back right now. Try again later.", isPresented: $hasFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func row(_ story: ShelfStory) -> some View {
        // Beside the title the button would leave it a few letters a line at the largest text sizes.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            if !typeSize.isAccessibilitySize { BookCover(title: story.title) }
            VStack(alignment: .leading, spacing: 4) {
                Text(story.title).font(.headline)
                StoryLevel(level: story.level)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityFocused($focused, equals: story.resource)
            Button("Put back") { putBack(story) }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityLabel(Text("Put back \(story.title)"))
        }
        .padding(.vertical, 4)
    }

    private func putBack(_ story: ShelfStory) {
        let before = model.state.removedStories
        guard model.restoreStory(story) != nil else {
            failed = story.title
            hasFailed = true
            return
        }
        let left = model.state.removedStories
        let index = before.firstIndex { $0.resource == story.resource } ?? 0
        announceNow(String(localized: "“\(story.title)” is back in your library."))
        // Once the list has its new rows.
        DispatchQueue.main.async { focused = left.isEmpty ? Self.nothingLeft : left[min(index, left.count - 1)].resource }
    }
}

/// The question before a book leaves the library. What is asked is settled when the learner swipes: the book is gone while
/// the question closes, and its words must not change then.
struct BookQuestion {
    var book: Book?
    var isStory = false
    var isAsked = false
}

/// Says `text` over the focus change that follows a tap.
@MainActor
func announceNow(_ text: String) {
    var announcement = AttributedString(text)
    announcement.accessibilitySpeechAnnouncementPriority = .high
    AccessibilityNotification.Announcement(announcement).post()
}

extension View {
    /// Swipe to delete a book of the learner's, or to remove a story of the app: `DeleteBookDialog` asks first.
    func deletable(_ book: Book, isStory: Bool, isLocked: Bool, _ question: Binding<BookQuestion>) -> some View {
        swipeActions {
            // Its place could not be kept (`Library.deleteBook`).
            if !(isStory && isLocked) {
                // Not `.destructive`: the list would play the row leaving, and the row stays until the learner says yes.
                Button { question.wrappedValue = BookQuestion(book: book, isStory: isStory, isAsked: true) } label: {
                    isStory ? Text("Remove") : Text("Delete")
                }
                .tint(.red)
            }
        }
    }
}

/// Asks before a book leaves the library, and says what can't be undone. An alert, not a confirmation dialog: iOS 26
/// shows that one as a popover pointing at the view it hangs from (here the whole stack), without "Cancel".
struct DeleteBookDialog: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var question: BookQuestion

    func body(content: Content) -> some View {
        content.alert(
            question.isStory ? Text("Remove story?") : Text("Delete book?"),
            isPresented: $question.isAsked,
            presenting: question.book
        ) { book in
            Button(role: .destructive) { remove(book) } label: {
                question.isStory ? Text("Remove") : Text("Delete")
            }
            Button("Cancel", role: .cancel) {}
        } message: { book in
            if question.isStory {
                // swiftlint:disable:next line_length
                Text("“\(book.title)” will leave your library. You can put it back from “Removed stories”. Your place and your saved words stay.")
            } else if book.gutenbergID != nil {
                // swiftlint:disable:next line_length
                Text("“\(book.title)” and your place in it will be deleted. You can't download it again in Lingleaf. Your saved words stay.")
            } else {
                Text("“\(book.title)” and your place in it will be deleted. This can't be undone. Your saved words stay.")
            }
        }
    }

    private func remove(_ book: Book) {
        model.library.deleteBook(book.id)
        announceNow(question.isStory
            ? String(localized: "“\(book.title)” removed. You can put it back from “Removed stories”.")
            : String(localized: "“\(book.title)” deleted."))
    }
}
