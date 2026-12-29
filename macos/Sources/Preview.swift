import AppKit

// 通过实际输出的帧判断直播状态，避免连接中断时把静止画面误报为直播。
final class Preview: NSWindowController, NSWindowDelegate {
    let host = NSView()
    let status = NSTextField(labelWithString: "")
    let hint = NSTextField(labelWithString: "")
    private let dial = Dial()
    private let panel = NSVisualEffectView()
    private let speed = NSTextField(labelWithString: "转速 3")
    private let note = NSTextField(labelWithString: "")
    private let quality = NSSegmentedControl()
    private let toggle = NSButton()
    private var timer: Timer?
    private var video: Video?
    private var lastFrame = 0
    private var lastChange: TimeInterval = 0
    private var drive: Drive?
    private var prepare: Task<Void, Never>?
    private var driveError: String?
    private var rate = 3
    private var resume = false
    var retry: (() -> Void)?
    var setup: (() -> Void)?
    var playing: Bool { lastFrame > 0 && video != nil }

    init() {
        let win = LiveWindow(contentRect: NSRect(x: 0, y: 0, width: 768, height: 480),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
        super.init(window: win)
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.title = "CamBar"
        win.contentMinSize = NSSize(width: 490, height: 310)
        win.appearance = NSAppearance(named: .darkAqua)
        let root = win.contentView!
        host.frame = NSRect(x: 0, y: 48, width: 768, height: 432)
        host.autoresizingMask = [.width, .height]
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.black.cgColor
        root.addSubview(host)
        hint.frame = NSRect(x: 0, y: 203, width: 768, height: 26)
        hint.alignment = .center
        hint.autoresizingMask = [.width, .minYMargin, .maxYMargin]
        hint.textColor = .lightGray
        hint.font = .systemFont(ofSize: 15, weight: .medium)
        host.addSubview(hint)
        status.frame = NSRect(x: 16, y: 14, width: 420, height: 20)
        status.autoresizingMask = .width
        status.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        root.addSubview(status)

        quality.segmentCount = 2
        quality.setLabel("高清", forSegment: 0)
        quality.setLabel("流畅", forSegment: 1)
        quality.selectedSegment = UserDefaults.standard.bool(forKey: "low") ? 1 : 0
        quality.target = self
        quality.action = #selector(switchStream)
        quality.frame = NSRect(x: 456, y: 10, width: 100, height: 28)
        quality.autoresizingMask = .minXMargin
        root.addSubview(quality)
        for (i, item) in [("云台", #selector(showDial)), ("重连", #selector(reconnect)), ("设置", #selector(configure))].enumerated() {
            let button = i == 0 ? toggle : NSButton()
            button.title = item.0
            button.target = self
            button.action = item.1
            button.bezelStyle = .rounded
            button.frame = NSRect(x: 560 + i*66, y: 8, width: 66, height: 32)
            button.autoresizingMask = .minXMargin
            root.addSubview(button)
        }
        toggle.setButtonType(.pushOnPushOff)
        toggle.toolTip = "显示方向盘和转速。直播窗口中可直接按方向键。"
        addDial(root)
        win.steer = { [weak self] in self?.steer($0) }
        dial.steer = win.steer
        win.center()
        win.setFrameAutosaveName("CameraPreview")
    }

    required init?(coder: NSCoder) { fatalError() }

    private func addDial(_ root: NSView) {
        // 控制层放在视频容器外，避免 VLC 重建渲染视图时遮住方向盘。
        dial.frame = NSRect(x: 588, y: 68, width: 160, height: 160)
        dial.autoresizingMask = [.minXMargin, .maxYMargin]
        dial.wantsLayer = true
        root.addSubview(dial)
        panel.frame = NSRect(x: 598, y: 424, width: 150, height: 36)
        panel.autoresizingMask = [.minXMargin, .minYMargin]
        panel.blendingMode = .withinWindow
        panel.material = .hudWindow
        panel.wantsLayer = true
        panel.layer?.cornerRadius = 9
        root.addSubview(panel)
        speed.frame = NSRect(x: 40, y: 8, width: 70, height: 20)
        speed.alignment = .center
        speed.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        panel.addSubview(speed)
        for delta in [-1, 1] {
            let b = NSButton(title: delta < 0 ? "−" : "+", target: self, action: #selector(changeSpeed))
            b.tag = delta
            b.frame = NSRect(x: delta < 0 ? 2 : 112, y: 1, width: 36, height: 34)
            b.isBordered = false
            b.font = .systemFont(ofSize: 21, weight: .medium)
            panel.addSubview(b)
        }
        note.frame = NSRect(x: 16, y: 427, width: 408, height: 29)
        note.autoresizingMask = [.width, .minYMargin]
        note.backgroundColor = NSColor.black.withAlphaComponent(0.78)
        note.drawsBackground = true
        note.textColor = .white
        note.alignment = .center
        note.font = .systemFont(ofSize: 13)
        root.addSubview(note)
        note.isHidden = true
        panel.isHidden = true
        dial.isHidden = true
    }

    func open(_ cam: Camera) {
        stop()
        resume = false
        window?.title = "CamBar   ·   \(cam.ip)"
        status.textColor = .systemOrange
        status.stringValue = "●  正在连接"
        hint.stringValue = "正在打开实时画面…"
        showWindow(nil)
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        guard let session = Video(host: host) else {
            fail("无法加载播放器，请重新构建 CamBar。")
            return
        }
        video = session
        let control = Drive(cam)
        control.error = { [weak self] message in
            self?.driveError = message
            if self?.dial.isHidden == false { self?.showError() }
        }
        drive = control
        lastChange = ProcessInfo.processInfo.systemUptime
        session.play(cam.url(low: quality.selectedSegment == 1), user: cam.user, password: cam.password)
        let tick = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.update() }
        timer = tick
        RunLoop.main.add(tick, forMode: .common)
    }

    private func update() {
        guard let video else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let frames = video.frames
        if video.failed || now - lastChange > 12 {
            fail(lastFrame == 0 ? "未收到画面，请检查网络、设备地址和密码。" : "视频已中断，请点击「重连」。")
        } else if frames > lastFrame {
            if lastFrame == 0, let drive {
                prepare = Task { await drive.prepare() }
            }
            lastFrame = frames
            lastChange = now
            toggle.isEnabled = true
            hint.stringValue = ""
            status.textColor = .systemMint
            let size = video.size
            status.stringValue = "●  直播中   \(Int(size.width)) × \(Int(size.height))"
        } else if playing && now - lastChange > 2 {
            release()
            status.stringValue = "●  等待新画面"
            status.textColor = .systemOrange
        }
    }

    private func fail(_ reason: String) {
        stop()
        status.stringValue = "●  未连接"
        status.textColor = .systemRed
        hint.stringValue = reason
    }

    private func showError() {
        note.stringValue = driveError ?? ""
        note.isHidden = driveError == nil
    }

    private func steer(_ point: CGPoint) {
        if point != .zero {
            guard playing, window?.isKeyWindow == true,
                  ProcessInfo.processInfo.systemUptime - lastChange <= 2 else { return }
            if driveError != nil {
                toggle.state = .on
                showDial()
                return
            }
        }
        guard dial.direction != point else { return }
        dial.direction = point
        drive?.set(point, speed: rate)
    }

    private func release() {
        (window as? LiveWindow)?.releaseKeys()
        dial.cancel()
        drive?.set(.zero, speed: rate)
    }

    func stop() {
        release()
        prepare?.cancel()
        prepare = nil
        drive?.close()
        drive = nil
        driveError = nil
        note.isHidden = true
        panel.isHidden = true
        dial.isHidden = true
        toggle.state = .off
        toggle.isEnabled = false
        timer?.invalidate()
        timer = nil
        video?.stop()
        video = nil
        lastFrame = 0
    }

    func windowDidResignKey(_ notification: Notification) { release() }
    func windowWillClose(_ notification: Notification) { resume = false; stop() }
    func windowWillMiniaturize(_ notification: Notification) { resume = video != nil; stop() }
    func windowDidDeminiaturize(_ notification: Notification) { if resume { retry?() } }

    @objc private func showDial() {
        let hidden = toggle.state != .on
        if hidden { release() }
        dial.isHidden = hidden
        panel.isHidden = hidden
        note.isHidden = hidden || driveError == nil
        if !hidden { showError() }
    }

    @objc private func changeSpeed(_ sender: NSButton) {
        rate = min(5, max(1, rate + sender.tag))
        speed.stringValue = "转速 \(rate)"
        if dial.direction != .zero { drive?.set(dial.direction, speed: rate) }
    }

    @objc private func switchStream() {
        UserDefaults.standard.set(quality.selectedSegment == 1, forKey: "low")
        retry?()
    }

    @objc private func reconnect() { retry?() }
    @objc private func configure() { setup?() }
}
