//
//  EvConfettiView.swift
//  UiBase
//
//  축하용 종이가루(컨페티). SwiftUI Canvas + TimelineView 로만 그려서 iOS·macOS 에서 똑같이 동작한다.
//  (UIKit 전용인 SwiftConfettiView 를 맥에서 쓸 수 없어 같은 느낌으로 새로 만듦)
//
//  시작 방식 3가지:
//
//      .top                    .cannons                 .point(UnitPoint)
//   ┌──────────────┐        ┌──────────────┐         ┌──────────────┐
//   │ ▪ ● ▬ ▪ ● ▬  │        │   ▪  ●  ▬    │         │    ▪ ● ▬     │
//   │  ▬ ▪ ● ▪ ●   │        │ ▬  ↗    ↖  ▪ │         │   ● ✸ ▪      │
//   │   ↓ 하늘하늘   │        │ ↗          ↖ │         │    ▬ ● ▪     │
//   └──────────────┘        └●────────────●┘         └──────────────┘
//    위에서 비처럼             아래 양쪽에서 쏘아 올림      한 점에서 사방으로
//
//  공기 저항(drag)이 있어 종이가 일정 속도 이상 빨라지지 않고 흔들리며 떨어진다.
//    속도 v(t) = vt + (v0 - vt)·e^(-k·t),  위치 x(t) = vt·t + (v0 - vt)·(1 - e^(-k·t)) / k,  vt = g / k
//
//  사용 예:
//      @State private var confetti = 0
//      ContentView()
//          .overlay { EvConfettiView(trigger: confetti, style: .cannons) }
//      confetti += 1      // 축하할 때
//
//  - trigger 값이 바뀔 때마다 한 번 터진다 (0 은 무시 → 처음 화면에서는 안 터짐).
//  - 터치/클릭은 통과시키므로 화면 맨 위에 덮어 두면 된다.
//  - "동작 줄이기" 손쉬운 사용 설정이 켜져 있으면 그리지 않는다.
//

import SwiftUI

public enum EvConfettiPalette {
    public static let classic: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]
    public static let pastel: [Color] = [
        Color(red: 1.00, green: 0.62, blue: 0.66), Color(red: 1.00, green: 0.80, blue: 0.52),
        Color(red: 0.99, green: 0.93, blue: 0.55), Color(red: 0.62, green: 0.89, blue: 0.70),
        Color(red: 0.58, green: 0.78, blue: 1.00), Color(red: 0.77, green: 0.66, blue: 1.00),
    ]
}

/// 컨페티 시작 방식·물리값·모양 프리셋
public struct EvConfettiStyle: Sendable {
    public enum Origin: Sendable {
        /// 화면 위 전체에서 비처럼
        case top
        /// 아래 양쪽에서 위로 쏘아 올림. x = 왼쪽 대포의 가로 위치(오른쪽은 대칭), y = 세로 위치 (0...1)
        case cannons(x: CGFloat = 0.1, y: CGFloat = 0.92)
        /// 한 점에서 사방으로 터짐
        case point(UnitPoint)
    }

    public var origin: Origin
    /// 조각 수
    public var count: Int
    /// 조각 하나의 수명(초). 마지막 25% 동안 서서히 사라진다
    public var duration: Double
    /// 중력 (pt/s²)
    public var gravity: Double
    /// 공기 저항. 클수록 빨리 느려지고 천천히 떨어진다
    public var drag: Double
    /// 처음 속도 (pt/s)
    public var speed: ClosedRange<Double>
    public var colors: [Color]
    /// 조각 크기 (긴 변, pt)
    public var size: ClosedRange<CGFloat>
    /// 조각마다 출발을 늦춰 한꺼번에 쏟아지지 않게 (초)
    public var stagger: ClosedRange<Double>
    /// 있으면 색종이 대신 이 이모지를 뿌린다
    public var emoji: String?

    public init(origin: Origin = .top, count: Int = 90, duration: Double = 3.6,
                gravity: Double = 380, drag: Double = 1.4, speed: ClosedRange<Double> = 0...80,
                colors: [Color] = EvConfettiPalette.pastel, size: ClosedRange<CGFloat> = 7...12,
                stagger: ClosedRange<Double> = 0...0.6, emoji: String? = nil) {
        self.origin = origin
        self.count = count
        self.duration = duration
        self.gravity = gravity
        self.drag = drag
        self.speed = speed
        self.colors = colors
        self.size = size
        self.stagger = stagger
        self.emoji = emoji
    }

    /// 파스텔 색종이가 위에서 하늘하늘
    public static let standard = EvConfettiStyle()

    /// 아래 양쪽에서 쏘아 올리는 화려한 연출
    public static let cannons = EvConfettiStyle(
        origin: .cannons(), count: 120, duration: 3.4, gravity: 560, drag: 1.5,
        speed: 750...1150, colors: EvConfettiPalette.classic, stagger: 0...0.12)

    /// 한 점에서 작게 '팡' (짧음)
    public static func pop(at point: UnitPoint, colors: [Color] = EvConfettiPalette.pastel) -> EvConfettiStyle {
        EvConfettiStyle(origin: .point(point), count: 38, duration: 1.4, gravity: 320, drag: 3.2,
                        speed: 160...420, colors: colors, size: 5...9, stagger: 0...0.04)
    }

