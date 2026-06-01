import SwiftUI

struct ChatView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var auth: SupabaseManager
    @StateObject private var viewModel = ChatViewModel()
    @State private var inputText = ""
    @FocusState private var isInputFocused: Bool

    private var username: String {
        if let meta = auth.session?.user.userMetadata["full_name"],
           case .string(let name) = meta, !name.isEmpty {
            return name.components(separatedBy: " ").first ?? name
        }
        return ""
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.moldovaCream.ignoresSafeArea()

                VStack(spacing: 0) {
                    messagesList
                    inputBar
                }
                .alert("Error", isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )) {
                    Button("OK") { viewModel.errorMessage = nil }
                } message: {
                    Text(viewModel.errorMessage ?? "")
                }
            }
            .navigationTitle("Moldova Travel Guide")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                viewModel.updateGreeting(username: username)
            }
        }
    }

    // MARK: Messages

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(viewModel.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                    if viewModel.isLoading {
                        TypingIndicator()
                            .id("loading")
                    }
                }
                .padding(.horizontal)
                .padding(.top, 14)
                .padding(.bottom, 14)
            }
            .onChange(of: viewModel.messages.count) { _, _ in scrollToBottom(proxy) }
            .onChange(of: viewModel.isLoading)      { _, _ in scrollToBottom(proxy) }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.25)) {
            if viewModel.isLoading {
                proxy.scrollTo("loading", anchor: .bottom)
            } else if let last = viewModel.messages.last {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    // MARK: Input Bar

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Ask about Moldova...", text: $inputText, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.moldovaGreen.opacity(0.5), lineWidth: 1.5)
                )
                .focused($isInputFocused)

            Button {
                let text = inputText
                inputText = ""
                Task { await viewModel.sendMessage(text, apiKey: appState.apiKey) }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 38))
                    .foregroundStyle(canSend ? Color.moldovaBlue : Color.gray.opacity(0.4))
            }
            .disabled(!canSend)
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 50)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider().opacity(0.5) }
    }

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.isLoading
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: Message
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var auth: SupabaseManager
    @State private var showSaveSheet = false

    var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isUser {
                Spacer(minLength: 60)
                Text(message.content)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(Color.moldovaGreen)
                    .foregroundStyle(Color(red: 0.1, green: 0.2, blue: 0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            } else {
                Image("logotip")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 8) {
                    Text(message.content)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 11)
                        .background(Color(.systemBackground))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)

                    if !message.locations.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(message.locations) { location in
                                    LocationChatCard(location: location)
                                }
                            }
                            .padding(.horizontal, 2)
                        }
                    }

                    Button {
                        showSaveSheet = true
                    } label: {
                        Label("Save as Trip", systemImage: "bookmark.fill")
                            .font(.caption.bold())
                            .foregroundStyle(Color.moldovaBlue)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.moldovaBlue.opacity(0.1))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 4)
                }
                Spacer(minLength: 60)
            }
        }
        .sheet(isPresented: $showSaveSheet) {
            SaveTripSheet(messageContent: message.content, locations: message.locations) { trip in
                if let userId = auth.session?.user.id.uuidString {
                    appState.addTrip(trip, userId: userId)
                }
            }
        }
    }
}

// MARK: - Save Trip Sheet

struct SaveTripSheet: View {
    @Environment(\.dismiss) private var dismiss
    let messageContent: String
    var locations: [JSONLocation] = []
    let onSave: (Trip) -> Void

    @State private var name = ""
    @State private var destinations: [String] = []
    @State private var destinationInput = ""
    @State private var startDate = Date()
    @State private var endDate = Date().addingTimeInterval(86400 * 3)
    @State private var selectedIcon = "restaurant"

    private let icons = ["restaurant", "wine", "museum", "park", "church", "theatre"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Trip name") {
                    TextField("e.g. Wine & Monasteries Tour", text: $name)
                }

