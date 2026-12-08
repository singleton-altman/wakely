import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AwakeController.shared.applicationDidLaunch()

        if CommandLine.arguments.contains("--dark") {
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }

        if CommandLine.arguments.contains("--display") {
            AwakeController.shared.keepDisplayOn = true
        }

        if CommandLine.arguments.contains("--start") {
            AwakeController.shared.start()
        }

        if let index = CommandLine.arguments.firstIndex(of: "--snapshot-settings") {
            let path = CommandLine.arguments.indices.contains(index + 1)
                ? CommandLine.arguments[index + 1]
                : "/tmp/wakely-settings.png"
            SnapshotRenderer.renderSettings(controller: AwakeController.shared, to: path)
            AwakeController.shared.prepareForTermination()
            NSApplication.shared.terminate(nil)
            return
        }

        if let index = CommandLine.arguments.firstIndex(of: "--snapshot-icon") {
            let path = CommandLine.arguments.indices.contains(index + 1)
                ? CommandLine.arguments[index + 1]
                : "/tmp/wakely-icon.png"
            SnapshotRenderer.renderCoffeeFrames(to: path)
            AwakeController.shared.prepareForTermination()
            NSApplication.shared.terminate(nil)
            return
        }

        if let index = CommandLine.arguments.firstIndex(of: "--snapshot") {
            let path = CommandLine.arguments.indices.contains(index + 1)
                ? CommandLine.arguments[index + 1]
                : "/tmp/wakely-panel.png"

            if CommandLine.arguments.contains("--active") {
                AwakeController.shared.select(duration: .hour1)
                AwakeController.shared.start()
            }

            SnapshotRenderer.render(controller: AwakeController.shared, to: path)
            AwakeController.shared.prepareForTermination()
            NSApplication.shared.terminate(nil)
            return
        }

        if CommandLine.arguments.contains("--preview") {
            PreviewWindow.show(controller: AwakeController.shared)
            return
        }

        if CommandLine.arguments.contains("--settings") {
            SettingsWindowController.shared.show(controller: AwakeController.shared)
            return
        }

        let statusController = StatusItemController(controller: AwakeController.shared)
        statusItemController = statusController

        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                statusController.showPanel()
            }
        }

        if let index = CommandLine.arguments.firstIndex(of: "--snapshot-statusitem") {
            let path = CommandLine.arguments.indices.contains(index + 1)
                ? CommandLine.arguments[index + 1]
                : "/tmp/wakely-statusitem.png"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                statusController.snapshotButton(to: path)
                AwakeController.shared.prepareForTermination()
                NSApplication.shared.terminate(nil)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusItemController?.stop()
        AwakeController.shared.prepareForTermination()
    }
}
