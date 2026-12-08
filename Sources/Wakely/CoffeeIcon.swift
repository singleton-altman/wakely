import AppKit
import SwiftUI

struct CupDecorations: Hashable {
    var active = false
    var lidded = false
    var timed = false
    var displayOn = false
}

private struct CupPalette {
    let cupTop: Color
    let cupBottom: Color
    let base: Color
    let steam: Color
    let clock: Color
    let sun: Color
    let lid: Color

    static let idle = CupPalette(
        cupTop: Color(red: 0.58, green: 0.70, blue: 0.82),
        cupBottom: Color(red: 0.32, green: 0.45, blue: 0.59),
        base: Color(red: 0.29, green: 0.41, blue: 0.54),
        steam: Color(red: 0.55, green: 0.67, blue: 0.78),
        clock: Color(red: 0.12, green: 0.54, blue: 0.50),
        sun: Color(red: 0.85, green: 0.56, blue: 0.06),
        lid: Color(red: 0.48, green: 0.34, blue: 0.66)
    )

    static let active = CupPalette(
        cupTop: Color(red: 1.00, green: 0.71, blue: 0.34),
        cupBottom: Color(red: 0.91, green: 0.34, blue: 0.22),
        base: Color(red: 0.69, green: 0.36, blue: 0.22),
        steam: Color(red: 0.83, green: 0.65, blue: 0.48),
        clock: Color(red: 0.12, green: 0.54, blue: 0.50),
        sun: Color(red: 0.85, green: 0.56, blue: 0.06),
        lid: Color(red: 0.48, green: 0.34, blue: 0.66)
    )
}

@MainActor
final class CoffeeIconAssets {
    static let shared = CoffeeIconAssets()
    static let iconSize = CGSize(width: 30, height: 22)

    let steamOverlay: NSImage

    private let cups: [CupDecorations: NSImage]

    private init() {
        steamOverlay = Self.render(
            decorations: CupDecorations(active: true),
            showsSteam: true,
            drawsCup: false
        )

        var generated: [CupDecorations: NSImage] = [:]
        for active in [false, true] {
            for lidded in [false, true] {
                for timed in [false, true] {
                    for displayOn in [false, true] {
                        let decorations = CupDecorations(
                            active: active,
                            lidded: lidded,
                            timed: timed,
                            displayOn: displayOn
                        )
                        generated[decorations] = Self.render(
                            decorations: decorations,
                            showsSteam: false,
                            drawsCup: true
                        )
                    }
                }
            }
        }
        cups = generated
    }

    func cup(for decorations: CupDecorations) -> NSImage {
        cups[decorations] ?? cups[CupDecorations()]!
    }

    private static func render(
        decorations: CupDecorations,
        showsSteam: Bool,
        drawsCup: Bool
    ) -> NSImage {
        let content = CoffeeIconCanvas(
            decorations: decorations,
            showsSteam: showsSteam,
            drawsCup: drawsCup
        )
        .frame(width: iconSize.width, height: iconSize.height)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        renderer.isOpaque = false

        guard let image = renderer.nsImage else {
            if !drawsCup {
                return NSImage(size: iconSize)
            }
            let fallback = NSImage(
                systemSymbolName: "cup.and.saucer.fill",
                accessibilityDescription: nil
            ) ?? NSImage(size: iconSize)
            fallback.isTemplate = true
            fallback.size = iconSize
            return fallback
        }

        image.size = iconSize
        return image
    }
}

struct CoffeeIconCanvas: View {
    var decorations = CupDecorations()
    var showsSteam = false
    var drawsCup = true

    private let designWidth: CGFloat = 30
    private let designHeight: CGFloat = 22

    private var palette: CupPalette {
        decorations.active ? .active : .idle
    }

    var body: some View {
        Canvas { context, canvasSize in
            let scale = min(canvasSize.width / designWidth, canvasSize.height / designHeight)
            let offsetX = (canvasSize.width - designWidth * scale) / 2
            let offsetY = (canvasSize.height - designHeight * scale) / 2
            context.translateBy(x: offsetX, y: offsetY)
            context.scaleBy(x: scale, y: scale)
            draw(context: &context)
        }
    }

    private func draw(context: inout GraphicsContext) {
        if showsSteam {
            drawSteam(context: &context)
        }

        guard drawsCup else { return }

        drawCup(context: &context)
        if decorations.lidded {
            drawLid(context: &context)
        }
        if decorations.timed {
            drawClockBadge(context: &context)
        }
        if decorations.displayOn {
            drawSunBadge(context: &context)
        }
    }

