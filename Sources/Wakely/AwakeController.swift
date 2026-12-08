import AppKit
import Combine
import Foundation
import IOKit.pwr_mgt
import ServiceManagement

@MainActor
final class AwakeController: ObservableObject {
    static let shared = AwakeController()

    enum Duration: String, CaseIterable, Identifiable {
        case indefinite
        case minutes30
        case hour1
        case hours2
        case hours4
        case hours8

        var id: String { rawValue }

        var title: String {
            switch self {
            case .indefinite: return "不限时"
            case .minutes30: return "30 分钟"
            case .hour1: return "1 小时"
            case .hours2: return "2 小时"
            case .hours4: return "4 小时"
            case .hours8: return "8 小时"
            }
        }

        var compactTitle: String {
            switch self {
            case .indefinite: return "∞"
            case .minutes30: return "30m"
            case .hour1: return "1h"
            case .hours2: return "2h"
            case .hours4: return "4h"
            case .hours8: return "8h"
            }
        }

        var seconds: TimeInterval? {
            switch self {
            case .indefinite: return nil
            case .minutes30: return 30 * 60
            case .hour1: return 60 * 60
            case .hours2: return 2 * 60 * 60
            case .hours4: return 4 * 60 * 60
            case .hours8: return 8 * 60 * 60
            }
        }
    }

    @Published private(set) var isActive = false
    @Published private(set) var endDate: Date?
    @Published private(set) var now = Date()
    @Published var keepDisplayOn: Bool {
        didSet {
            UserDefaults.standard.set(keepDisplayOn, forKey: Keys.keepDisplayOn)
            refreshDisplayAssertion()
        }
    }
    @Published private(set) var closedDisplayOn = false
    @Published private(set) var onACPower = PowerSource.isOnACPower()
    @Published private(set) var sleepDisabled = false
    @Published private(set) var helperInstalled = ClosedDisplayHelper.isInstalled
    @Published private(set) var launchAtLogin = false
    @Published private(set) var launchAtLoginNeedsApproval = false
    @Published private(set) var duration: Duration
    @Published private(set) var warning: String?

    let isMacBook = PowerSource.isMacBook

    private var systemAssertionID: IOPMAssertionID = 0
    private var displayAssertionID: IOPMAssertionID = 0
    private var cancellables = Set<AnyCancellable>()
    private var heartbeatCount = 0
    private var closedDisplayEnabledAt: Date?
    private var isTerminating = false
    private var didLaunch = false

    private enum Keys {
        static let keepDisplayOn = "keepDisplayOn"
        static let duration = "duration"
    }

    private init() {
        let defaults = UserDefaults.standard
        keepDisplayOn = defaults.bool(forKey: Keys.keepDisplayOn)
        duration = Duration(rawValue: defaults.string(forKey: Keys.duration) ?? "") ?? .indefinite

        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        launchAtLoginNeedsApproval = status == .requiresApproval
    }

    var remainingSeconds: Int? {
        guard isActive, let endDate else { return nil }
        return max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
    }

    var remainingText: String {
        guard let remainingSeconds else { return "不限时" }
        let hours = remainingSeconds / 3600
        let minutes = (remainingSeconds % 3600) / 60
        let seconds = remainingSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var primarySubtitle: String {
        guard isActive else {
            return "阻止空闲休眠，随时可停"
        }
        if closedDisplayOn {
            return sleepDisabled ? "系统与合盖睡眠均已阻止" : "正在应用合盖保活…"
        }
        if keepDisplayOn {
            return "系统和屏幕都保持唤醒"
        }
        return "屏幕可休眠，任务继续运行"
    }

    var closedDisplaySubtitle: String {
        guard isMacBook else { return "" }
        if !isActive {
            return "先开始保持清醒"
        }
        if !onACPower {
            return "需要接通电源"
        }
        if closedDisplayOn {
            return sleepDisabled ? "已生效 · 合盖后继续运行" : "正在应用系统设置…"
        }
        return helperInstalled ? "合盖后屏幕熄灭，任务继续" : "首次使用需安装后台助手"
    }

    func applicationDidLaunch() {
        guard !didLaunch else { return }
        didLaunch = true

        ClosedDisplayHelper.writeState(enabled: false)
        helperInstalled = ClosedDisplayHelper.isInstalled
        onACPower = PowerSource.isOnACPower()
        refreshLaunchAtLogin()

        Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.heartbeat()
            }
            .store(in: &cancellables)
    }

    func toggle() {
        isActive ? stop() : start()
    }

    func start() {
        guard !isActive else { return }

        let assertion = createAssertion(
            type: kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            name: "Wakely is keeping the Mac awake"
        )
        guard assertion != 0 else {
            presentError("无法阻止系统休眠", "系统没有接受 Wakely 的电源断言，请稍后再试。")
            return
        }

        systemAssertionID = assertion
        isActive = true
        endDate = duration.seconds.map { Date().addingTimeInterval($0) }
        now = Date()
        warning = nil
        refreshDisplayAssertion()
    }

    func stop() {
        guard isActive else { return }

        if closedDisplayOn {
            setClosedDisplay(false)
        }
        releaseAssertions()
        isActive = false
        endDate = nil
        warning = nil
    }

    func select(duration newDuration: Duration) {
        duration = newDuration
        UserDefaults.standard.set(newDuration.rawValue, forKey: Keys.duration)

        guard isActive else { return }
        endDate = newDuration.seconds.map { Date().addingTimeInterval($0) }
        now = Date()
    }

