import Foundation
import Testing
@testable import TameWheel

private final class FakeLoginItemService: LoginItemService {
    var status: LoginItemStatus = .notRegistered
    var registrationResult: LoginItemStatus = .enabled
    var registrationCalls = 0
    var unregistrationCalls = 0
    var settingsCalls = 0
    var shouldFail = false

    func register() throws {
        registrationCalls += 1
        if shouldFail { throw TestError.failed }
        status = registrationResult
    }

    func unregister() throws {
        unregistrationCalls += 1
        if shouldFail { throw TestError.failed }
        status = .notRegistered
    }

    func openSystemSettings() { settingsCalls += 1 }

    private enum TestError: Error { case failed }
}

@MainActor
@Test func launchAtLoginIsOptInAndIndependentOfScrollSettings() {
    let service = FakeLoginItemService()
    let state = AppState(loginItemService: service)
    let initialSettings = state.settings.isEnabled
    #expect(!state.isLaunchAtLoginEnabled)
    #expect(service.registrationCalls == 0)

    state.setLaunchAtLogin(true)
    #expect(state.isLaunchAtLoginEnabled)
    #expect(state.loginItemStatus == .enabled)
    #expect(state.loginItemError == nil)
    state.setLaunchAtLogin(true)
    #expect(service.registrationCalls == 1)

    let reopened = AppState(loginItemService: service)
    #expect(reopened.isLaunchAtLoginEnabled)
    reopened.setLaunchAtLogin(false)
    #expect(!reopened.isLaunchAtLoginEnabled)
    #expect(service.unregistrationCalls == 1)
    #expect(reopened.settings.isEnabled == initialSettings)
}

@MainActor
@Test func launchAtLoginPendingApprovalCanBeCancelled() {
    let service = FakeLoginItemService()
    service.registrationResult = .requiresApproval
    let state = AppState(loginItemService: service)

    state.setLaunchAtLogin(true)
    #expect(state.loginItemStatus == .requiresApproval)
    #expect(state.isLaunchAtLoginEnabled)
    state.openLoginItemSettings()
    #expect(service.settingsCalls == 1)
    state.setLaunchAtLogin(false)
    #expect(state.loginItemStatus == .notRegistered)
    #expect(!state.isLaunchAtLoginEnabled)
}

@MainActor
@Test func launchAtLoginRefreshesExternalChangesWithoutReregistering() {
    let service = FakeLoginItemService()
    service.status = .enabled
    let state = AppState(loginItemService: service)
    #expect(state.isLaunchAtLoginEnabled)
    service.status = .requiresApproval
    state.refreshLoginItem()
    #expect(state.loginItemStatus == .requiresApproval)
    service.status = .notRegistered
    state.refreshLoginItem()
    #expect(!state.isLaunchAtLoginEnabled)
    #expect(service.registrationCalls == 0)
}

@MainActor
@Test func launchAtLoginFailureDoesNotFalselyChangeSwitch() {
    let service = FakeLoginItemService()
    service.shouldFail = true
    let state = AppState(loginItemService: service)
    state.setLaunchAtLogin(true)
    #expect(!state.isLaunchAtLoginEnabled)
    #expect(state.loginItemError != nil)

    service.shouldFail = false
    state.setLaunchAtLogin(true)
    #expect(state.isLaunchAtLoginEnabled)
    #expect(state.loginItemError == nil)

    service.shouldFail = true
    state.setLaunchAtLogin(false)
    #expect(state.isLaunchAtLoginEnabled)
    #expect(state.loginItemError != nil)
}

@MainActor
@Test func previewNeverChangesSystemLoginItems() {
    let service = FakeLoginItemService()
    service.status = .enabled
    let state = AppState(isPreview: true, loginItemService: service)
    #expect(!state.isLaunchAtLoginEnabled)
    state.setLaunchAtLogin(true)
    #expect(state.isLaunchAtLoginEnabled)
    state.openLoginItemSettings()
    state.setLaunchAtLogin(false)
    #expect(!state.isLaunchAtLoginEnabled)
    #expect(service.registrationCalls == 0)
    #expect(service.unregistrationCalls == 0)
    #expect(service.settingsCalls == 0)
    #expect(service.status == .enabled)
}
