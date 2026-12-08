import AppKit
import Foundation

enum ClosedDisplayHelper {
    static let label = "com.junchen.wakely.watchdog"
    static let helperPath = "/Library/PrivilegedHelperTools/\(label).sh"
    static let plistPath = "/Library/LaunchDaemons/\(label).plist"

    static var applicationSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Wakely", isDirectory: true)
    }

    static var stateFileURL: URL {
        applicationSupportDirectory.appendingPathComponent("closed-display.state")
    }

    static var installDirectory: URL {
        applicationSupportDirectory.appendingPathComponent("Helper", isDirectory: true)
    }

    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: plistPath)
            && FileManager.default.fileExists(atPath: helperPath)
    }

    static var executablePath: String {
        Bundle.main.executableURL?.resolvingSymlinksInPath().path
            ?? CommandLine.arguments[0]
    }

    static func writeState(enabled: Bool) {
        let directory = applicationSupportDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        guard enabled else {
            try? Data("0".utf8).write(to: stateFileURL, options: .atomic)
            return
        }

        let pid = ProcessInfo.processInfo.processIdentifier
        let payload = "\(pid) 1 \(executablePath)\n"
        try? Data(payload.utf8).write(to: stateFileURL, options: .atomic)
    }

    static func install() throws {
        let fileManager = FileManager.default
        let directory = installDirectory
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        let helperURL = directory.appendingPathComponent("watchdog.sh")
        let plistURL = directory.appendingPathComponent("\(label).plist")
        try helperScript.write(to: helperURL, atomically: true, encoding: .utf8)
        try launchDaemonPlist.write(to: plistURL, atomically: true, encoding: .utf8)

        let commands = [
            "/bin/mkdir -p /Library/PrivilegedHelperTools",
            "/usr/bin/install -m 755 -o root -g wheel \(shellQuote(helperURL.path)) \(shellQuote(helperPath))",
            "/usr/bin/install -m 644 -o root -g wheel \(shellQuote(plistURL.path)) \(shellQuote(plistPath))",
            "/usr/bin/pmset -a disablesleep 0",
            "/bin/launchctl bootout system \(shellQuote(plistPath)) >/dev/null 2>&1 || true",
            "/bin/launchctl bootstrap system \(shellQuote(plistPath))",
            "/bin/launchctl enable system/\(label)"
        ]

        try runAsAdministrator(commands.joined(separator: "; "))
        try? fileManager.removeItem(at: directory)
    }

    static func uninstall() throws {
        writeState(enabled: false)

        let commands = [
            "/bin/launchctl bootout system \(shellQuote(plistPath)) >/dev/null 2>&1 || true",
            "/bin/rm -f \(shellQuote(plistPath)) \(shellQuote(helperPath))",
            "/usr/bin/pmset -a disablesleep 0"
        ]

        try runAsAdministrator(commands.joined(separator: "; "))
    }

    static func sleepDisabled() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return false
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(decoding: data, as: UTF8.self)

        return output.split(separator: "\n").contains { line in
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            return parts.count >= 2 && parts[0] == "SleepDisabled" && parts[1] == "1"
        }
    }

    private static func runAsAdministrator(_ command: String) throws {
        let escaped = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with administrator privileges"

        guard let script = NSAppleScript(source: source) else {
            throw HelperError.appleScriptUnavailable
        }

        var errorInfo: NSDictionary?
        script.executeAndReturnError(&errorInfo)

        if let errorInfo {
            let code = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
            let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "未知错误"
            if code == -128 {
                throw HelperError.cancelled
            }
            throw HelperError.scriptFailed(message)
        }
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    enum HelperError: LocalizedError {
        case appleScriptUnavailable
        case cancelled
        case scriptFailed(String)

        var errorDescription: String? {
            switch self {
            case .appleScriptUnavailable:
                return "无法启动系统授权对话框。"
            case .cancelled:
                return "已取消管理员授权，合盖继续运行没有开启。"
            case .scriptFailed(let message):
                return message
            }
        }
    }

    private static var helperScript: String {
        """
        #!/bin/sh
        STATE_FILE=\(shellQuote(stateFileURL.path))
        LAST="unknown"

        while true; do
            DESIRED=0
            if [ -f "$STATE_FILE" ]; then
                PID=""
                FLAG=""
                EXE=""
                read -r PID FLAG EXE < "$STATE_FILE" 2>/dev/null
                case "$PID" in
                    ''|*[!0-9]*) PID=0 ;;
                esac
                if [ "$FLAG" = "1" ] && [ "$PID" -gt 0 ] && [ -n "$EXE" ]; then
                    CMD=$(/bin/ps -p "$PID" -o command= 2>/dev/null)
                    case "$CMD" in
                        "$EXE"|"$EXE "*) DESIRED=1 ;;
                    esac
                fi
            fi

            if [ "$DESIRED" != "$LAST" ]; then
                /usr/bin/pmset -a disablesleep "$DESIRED" >/dev/null 2>&1
                LAST="$DESIRED"
            fi

            /bin/sleep 1
        done
        """
    }

    private static var launchDaemonPlist: String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>\(label)</string>
            <key>ProgramArguments</key>
            <array>
                <string>/bin/sh</string>
                <string>\(helperPath)</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>KeepAlive</key>
            <true/>
            <key>ThrottleInterval</key>
            <integer>2</integer>
        </dict>
        </plist>
        """
    }
}
