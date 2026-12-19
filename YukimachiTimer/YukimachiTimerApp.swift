import SwiftUI

@main
struct YukimachiTimerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var timer = TimerStore.shared

    var body: some Scene {
        WindowGroup {
            TimerScreen(timer: timer)
                .frame(minWidth: 360, minHeight: 360)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 360, height: 500)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("タイマー") {
                Button(timer.state == .running ? "一時停止" : timer.state == .paused ? "つづける" : "はじめる") { timer.toggle() }
                    .keyboardShortcut(.space, modifiers: [])
                Button("やめる") { timer.stop() }
                    .keyboardShortcut(".")
                    .disabled(timer.state == .idle)
                Button("次へ進む") { timer.skip() }
                    .keyboardShortcut(.rightArrow)
                    .disabled(!timer.isActive || timer.segment == .single)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = Notifier.shared   // 通知の受け取り役を、早めに用意しておく
    }

    /// はかっている途中なら、窓を閉じても続ける（Dock のアイコンを押すと窓が戻る）
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        MainActor.assumeIsolated { !TimerStore.shared.isActive }
    }
}

// MARK: - 画面

struct TimerScreen: View {
    @ObservedObject var timer: TimerStore
    @AppStorage("night") private var night = false
    @AppStorage("showTime") private var showTime = true
    @State private var field = SnowField()

    var body: some View {
        ZStack {
            sky
            CityscapeView(night: night, level: timer.snowLevel)
            SnowView(field: field, snowing: timer.isSnowing, night: night)

            GeometryReader { geo in
                center
                    .frame(maxWidth: .infinity)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.40)
            }

            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Spacer()
                    if timer.isActive { RunControls(timer: timer) }
                    RoundButton(symbol: showTime ? "eye" : "eye.slash",
                                help: showTime ? "残り時間をかくす" : "残り時間を出す",
                                weak: !showTime) { showTime.toggle() }
                    RoundButton(symbol: night ? "moon.stars" : "sun.max",
                                help: night ? "昼にする" : "夜にする") { night.toggle() }
                    SoundToggle()
                }
                .padding(16)
            }
        }
        .ignoresSafeArea()
        .environment(\.night, night)
        .preferredColorScheme(night ? .dark : .light)
        .background(WindowSetup())
        .animation(.easeInOut(duration: 0.4), value: timer.state)
    }

    /// 昼は真っ白な空から、雪が積もるほど冬の淡い青に。白い雪が見えるように。
    private var sky: some View {
        ZStack {
            if night {
                LinearGradient(colors: [Palette.nightSkyTop, Palette.nightSkyBottom], startPoint: .top, endPoint: .bottom)
            } else {
                Color.white
                LinearGradient(colors: [Color(red: 0.93, green: 0.95, blue: 0.98), Color(red: 0.82, green: 0.87, blue: 0.94)],
                               startPoint: .top, endPoint: .bottom)
                    .opacity(timer.snowLevel)
            }
        }
    }

    @ViewBuilder
    private var center: some View {
        switch timer.state {
        case .idle:
            SetupPanel(start: timer.start)
        case .running, .paused:
            if showTime { RemainingTime(timer: timer) }
        case .finished:
            FinishedPanel(again: timer.start, close: timer.stop)
        }
    }
}

/// 残り時間。小さなフリップ時計で。
struct RemainingTime: View {
    @ObservedObject var timer: TimerStore
    @Environment(\.night) private var night

    var body: some View {
        let ink = Palette(night: night).iconStrong
        VStack(spacing: 12) {
            FlipClock(seconds: timer.secondsLeft)
                .opacity(timer.state == .paused ? 0.5 : 0.92)
            Text(caption)
                .font(.custom("HiraMinProN-W3", size: 12))
                .foregroundStyle(ink.opacity(0.45))
        }
    }

    private var caption: String {
        if timer.state == .paused { return "ひとやすみ中" }
        switch timer.segment {
        case .single: return " "
        case .focus: return "集中　\(timer.round)回目"
        case .rest: return "休憩"
        }
    }
}

/// はじめる前：はかり方と時間を決める
struct SetupPanel: View {
    let start: () -> Void
    @AppStorage(TimerStore.modeKey) private var mode: TimerMode = .single
    @AppStorage(Minutes.singleKey) private var single = Minutes.singleDefault
    @AppStorage(Minutes.focusKey) private var focus = Minutes.focusDefault
    @AppStorage(Minutes.restKey) private var rest = Minutes.restDefault
    @Environment(\.night) private var night
    private var p: Palette { Palette(night: night) }

