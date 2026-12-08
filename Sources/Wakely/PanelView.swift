import AppKit
import SwiftUI

struct PanelView: View {
    @ObservedObject var controller: AwakeController
    var isPreview = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            primaryButton
            durationPicker

            Divider()
                .opacity(0.5)

            toggles

            if let warning = controller.warning {
                warningBanner(warning)
            }

            footer
        }
        .padding(16)
        .frame(width: 340)
        .background(isPreview ? Color(nsColor: .windowBackgroundColor) : Color.clear)
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.63, blue: 0.24), Color(red: 0.96, green: 0.35, blue: 0.30)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 30, height: 30)

                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Wakely")
                    .font(.system(size: 14, weight: .semibold))
                Text(controller.isActive ? "正在阻止系统休眠" : "让 Mac 保持清醒")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()
            powerBadge
        }
    }

    private var powerBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: controller.onACPower ? "bolt.fill" : "battery.75percent")
                .font(.system(size: 9, weight: .semibold))
            Text(controller.onACPower ? "电源" : "电池")
                .font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(controller.onACPower ? Color.green : Color.orange)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill((controller.onACPower ? Color.green : Color.orange).opacity(0.12))
        )
    }

    private var primaryButton: some View {
        Button {
            controller.toggle()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(controller.isActive ? Color.white.opacity(0.18) : Color.primary.opacity(0.06))
                        .frame(width: 40, height: 40)

                    Image(systemName: controller.isActive ? "cup.and.saucer.fill" : "play.fill")
                        .font(.system(size: controller.isActive ? 17 : 15, weight: .semibold))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(controller.isActive ? "停止保持清醒" : "开始保持清醒")
                        .font(.system(size: 14, weight: .semibold))
                    Text(controller.primarySubtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(controller.isActive ? Color.white.opacity(0.78) : Color.secondary)
                }

                Spacer(minLength: 8)

                if controller.isActive {
                    Text(controller.remainingText)
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.92))
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity)
            .foregroundStyle(controller.isActive ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(primaryFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(controller.isActive ? 0.14 : 0), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var primaryFill: LinearGradient {
        if controller.isActive {
            return LinearGradient(
                colors: [Color(red: 1.0, green: 0.60, blue: 0.20), Color(red: 0.95, green: 0.32, blue: 0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [Color.primary.opacity(0.07), Color.primary.opacity(0.04)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var durationPicker: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("时长")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 4) {
                ForEach(AwakeController.Duration.allCases) { option in
                    Button {
                        controller.select(duration: option)
                    } label: {
                        Text(option.compactTitle)
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(controller.duration == option ? Color.primary.opacity(0.12) : Color.clear)
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        controller.duration == option
                                            ? Color.primary.opacity(0.16)
                                            : Color.primary.opacity(0.06),
                                        lineWidth: 1
                                    )
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(controller.duration == option ? Color.primary : Color.secondary)
                    .help(option.title)
                }
            }
        }
    }

    private var toggles: some View {
        VStack(spacing: 9) {
            settingRow(
                icon: "sun.max.fill",
                title: "保持屏幕常亮",
                subtitle: "关闭时屏幕可正常变暗休眠",
                isOn: $controller.keepDisplayOn,
                disabled: false
            )

            if controller.isMacBook {
                settingRow(
                    icon: "laptopcomputer",
                    title: "合盖继续运行",
                    subtitle: controller.closedDisplaySubtitle,
                    isOn: Binding(
                        get: { controller.closedDisplayOn },
                        set: { controller.requestClosedDisplay($0) }
                    ),
                    disabled: !controller.isActive
                )
            }
        }
    }

    private func settingRow(
        icon: String,
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        disabled: Bool
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(controller.isActive ? Color.orange : Color.secondary)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(disabled)
        }
        .opacity(disabled ? 0.55 : 1)
        .contentShape(Rectangle())
    }

    private func warningBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10, weight: .semibold))
            Text(message)
                .font(.system(size: 10.5))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.orange)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.orange.opacity(0.10))
        )
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(controller.isActive ? "清醒会话进行中" : "Wakely")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)

            Spacer()

            Button {
                SettingsWindowController.shared.show(controller: controller)
            } label: {
                footerIcon("gearshape")
            }
            .buttonStyle(.plain)
            .help("设置")

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                footerIcon("power")
            }
            .buttonStyle(.plain)
            .help("退出 Wakely")
        }
    }

    private func footerIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 11, weight: .medium))
            .frame(width: 25, height: 25)
            .foregroundStyle(.secondary)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
