import SwiftUI

struct GameView: View {
    @EnvironmentObject private var store: GameStore
    @FocusState private var inputFocused: Bool
    @State private var showQuitConfirmation = false

    var body: some View {
        if let engine = store.engine {
            VStack(spacing: 0) {
                hud(engine)
                ScrollView {
                    VStack(spacing: 14) {
                        teamCards(engine)
                        questionCard(engine)
                        AnswersBoard(engine: engine)
                        proposalCard(engine)
                        controlPanel(engine)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .overlay(alignment: .top) {
                bannerView(engine)
            }
            .confirmationDialog(
                "Quitter la partie en cours ?",
                isPresented: $showQuitConfirmation,
                titleVisibility: .visible
            ) {
                Button("Quitter la partie", role: .destructive) {
                    store.goHome()
                }
                Button("Continuer", role: .cancel) {}
            }
            .onAppear {
                inputFocused = !store.isIntroVisible
            }
            .onChange(of: store.isIntroVisible) { _, visible in
                inputFocused = !visible
            }
            .onChange(of: engine.prompt.isEnabled) { _, enabled in
                inputFocused = enabled
            }
        }
    }

    private func hud(_ engine: GameEngine) -> some View {
        HStack(spacing: 10) {
            Text(engine.roundLabel)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Palette.gold)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            Spacer()
            Button {
                store.toggleSound()
            } label: {
                Image(systemName: store.isSoundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            Button {
                showQuitConfirmation = true
            } label: {
                Image(systemName: "house.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private func teamCards(_ engine: GameEngine) -> some View {
        HStack(spacing: 10) {
            ForEach(Array(engine.teams.enumerated()), id: \.offset) { entry in
                teamCard(engine, index: entry.offset, team: entry.element)
            }
        }
    }

    private func teamCard(_ engine: GameEngine, index: Int, team: Team) -> some View {
        let active = engine.isActiveTeam(index)
        return VStack(alignment: .leading, spacing: 4) {
            Text(team.name)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(1)
            Text(ScoreFormatter.string(team.score))
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.gold)
            HStack(spacing: 6) {
                Text(engine.turnLabel(for: index))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(engine.isStealing(index) ? Palette.rose : Palette.dimText)
                if let gain = engine.bankGain(for: index) {
                    Text("+\(ScoreFormatter.string(gain))")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(Palette.mint)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(active ? Palette.gold.opacity(0.18) : Palette.panel)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(active ? Palette.gold.opacity(0.7) : Palette.stroke, lineWidth: 1)
        )
    }

    private func questionCard(_ engine: GameEngine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(engine.questionBadge.uppercased())
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(Palette.gold)
            Text(engine.question?.text ?? "")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("BANQUE")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .tracking(1.4)
                        .foregroundStyle(Palette.dimText)
                    HStack(spacing: 6) {
                        Text(ScoreFormatter.string(engine.pot))
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundStyle(Palette.goldSoft)
                        if !engine.isFinalFaceOff {
                            Text("×\(engine.multiplier)")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .foregroundStyle(Palette.dimText)
                        }
                    }
                }
                Spacer()
                strikesView(engine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    private func strikesView(_ engine: GameEngine) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<GameEngine.maxStrikes, id: \.self) { index in
                Image(systemName: index < engine.strikes ? "xmark" : "circle")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(index < engine.strikes ? Palette.rose : Palette.dimText)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(Color.white.opacity(index < engine.strikes ? 0.16 : 0.05))
                    )
            }
        }
    }

    private func proposalCard(_ engine: GameEngine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(engine.prompt.label)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.gold)
            HStack(spacing: 8) {
                TextField(engine.prompt.placeholder, text: $store.proposalText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($inputFocused)
                    .disabled(!engine.prompt.isEnabled)
                    .onSubmit {
                        store.submitProposal()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )
                Button("Valider") {
                    store.submitProposal()
                }
                .buttonStyle(PrimaryButtonStyle())
                .frame(width: 104)
                .disabled(!engine.prompt.isEnabled)
                .opacity(engine.prompt.isEnabled ? 1.0 : 0.45)
            }
            Text(engine.hintText)
                .font(.system(size: 12))
                .foregroundStyle(hintColor(engine.hint?.kind))
                .fixedSize(horizontal: false, vertical: true)
            if !engine.proposals.isEmpty {
                proposalChips(engine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    private func proposalChips(_ engine: GameEngine) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(engine.proposals) { proposal in
                    HStack(spacing: 5) {
                        Text(proposal.kind.symbol)
                            .font(.system(size: 10, weight: .heavy))
                        Text(proposal.text)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(chipColor(proposal.kind))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(chipColor(proposal.kind).opacity(0.16)))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func controlPanel(_ engine: GameEngine) -> some View {
        VStack(spacing: 8) {
            if !engine.isFinalFaceOff {
                HStack(spacing: 8) {
                    Button(engine.strikeButtonTitle) {
                        store.addStrike()
                    }
                    .buttonStyle(GhostButtonStyle())
                    .disabled(!engine.canStrike)
                    .opacity(engine.canStrike ? 1.0 : 0.45)

                    Button("Changer d'équipe") {
                        store.changeTeam()
                    }
                    .buttonStyle(GhostButtonStyle())
                    .disabled(!engine.canChangeTeam)
                    .opacity(engine.canChangeTeam ? 1.0 : 0.45)
                }
            }
            HStack(spacing: 8) {
                Button("↶ Annuler") {
                    store.undo()
                }
                .buttonStyle(GhostButtonStyle())
                .disabled(!engine.canUndo)
                .opacity(engine.canUndo ? 1.0 : 0.45)

                if !engine.isFinalFaceOff {
                    Button("Tout révéler") {
                        store.revealAll()
                    }
                    .buttonStyle(GhostButtonStyle())
                    .disabled(!engine.canRevealAll)
                    .opacity(engine.canRevealAll ? 1.0 : 0.45)
                }
            }
            Button(engine.nextLabel) {
                store.next()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!engine.isSettled)
            .opacity(engine.isSettled ? 1.0 : 0.45)
        }
    }

    @ViewBuilder
    private func bannerView(_ engine: GameEngine) -> some View {
        if let banner = engine.banner {
            Text(banner.text)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    Capsule().fill(
                        banner.tone == .danger
                            ? Palette.rose.opacity(0.92)
                            : Palette.blue.opacity(0.92)
                    )
                )
                .padding(.horizontal, 18)
                .padding(.top, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: banner.id) {
                    try? await Task.sleep(nanoseconds: 3_400_000_000)
                    store.clearBanner()
                }
        }
    }

    private func hintColor(_ kind: ProposalKind?) -> Color {
        guard let kind else { return Palette.dimText }
        switch kind {
        case .ok: return Palette.mint
        case .bad: return Palette.rose
        case .dup: return Palette.goldSoft
        }
    }

    private func chipColor(_ kind: ProposalKind) -> Color {
        switch kind {
        case .ok: return Palette.mint
        case .bad: return Palette.rose
        case .dup: return Palette.goldSoft
        }
    }
}
