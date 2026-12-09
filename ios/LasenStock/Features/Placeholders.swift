import SwiftUI
import FirebaseFirestore

// Tabs whose features arrive in later milestones (SPEC §15).
// Each shows the real header so navigation, sync status and Settings can be tested now.

struct ComingLaterScreen: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    MainScreenHeader(title: title)
                    EmptyStateView(systemImage: systemImage, title: "Coming later", message: message)
                        .padding(.top, 40)
                }
                .screenPadding()
            }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
