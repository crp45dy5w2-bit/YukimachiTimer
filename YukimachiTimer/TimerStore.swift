import Foundation
import SwiftUI

/// はかり方
enum TimerMode: String {
    case single   // ふつうのタイマー
    case cycle    // 集中と休憩のくり返し
}

/// いまはかっている時間の種類
enum Segment {
    case single, focus, rest

    /// 休憩のあいだは、積もった雪が溶けていく
    var melts: Bool { self == .rest }
}

enum RunState {
    case idle, running, paused, finished
}

/// 設定した時間（分）
enum Minutes {
    static let singleKey = "singleMinutes"
    static let focusKey = "focusMinutes"
    static let restKey = "restMinutes"
    static let singleDefault = 10
    static let focusDefault = 25
    static let restDefault = 5
    static let singleRange = 1...180
    static let focusRange = 5...120
    static let restRange = 1...60
}

/// タイマー本体。終わる時刻を決めておいて、そこまでの残りを見る（描画が遅れても時間はずれない）。
@MainActor
final class TimerStore: ObservableObject {
    static let shared = TimerStore()
    static let modeKey = "mode"

    @Published private(set) var state: RunState = .idle
    @Published private(set) var segment: Segment = .single
    /// 画面に出す残り秒数
    @Published private(set) var secondsLeft = 0
    /// 何回目の集中か
    @Published private(set) var round = 1
    /// 町に積もった雪の量（0 = なし、1 = 雪景色）
    @Published private(set) var snowLevel: Double = 0

    private var total: TimeInterval = 1
    private var endDate = Date()
    private var pausedLeft: TimeInterval = 0
    private var easedLevel: Double = 0
    private var ticker: Timer?
    private var activity: NSObjectProtocol?

    /// 一時停止もふくめて、はかっている途中か
    var isActive: Bool { state == .running || state == .paused }
    /// 雪が降っているか
    var isSnowing: Bool { state == .running && !segment.melts }

    private init() {
        let t = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = 0.02
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    // MARK: - 操作

    func start() {
        Notifier.shared.requestPermission()
        round = 1
        let mode = TimerMode(rawValue: UserDefaults.standard.string(forKey: Self.modeKey) ?? "") ?? .single
        begin(mode == .cycle ? .focus : .single)
    }

    func toggle() {
        switch state {
        case .idle, .finished:
            start()
        case .running:
            pausedLeft = max(0, endDate.timeIntervalSinceNow)
            state = .paused
            endActivity()
        case .paused:
            endDate = Date().addingTimeInterval(pausedLeft)
            state = .running
            beginActivity()
        }
    }

    /// やめて、はじめの画面に戻る
    func stop() {
        state = .idle
        endActivity()
        Bell.shared.stop()
    }

    /// いまの集中／休憩を切り上げて、次へ進む
    func skip() {
        guard isActive, segment != .single else { return }
        advance()
    }

    // MARK: - 進行

    private func begin(_ s: Segment) {
        segment = s
        total = Self.duration(of: s)
        endDate = Date().addingTimeInterval(total)
        secondsLeft = Int(total.rounded(.up))
        state = .running
        beginActivity()
    }

    private static func duration(of s: Segment) -> TimeInterval {
        func minutes(_ key: String, _ fallback: Int, _ range: ClosedRange<Int>) -> Int {
            let v = UserDefaults.standard.object(forKey: key) as? Int ?? fallback
            return min(max(v, range.lowerBound), range.upperBound)
        }
        let m: Int
        switch s {
        case .single: m = minutes(Minutes.singleKey, Minutes.singleDefault, Minutes.singleRange)
        case .focus: m = minutes(Minutes.focusKey, Minutes.focusDefault, Minutes.focusRange)
        case .rest: m = minutes(Minutes.restKey, Minutes.restDefault, Minutes.restRange)
        }
        var seconds = TimeInterval(m * 60)
        #if DEBUG
        // 動きの確認用：「-speed 30」をつけて起動すると30倍速
        let speed = UserDefaults.standard.double(forKey: "speed")
        if speed > 0 { seconds /= speed }
        #endif
        return seconds
    }

    private func advance() {
        if segment == .focus {
            begin(.rest)
        } else {
            round += 1
            begin(.focus)
        }
    }

    private func segmentEnded() {
        switch segment {
        case .single:
            state = .finished
            endActivity()
            Bell.shared.ring(times: 4)
            Notifier.shared.notify(title: "時間になりました", body: "町はすっかり雪景色です。")
        case .focus:
            Bell.shared.ring(times: 4)
            Notifier.shared.notify(title: "休憩の時間です", body: "おつかれさま。雪が溶けるまで、ひとやすみ。")
            advance()
        case .rest:
            Bell.shared.ring(times: 2)
            Notifier.shared.notify(title: "集中の時間です", body: "また、雪が降りはじめます。")
            advance()
        }
    }

    private func tick() {
        if state == .running {
            let left = endDate.timeIntervalSinceNow
            if left <= 0 {
                secondsLeft = 0
                segmentEnded()
            } else {
                let s = Int(left.rounded(.up))
                if s != secondsLeft { secondsLeft = s }
            }
        }
        updateSnow()
    }

    private func updateSnow() {
        let target: Double
        switch state {
        case .idle: target = 0
        case .finished: target = 1
        case .running, .paused:
            let left = state == .paused ? pausedLeft : max(0, endDate.timeIntervalSinceNow)
            let progress = min(1, max(0, 1 - left / total))
            target = segment.melts ? 1 - progress : progress
        }
        // やめたときなどに急に変わらないよう、なめらかに追いかける
        easedLevel += (target - easedLevel) * 0.06
        if abs(target - easedLevel) < 0.0005 { easedLevel = target }
        // 見た目が変わるぶんだけ動いたときに描き直す
        if abs(easedLevel - snowLevel) > 0.0015 || (easedLevel == target && (target == 0 || target == 1) && snowLevel != target) {
            snowLevel = easedLevel
        }
    }

    // MARK: - ほかの窓に隠れていても、時間どおりに鐘を鳴らす

    private func beginActivity() {
        guard activity == nil else { return }
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "タイマーの計測中")
    }

    private func endActivity() {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }
}
