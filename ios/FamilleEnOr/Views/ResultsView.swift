import SwiftUI

struct ResultsView: View {
    @EnvironmentObject private var store: GameStore
    @State private var pulse = false

    var body: some View {
        ScrollView {
            if let engine = store.engine {
                VStack(spacing: 18) {
                    header(engine)
                    ForEach(Array(engine.teams.enumerated()), id: \.offset) { entry in
                        scoreCard(engine: engine, index: entry.offset, team: entry.element)
                    }
                    VStack(spacing: 10) {
                        Button("Rejouer une partie") {
                            store.startGame()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        Button("Revenir à l'accueil") {
                            store.goHome()
                        }
                        .buttonStyle(GhostButtonStyle())
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 28)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private func header(_ engine: GameEngine) -> some View {
        VStack(spacing: 10) {
            Text("FIN DE LA PARTIE")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .tracking(3)
                .foregroundStyle(Palette.gold)
            if engine.winner != nil {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(Palette.gold)
                    .scaleEffect(pulse ? 1.06 : 0.94)
            }
            Text(engine.resultsTitle)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(engine.resultsLede)
                .font(.system(size: 14))
                .foregroundStyle(Palette.dimText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }

    private func scoreCard(engine: GameEngine, index: Int, team: Team) -> some View {
        let isWinner = engine.winner == index
        return VStack(alignment: .leading, spacing: 6) {
            Text("ÉQUIPE \(index + 1)")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(Palette.dimText)
            Text(team.name)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(1)
            Text("\(ScoreFormatter.string(team.score)) pts")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(isWinner ? Palette.gold : Color.white.opacity(0.8))
            if isWinner {
                Text("🏆 Famille en or")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.night)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Palette.gold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isWinner ? Palette.gold.opacity(0.16) : Palette.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isWinner ? Palette.gold.opacity(0.7) : Palette.stroke, lineWidth: 1)
        )
    }
}
