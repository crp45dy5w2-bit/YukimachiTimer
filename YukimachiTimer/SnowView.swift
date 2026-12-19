import SwiftUI

/// 降ってくる雪の状態。描画のたびに少しずつ動かす。
final class SnowField {
    struct Flake {
        var x: CGFloat
        var y: CGFloat
        var radius: CGFloat
        var speed: CGFloat
        var phase: CGFloat
        var sway: CGFloat
        var swaySpeed: CGFloat
        var alpha: CGFloat
    }

    private(set) var flakes: [Flake] = []
    private var carry: CGFloat = 0
    private var lastTime: Date?

    func step(to now: Date, size: CGSize, snowing: Bool) {
        let dt = CGFloat(min(max(0, now.timeIntervalSince(lastTime ?? now)), 1.0 / 15.0))
        lastTime = now

        if snowing {
            // 窓の幅に合わせて、1秒に数粒
            carry += dt * max(5, size.width / 110)
            while carry >= 1 {
                carry -= 1
                if flakes.count < 500 { flakes.append(makeFlake(width: size.width)) }
            }
        }
        for i in flakes.indices {
            flakes[i].y += flakes[i].speed * dt
            flakes[i].phase += flakes[i].swaySpeed * dt
        }
        flakes.removeAll { $0.y > size.height + 10 }
    }

    private func makeFlake(width: CGFloat) -> Flake {
        let r = CGFloat.random(in: 1.4...3.6)
        return Flake(
            x: .random(in: 0...max(1, width)),
            y: .random(in: -40 ... -4),
            radius: r,
            speed: 28 + r * 14 + .random(in: 0...18),   // 大きい粒ほど少し速く
            phase: .random(in: 0...(.pi * 2)),
            sway: .random(in: 6...22),
            swaySpeed: .random(in: 0.6...1.6),
            alpha: .random(in: 0.45...0.85))
    }
}

struct SnowView: View {
    let field: SnowField
    let snowing: Bool
    var night = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            Canvas { ctx, size in
                field.step(to: timeline.date, size: size, snowing: snowing)
                let fadeStart = size.height * 0.78
                let color = Palette(night: night).snow
                for f in field.flakes {
                    var a = f.alpha
                    if f.y > fadeStart {
                        a *= max(0, 1 - (f.y - fadeStart) / (size.height - fadeStart))
                    }
                    let x = f.x + sin(f.phase) * f.sway
                    let rect = CGRect(x: x - f.radius, y: f.y - f.radius, width: f.radius * 2, height: f.radius * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(a)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
