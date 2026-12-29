import SwiftUI

struct AnswersBoard: View {
    @EnvironmentObject private var store: GameStore
    let engine: GameEngine

    var body: some View {
        VStack(spacing: 7) {
            ForEach(Array(engine.answers.enumerated()), id: \.offset) { entry in
                row(index: entry.offset, answer: entry.element)
            }
        }
    }

    private func row(index: Int, answer: Answer) -> some View {
        let revealed = engine.revealed.indices.contains(index) && engine.revealed[index]
        let badge = engine.pickBadge(for: index)
        let tapable = engine.canTapAnswer(index)

        return Button {
            store.revealAnswer(index)
        } label: {
            HStack(spacing: 11) {
                Text("\(index + 1)")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(revealed ? Palette.night : Color.white.opacity(0.7))
                    .frame(width: 24, height: 24)
                    .background(
                        Circle().fill(revealed ? Palette.gold : Color.white.opacity(0.12))
                    )
                Text(revealed ? answer.text : GameEngine.mask(answer.text))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(revealed ? Color.white : Palette.dimText)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let badge {
                    Text(badge)
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.night)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Palette.blue))
                }
                Text(revealed ? "\(answer.points)" : "–")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(revealed ? Palette.gold : Palette.dimText.opacity(0.7))
                    .frame(minWidth: 32, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(revealed ? Palette.gold.opacity(0.12) : Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(revealed ? Palette.gold.opacity(0.5) : Palette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!tapable)
        .opacity(tapable || revealed ? 1.0 : 0.85)
    }
}
