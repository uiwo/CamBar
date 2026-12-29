import AppKit
import Security

struct Camera {
    let ip: String
    let user: String
    var password: String
    func url(low: Bool) -> URL { URL(string: "rtsp://\(ip):554/stream\(low ? 2 : 1)")! }

    // 仅允许标准 IPv4 地址，避免将密码发给粘贴进来的其他 URL。
    init?(ip: String, user: String, password: String) {
        var addr = in_addr()
        guard inet_pton(AF_INET, ip, &addr) == 1, password.isEmpty || !user.isEmpty else { return nil }
        self.ip = ip
        self.user = user
        self.password = password
    }

    private var item: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "local.cambar.camera",
         kSecAttrAccount as String: "\(user)@\(ip)"]
    }

    static func load() throws -> Camera? {
        let prefs = UserDefaults.standard
        guard let ip = prefs.string(forKey: "ip"),
              let user = prefs.string(forKey: "user"),
              var cam = Camera(ip: ip, user: user, password: "") else { return nil }
        if prefs.bool(forKey: "needsPassword") { return nil }
        if prefs.bool(forKey: "remember") {
            var query = cam.item
            query[kSecReturnData as String] = true
            var result: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &result)
            guard status == errSecSuccess, let data = result as? Data else { throw KeyError() }
            cam.password = String(decoding: data, as: UTF8.self)
        }
        return cam
    }

    struct KeyError: Error {}

    func save(remember: Bool, old: Camera?) throws {
        let store = remember && !password.isEmpty
        if store {
            let value = [kSecValueData as String: Data(password.utf8)]
            var status = SecItemUpdate(item as CFDictionary, value as CFDictionary)
            if status == errSecItemNotFound {
                var entry = item
                entry[kSecValueData as String] = Data(password.utf8)
                status = SecItemAdd(entry as CFDictionary, nil)
            }
            guard status == errSecSuccess else { throw KeyError() }
        }
        if let old, (!store || old.ip != ip || old.user != user),
           UserDefaults.standard.bool(forKey: "remember") {
            let status = SecItemDelete(old.item as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw KeyError() }
        }
        let prefs = UserDefaults.standard
        prefs.set(ip, forKey: "ip")
        prefs.set(user, forKey: "user")
        prefs.set(store, forKey: "remember")
        prefs.set(!password.isEmpty && !store, forKey: "needsPassword")
    }
}

// 首次启动只展示连接设置，用户确认前不访问摄像头。
final class Setup: NSWindowController, NSWindowDelegate, NSTextFieldDelegate {
    let ip = NSTextField()
    let user = NSTextField()
    let password = NSSecureTextField()
    let remember = NSButton(checkboxWithTitle: "将密码保存到本机钥匙串", target: nil, action: nil)
    let message = NSTextField(wrappingLabelWithString: "")
    var connect: ((Camera, Bool) -> String?)?

    init() {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 354),
                           styleMask: [.titled, .closable, .fullSizeContentView],
                           backing: .buffered, defer: false)
        super.init(window: win)
        win.title = "CamBar"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.center()
        let root = win.contentView!
        let icon = NSImageView(image: NSImage(systemSymbolName: "video.fill", accessibilityDescription: nil)!)
        icon.symbolConfiguration = .init(pointSize: 25, weight: .medium)
        icon.contentTintColor = .controlAccentColor
        icon.frame = NSRect(x: 28, y: 284, width: 38, height: 40)
        root.addSubview(icon)
        let title = NSTextField(labelWithString: "连接摄像头")
        title.font = .systemFont(ofSize: 20, weight: .semibold)
        title.frame = NSRect(x: 78, y: 289, width: 285, height: 30)
        root.addSubview(title)

        for (i, pair) in [("设备 IP", ip), ("用户名", user), ("密码", password)].enumerated() {
            let y = 229 - i * 43
            let label = NSTextField(labelWithString: pair.0)
            label.frame = NSRect(x: 32, y: y+6, width: 66, height: 20)
            root.addSubview(label)
            let field = pair.1
            field.bezelStyle = .roundedBezel
            field.controlSize = .large
            field.frame = NSRect(x: 105, y: y, width: 284, height: 30)
            root.addSubview(field)
        }
        ip.placeholderString = "摄像头的局域网 IP"
        ip.delegate = self
        user.placeholderString = "设备用户名"
        password.placeholderString = "无需验证时留空"
        remember.frame = NSRect(x: 105, y: 109, width: 286, height: 24)
        root.addSubview(remember)
        message.font = .systemFont(ofSize: 12)
        message.frame = NSRect(x: 32, y: 62, width: 356, height: 36)
        root.addSubview(message)
        let button = NSButton(title: "连接并播放", target: self, action: #selector(submit))
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.keyEquivalent = "\r"
        button.frame = NSRect(x: 260, y: 19, width: 136, height: 38)
        root.addSubview(button)
    }

    required init?(coder: NSCoder) { fatalError() }

    // 改接另一台摄像头时，不沿用旧设备的密码。
    func controlTextDidChange(_ obj: Notification) {
        password.stringValue = ""
    }

    func present(_ cam: Camera?, error: Bool = false) {
        let prefs = UserDefaults.standard
        ip.stringValue = cam?.ip ?? prefs.string(forKey: "ip") ?? ""
        user.stringValue = cam?.user ?? prefs.string(forKey: "user") ?? ""
        password.stringValue = cam?.password ?? ""
        remember.state = prefs.bool(forKey: "remember") ? .on : .off
        message.textColor = error ? .systemRed : .secondaryLabelColor
        message.stringValue = error ? "无法读取钥匙串，请重新输入设备密码。" :
            "使用摄像头的本地账号。关闭预览后停止拉流。"
        showWindow(nil)
        window?.makeFirstResponder(ip.stringValue.isEmpty ? ip : password)
    }

    @objc func submit() {
        message.textColor = .systemRed
        guard let cam = Camera(ip: ip.stringValue.trimmingCharacters(in: .whitespaces),
                               user: user.stringValue.trimmingCharacters(in: .whitespaces),
                               password: password.stringValue) else {
            message.stringValue = "请检查 IPv4 地址和设备用户名。"
            return
        }
        if let error = connect?(cam, remember.state == .on) {
            message.stringValue = error
        } else {
            close()
        }
    }

    func windowWillClose(_ notification: Notification) {
        password.stringValue = ""
    }
}
