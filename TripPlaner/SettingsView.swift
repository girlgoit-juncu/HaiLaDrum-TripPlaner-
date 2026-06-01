import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var auth: SupabaseManager
    @State private var draftKey = ""
    @State private var showKey = false
    @State private var saved = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Claude API Key", systemImage: "key.fill")
                            .font(.headline)

                        HStack {
                            Group {
                                if showKey {
                                    TextField("sk-ant-...", text: $draftKey)
                                } else {
                                    SecureField("sk-ant-...", text: $draftKey)
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(.body, design: .monospaced))

                            Button {
                                showKey.toggle()
                            } label: {
                                Image(systemName: showKey ? "eye.slash" : "eye")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("API Configuration")
                } footer: {
                    Text("Your API key is stored locally on this device. Get your key from the Anthropic Console.")
                }

                Section {
                    Button {
                        saveKey()
                    } label: {
                        HStack {
                            Spacer()
                            if saved {
                                Label("Saved!", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .bold()
                            } else {
                                Text("Save API Key")
                                    .bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(draftKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section {
                    Button(role: .destructive) {
                        Task { await auth.signOut() }
                    } label: {
                        HStack {
                            Spacer()
                            Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                                .bold()
                            Spacer()
                        }
                    }
                }

                Section("About") {
                    LabeledContent("App", value: "TripPlaner Moldova")
                    LabeledContent("AI Model", value: "Claude Haiku 4.5")
                    LabeledContent("Version", value: "1.0")
                }

                Section("Moldova Highlights") {
                    Label("Orheiul Vechi — Cave Monastery", systemImage: "building.columns")
                    Label("Cricova & Mileștii Mici — Wine Cellars", systemImage: "wineglass")
                    Label("Soroca — Medieval Fortress", systemImage: "shield")
                    Label("Saharna & Tipova Monasteries", systemImage: "mountain.2")
                    Label("Chișinău — The Capital", systemImage: "mappin.circle")
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                draftKey = appState.apiKey
            }
        }
    }

    private func saveKey() {
        appState.apiKey = draftKey.trimmingCharacters(in: .whitespacesAndNewlines)
        withAnimation { saved = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { saved = false }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
}
