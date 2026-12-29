import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: GameStore
    @FocusState private var focus: Field?

    private enum Field {
        case first
        case second
    }

    private static let rules: [String] = [
        "Trois manches de trois questions, avec des multiplicateurs ×1, ×2 puis ×3.",
        "Chaque famille tape sa réponse : trouvée, elle rejoint la banque ; sinon c'est une erreur.",
        "Trois erreurs et l'équipe adverse peut voler la banque avec une seule réponse.",
        "Face à face final : cinq questions, réponses identiques et points doublés."
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                fields
                Button("Lancer la partie") {
                    focus = nil
                    store.startGame()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!store.hasBank)
                .opacity(store.hasBank ? 1.0 : 0.5)
                rulesPanel
                soundButton
                if !store.hasBank {
                    Text("La banque de questions est introuvable dans l'application.")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Palette.rose)
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 28)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("LA FAMILLE EN OR")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .tracking(3.5)
                .foregroundStyle(Palette.gold)
            Text("Devinez ce que 100 personnes ont répondu")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
            Text("Deux familles, trois manches, trois erreurs autorisées… et un vol qui peut tout faire basculer.")
                .font(.system(size: 15))
                .foregroundStyle(Palette.dimText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var fields: some View {
        VStack(spacing: 12) {
            teamField(title: "Famille 1", text: $store.teamAName, field: .first, submitLabel: .next)
            teamField(title: "Famille 2", text: $store.teamBName, field: .second, submitLabel: .done)
        }
    }

    private func teamField(
        title: String,
        text: Binding<String>,
        field: Field,
        submitLabel: SubmitLabel
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(Palette.dimText)
            TextField(title, text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(submitLabel)
                .focused($focus, equals: field)
                .onSubmit {
                    focus = field == .first ? .second : nil
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )
        }
    }

    private var rulesPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DÉROULÉ D'UNE PARTIE")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(Palette.gold)
            ForEach(Array(Self.rules.enumerated()), id: \.offset) { entry in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(entry.offset + 1)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.night)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Palette.gold))
                    Text(entry.element)
                        .font(.system(size: 14))
                        .foregroundStyle(Palette.dimText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    private var soundButton: some View {
        Button {
            store.toggleSound()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: store.isSoundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                Text(store.isSoundOn ? "Son activé" : "Son coupé")
            }
        }
        .buttonStyle(GhostButtonStyle())
    }
}
