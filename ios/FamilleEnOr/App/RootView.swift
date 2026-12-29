import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        ZStack {
            StageBackground()
            content
            if store.isIntroVisible {
                IntroView()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.isIntroVisible)
    }

    @ViewBuilder
    private var content: some View {
        switch store.screen {
        case .home:
            HomeView()
        case .game:
            GameView()
        case .results:
            ResultsView()
        }
    }
}
