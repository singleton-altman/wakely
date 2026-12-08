import AppKit
import SwiftUI

@MainActor
enum SnapshotRenderer {
    static func render(controller: AwakeController, to path: String) {
        let rootView = PanelView(controller: controller, isPreview: true)
            .frame(width: 340)
        renderView(AnyView(rootView), proposedWidth: 340, to: path)
    }

    static func renderSettings(controller: AwakeController, to path: String) {
        let rootView = SettingsView(controller: controller)
        renderView(AnyView(rootView), proposedWidth: 480, to: path)
    }

    static func renderCoffeeFrames(to path: String) {
        struct CupSample: Identifiable {
            let id: String
            let decorations: CupDecorations
            let showsSteam: Bool
            let label: String
        }

        let samples = [
            CupSample(id: "idle", decorations: CupDecorations(), showsSteam: false, label: "待机"),
            CupSample(id: "active", decorations: CupDecorations(active: true), showsSteam: true, label: "保持中"),
            CupSample(id: "timed", decorations: CupDecorations(active: true, timed: true), showsSteam: true, label: "定时"),
            CupSample(id: "display", decorations: CupDecorations(active: true, displayOn: true), showsSteam: true, label: "屏幕常亮"),
            CupSample(id: "timed-display", decorations: CupDecorations(active: true, timed: true, displayOn: true), showsSteam: true, label: "定时+常亮"),
            CupSample(id: "closed", decorations: CupDecorations(active: true, lidded: true), showsSteam: false, label: "合盖"),
            CupSample(id: "closed-timed", decorations: CupDecorations(active: true, lidded: true, timed: true), showsSteam: false, label: "合盖+定时"),
            CupSample(id: "closed-display", decorations: CupDecorations(active: true, lidded: true, displayOn: true), showsSteam: false, label: "合盖+常亮"),
            CupSample(
                id: "closed-timed-display",
                decorations: CupDecorations(active: true, lidded: true, timed: true, displayOn: true),
                showsSteam: false,
                label: "合盖+定时+常亮"
            )
        ]

        let content = HStack(alignment: .top, spacing: 14) {
            ForEach(samples) { sample in
                VStack(spacing: 6) {
                    CoffeeIconCanvas(
                        decorations: sample.decorations,
                        showsSteam: sample.showsSteam
                    )
                    .frame(width: 72, height: 40)
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(nsColor: .windowBackgroundColor))
                    )

                    Text(sample.label)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(20)
        .background(Color(nsColor: .windowBackgroundColor))

        renderView(AnyView(content), proposedWidth: 1_200, to: path)
    }

    private static func renderView(_ rootView: AnyView, proposedWidth: CGFloat, to path: String) {
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(x: 0, y: 0, width: proposedWidth, height: 720)
        hostingView.layoutSubtreeIfNeeded()

        let fittingHeight = hostingView.fittingSize.height
        hostingView.frame = NSRect(x: 0, y: 0, width: proposedWidth, height: fittingHeight)

        let window = NSWindow(
            contentRect: hostingView.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hostingView
        window.setFrameOrigin(NSPoint(x: -2000, y: -2000))
        window.orderBack(nil)

        RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        hostingView.layoutSubtreeIfNeeded()
        hostingView.displayIfNeeded()

        guard let representation = hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds) else {
            return
        }
        hostingView.cacheDisplay(in: hostingView.bounds, to: representation)

        guard let data = representation.representation(using: .png, properties: [:]) else {
            return
        }
        try? data.write(to: URL(fileURLWithPath: path))
    }
}
