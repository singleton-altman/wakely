import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: AwakeController

    var body: some View {
        Form {
            Section("通用") {
                Toggle(
                    "登录时自动启动",
                    isOn: Binding(
                        get: { controller.launchAtLogin },
                        set: { controller.setLaunchAtLogin($0) }
                    )
                )

                if controller.launchAtLoginNeedsApproval {
                    Label("等待系统在“登录项”中批准", systemImage: "hourglass")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                LabeledContent("默认时长", value: controller.duration.title)
            }

            if controller.isMacBook {
                Section("合盖继续运行") {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(controller.helperInstalled ? "后台助手已安装" : "后台助手未安装")
                                .font(.system(size: 13, weight: .medium))
                            Text("助手只在合盖保活开启时修改系统睡眠设置，App 退出或异常结束后会自动恢复。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        if controller.helperInstalled {
                            Button("卸载") {
                                controller.uninstallHelper()
                            }
                        } else {
                            Button("安装") {
                                controller.installHelperFromSettings()
                            }
                        }
                    }

                    Text("合盖保活需要接通电源。合盖后屏幕会关闭，但系统和任务会继续运行。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("关于") {
                LabeledContent("版本", value: appVersion)
                Text("Wakely 使用 IOKit 电源断言阻止空闲休眠。合盖保活由本地后台助手调用 pmset 实现，不联网、不上传数据。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 440)
        .padding(.vertical, 6)
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "dev"
        return "\(version) (\(build))"
    }
}
