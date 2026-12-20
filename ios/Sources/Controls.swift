import SwiftUI
import UIKit

// MARK: - Multitouch button (UIKit)

final class TouchButtonUIView: UIView {
    var normalColor: UIColor = UIColor(white: 0.11, alpha: 1.0)
    var pressedColor: UIColor = UIColor(red: 0.13, green: 0.75, blue: 0.82, alpha: 1.0)
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?

    private var activeTouches = 0
    private var down = false

    var isDown: Bool { down }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = normalColor
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = UIColor.white.withAlphaComponent(0.10).cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches += touches.count
        if !down {
            down = true
            backgroundColor = pressedColor
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onDown?()
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches)
    }

    private func finish(_ touches: Set<UITouch>) {
        activeTouches = max(0, activeTouches - touches.count)
        if activeTouches == 0 && down {
            down = false
            backgroundColor = normalColor
            onUp?()
        }
    }
}

struct TouchButtonRepresentable: UIViewRepresentable {
    let normal: UIColor
    let pressed: UIColor
    let corner: CGFloat
    let onDown: () -> Void
    let onUp: () -> Void

    func makeUIView(context: Context) -> TouchButtonUIView {
        TouchButtonUIView()
    }

    func updateUIView(_ v: TouchButtonUIView, context: Context) {
        v.normalColor = normal
        v.pressedColor = pressed
        v.onDown = onDown
        v.onUp = onUp
        v.layer.cornerRadius = corner
        if !v.isDown {
            v.backgroundColor = normal
        }
    }
}

// MARK: - Styled button

struct PadButtonView: View {
    let title: String
    let width: CGFloat
    let height: CGFloat
    let corner: CGFloat
    let textSize: CGFloat
    let normal: Color
    let pressed: Color
    let bit: UInt32
    let model: PadModel

    var body: some View {
        ZStack {
            TouchButtonRepresentable(
                normal: UIColor(normal),
                pressed: UIColor(pressed),
                corner: corner,
                onDown: { model.press(bit) },
                 onUp: { model.release(bit) }
            )
            Text(title)
                .font(.system(size: textSize, weight: .heavy, design: .rounded))
                .foregroundColor(.white.opacity(0.92))
                .allowsHitTesting(false)
        }
        .frame(width: width, height: height)
        .shadow(color: Color.black.opacity(0.55), radius: 6, x: 0, y: 3)
    }
}

// MARK: - Multitouch joystick (UIKit)

final class JoystickUIView: UIView {
    var onChange: ((CGFloat, CGFloat) -> Void)?
    private var activeTouch: UITouch?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let t = touches.first else { return }
        activeTouch = t
        handle(t)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        handle(t)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        activeTouch = nil
        onChange?(0, 0)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        activeTouch = nil
        onChange?(0, 0)
    }

    private func handle(_ t: UITouch) {
        let p = t.location(in: self)
        let r = min(bounds.width, bounds.height) / 2
        guard r > 1 else { return }
        var dx = (p.x - bounds.midX) / r
        var dy = (p.y - bounds.midY) / r
        let m = (dx * dx + dy * dy).squareRoot()
        if m > 1 {
            dx /= m
            dy /= m
        }
        let dead: CGFloat = 0.08
        let mm = (dx * dx + dy * dy).squareRoot()
        if mm < dead {
            dx = 0
            dy = 0
        } else {
            let k = (mm - dead) / (1 - dead) / mm
            dx *= k
            dy *= k
        }
        onChange?(dx, dy)
    }
}

struct JoystickRepresentable: UIViewRepresentable {
    let onChange: (CGFloat, CGFloat) -> Void

    func makeUIView(context: Context) -> JoystickUIView {
        JoystickUIView()
    }

    func updateUIView(_ v: JoystickUIView, context: Context) {
        v.onChange = onChange
    }
}

struct JoystickView: View {
    let model: PadModel
    let diameter: CGFloat
    @State private var knob: CGSize = .zero

    var body: some View {
        let knobD = diameter * 0.40
        let travel = (diameter - knobD) / 2
        let accent = Color(red: 0.13, green: 0.75, blue: 0.82)
        ZStack {
            Circle()
                .fill(Color(white: 0.07))
                .overlay(Circle().stroke(accent.opacity(0.35), lineWidth: 1.5))
            Circle()
                .fill(Color(white: 0.15))
                .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
                .frame(width: knobD, height: knobD)
                .shadow(color: accent.opacity(0.35), radius: 10)
                .offset(knob)
        }
        .frame(width: diameter, height: diameter)
        .overlay(
            JoystickRepresentable { x, y in
                knob = CGSize(width: x * travel, height: y * travel)
                model.setLeftStick(x, y)
            }
        )
    }
}
