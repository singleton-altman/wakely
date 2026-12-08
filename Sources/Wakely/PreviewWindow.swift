import AppKit
import SwiftUI

@MainActor
enum PreviewWindow {
    private static var window: NSWindow?

    static func show(controller: AwakeController) {
        let rootView = PanelView(controller: controller, isPreview: true)
            .frame(width: 340)

        let hostingController = NSHostingController(rootView: rootView)
        hostingController.sizingOptions = [.preferredContentSize]

        let window = NSWindow(contentViewController: hostingController)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.setContentSize(NSSize(width: 340, height: 440))
        window.center()
        window.makeKeyAndOrderFront(nil)

        NSApplication.shared.activate(ignoringOtherApps: true)
        Self.window = window
    }
}
