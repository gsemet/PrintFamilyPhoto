import SwiftUI

/// Concise About, Help and Privacy sheet accessible from the main Photos toolbar.
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private static let privacyPolicyURL = URL(
        string: "https://github.com/gsemet/PrintFamilyPhoto/blob/main/PRIVACY.md"
    )
    private static let supportURL = URL(
        string: "https://github.com/gsemet/PrintFamilyPhoto/issues"
    )

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(AppInfo.name)
                            .font(.title3.bold())
                        Text("Version \(appVersion)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("How it works") {
                    Text(
                        "Print photos with a subtle, non-destructive capture date from here or "
                        + "directly from Apple Photos via the Share menu."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                Section("Privacy") {
                    Text(
                        "Everything runs locally on your iPhone. Your photo library is never modified "
                        + "and no data is ever collected or sent anywhere."
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    if let privacyURL = Self.privacyPolicyURL {
                        Link(destination: privacyURL) {
                            Label("Privacy Policy", systemImage: "hand.raised")
                        }
                    }
                    if let supportURL = Self.supportURL {
                        Link(destination: supportURL) {
                            Label("Support", systemImage: "questionmark.circle")
                        }
                    }
                }
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
