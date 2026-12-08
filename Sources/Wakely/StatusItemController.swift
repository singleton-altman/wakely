import AppKit
import Combine
import SwiftUI

@MainActor
final class StatusItemController: NSObject {
    private let controller: AwakeController
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let steamView = PassthroughImageView()
    private var panelHostingController: NSHostingController<PanelView>?
    private var cancellables = Set<AnyCancellable>()
    private var lastDecorations: CupDecorations?
    private var lastShowsSteam = false
    private var lastReduceMotion = false

    init(controller: AwakeController) {
        self.controller = controller
        self.statusItem = NSStatusBar.system.statusItem(withLength: 24)
        super.init()

        configureStatusItem()
        configurePopover()

        sync(force: true)
        observeController()

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(accessibilityDisplayOptionsChanged),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
    }

    func stop() {
        stopSteamAnimation()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    func showPanel() {
        guard let button = statusItem.button, !popover.isShown else { return }
        NSApplication.shared.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func snapshotButton(to path: String) {
        guard let button = statusItem.button else { return }
        button.layoutSubtreeIfNeeded()
        guard let representation = button.bitmapImageRepForCachingDisplay(in: button.bounds) else {
            return
        }
        button.cacheDisplay(in: button.bounds, to: representation)
        guard let data = representation.representation(using: .png, properties: [:]) else {
            return
        }
        try? data.write(to: URL(fileURLWithPath: path))
    }

    private var currentDecorations: CupDecorations {
        CupDecorations(
            active: controller.isActive,
            lidded: controller.isActive && controller.closedDisplayOn,
            timed: controller.isActive && controller.endDate != nil,
            displayOn: controller.isActive && controller.keepDisplayOn
        )
    }

    private var showsSteam: Bool {
        controller.isActive && !controller.closedDisplayOn
    }

    private var statusDescription: String {
        guard controller.isActive else { return "待机" }

        var parts = [controller.endDate == nil ? "保持中" : "定时保持中"]
        if controller.keepDisplayOn {
            parts.append("屏幕常亮")
        }
        if controller.closedDisplayOn {
            parts.append("合盖运行")
        }
        return parts.joined(separator: " · ")
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.image = CoffeeIconAssets.shared.cup(for: CupDecorations())
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.target = self
        button.action = #selector(togglePopover)
        button.sendAction(on: [.leftMouseUp])
        button.toolTip = "Wakely · 待机"

        steamView.image = CoffeeIconAssets.shared.steamOverlay
        steamView.imageScaling = .scaleProportionallyDown
        steamView.imageAlignment = .alignCenter
        steamView.wantsLayer = true
        steamView.isHidden = true
        button.addSubview(steamView)

        DispatchQueue.main.async { [weak self] in
            self?.updateSteamViewFrame()
        }
    }

    private func configurePopover() {
        let hostingController = NSHostingController(rootView: PanelView(controller: controller))
        hostingController.sizingOptions = [.preferredContentSize]
        panelHostingController = hostingController
        popover.contentViewController = hostingController
        popover.behavior = .transient
        popover.animates = true

        let fittingSize = hostingController.sizeThatFits(
            in: NSSize(width: 340, height: CGFloat.greatestFiniteMagnitude)
        )
        popover.contentSize = NSSize(
            width: 340,
            height: fittingSize.height > 100 ? fittingSize.height : 334
        )
    }

    private func observeController() {
        controller.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.sync()
                }
            }
            .store(in: &cancellables)
    }

    @objc private func accessibilityDisplayOptionsChanged() {
        sync()
    }

    private func sync(force: Bool = false) {
        let decorations = currentDecorations
        let steam = showsSteam
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if force
            || decorations != lastDecorations
            || steam != lastShowsSteam
            || reduceMotion != lastReduceMotion {
            lastDecorations = decorations
            lastShowsSteam = steam
            lastReduceMotion = reduceMotion
            updateIcon(decorations: decorations, showsSteam: steam)
        }

        resizePopoverIfNeeded()
    }

    private func updateIcon(decorations: CupDecorations, showsSteam: Bool) {
        guard let button = statusItem.button else { return }

        button.image = CoffeeIconAssets.shared.cup(for: decorations)
        button.toolTip = "Wakely · \(statusDescription)"
        button.setAccessibilityLabel("Wakely：\(statusDescription)")

        if showsSteam {
            steamView.isHidden = false
            steamView.image = CoffeeIconAssets.shared.steamOverlay
            if lastReduceMotion {
                stopSteamAnimation()
            } else {
                startSteamAnimation()
            }
        } else {
            stopSteamAnimation()
            steamView.isHidden = true
        }

        updateSteamViewFrame()
    }

    private func startSteamAnimation() {
        guard let layer = steamView.layer else { return }
        layer.removeAllAnimations()

        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 0.45
        opacity.toValue = 1.0
        opacity.duration = 1.6
        opacity.autoreverses = true
        opacity.repeatCount = .infinity
        opacity.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(opacity, forKey: "steam.opacity")

        let rise = CABasicAnimation(keyPath: "transform.translation.y")
        rise.fromValue = -0.7
        rise.toValue = 0.9
        rise.duration = 2.1
        rise.autoreverses = true
        rise.repeatCount = .infinity
        rise.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(rise, forKey: "steam.rise")
    }

    private func stopSteamAnimation() {
        steamView.layer?.removeAllAnimations()
    }

    private func updateSteamViewFrame() {
        guard let button = statusItem.button else { return }
        button.layoutSubtreeIfNeeded()

        let iconSize = CoffeeIconAssets.iconSize
        let fallbackRect = NSRect(
            x: (button.bounds.width - iconSize) / 2,
            y: (button.bounds.height - iconSize) / 2,
            width: iconSize,
            height: iconSize
        )
        let imageRect = button.cell?.imageRect(forBounds: button.bounds) ?? fallbackRect

        let side: CGFloat
        if imageRect.width > 1, imageRect.height > 1 {
            side = min(iconSize, max(8, min(imageRect.width, imageRect.height)))
        } else {
            side = iconSize
        }

        steamView.frame = NSRect(
            x: imageRect.midX - side / 2,
            y: imageRect.midY - side / 2,
            width: side,
            height: side
        )
    }

    private func resizePopoverIfNeeded() {
        guard popover.isShown,
              let hostingController = panelHostingController else {
            return
        }

        let fitted = hostingController.sizeThatFits(
            in: NSSize(width: 340, height: CGFloat.greatestFiniteMagnitude)
        )
        guard fitted.height > 100 else { return }

        if abs(popover.contentSize.height - fitted.height) > 1 {
            popover.contentSize = NSSize(width: 340, height: fitted.height)
        }
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
            return
        }

        NSApplication.shared.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}

private final class PassthroughImageView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
