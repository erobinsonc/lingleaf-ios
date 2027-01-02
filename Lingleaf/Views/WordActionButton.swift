import SwiftUI

/// The word card's buttons, and Save word on a verb page: the same action looks the same everywhere.
/// Primary: the yellow marker that underlines saved words, black text (on iOS 26 the prominent glass button tinted with
/// it). Secondary: the system glass button on iOS 26, a neutral tonal one before. Both share the system's button metrics
/// on iOS 26. A checked button shows ✓, has the selected trait and a hint saying that tapping it removes the word.
struct WordActionButton: View {
    let title: LocalizedStringKey
    let checked: Bool
    let primary: Bool
    /// In a page that scrolls: no glass, which iOS 26 keeps for controls over the content.
    let scrolls: Bool
    let action: () -> Void

    init(_ title: LocalizedStringKey, checked: Bool, primary: Bool, scrolls: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.checked = checked
        self.primary = primary
        self.scrolls = scrolls
        self.action = action
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        let hasGlass = WordCardView.hasGlass && !scrolls
        let background = hasGlass ? Color.clear : primary ? Brand.marker : Color(uiColor: .secondarySystemFill)
        return Button(action: action) {
            HStack(spacing: 6) {
                if checked {
                    Image(systemName: "checkmark").fontWeight(.bold).accessibilityHidden(true)
                }
                Text(title)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.headline)
            .foregroundStyle(primary ? Color.black : Color.primary)
            // The glass button has its own margin: with 12 more, "Guardar palabra" took two lines.
            .padding(.horizontal, hasGlass ? 4 : 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity)
            .background(background, in: shape)
            .contentShape(shape)
        }
        .modifier(GlassButtonStyle(prominent: primary, isOff: scrolls))
        .tint(primary ? Brand.marker : nil)
        .buttonBorderShape(.roundedRectangle(radius: 12))
        .accessibilityAddTraits(checked ? .isSelected : [])
        .accessibilityHint(checked ? Text("Remove from Words") : Text(verbatim: ""))
    }
}
