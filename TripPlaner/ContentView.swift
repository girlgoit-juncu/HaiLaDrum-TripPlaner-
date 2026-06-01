import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 1
    @Namespace private var tabNamespace

    var body: some View {
        TabView(selection: $selectedTab) {
            ProfileView()
                .tag(0)
            ChatView()
                .tag(1)
            ExploreMapView()
                .tag(2)
            DiscoverView()
                .tag(3)
        }
        .toolbar(.hidden, for: .tabBar)
        .overlay(alignment: .bottom) {
            LiquidGlassTabBar(selectedTab: $selectedTab, namespace: tabNamespace)
                .padding(.horizontal, 28)
                .padding(.bottom, 12)
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

// MARK: - Liquid Glass Tab Bar

struct LiquidGlassTabBar: View {
    @Binding var selectedTab: Int
    var namespace: Namespace.ID

    private let tabs: [(icon: String, label: String, color: Color)] = [
        ("person.fill",      "Profile",  .moldovaPink),
        ("bubble.left.fill", "Chat",     .moldovaBlue),
        ("map.fill",         "Explore",  .moldovaGreen),
        ("safari.fill",      "Discover", Color.orange)
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs.indices, id: \.self) { index in
                tabItem(index: index)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 32)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 32)
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.6), .white.opacity(0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
        }
        .shadow(color: .black.opacity(0.12), radius: 32, x: 0, y: 12)
        .shadow(color: .moldovaBlue.opacity(0.08), radius: 16, x: 0, y: 6)
    }

    private func tabItem(index: Int) -> some View {
        let tab = tabs[index]
        let isSelected = selectedTab == index

        return Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.72)) {
                selectedTab = index
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19, weight: .semibold))
                    .scaleEffect(isSelected ? 1.08 : 1.0)

                Text(tab.label)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(isSelected ? tab.color : Color.secondary.opacity(0.6))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(tab.color.opacity(0.16))
                        .matchedGeometryEffect(id: "tab_pill", in: namespace)
                }
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.35, dampingFraction: 0.72), value: isSelected)
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
