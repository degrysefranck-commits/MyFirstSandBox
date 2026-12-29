import Foundation

enum Waveform {
    case sine
    case triangle
    case square
    case sawtooth
}

struct Tone {
    var frequency: Double
    var start: Double
    var duration: Double
    var waveform: Waveform = .sine
    var peak: Double = 0.16
}

enum ToneSynth {
    static let sampleRate: Double = 44100

    static func oscillator(_ waveform: Waveform, phase: Double) -> Double {
        let sine = sin(phase)
        switch waveform {
        case .sine:
            return sine
        case .triangle:
            return 2 / Double.pi * asin(sine)
        case .square:
            return sine >= 0 ? 1 : -1
        case .sawtooth:
            let turn = phase / (2 * Double.pi)
            return 2 * (turn - turn.rounded(.down)) - 1
        }
    }

    static func samples(for tones: [Tone]) -> [Double] {
        guard !tones.isEmpty else { return [] }
        let longest = tones.map { $0.start + $0.duration }.max() ?? 0
        let count = max(1, Int((longest + 0.05) * sampleRate))
        let attackFrames = max(1, Int(0.02 * sampleRate))
        var buffer = [Double](repeating: 0, count: count)

        for tone in tones {
            let startFrame = max(0, Int((tone.start * sampleRate).rounded()))
            let frames = max(1, Int((tone.duration * sampleRate).rounded()))
            for frame in 0..<frames {
                let index = startFrame + frame
                if index >= count { break }
                let envelope: Double
                if frame < attackFrames {
                    envelope = tone.peak * (Double(frame) / Double(attackFrames))
                } else {
                    envelope = tone.peak * (Double(frames - frame) / Double(frames))
                }
                let phase = 2 * Double.pi * tone.frequency * (Double(frame) / sampleRate)
                buffer[index] += envelope * oscillator(tone.waveform, phase: phase)
            }
        }
        return buffer
    }

    static func wav(from values: [Double]) -> Data {
        var data = Data()
        let samples = values.map { sample -> Int16 in
            let clamped = min(1, max(-1, sample))
            return Int16(clamped * 32000)
        }
        let dataSize = samples.count * 2
        let byteRate = Int(sampleRate) * 2

        data.append(contentsOf: Array("RIFF".utf8))
        data.append(littleEndian(UInt32(36 + dataSize)))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        data.append(littleEndian(UInt32(16)))
        data.append(littleEndian(UInt16(1)))
        data.append(littleEndian(UInt16(1)))
        data.append(littleEndian(UInt32(sampleRate)))
        data.append(littleEndian(UInt32(byteRate)))
        data.append(littleEndian(UInt16(2)))
        data.append(littleEndian(UInt16(16)))
        data.append(contentsOf: Array("data".utf8))
        data.append(littleEndian(UInt32(dataSize)))

        for sample in samples {
            data.append(littleEndian(UInt16(bitPattern: sample)))
        }
        return data
    }

    static func wav(for tones: [Tone]) -> Data {
        wav(from: samples(for: tones))
    }

    private static func littleEndian(_ value: UInt32) -> Data {
        Data([
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF)
        ])
    }

    private static func littleEndian(_ value: UInt16) -> Data {
        Data([UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)])
    }
}

extension SoundKind {
    private static let beat: Double = 0.36

    var tones: [Tone] {
        switch self {
        case .tick:
            return [Tone(frequency: 880, start: 0, duration: 0.05, waveform: .triangle, peak: 0.06)]
        case .correct:
            return [
                Tone(frequency: 660, start: 0, duration: 0.14, waveform: .triangle, peak: 0.14),
                Tone(frequency: 880, start: 0.08, duration: 0.16, waveform: .triangle, peak: 0.14),
                Tone(frequency: 1320, start: 0.16, duration: 0.24, waveform: .triangle, peak: 0.12)
            ]
        case .wrong:
            return [
                Tone(frequency: 150, start: 0, duration: 0.3, waveform: .sawtooth, peak: 0.12),
                Tone(frequency: 96, start: 0.12, duration: 0.34, waveform: .sawtooth, peak: 0.1)
            ]
        case .strike:
            return [
                Tone(frequency: 200, start: 0, duration: 0.18, waveform: .square, peak: 0.12),
                Tone(frequency: 150, start: 0.16, duration: 0.24, waveform: .square, peak: 0.12),
                Tone(frequency: 110, start: 0.34, duration: 0.32, waveform: .square, peak: 0.1)
            ]
        case .steal:
            return [
                Tone(frequency: 520, start: 0, duration: 0.1, waveform: .triangle, peak: 0.13),
                Tone(frequency: 720, start: 0.07, duration: 0.1, waveform: .triangle, peak: 0.13),
                Tone(frequency: 980, start: 0.14, duration: 0.26, waveform: .triangle, peak: 0.12)
            ]
        case .win:
            var notes: [Tone] = [523, 659, 784, 1046].enumerated().map { index, note in
                Tone(frequency: Double(note), start: Double(index) * 0.16, duration: 0.3, waveform: .triangle, peak: 0.14)
            }
            notes.append(Tone(frequency: 1318, start: 0.7, duration: 0.6, waveform: .sine, peak: 0.1))
            return notes
        case .theme:
            return Self.themeTones
        }
    }

    private static var themeTones: [Tone] {
        var tones: [Tone] = []

        let melody: [(frequency: Double, beat: Double, length: Double)] = [
            (659.25, 0, 1), (659.25, 1, 1), (659.25, 2, 2), (659.25, 4, 1),
            (659.25, 5, 1), (659.25, 6, 2), (659.25, 8, 1), (783.99, 9, 1),
            (1046.5, 10, 1), (1174.66, 11, 1), (1318.51, 12, 3)
        ]
        for note in melody {
            let frequency = note.frequency
            let start = note.beat * beat
            let duration = note.length * beat - 0.05
            tones.append(Tone(frequency: frequency, start: start, duration: duration, waveform: .sine, peak: 0.11))
            tones.append(
                Tone(
                    frequency: frequency * 2.01,
                    start: start,
                    duration: duration * 0.7,
                    waveform: .sine,
                    peak: 0.044
                )
            )
            tones.append(
                Tone(
                    frequency: frequency * 3.02,
                    start: start,
                    duration: duration * 0.45,
                    waveform: .sine,
                    peak: 0.022
                )
            )
        }

        let bass: [(Double, Double, Double)] = [(130.81, 0, 2.7), (98, 2.88, 1.4), (130.81, 4.32, 1.2)]
        for (frequency, start, duration) in bass {
            tones.append(
                Tone(frequency: frequency, start: start, duration: duration, waveform: .sawtooth, peak: 0.05)
            )
        }

        for pulse in 0..<17 {
            let start = Double(pulse) * 0.36
            tones.append(Tone(frequency: 2350, start: start, duration: 0.05, waveform: .triangle, peak: 0.045))
            tones.append(Tone(frequency: 3150, start: start + 0.006, duration: 0.04, waveform: .triangle, peak: 0.03))
        }

        for (index, frequency) in [523.25, 659.25, 783.99, 1046.5, 1318.51].enumerated() {
            tones.append(
                Tone(
                    frequency: frequency,
                    start: 5.62 + Double(index) * 0.07,
                    duration: max(0.2, 1.5 - Double(index) * 0.12),
                    waveform: .sine,
                    peak: 0.085
                )
            )
        }
        return tones
    }
}
