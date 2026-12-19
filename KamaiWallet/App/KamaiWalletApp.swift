import SwiftUI
import SwiftData

@main
struct KamaiWalletApp: App {
    private let container: ModelContainer
    @State private var store: WalletStore

    init() {
        let container = PersistenceSchema.makeContainer()
        self.container = container
        let dependencies = AppDependencies(context: container.mainContext)
        let store = WalletStore(dependencies: dependencies)
        #if DEBUG
        DebugLaunch.apply(to: store)
        #endif
        _store = State(initialValue: store)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(PT.Color.cyan)
        }
        .modelContainer(container)
    }
}

/// The app is a stand-in for the Paytm app; Kamai lives inside it as a feature.
struct RootView: View {
    @Environment(WalletStore.self) private var store

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $store.path) {
            PaytmHomeView()
                .navigationDestination(for: KamaiRoute.self) { route in
                    switch route {
                    case .hub: KamaiHubView(store: store)
                    case .buckets: BucketsView(store: store)
                    case .insights: InsightsView(store: store)
                    case .grow: GrowView(store: store)
                    case .pay: PayView(store: store)
                    }
                }
        }
        .fullScreenCover(isPresented: $store.showSetup) {
            KamaiSetupView(store: store)
        }
        .overlay(alignment: .top) {
            if let toast = store.toast {
                ToastView(message: toast)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: store.toast)
    }
}
