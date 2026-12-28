import AppKit
import ApplicationServices
import Combine

enum MonitorStatus: Equatable {
    case running, paused, permissionRequired, unavailable, preview
}

/// 应用的组装点：界面修改设置，由这里交给存储和后续的滚动服务。
@MainActor
final class AppState: ObservableObject {
    @Published private(set) var settings: ScrollSettings {
        didSet {
            if !isPreview { store.save(settings) }
            monitor.update(settings: settings)
            refresh()
        }
    }

    @Published private(set) var status: MonitorStatus = .permissionRequired

    @Published private(set) var loginItemStatus: LoginItemStatus = .notRegistered
    @Published private(set) var loginItemError: String?

    private let loginItemService: LoginItemService
    private let store: SettingsStore
    private let monitor = ScrollEventMonitor()
    private var healthTimer: Timer?
    let isPreview: Bool

    /// 开关反映实际运行状态，避免缺少权限时仍显示为已启用。
    var isScrollEnabled: Bool {
        settings.isEnabled && (status == .running || status == .preview)
    }

    func setScrollEnabled(_ enabled: Bool) {
        settings.isEnabled = enabled
        if enabled && status == .permissionRequired { requestAccessibility() }
    }

    init(store: SettingsStore = SettingsStore(), isPreview: Bool = false,
         loginItemService: LoginItemService = SystemLoginItemService()) {
        self.store = store
        self.loginItemService = loginItemService
        self.isPreview = isPreview
        self.settings = isPreview ? ScrollSettings() : store.load()
        monitor.update(settings: settings)
        if isPreview {
            status = .preview
        } else {
            refreshLoginItem()
        }
    }

    var isLaunchAtLoginEnabled: Bool { loginItemStatus.isRegistered }

    func setLaunchAtLogin(_ enabled: Bool) {
        if isPreview {
            loginItemStatus = enabled ? .enabled : .notRegistered
            return
        }
        refreshLoginItem()
        if loginItemError != nil { loginItemError = nil }
        guard enabled != isLaunchAtLoginEnabled else { return }

        do {
            if enabled {
                try loginItemService.register()
            } else {
                try loginItemService.unregister()
            }
            refreshLoginItem()
            if enabled && !loginItemStatus.isRegistered {
                loginItemError = "未能添加登录项，请重试"
            } else if !enabled && loginItemStatus.isRegistered {
                loginItemError = "未能移除登录项，请重试"
            }
        } catch {
            refreshLoginItem()
            loginItemError = enabled ? "未能添加登录项，请重试" : "未能移除登录项，请重试"
        }
    }

    func refreshLoginItem() {
        guard !isPreview else { return }
        let nextStatus = loginItemService.status
        if loginItemStatus != nextStatus {
            loginItemStatus = nextStatus
            if loginItemError != nil { loginItemError = nil }
        }
    }

    func openLoginItemSettings() {
        guard !isPreview else { return }
        loginItemService.openSystemSettings()
    }

    func start() {
        guard !isPreview, healthTimer == nil else { return }
        refresh()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        healthTimer = timer
    }

    func refresh() {
        guard !isPreview else { return }
        refreshLoginItem()
        let nextStatus: MonitorStatus
        if !settings.isEnabled {
            monitor.stop()
            nextStatus = .paused
        } else if !AXIsProcessTrusted() {
            monitor.stop()
            nextStatus = .permissionRequired
        } else {
            nextStatus = monitor.start() ? .running : .unavailable
        }
        if status != nextStatus { status = nextStatus }
    }

    func restart() {
        monitor.stop()
        refresh()
    }

    func stop() {
        healthTimer?.invalidate()
        healthTimer = nil
        monitor.stop()
    }

    func requestAccessibility() {
        guard !isPreview else { return }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        refresh()
    }
}
