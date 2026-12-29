import SwiftUI

struct IntroView: View {
    @EnvironmentObject private var store: GameStore
    @State private var showTitle = false
    @State private var showTeams = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.02, green: 0.09, blue: 0.06), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {
                Spacer()
                Text("LA FAMILLE EN OR")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(4)
                    .foregroundStyle(Palette.gold)
                    .opacity(showTitle ? 1 : 0)
                Text("Édition spéciale")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .opacity(showTitle ? 1 : 0)
                Text("Bienvenue dans La Famille en Or !")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.goldSoft)
                    .multilineTextAlignment(.center)
                    .opacity(showTeams ? 1 : 0)
                HStack(spacing: 10) {
                    ForEach(Array(teamNames.enumerated()), id: \.offset) { entry in
                        Text(entry.element)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Palette.goldSoft)
                            .lineLimit(1)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.white.opacity(0.1)))
                    }
                }
                .opacity(showTeams ? 1 : 0)
                Spacer()
                Button("Passer") {
                    store.dismissIntro()
                }
                .buttonStyle(GhostButtonStyle())
                .frame(maxWidth: 180)
                .padding(.bottom, 36)
            }
            .padding(.horizontal, 26)
        }
        .onTapGesture {
            store.dismissIntro()
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) {
                showTitle = true
            }
            withAnimation(.easeOut(duration: 0.6).delay(0.5)) {
                showTeams = true
            }
        }
    }

    private var teamNames: [String] {
        store.engine?.teams.map(\.name) ?? []
    }
}
