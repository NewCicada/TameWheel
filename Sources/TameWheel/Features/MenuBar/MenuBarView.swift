import SwiftUI

struct MenuBarView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                rowIcon("computermouse.fill")

                VStack(alignment: .leading, spacing: 3) {
                    Text("小滚轮")
                        .font(.system(size: 13, weight: .semibold))
                    if let hint {
                        Text(hint)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 12)

                Toggle("鼠标滚轮", isOn: Binding(
                    get: { state.isScrollEnabled },
                    set: { state.setScrollEnabled($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.large)
                .accessibilityIdentifier("mouseScrolling")
                .accessibilityHint(hint ?? "开启鼠标反向匀速滚动，触控板保持原样")
            }
            .frame(minHeight: 24)

            Divider()

            HStack(spacing: 8) {
                rowIcon("power")

                VStack(alignment: .leading, spacing: 3) {
                    Text("开机自动启动")
                        .font(.system(size: 13, weight: .regular))
                    if let error = state.loginItemError {
                        Text(error)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if state.loginItemStatus == .requiresApproval {
                        Button("待批准 · 打开系统设置") {
                            state.openLoginItemSettings()
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                        .fixedSize(horizontal: false, vertical: true)
                    } else if state.loginItemStatus == .unavailable {
                        Text("请从应用程序打开")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 12)

                Toggle("开机自动启动", isOn: Binding(
                    get: { state.isLaunchAtLoginEnabled },
                    set: { state.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.large)
                .accessibilityIdentifier("launchAtLogin")
                .accessibilityHint(state.loginItemStatus == .requiresApproval
                    ? "已注册，尚需在系统设置中允许；关闭可取消登录项"
                    : "开启后，登录 macOS 时自动启动小滚轮")
            }
            .frame(minHeight: 24)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: 220)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func rowIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 16, weight: .regular))
            .frame(width: 20)
            .accessibilityHidden(true)
    }

    private var hint: String? {
        switch state.status {
        case .permissionRequired: return "需要辅助功能权限"
        case .unavailable: return "开启以重新连接"
        case .running, .paused, .preview: return nil
        }
    }
}
