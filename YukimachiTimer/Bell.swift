import AVFoundation

/// 町の小さな鐘「カンカンカンカン」。その場で合成する。音声ファイルは使わない。
final class Bell {
    static let shared = Bell()
    static let mutedKey = "muted"

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private let players = (0..<4).map { _ in AVAudioPlayerNode() }   // 余韻が重なるよう、打つ回数ぶん
    private lazy var buffer = makeBuffer(Self.synthesize(sampleRate: format.sampleRate))
    private var prepared = false
    private var generation = 0

    /// 鐘と鐘のあいだ（秒）
    private let interval = 0.3

    private init() {}

    private var muted: Bool { UserDefaults.standard.bool(forKey: Self.mutedKey) }

    func ring(times: Int) {
        generation += 1
        let g = generation
        guard !muted else { return }
        for i in 0..<times {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * interval) { [weak self] in
                guard let self, self.generation == g, !self.muted else { return }
                self.strike(player: self.players[i % self.players.count])
            }
        }
    }

    /// 鳴っている鐘と、これから鳴る鐘を止める
    func stop() {
        generation += 1
        guard prepared else { return }
        players.forEach { $0.stop() }
    }

    private func strike(player: AVAudioPlayerNode) {
        if !prepared {
            prepared = true
            for p in players {
                engine.attach(p)
                engine.connect(p, to: engine.mainMixerNode, format: format)
            }
            engine.mainMixerNode.outputVolume = 0.45
        }
        if !engine.isRunning {
            do { try engine.start() } catch {
                NSLog("YukimachiTimer: bell start failed: \(error)")
                return
            }
        }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    /// 小さな金属の鐘を打つ音。高い響きほど早く消えるので、「カンッ」と短く澄んで聞こえる。
    static func synthesize(sampleRate sr: Double) -> [Float] {
        let n = Int(sr * 0.7)
        let f0 = 2350.0
        let partials: [(ratio: Double, amp: Double, decay: Double)] = [
            (0.5, 0.18, 11),
            (1.0, 1.00, 9),
            (1.51, 0.28, 13),
            (2.02, 0.42, 14),
            (2.74, 0.26, 20),
            (4.07, 0.15, 30),
            (5.40, 0.08, 42),
        ]
        var out = [Double](repeating: 0, count: n)
        for p in partials {
            let w = 2 * Double.pi * f0 * p.ratio / sr
            for i in 0..<n {
                let t = Double(i) / sr
                out[i] += sin(w * Double(i)) * (1 - exp(-t * 1500)) * exp(-t * p.decay) * p.amp
            }
        }
        // 町に反射して返ってくる、小さなこだま
        let dry = out
        for (delay, gain) in [(0.061, 0.10), (0.137, 0.07)] {
            let d = Int(sr * delay)
            for i in d..<n { out[i] += dry[i - d] * gain }
        }
        let peak = out.map { abs($0) }.max() ?? 1
        let fade = sr * 0.1
        return out.enumerated().map { i, v in
            Float(v / peak * 0.7 * min(1, Double(n - i) / fade))
        }
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer {
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
        b.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            b.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        return b
    }
}