                Section("Destinations") {
                    HStack {
                        TextField("Add a destination", text: $destinationInput)
                            .submitLabel(.done)
                            .onSubmit { addDestination() }
                        Button(action: addDestination) {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Color.moldovaBlue)
                                .font(.title3)
                        }
                        .disabled(destinationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    ForEach(destinations, id: \.self) { dest in
                        HStack {
                            Text(dest.components(separatedBy: "|||").first ?? dest)
                            Spacer()
                            Button {
                                destinations.removeAll { $0 == dest }
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Icon") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(icons, id: \.self) { icon in
                                Image(icon)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 54, height: 54)
                                    .background(selectedIcon == icon ? Color.moldovaBlue.opacity(0.15) : Color(.systemFill))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(selectedIcon == icon ? Color.moldovaBlue : Color.clear, lineWidth: 2))
                                    .onTapGesture { selectedIcon = icon }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                Section("Dates") {
                    DatePicker("Start date", selection: $startDate, displayedComponents: .date)
                    DatePicker("End date", selection: $endDate, in: startDate..., displayedComponents: .date)
                }
            }
            .navigationTitle("Save as Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trip = Trip(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            destinations: destinations,
                            startDate: startDate,
                            endDate: endDate,
                            status: .planned,
                            emoji: selectedIcon
                        )
                        onSave(trip)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .bold()
                }
            }
            .onAppear {
                if !locations.isEmpty {
                    destinations = locations.map { loc in
                        let trimmed = loc.address?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        var entry = trimmed.isEmpty ? loc.name : "\(loc.name) – \(trimmed)"
                        if let lat = loc.latitude, let lon = loc.longitude {
                            entry += "|||\(lat)|\(lon)"
                        }
                        return entry
                    }
                } else {
                    destinations = parseDestinations(from: messageContent)
                }
            }
        }
    }

    private func addDestination() {
        let trimmed = destinationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !destinations.contains(trimmed) else { return }
        destinations.append(trimmed)
        destinationInput = ""
    }

    private func parseDestinations(from text: String) -> [String] {
        let knownPlaces = [
            "Chișinău", "Chisinau", "Cricova", "Mileștii Mici", "Milestii Mici",
            "Orheiul Vechi", "Saharna", "Tipova", "Soroca", "Bender",
            "Transnistria", "Comrat", "Purcari", "Capriana", "Ivancea",
            "Cahul", "Ungheni", "Orhei", "Căușeni", "Tighina"
        ]
        var found: [String] = []
        for place in knownPlaces {
            if text.range(of: place, options: .caseInsensitive) != nil && !found.contains(place) {
                found.append(place)
            }
        }
        return found
    }
}

// MARK: - Location Chat Card

struct LocationChatCard: View {
    let location: JSONLocation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if UIImage(named: location.imageName) != nil {
                    Image(location.imageName)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [.moldovaBlue, .moldovaPink.opacity(0.7)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                }
            }
            .frame(width: 130, height: 90)
            .clipped()

            VStack(alignment: .leading, spacing: 4) {
                Text(location.name)
                    .font(.caption.bold())
                    .lineLimit(2)
                    .foregroundStyle(.primary)

                if let address = location.address, !address.isEmpty {
                    Text(address)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                if let url = location.mapsURL {
                    Button {
                        UIApplication.shared.open(url)
                    } label: {
                        Label("Navigate", systemImage: "map.fill")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.moldovaBlue)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(width: 130, alignment: .leading)
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

// MARK: - Typing Indicator

struct TypingIndicator: View {
    @State private var animating = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Image("logotip")
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)

            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .frame(width: 8, height: 8)
                        .foregroundStyle(Color.moldovaBlue.opacity(0.7))
                        .scaleEffect(animating ? 1.0 : 0.4)
                        .animation(
                            .easeInOut(duration: 0.5).repeatForever().delay(Double(i) * 0.15),
                            value: animating
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: .black.opacity(0.06), radius: 6, y: 2)

            Spacer(minLength: 60)
        }
        .onAppear { animating = true }
    }
}

#Preview {
    ChatView().environmentObject(AppState())
}
