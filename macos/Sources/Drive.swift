import AppKit

// 一个预览会话只用一条队列。松手立即唤醒等待，移动请求返回后优先停止。
@MainActor
final class Drive {
    private let client: ONVIF
    private var target = CGPoint.zero
    private var speed = 3
    private var running = false
    private var wait: Task<Void, Never>?
    private var enabled = false
    private var closed = false
    var error: ((String) -> Void)?

    init(_ cam: Camera) {
        client = ONVIF(cam)
    }

    func prepare() async {
        do {
            try await client.prepare()
            enabled = !closed
        } catch {
            if !closed { report(error) }
        }
    }

    func set(_ point: CGPoint, speed: Int) {
        guard enabled, !closed else { return }
        target = point
        self.speed = speed
        wait?.cancel()
        guard !running, point != .zero else { return }
        running = true
        Task { await run() }
    }

    func close() {
        closed = true
        target = .zero
        wait?.cancel()
    }

    private func report(_ failure: Error) {
        error?(((failure as? PTZError) ?? .offline).rawValue)
    }

    private func run() async {
        var moving = false
        defer { running = false }
        while true {
            if target == .zero {
                if !moving { return }
                do { try await client.stop() }
                catch { if !closed { report(error) } }
                moving = false
                continue
            }
            let direction = target
            let rate = speed
            moving = true
            do { try await client.move(direction, speed: rate) }
            catch {
                target = .zero
                if !closed { report(error) }
                continue
            }
            if direction != target || rate != speed { continue }
            let pause = Task<Void, Never> { try? await Task.sleep(for: .milliseconds(450)) }
            wait = pause
            await pause.value
            wait = nil
        }
    }
}

// 只拦截当前预览窗口内未带修饰键的方向键，不安装全局键盘监听。
final class LiveWindow: NSWindow {
    var steer: ((CGPoint) -> Void)?
    private var held = Set<UInt16>()

    override func sendEvent(_ event: NSEvent) {
        guard isKeyWindow, event.type == .keyDown || event.type == .keyUp,
              (123...126).contains(event.keyCode),
              held.contains(event.keyCode) || event.modifierFlags.intersection([.command, .control, .option]).isEmpty
        else { return super.sendEvent(event) }
        if event.type == .keyDown {
            guard !event.isARepeat else { return }
            held.insert(event.keyCode)
        } else {
            held.remove(event.keyCode)
        }
        let x = (held.contains(124) ? 1 : 0) - (held.contains(123) ? 1 : 0)
        let y = (held.contains(126) ? 1 : 0) - (held.contains(125) ? 1 : 0)
        steer?(CGPoint(x: x, y: y))
    }

    func releaseKeys() { held.removeAll() }
}