    private let presets = [3, 5, 10, 15, 30, 60]

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 2) {
                pill("タイマー", selected: mode == .single) { mode = .single }
                pill("集中と休憩", selected: mode == .cycle) { mode = .cycle }
            }
            .padding(4)
            .background(p.panel, in: Capsule())
            .overlay(Capsule().stroke(p.panelStroke))

            Group {
                if mode == .single {
                    VStack(spacing: 12) {
                        MinuteStepper(minutes: $single, range: Minutes.singleRange, step: 1, size: 40)
                        HStack(spacing: 2) {
                            ForEach(presets, id: \.self) { m in
                                pill("\(m)", selected: single == m) { single = m }
                            }
                        }
                    }
                } else {
                    HStack(spacing: 18) {
                        labeled("集中") { MinuteStepper(minutes: $focus, range: Minutes.focusRange, step: 5, size: 32) }
                        labeled("休憩") { MinuteStepper(minutes: $rest, range: Minutes.restRange, step: 1, size: 32) }
                    }
                }
            }
            .frame(height: 92)

            PlainCapsuleButton(title: "はじめる", action: start)
                .help("はじめる (スペース)")
        }
    }

    private func labeled(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.custom("HiraMinProN-W3", size: 13)).foregroundStyle(p.icon)
            content()
        }
    }

    private func pill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(selected ? p.iconStrong : p.icon)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(selected ? p.selectedFill : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusable(false)
    }
}

struct MinuteStepper: View {
    @Binding var minutes: Int
    let range: ClosedRange<Int>
    let step: Int
    let size: CGFloat
    @Environment(\.night) private var night
    private var p: Palette { Palette(night: night) }

    var body: some View {
        HStack(spacing: 8) {
            button("minus", enabled: minutes > range.lowerBound) { minutes = max(range.lowerBound, minutes - step) }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(minutes)")
                    .font(.system(size: size, weight: .light))
                    .monospacedDigit()
                Text("分").font(.custom("HiraMinProN-W3", size: 14))
            }
            .foregroundStyle(p.iconStrong)
            .fixedSize()
            .frame(minWidth: size * 2.2)
            button("plus", enabled: minutes < range.upperBound) { minutes = min(range.upperBound, minutes + step) }
        }
    }

    private func button(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(p.icon)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .focusable(false)
        .disabled(!enabled)
        .accessibilityLabel(symbol == "plus" ? "時間をふやす" : "時間をへらす")
    }
}

/// 時間になったとき
struct FinishedPanel: View {
    let again: () -> Void
    let close: () -> Void
    @Environment(\.night) private var night

    var body: some View {
        VStack(spacing: 22) {
            Text("時間になりました")
                .font(.custom("HiraMinProN-W3", size: 22))
                .kerning(2)
                .foregroundStyle(Palette(night: night).iconStrong.opacity(0.8))
            HStack(spacing: 10) {
                PlainCapsuleButton(title: "もう一度", action: again)
                PlainCapsuleButton(title: "おわる", action: close)
            }
        }
    }
}

// MARK: - ボタン

struct PlainCapsuleButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.night) private var night
    @State private var hover = false

    var body: some View {
        let p = Palette(night: night)
        Button(action: action) {
            Text(title)
                .font(.custom("HiraMinProN-W3", size: 14))
                .kerning(1)
                .foregroundStyle(p.iconStrong)
                .padding(.horizontal, 24)
                .frame(height: 36)
                .background(hover ? p.selectedFill : .clear, in: Capsule())
                .background(p.panel, in: Capsule())
                .overlay(Capsule().stroke(p.panelStroke))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hover = $0 }
    }
}

struct RoundButton: View {
    let symbol: String
    let help: String
    var weak = false
    let action: () -> Void
    @Environment(\.night) private var night

    var body: some View {
        let p = Palette(night: night)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(weak ? p.iconWeak : p.icon)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
        .accessibilityLabel(help)
        .padding(4)
        .background(p.panel, in: Circle())
        .overlay(Circle().stroke(p.panelStroke))
    }
}

/// 一時停止・次へ・やめる
struct RunControls: View {
    @ObservedObject var timer: TimerStore
    @Environment(\.night) private var night
    private var p: Palette { Palette(night: night) }

    var body: some View {
        HStack(spacing: 2) {
            let paused = timer.state == .paused
            button(paused ? "play.fill" : "pause.fill", help: paused ? "つづける (スペース)" : "一時停止 (スペース)") { timer.toggle() }
            if timer.segment != .single {
                button("forward.end.fill", help: timer.segment == .focus ? "休憩に進む (⌘→)" : "集中に進む (⌘→)") { timer.skip() }
            }
            button("stop.fill", help: "やめる (⌘.)") { timer.stop() }
        }
        .padding(4)
        .background(p.panel, in: Capsule())
        .overlay(Capsule().stroke(p.panelStroke))
    }

    private func button(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(p.icon)
                .frame(width: 30, height: 28)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
        .accessibilityLabel(help)
    }
}

struct SoundToggle: View {
    @AppStorage(Bell.mutedKey) private var muted = false

    var body: some View {
        RoundButton(symbol: muted ? "speaker.slash" : "speaker.wave.2",
                    help: muted ? "音を出す" : "音を消す", weak: muted) {
            muted.toggle()
            if muted { Bell.shared.stop() }
        }
    }
}

struct WindowSetup: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowHook() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class WindowHook: NSView {
        private var done = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, !done else { return }
            done = true
            window.backgroundColor = .white
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.collectionBehavior.insert(.fullScreenPrimary)
        }
    }
}
