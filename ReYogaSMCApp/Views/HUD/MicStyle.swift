import AppKit

enum MicStyle {
    static var useMacHUD: Bool {
        get { UserDefaults.standard.bool(forKey: "T14UseMacMicHUD") }
        set { UserDefaults.standard.set(newValue, forKey: "T14UseMacMicHUD") }
    }
    private static let panel = MicPanel()
    static func show(_ name: String, _ muted: Bool) {
        DispatchQueue.main.async {
            if useMacHUD {
                panel.show(muted)
            } else {
                panel.hide()
                if muted { showOSDRes(name, "Mute", .kMicOff) }
                else { showOSDRes(name, "Unmute", .kMic) }
            }
        }
    }
}

private final class MicPanel {
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 200),
        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let icon = NSImageView(frame: NSRect(x: 45, y: 45, width: 110, height: 110))
    private var fade: Timer?
    init() {
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        let glass = NSVisualEffectView(frame: panel.contentView!.bounds)
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 20
        glass.layer?.masksToBounds = true
        panel.contentView = glass
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = .labelColor
        glass.addSubview(icon)
    }
    func show(_ muted: Bool) {
        guard let screen = NSScreen.main else { return }
        fade?.invalidate()
        let name = muted ? "mic.slash.fill" : "mic.fill"
        icon.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 96, weight: .regular))
        panel.setFrameOrigin(NSPoint(x: round(screen.frame.midX - 100),
                                     y: round(screen.frame.minY + screen.frame.height * 0.14)))
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        let start = ProcessInfo.processInfo.systemUptime + 1.15
        let t = Timer(fire: Date(timeIntervalSinceNow: 1.15), interval: 1/60.0, repeats: true) { [weak self] timer in
            let progress = max(0, (ProcessInfo.processInfo.systemUptime - start) / 0.35)
            if progress >= 1 || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                self?.hide()
            } else {
                self?.panel.alphaValue = 1 - progress * progress
            }
        }
        RunLoop.main.add(t, forMode: .common)
        fade = t
    }
    func hide() {
        fade?.invalidate()
        panel.orderOut(nil)
    }
}

extension AppDelegate {
    @objc func statusButtonClicked(_ sender: NSStatusBarButton) {
        guard NSApp.currentEvent?.type == .rightMouseUp else {
            openControlsWindow(sender)
            return
        }
        let menu = microphoneMenu()
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height), in: sender)
    }

    func microphoneMenu() -> NSMenu {
        let menu = NSMenu()
        let style = menu.addItem(withTitle: localizedMessage("F4 Microphone HUD"), action: nil, keyEquivalent: "")
        style.image = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil)
        let choices = NSMenu(title: style.title)
        for (index, title) in ["ReYogaSMC", "MicHUD (macOS)"].enumerated() {
            let item = choices.addItem(withTitle: title, action: #selector(selectMicStyle(_:)), keyEquivalent: "")
            item.tag = index
            item.target = self
            item.state = (index == 1) == MicStyle.useMacHUD ? .on : .off
        }
        style.submenu = choices
        menu.addItem(.separator())
        let open = menu.addItem(withTitle: localizedMessage("Open ReYogaSMC"),
                                action: #selector(openControlsWindow(_:)), keyEquivalent: "")
        open.target = self
        return menu
    }

    @objc private func selectMicStyle(_ item: NSMenuItem) {
        MicStyle.useMacHUD = item.tag == 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            if let muted = currentInputMute() { MicStyle.show("Microphone", muted) }
        }
    }
}