    /// 이모지 몇 개가 떨어짐
    public static func emoji(_ emoji: String) -> EvConfettiStyle {
        EvConfettiStyle(count: 22, duration: 3.2, gravity: 360, drag: 1.8, speed: 0...40,
                        size: 9...14, stagger: 0...0.9, emoji: emoji)
    }
}

public struct EvConfettiView: View {
    let trigger: Int
    let style: EvConfettiStyle

    @State private var pieces: [Piece] = []
    @State private var running: EvConfettiStyle?
    @State private var startDate: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(trigger: Int, style: EvConfettiStyle = .standard) {
        self.trigger = trigger
        self.style = style
    }

    public var body: some View {
        TimelineView(.animation(paused: startDate == nil)) { timeline in
            Canvas { context, size in
                guard let startDate, let style = running else { return }
                let t = timeline.date.timeIntervalSince(startDate)
                for piece in pieces {
                    draw(piece, time: t - piece.delay, style: style, size: size, context: &context)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: trigger) {
            guard trigger != 0, !reduceMotion else { return }
            running = style
            pieces = (0..<style.count).map { Piece.make(index: $0, style: style) }
            startDate = .now
            try? await Task.sleep(for: .seconds(style.duration + style.stagger.upperBound))
            guard !Task.isCancelled else { return } // 연달아 터지면 새 연출이 이어받는다
            startDate = nil
            pieces = []
        }
    }

    private func draw(_ p: Piece, time t: Double, style: EvConfettiStyle, size: CGSize,
                      context: inout GraphicsContext) {
        guard t > 0, t < style.duration else { return }
        let k = style.drag
        let terminal = style.gravity / k
        let decay = (1 - exp(-k * t)) / k
        let x = p.start.x * size.width + p.velocity.dx * decay + sin(t * p.swaySpeed + p.phase) * p.sway
        let y = p.start.y * size.height + terminal * t + (p.velocity.dy - terminal) * decay
        guard y < size.height + 40, y > -size.height else { return }

        let fadeStart = style.duration * 0.75
        var ctx = context
        ctx.opacity = t < fadeStart ? 1 : max(0, 1 - (t - fadeStart) / (style.duration - fadeStart))
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: .radians(p.spin * t + p.phase))

        if let emoji = style.emoji {
            ctx.draw(Text(emoji).font(.system(size: p.size * 2)), at: .zero)
            return
        }
        // 종이가 뒤집히는 느낌 + 뒷면은 살짝 어둡게
        let flip = cos(t * p.flipSpeed + p.phase)
        ctx.scaleBy(x: max(0.12, abs(flip)), y: 1)
        let path: Path = switch p.shape {
        case .rect: Path(roundedRect: CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2), cornerRadius: 1.5)
        case .circle: Path(ellipseIn: CGRect(x: -p.size / 3, y: -p.size / 3, width: p.size * 2 / 3, height: p.size * 2 / 3))
        case .ribbon: Path(roundedRect: CGRect(x: -p.size / 2, y: -p.size / 8, width: p.size * 1.2, height: p.size / 4), cornerRadius: 1)
        }
        ctx.fill(path, with: .color(flip < 0 ? p.color.opacity(0.75) : p.color))
    }

    /// 조각 하나의 고정 속성 (매 프레임 위치는 시간으로 계산)
    struct Piece {
        enum Shape { case rect, circle, ribbon }

        var start: CGPoint      // 0...1 화면 비율
        var velocity: CGVector  // pt/s
        var delay: Double
        var sway: Double
        var swaySpeed: Double
        var spin: Double
        var flipSpeed: Double
        var phase: Double
        var size: CGFloat
        var shape: Shape
        var color: Color

        static func make(index: Int, style: EvConfettiStyle) -> Piece {
            let speed = Double.random(in: style.speed)
            let start: CGPoint
            let velocity: CGVector
            switch style.origin {
            case .top:
                start = CGPoint(x: .random(in: 0.02...0.98), y: -.random(in: 0.01...0.08))
                velocity = CGVector(dx: .random(in: -40...40), dy: speed)
            case .cannons(let x, let y):
                let left = index.isMultiple(of: 2)
                let angle = Double.random(in: 58...80) * .pi / 180   // 수평에서 위로, 안쪽을 향해
                start = CGPoint(x: left ? x : 1 - x, y: y)
                velocity = CGVector(dx: (left ? 1 : -1) * cos(angle) * speed, dy: -sin(angle) * speed)
            case .point(let p):
                let angle = Double.random(in: 0...(2 * .pi))
                start = CGPoint(x: p.x, y: p.y)
                velocity = CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed - speed * 0.35)
            }
            let roll = Int.random(in: 0..<10)
            return Piece(start: start, velocity: velocity,
                         delay: .random(in: style.stagger),
                         sway: .random(in: 3...14), swaySpeed: .random(in: 1.5...4),
                         spin: .random(in: -5...5), flipSpeed: .random(in: 2.5...7),
                         phase: .random(in: 0...(2 * .pi)),
                         size: .random(in: style.size),
                         shape: roll < 2 ? .circle : (roll < 5 ? .ribbon : .rect),
                         color: style.colors.randomElement() ?? .pink)
        }
    }
}
