import AppKit
import Combine
import ServiceManagement
import SwiftUI

@main
struct Sub2APIStatusApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(model: appDelegate.model, availabilityMonitor: appDelegate.availabilityMonitor)
                .environmentObject(appDelegate.themeStore)
        }
        .defaultSize(width: 396, height: 580)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = UsageModel()
    let themeStore = ThemeStore()
    let availabilityMonitor = AvailabilityMonitor()
    private let popover = NSPopover()
    private let statusMenu = NSMenu()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var appearanceObserver: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "S2API"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover(_:))
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        configureStatusMenu()

        popover.behavior = .transient
        popover.appearance = themeStore.nsAppearance
        popover.contentSize = NSSize(width: 380, height: 520)
        let dashboardController = NSHostingController(
            rootView: DashboardView(model: model, availabilityMonitor: availabilityMonitor)
                .environmentObject(themeStore)
        )
        dashboardController.view.wantsLayer = true
        dashboardController.view.layer?.backgroundColor = NSColor.clear.cgColor
        popover.contentViewController = dashboardController

        appearanceObserver = themeStore.$appearance.sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.syncWindowAppearances()
            }
        }

        model.onStatusTitleChange = { [weak self] title in
            self?.statusItem.button?.title = title
        }
        model.start()
        availabilityMonitor.start()
    }

    private func syncWindowAppearances() {
        popover.appearance = themeStore.nsAppearance
        settingsWindow?.appearance = themeStore.nsAppearance
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem.button else { return }
        if NSApp.currentEvent?.type == .rightMouseUp {
            updateStatusMenu()
            statusItem.menu = statusMenu
            button.performClick(nil)
            statusItem.menu = nil
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func configureStatusMenu() {
        let launchItem = NSMenuItem(
            title: "登录时启动",
            action: #selector(toggleLaunchAtLogin(_:)),
            keyEquivalent: ""
        )
        launchItem.target = self
        statusMenu.addItem(launchItem)
        statusMenu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "设置…",
            action: #selector(openSettings),
            keyEquivalent: ""
        )
        settingsItem.target = self
        statusMenu.addItem(settingsItem)

        let quitItem = NSMenuItem(
            title: "退出 Sub2API Status",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        statusMenu.addItem(quitItem)
    }

    private func updateStatusMenu() {
        statusMenu.items.first?.state = LoginItemManager.isEnabled ? .on : .off
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        setLaunchAtLogin(!LoginItemManager.isEnabled)
    }

    @objc private func openSettings() {
        popover.performClose(nil)
        let hostingController = NSHostingController(
            rootView: SettingsView(model: model, availabilityMonitor: availabilityMonitor)
                .environmentObject(themeStore)
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Sub2API Status 设置"
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.setContentSize(NSSize(width: 396, height: 580))
        window.center()
        window.isReleasedWhenClosed = false
        settingsWindow = window
        syncWindowAppearances()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LoginItemManager.setEnabled(enabled)
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法更改开机启动设置"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.runModal()
        }
    }
}
