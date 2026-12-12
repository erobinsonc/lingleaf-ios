#if DEBUG
import SwiftUI

/// UI tests only (debug builds, launch argument `-ui-testing-type-fixture`): texts and buttons whose Dynamic Type behaviour
/// is known, so the tests prove that the Dynamic Type checks fail on what cannot scale and pass on what can.
/// Verbatim (not localized): learners never see it and release builds don't have it.
struct DynamicTypeFixture: View {
    var body: some View {
        ScrollView {
            // Lazy: the last probe exists only once scrolled to, like a row of a long list.
            LazyVStack(alignment: .leading, spacing: 16) {
                Text(verbatim: "Scales probe").font(.body)
                // A fixed point size: it never follows the learner's text size.
                Text(verbatim: "Fixed size probe").font(.system(size: 17))
                // A text style capped at Large: it stops growing at the default size.
                Text(verbatim: "Capped size probe").font(.body).dynamicTypeSize(.large)
                // Body text capped at the first accessibility size: it grows about 1.6×, far less than body text does.
                Text(verbatim: "AX1-capped probe").font(.body).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // A paragraph of several lines (its frame is no one line of a style) capped at the second accessibility
                // size: it grows about 1.9×, far less than body text does.
                Text(verbatim: "Capped paragraph probe: a few sentences of body text, long enough to wrap onto three lines "
                    + "at the default size, so that its frame tells no style and its first line of ink is measured instead.")
                    .font(.body).dynamicTypeSize(...DynamicTypeSize.accessibility2)
                // Buttons with a minimum height, like the Grammar options: the frame barely grows, the text must.
                Button {} label: {
                    Text(verbatim: "Scales button probe").font(.body).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                Button {} label: {
                    Text(verbatim: "Fixed button probe").font(.system(size: 17)).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                Button {} label: {
                    Text(verbatim: "AX1-capped button probe").font(.body).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // Capsules, whose corners reach into the text's rows at the largest sizes: one label that scales and one
                // capped at the first accessibility size, in each shape the app uses.
                CapsuleProbe(label: "Capsule probe", glass: false)
                CapsuleProbe(label: "Capped capsule probe", glass: false).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                CapsuleProbe(label: "Glass probe", glass: true)
                CapsuleProbe(label: "Capped glass probe", glass: true).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                // Below the fold at every text size: measured only by scrolling to it.
                Color.clear.frame(height: 1200).accessibilityHidden(true)
                Text(verbatim: "Far probe").font(.body)
            }
            .padding()
        }
        .background(Color(.systemBackground))
    }
}

/// A one-line button in a capsule: the prominent capsule of the Grammar "Try it", or the glass of the word card (iOS 26;
/// the prominent capsule before).
private struct CapsuleProbe: View {
    let label: String
    let glass: Bool

    var body: some View {
        if glass {
            if #available(iOS 26, *) {
                button.buttonStyle(.glassProminent)
            } else {
                prominentCapsule
            }
        } else {
            prominentCapsule
        }
    }

    private var button: some View { Button {} label: { Text(verbatim: label).font(.body) } }

    private var prominentCapsule: some View {
        Button {} label: { Text(verbatim: label).font(.body) }
            .brandProminent().buttonBorderShape(.capsule).controlSize(.large)
    }
}
#endif