    private func drawCup(context: inout GraphicsContext) {
        var cup = Path()
        cup.move(to: CGPoint(x: 5.2, y: 9.4))
        cup.addLine(to: CGPoint(x: 24.8, y: 9.4))
        cup.addLine(to: CGPoint(x: 23.4, y: 17.0))
        cup.addQuadCurve(
            to: CGPoint(x: 20.0, y: 19.2),
            control: CGPoint(x: 23.2, y: 19.0)
        )
        cup.addLine(to: CGPoint(x: 10.0, y: 19.2))
        cup.addQuadCurve(
            to: CGPoint(x: 6.6, y: 17.0),
            control: CGPoint(x: 6.8, y: 19.0)
        )
        cup.closeSubpath()
        context.fill(
            cup,
            with: .linearGradient(
                Gradient(colors: [palette.cupTop, palette.cupBottom]),
                startPoint: CGPoint(x: 15, y: 9.4),
                endPoint: CGPoint(x: 15, y: 19.2)
            )
        )

        var handle = Path()
        handle.move(to: CGPoint(x: 24.7, y: 11.4))
        handle.addCurve(
            to: CGPoint(x: 24.7, y: 17.4),
            control1: CGPoint(x: 29.0, y: 10.8),
            control2: CGPoint(x: 29.0, y: 18.0)
        )
        context.stroke(
            handle,
            with: .color(palette.base),
            style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
        )

        let saucer = Path(
            roundedRect: CGRect(x: 1.6, y: 19.8, width: 26.8, height: 2.0),
            cornerRadius: 1.0
        )
        context.fill(saucer, with: .color(palette.base))
    }

    private func drawLid(context: inout GraphicsContext) {
        let lid = Path(
            roundedRect: CGRect(x: 4.3, y: 8.5, width: 21.4, height: 1.7),
            cornerRadius: 0.85
        )
        context.fill(lid, with: .color(palette.lid))

        let knob = Path(
            roundedRect: CGRect(x: 13.0, y: 7.7, width: 4.0, height: 0.9),
            cornerRadius: 0.45
        )
        context.fill(knob, with: .color(palette.lid))
    }

    private func drawClockBadge(context: inout GraphicsContext) {
        let ring = Path(ellipseIn: CGRect(x: 24.6, y: 1.0, width: 4.4, height: 4.4))
        context.stroke(
            ring,
            with: .color(palette.clock),
            style: StrokeStyle(lineWidth: 0.95)
        )

        var hands = Path()
        hands.move(to: CGPoint(x: 26.8, y: 3.2))
        hands.addLine(to: CGPoint(x: 26.8, y: 2.0))
        hands.move(to: CGPoint(x: 26.8, y: 3.2))
        hands.addLine(to: CGPoint(x: 27.8, y: 3.6))
        context.stroke(
            hands,
            with: .color(palette.clock),
            style: StrokeStyle(lineWidth: 0.85, lineCap: .round)
        )
    }

    private func drawSunBadge(context: inout GraphicsContext) {
        let center = CGPoint(x: 3.2, y: 3.2)
        context.fill(
            Path(ellipseIn: CGRect(x: 1.7, y: 1.7, width: 3.0, height: 3.0)),
            with: .color(palette.sun)
        )

        for index in 0..<8 {
            let angle = Double(index) * .pi / 4
            let inner: CGFloat = 2.0
            let outer: CGFloat = 2.9
            var ray = Path()
            ray.move(
                to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * inner,
                    y: center.y + CGFloat(sin(angle)) * inner
                )
            )
            ray.addLine(
                to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * outer,
                    y: center.y + CGFloat(sin(angle)) * outer
                )
            )
            context.stroke(
                ray,
                with: .color(palette.sun),
                style: StrokeStyle(lineWidth: 0.85, lineCap: .round)
            )
        }
    }

    private func drawSteam(context: inout GraphicsContext) {
        let bases: [CGFloat] = [10.5, 15.0, 19.5]

        for (index, baseX) in bases.enumerated() {
            let phase = Double(index) * 2.0
            let bottomY: CGFloat = 8.7
            let topY = 1.2 + CGFloat(sin(Double(index) * 1.7)) * 0.35

            var path = Path()
            var y = bottomY
            var isFirst = true

            while y >= topY {
                let progress = (bottomY - y) / max(bottomY - topY, 0.001)
                let taper = 0.45 + 0.55 * progress
                let x = baseX + CGFloat(sin(Double(y) * 1.65 + phase)) * taper * 1.1
                let point = CGPoint(x: x, y: y)

                if isFirst {
                    path.move(to: point)
                    isFirst = false
                } else {
                    path.addLine(to: point)
                }
                y -= 0.45
            }

            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        palette.steam.opacity(0.9),
                        palette.steam.opacity(0.04)
                    ]),
                    startPoint: CGPoint(x: baseX, y: bottomY),
                    endPoint: CGPoint(x: baseX, y: topY)
                ),
                style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
