import SwiftUI

/// パタパタめくれる残り時間（分:秒。1時間以上なら 時:分:秒）
struct FlipClock: View {
    let seconds: Int

    var body: some View {
        HStack(spacing: 10) {
            if seconds >= 3600 {
                FlipDigit(value: seconds / 3600)
                colon
            }
            pair(seconds / 60 % 60)
            colon
            pair(seconds % 60)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("残り \(seconds / 60)分\(seconds % 60)秒")
    }

    private func pair(_ n: Int) -> some View {
        HStack(spacing: 4) {
            FlipDigit(value: n / 10)
            FlipDigit(value: n % 10)
        }
    }

    private var colon: some View { FlipColon() }
}

private struct FlipColon: View {
    @Environment(\.night) private var night

    var body: some View {
        VStack(spacing: 13) {
            Circle().frame(width: 5, height: 5)
            Circle().frame(width: 5, height: 5)
        }
        .foregroundStyle(Palette(night: night).iconStrong.opacity(0.4))
    }
}

/// 1けたぶんの札。数字が変わると、上半分が手前に倒れて次の数字が出る。
private struct FlipDigit: View {
    let value: Int
    @State private var old: Int
    @State private var new: Int
    /// めくった回数。phase がこれに追いつくまでのあいだが「めくれている途中」
    @State private var turns = 0.0
    @State private var phase = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(value: Int) {
        self.value = value
        _old = State(initialValue: value)
        _new = State(initialValue: value)
    }

    var body: some View {
        FlipCard(old: old, new: new, turns: turns, phase: phase)
            .onChange(of: value) { _, next in
                old = new
                new = next
                turns += 1
                if reduceMotion {
                    phase = turns
                } else {
                    withAnimation(.easeIn(duration: 0.42)) { phase = turns }
                }
            }
    }
}

private struct FlipCard: View, Animatable {
    let old: Int
    let new: Int
    let turns: Double
    var phase: Double
    @Environment(\.night) private var night

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    private let width: CGFloat = 51
    private let height: CGFloat = 72

    var body: some View {
        let t = min(1, max(0, 1 - (turns - phase)))
        ZStack {
            VStack(spacing: 1) {
                half(new, top: true)
                half(t < 1 ? old : new, top: false)
            }
            if t < 0.5 {
                // 前の数字の上半分が、手前に倒れてくる
                VStack(spacing: 1) {
                    half(old, top: true, shade: t * 0.24)
                        .rotation3DEffect(.degrees(-180 * t), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.4)
                    Color.clear.frame(width: width, height: height / 2)
                }
            } else if t < 1 {
                // 裏側にある次の数字の下半分が、下まで倒れる
                VStack(spacing: 1) {
                    Color.clear.frame(width: width, height: height / 2)
                    half(new, top: false, shade: (1 - t) * 0.24)
                        .rotation3DEffect(.degrees(180 * (1 - t)), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.4)
                }
            }
        }
        .shadow(color: .black.opacity(night ? 0.25 : 0.07), radius: 6, y: 3)
    }

    /// 札の上半分か下半分
    private func half(_ digit: Int, top: Bool, shade: Double = 0) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: top ? 9 : 1.5, bottomLeadingRadius: top ? 1.5 : 9,
            bottomTrailingRadius: top ? 1.5 : 9, topTrailingRadius: top ? 9 : 1.5)
        return Text("\(digit)")
            .font(.system(size: 50, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(Palette(night: night).iconStrong.opacity(0.72))
            .frame(width: width, height: height)
            .frame(width: width, height: height / 2, alignment: top ? .top : .bottom)
            .background(paper(top: top))
            .overlay(Color.black.opacity(shade))
            .clipShape(shape)
            .overlay(shape.stroke(Palette(night: night).panelStroke, lineWidth: 0.5))
    }

    private func paper(top: Bool) -> Color {
        if night {
            return top ? Color(red: 0.17, green: 0.20, blue: 0.29) : Color(red: 0.145, green: 0.17, blue: 0.25)
        }
        return top ? .white : Color(red: 0.975, green: 0.98, blue: 0.99)
    }
}
