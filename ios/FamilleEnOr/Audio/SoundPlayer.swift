import AVFoundation

final class SoundPlayer {
    var isMuted = false

    private var cache: [SoundKind: Data] = [:]
    private var players: [AVAudioPlayer] = []
    private var isSessionConfigured = false

    func play(_ kind: SoundKind) {
        guard !isMuted else { return }
        configureSession()
        guard let data = data(for: kind) else { return }
        guard let player = try? AVAudioPlayer(data: data) else { return }
        player.prepareToPlay()
        players = players.filter { $0.isPlaying }
        players.append(player)
        player.play()
    }

    private func data(for kind: SoundKind) -> Data? {
        if let cached = cache[kind] {
            return cached
        }
        let generated = ToneSynth.wav(for: kind.tones)
        guard !generated.isEmpty else { return nil }
        cache[kind] = generated
        return generated
    }

    private func configureSession() {
        guard !isSessionConfigured else { return }
        isSessionConfigured = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }
}