    func requestClosedDisplay(_ enabled: Bool) {
        guard isMacBook else { return }

        guard enabled else {
            setClosedDisplay(false)
            warning = nil
            return
        }

        guard isActive else {
            warning = "请先开始保持清醒。"
            return
        }

        guard onACPower else {
            warning = "合盖继续运行需要接通电源。"
            return
        }

        if !helperInstalled {
            guard confirmHelperInstallation() else { return }
            do {
                try ClosedDisplayHelper.install()
                helperInstalled = true
                ClosedDisplayHelper.writeState(enabled: false)
            } catch {
                if let helperError = error as? ClosedDisplayHelper.HelperError,
                   case .cancelled = helperError {
                    warning = helperError.errorDescription
                } else {
                    presentError("无法安装合盖助手", error.localizedDescription)
                }
                return
            }
        }

        warning = nil
        setClosedDisplay(true)
    }

    func installHelperFromSettings() {
        guard !helperInstalled else { return }
        guard confirmHelperInstallation() else { return }

        do {
            try ClosedDisplayHelper.install()
            helperInstalled = true
            ClosedDisplayHelper.writeState(enabled: false)
        } catch {
            if let helperError = error as? ClosedDisplayHelper.HelperError,
               case .cancelled = helperError {
                return
            }
            presentError("无法安装合盖助手", error.localizedDescription)
        }
    }

    func uninstallHelper() {
        guard helperInstalled else { return }
        guard confirmUninstall() else { return }

        if closedDisplayOn {
            setClosedDisplay(false)
        }

        do {
            try ClosedDisplayHelper.uninstall()
            helperInstalled = false
            sleepDisabled = false
            warning = nil
        } catch {
            if let helperError = error as? ClosedDisplayHelper.HelperError,
               case .cancelled = helperError {
                return
            }
            presentError("无法卸载合盖助手", error.localizedDescription)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            presentError(
                "无法更新登录项",
                "请先将 Wakely 放入“应用程序”文件夹，然后再试。\n\n\(error.localizedDescription)"
            )
        }
        refreshLaunchAtLogin()
    }

    func prepareForTermination() {
        guard !isTerminating else { return }
        isTerminating = true

        if closedDisplayOn {
            ClosedDisplayHelper.writeState(enabled: false)
        }
        releaseAssertions()
        cancellables.removeAll()
    }

    private func heartbeat() {
        heartbeatCount &+= 1

        if isActive {
            now = Date()
            if let endDate, now >= endDate {
                stop()
                return
            }
        }

        if heartbeatCount % 15 == 0 {
            refreshPowerState()
        }

        if closedDisplayOn, heartbeatCount % 3 == 0 {
            let disabled = ClosedDisplayHelper.sleepDisabled()
            if disabled != sleepDisabled {
                sleepDisabled = disabled
            }
            if disabled {
                return
            }
            if let enabledAt = closedDisplayEnabledAt,
               Date().timeIntervalSince(enabledAt) > 6 {
                warning = "合盖助手没有生效，请到设置中重新安装。"
            }
        }
    }

    private func refreshPowerState() {
        let acPower = PowerSource.isOnACPower()
        if acPower != onACPower {
            onACPower = acPower
        }

        helperInstalled = ClosedDisplayHelper.isInstalled

        guard isActive else { return }

        if !acPower, closedDisplayOn {
            setClosedDisplay(false)
            warning = "已切换为电池供电，合盖继续运行已自动关闭。"
        } else if !helperInstalled, closedDisplayOn {
            setClosedDisplay(false)
            warning = "合盖助手已被移除，合盖继续运行已关闭。"
        }
    }

    private func setClosedDisplay(_ enabled: Bool) {
        guard closedDisplayOn != enabled else { return }

        closedDisplayOn = enabled
        ClosedDisplayHelper.writeState(enabled: enabled)

        if enabled {
            sleepDisabled = false
            closedDisplayEnabledAt = Date()

            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self, self.closedDisplayOn else { return }
                self.sleepDisabled = ClosedDisplayHelper.sleepDisabled()
            }
        } else {
            closedDisplayEnabledAt = nil
            sleepDisabled = false
        }
    }

    private func refreshDisplayAssertion() {
        if isActive, keepDisplayOn {
            guard displayAssertionID == 0 else { return }
            displayAssertionID = createAssertion(
                type: kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                name: "Wakely is keeping the display awake"
            )
        } else if displayAssertionID != 0 {
            IOPMAssertionRelease(displayAssertionID)
            displayAssertionID = 0
        }
    }

    private func createAssertion(type: CFString, name: String) -> IOPMAssertionID {
        var assertionID: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            type,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            name as CFString,
            &assertionID
        )
        return result == kIOReturnSuccess ? assertionID : 0
    }

    private func releaseAssertions() {
        if systemAssertionID != 0 {
            IOPMAssertionRelease(systemAssertionID)
            systemAssertionID = 0
        }
        if displayAssertionID != 0 {
            IOPMAssertionRelease(displayAssertionID)
            displayAssertionID = 0
        }
    }

    private func refreshLaunchAtLogin() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        launchAtLoginNeedsApproval = status == .requiresApproval
    }

    private func confirmHelperInstallation() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "安装合盖保活助手？"
        alert.informativeText = """
        Wakely 需要在系统中安装一个后台助手，用来在合盖时关闭 macOS 的睡眠保护。

        安装需要输入一次管理员密码。助手只在 Wakely 运行且你开启该功能时生效；关闭功能、退出 App 或 App 异常退出后，会自动恢复系统原本的合盖睡眠行为。
        """
        alert.addButton(withTitle: "安装并开启")
        alert.addButton(withTitle: "取消")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func confirmUninstall() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "卸载合盖保活助手？"
        alert.informativeText = "卸载后会立即恢复 macOS 的合盖睡眠行为。之后仍然可以重新安装。"
        alert.addButton(withTitle: "卸载")
        alert.addButton(withTitle: "取消")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func presentError(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}
