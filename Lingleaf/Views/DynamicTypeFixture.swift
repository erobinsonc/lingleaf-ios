#if DEBUG
import SwiftUI

/// UI tests only (debug builds, launch argument `-ui-testing-type-fixture`): three texts whose Dynamic Type behaviour is
/// known, so the tests prove that the Dynamic Type checks fail on a text that cannot scale and pass on one that can.
/// Verbatim (not localized): learners never see it and release builds don't have it.
struct DynamicTypeFixture: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(verbatim: "Scales probe").font(.body)
            // A fixed point size: it never follows the learner's text size.
            Text(verbatim: "Fixed size probe").font(.system(size: 17))
            // A text style capped at Large: it stops growing at the default size.
            Text(verbatim: "Capped size probe").font(.body).dynamicTypeSize(.large)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemBackground))
    }
}
#endif
