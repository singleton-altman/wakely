# Wakely

A native macOS menu bar app that keeps your Mac awake.

一个原生 macOS 菜单栏小工具，灵感来自 Amphetamine。用来阻止 Mac 空闲休眠，并在合盖时继续运行任务。

![Wakely 面板](docs/panel-light.png)

![菜单栏状态杯](docs/status-cups.png)

## 下载安装

从 [GitHub Releases](https://github.com/singleton-altman/wakely/releases/latest) 下载最新的
`Wakely-1.0.2-macOS-arm64.zip`，解压后把 `Wakely.app` 拖到 `/Applications`。

当前发布包使用本机 ad-hoc 签名，未做 Apple 公证。首次打开如果被 Gatekeeper 拦截，请右键选择“打开”，或执行：

```bash
xattr -dr com.apple.quarantine /Applications/Wakely.app
```

## 功能

- 菜单栏一键保持清醒，支持不限时和 30 分钟到 8 小时的定时会话
- 可选择是否同时保持屏幕常亮
- 菜单栏只显示图标，用不同配色的咖啡杯区分配置：冷蓝空杯待机、暖橙冒汽杯保持中、青色时钟杯定时、金色太阳杯屏幕常亮、紫色带盖杯合盖运行
- 运行中蒸汽轻微上浮、明暗呼吸；系统开启“减少动态效果”时自动静止
- 合盖继续运行：合盖后屏幕关闭，系统和任务继续
- 合盖保活自动跟随电源状态，使用电池时自动关闭
- 登录时自动启动
- 纯本地运行，不联网、无遥测

## 构建与运行

```bash
./build.sh
open dist/Wakely.app
```

建议把 `dist/Wakely.app` 拖到 `/Applications`，否则“登录时自动启动”可能无法注册。

## 合盖保活是怎么做的

macOS 没有公开 API 可以阻止合盖睡眠，需要把系统设置 `SleepDisabled` 打开，也就是执行：

```bash
sudo pmset -a disablesleep 1
```

Wakely 第一次开启“合盖继续运行”时，会请求一次管理员授权，安装两个系统文件：

- `/Library/PrivilegedHelperTools/com.junchen.wakely.watchdog.sh`
- `/Library/LaunchDaemons/com.junchen.wakely.watchdog.plist`

这个后台助手只做一件事：读取当前用户的
`~/Library/Application Support/Wakely/closed-display.state`，在 Wakely 存活且功能开启时把 `disablesleep` 设为 `1`，否则设回 `0`。

因此：

- App 正常退出、崩溃或被强制结束时，合盖睡眠会自动恢复
- 使用电池供电时，合盖保活会自动关闭
- 可在 App 设置中一键卸载助手并立即恢复系统设置

助手是一个 root 权限的 shell 脚本，只调用 `/usr/bin/pmset`，不联网，也不接受其他命令。源码在 `Sources/Wakely/ClosedDisplayHelper.swift` 中，可自行审计。

如果 App 已被删除、来不及用设置里的卸载按钮，可以手动清理：

```bash
sudo launchctl bootout system /Library/LaunchDaemons/com.junchen.wakely.watchdog.plist
sudo rm -f /Library/LaunchDaemons/com.junchen.wakely.watchdog.plist
sudo rm -f /Library/PrivilegedHelperTools/com.junchen.wakely.watchdog.sh
sudo pmset -a disablesleep 0
```

## 注意事项

- 合盖运行时散热口被遮挡，不要把合盖运行的 MacBook 放进包里；请放在硬质桌面或散热架上
- 合盖后屏幕仍会关闭，这是正常行为；系统、下载、编译、SSH 等任务会继续
- 系统级“睡眠”菜单命令仍会立即休眠，合盖保活只改变合盖行为
- 合盖保活面向 MacBook；台式 Mac 会隐藏该选项
- 仅支持 macOS 14 及以上，当前构建为本机架构（Apple Silicon）

## 开发

```bash
swift build
swift run Wakely --preview   # 以普通窗口预览面板，方便调 UI
swift run Wakely --settings  # 直接打开设置窗口
./build.sh debug
./Tools/make_icon.sh          # 重新生成 App 图标
```

项目没有第三方依赖，使用 SwiftUI + AppKit + IOKit 实现。
