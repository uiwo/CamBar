import AppKit

final class App: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var camera: Camera?
    private lazy var setup = Setup()
    private lazy var preview: Preview = {
        let view = Preview()
        view.retry = { [weak self] in self?.play() }
        view.setup = { [weak self] in self?.settings() }
        return view
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "video.fill", accessibilityDescription: "CamBar")
            button.toolTip = "CamBar · 点击查看监控，右键打开菜单"
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        menu.addItem(withTitle: "查看直播", action: #selector(play), keyEquivalent: "").target = self
        menu.addItem(withTitle: "摄像头设置…", action: #selector(settings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 CamBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        // 让菜单栏应用的输入框支持常用编辑快捷键。
        let main = NSMenu()
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = menu
        let edit = NSMenu(title: "编辑")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        for (name, key, action) in [("剪切","x","cut:"), ("复制","c","copy:"),
                                    ("粘贴","v","paste:"), ("全选","a","selectAll:")] {
            edit.addItem(withTitle: name, action: Selector(action), keyEquivalent: key)
        }
        let window = NSMenu(title: "窗口")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = window
        window.addItem(withTitle: "关闭", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.mainMenu = main
        setup.connect = { [weak self] cam, remember in
            guard let self else { return nil }
            do { try cam.save(remember: remember, old: self.camera) }
            catch { return "钥匙串操作失败，请检查权限或取消勾选后重试。" }
            self.camera = cam
            self.start(cam)
            return nil
        }
        // 已配置时只驻留菜单栏，点击后才读取钥匙串和打开直播。
        let prefs = UserDefaults.standard
        if prefs.string(forKey: "ip") == nil || prefs.bool(forKey: "needsPassword") { settings() }
    }

    @objc private func toggle() {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: item.button?.bounds.height ?? 22), in: item.button)
        } else if setup.window?.isVisible == true {
            NSApp.activate()
            setup.showWindow(nil)
        } else if preview.window?.isMiniaturized == true {
            NSApp.activate()
            preview.window?.deminiaturize(nil)
        } else if preview.window?.isKeyWindow == true {
            preview.close()
        } else if preview.window?.isVisible == true {
            NSApp.activate()
            preview.showWindow(nil)
        } else {
            play()
        }
    }

    private func loadCamera() -> Bool {
        if camera == nil {
            do { camera = try Camera.load() }
            catch { setup.present(nil, error: true); return false }
        }
        return true
    }

    @objc func settings() {
        NSApp.activate()
        if loadCamera() { setup.present(camera) }
    }

    @objc func play() {
        NSApp.activate()
        guard loadCamera() else { return }
        guard let cam = camera else { setup.present(nil); return }
        start(cam)
    }

    private func start(_ cam: Camera) {
        preview.open(cam)
    }

    func applicationDidHide(_ notification: Notification) {
        if preview.window?.isVisible == true { preview.close() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { play() }
        return true
    }
}
