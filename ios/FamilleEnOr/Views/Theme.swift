import SwiftUI

enum Palette {
    static let night = Color(red: 0.043, green: 0.039, blue: 0.094)
    static let deep = Color(red: 0.027, green: 0.051, blue: 0.125)
    static let gold = Color(red: 0.961, green: 0.765, blue: 0.294)
    static let goldSoft = Color(red: 1.0, green: 0.886, blue: 0.604)
    static let blue = Color(red: 0.31, green: 0.545, blue: 1.0)
    static let rose = Color(red: 1.0, green: 0.373, blue: 0.525)
    static let mint = Color(red: 0.239, green: 0.863, blue: 0.592)
    static let panel = Color.white.opacity(0.06)
    static let stroke = Color.white.opacity(0.14)
    static let dimText = Color.white.opacity(0.62)
}

struct StageBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Palette.deep, Palette.night, Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Palette.gold.opacity(0.16), Color.clear],
                center: .top,
                startRadius: 8,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

struct PanelModifier: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Palette.panel)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Palette.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func panel(padding: CGFloat = 16) -> some View {
        modifier(PanelModifier(padding: padding))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Palette.gold
    var textColor: Color = Palette.night

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .heavy, design: .rounded))
            .foregroundStyle(textColor)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.75 : 1.0))
            )
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white)
            .padding(.vertical, 12)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.18 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Palette.stroke, lineWidth: 1)
            )
    }
}
