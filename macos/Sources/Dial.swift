import AppKit

// 轮盘支持按住、拖动换向、回到中心停止，拖出外圈同样停转。
final class Dial: NSView {
    var steer: ((CGPoint) -> Void)?
    var direction = CGPoint.zero { didSet { needsDisplay = true } }
    private var pressed = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        pressed = true
        mouseDragged(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard pressed else { return }
        let p = convert(event.locationInWindow, from: nil)
        let dx = p.x - bounds.midX
        let dy = p.y - bounds.midY
        let distance = hypot(dx, dy) / bounds.midX
        if distance < 0.3 || distance > 1 {
            steer?(.zero)
            return
        }
        let angle = ((atan2(dy, dx) / .pi) * 4).rounded() * .pi / 4
        steer?(CGPoint(x: cos(angle).rounded(), y: sin(angle).rounded()))
    }


    func cancel() {
        pressed = false
        direction = .zero
    }

    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.midX
        let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1))
        NSColor.black.withAlphaComponent(0.44).setFill()
        circle.fill()
        NSColor.white.withAlphaComponent(0.6).setStroke()
        circle.lineWidth = 1.5
        circle.stroke()
        let center = NSBezierPath(ovalIn: bounds.insetBy(dx: r * 0.68, dy: r * 0.68))
        NSColor.black.withAlphaComponent(0.38).setFill()
        center.fill()
        center.stroke()
        for d in [CGPoint(x: 0, y: 1), CGPoint(x: 0, y: -1), CGPoint(x: 1, y: 0), CGPoint(x: -1, y: 0)] {
            let active = d.x * direction.x + d.y * direction.y > 0
            (active ? NSColor.systemMint : NSColor.white).setStroke()
            let arrow = NSBezierPath()
            arrow.lineWidth = 2.6
            arrow.lineCapStyle = .round
            arrow.lineJoinStyle = .round
            for offset in [r * 0.66, r * 0.76] {
                let x = r + d.x * offset, y = r + d.y * offset
                arrow.move(to: NSPoint(x: x-6*d.x+7*d.y, y: y-6*d.y+7*d.x))
                arrow.line(to: NSPoint(x: x, y: y))
                arrow.line(to: NSPoint(x: x-6*d.x-7*d.y, y: y-6*d.y-7*d.x))
            }
            arrow.stroke()
        }
        let dot = NSPoint(x: r + 10*direction.x, y: r + 10*direction.y)
        (direction == .zero ? NSColor.white.withAlphaComponent(0.75) : .systemMint).setFill()
        NSBezierPath(ovalIn: NSRect(x: dot.x-4,y: dot.y-4,width: 8,height: 8)).fill()
    }

    override func mouseUp(with event: NSEvent) {
        if pressed { steer?(.zero) }
        cancel()
    }
}
