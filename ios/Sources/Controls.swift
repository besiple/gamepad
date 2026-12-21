import SwiftUI
import UIKit

// MARK: - Theme (NVIDIA GeForce NOW style overlay: translucent white controls + green accent)

enum PadTheme {
    static let accent = Color(red: 0.463, green: 0.725, blue: 0.0)            // NVIDIA green #76B900
    static let accentUI = UIColor(red: 0.463, green: 0.725, blue: 0.0, alpha: 1.0)
    static let fillUI = UIColor(white: 1.0, alpha: 0.065)
    static let stroke = Color.white.opacity(0.22)
    static let strokeUI = UIColor(white: 1.0, alpha: 0.22)
    static let iconUI = UIColor(white: 1.0, alpha: 0.80)
    static let label = Color.white.opacity(0.92)
    static let bgCenter = Color(red: 0.085, green: 0.10, blue: 0.13)
    static let bgEdge = Color(red: 0.012, green: 0.014, blue: 0.019)
}

// MARK: - Multitouch button (UIKit)

final class TouchButtonUIView: UIView {
    var normalColor: UIColor = PadTheme.fillUI
    var pressedColor: UIColor = PadTheme.accentUI
    var normalStroke: UIColor = PadTheme.strokeUI
    var pressedStroke: UIColor = PadTheme.accentUI
    var glowColor: UIColor = PadTheme.accentUI
    var haptics = true
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?

    private var activeTouches = 0
    private var down = false

    var isDown: Bool { down }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        apply(down: false)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches += touches.count
        if !down {
            down = true
            apply(down: true)
            if haptics {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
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
            apply(down: false)
            onUp?()
        }
    }

    func apply(down: Bool) {
        backgroundColor = down ? pressedColor : normalColor
        layer.borderColor = (down ? pressedStroke : normalStroke).cgColor
        if down {
            layer.shadowColor = glowColor.cgColor
            layer.shadowOpacity = 0.55
            layer.shadowRadius = 9
            layer.shadowOffset = .zero
        } else {
            layer.shadowOpacity = 0
            layer.shadowRadius = 0
            layer.shadowOffset = .zero
        }
    }
}

struct TouchButtonRepresentable: UIViewRepresentable {
    var normal: UIColor = PadTheme.fillUI
    var pressed: UIColor = PadTheme.accentUI
    var normalStroke: UIColor = PadTheme.strokeUI
    var pressedStroke: UIColor = PadTheme.accentUI
    var glow: UIColor = PadTheme.accentUI
    var haptics = true
    let corner: CGFloat
    let onDown: () -> Void
    let onUp: () -> Void

    func makeUIView(context: Context) -> TouchButtonUIView {
        TouchButtonUIView()
    }

    func updateUIView(_ v: TouchButtonUIView, context: Context) {
        v.normalColor = normal
        v.pressedColor = pressed
        v.normalStroke = normalStroke
        v.pressedStroke = pressedStroke
        v.glowColor = glow
        v.haptics = haptics
        v.onDown = onDown
        v.onUp = onUp
        if v.layer.cornerRadius != corner {
            v.layer.cornerRadius = corner
        }
        v.apply(down: v.isDown)
    }
}

// MARK: - Styled button

struct PadButtonView: View {
    let title: String
    let symbol: String?
    let width: CGFloat
    let height: CGFloat
    let corner: CGFloat
    let textSize: CGFloat
    let labelColor: Color
    let pressed: UIColor
    let pressedStroke: UIColor
    let glow: UIColor
    let bit: UInt32
    let model: PadModel

    init(_ title: String,
         symbol: String? = nil,
         width: CGFloat,
         height: CGFloat,
         corner: CGFloat,
         textSize: CGFloat,
         labelColor: Color = PadTheme.label,
         pressed: UIColor = PadTheme.accentUI,
         pressedStroke: UIColor = PadTheme.accentUI,
         glow: UIColor = PadTheme.accentUI,
         bit: UInt32,
         model: PadModel) {
        self.title = title
        self.symbol = symbol
        self.width = width
        self.height = height
        self.corner = corner
        self.textSize = textSize
        self.labelColor = labelColor
        self.pressed = pressed
        self.pressedStroke = pressedStroke
        self.glow = glow
        self.bit = bit
        self.model = model
    }

    var body: some View {
        ZStack {
            TouchButtonRepresentable(
                pressed: pressed,
                pressedStroke: pressedStroke,
                glow: glow,
                haptics: model.hapticsEnabled,
                corner: corner,
                onDown: { model.press(bit) },
                onUp: { model.release(bit) }
            )
            if let symbol = symbol {
                Image(systemName: symbol)
                    .font(.system(size: textSize, weight: .semibold))
                    .foregroundColor(labelColor)
                    .allowsHitTesting(false)
            } else {
                Text(title)
                    .font(.system(size: textSize, weight: .bold, design: .rounded))
                    .foregroundColor(labelColor)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: height)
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
        // Soft response: tiny dead zone + concave curve so the stick responds
        // long before reaching the edges (games add their own dead zone).
        let dead: CGFloat = 0.03
        let mm = (dx * dx + dy * dy).squareRoot()
        if mm < dead {
            dx = 0
            dy = 0
        } else {
            let t = (mm - dead) / (1 - dead)
            let shaped = CGFloat(pow(Double(t), 0.68))
            dx = dx / mm * shaped
            dy = dy / mm * shaped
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
    let diameter: CGFloat
    let onChange: (CGFloat, CGFloat) -> Void
    @State private var knob: CGSize = .zero

    var body: some View {
        let knobD = diameter * 0.42
        let travel = (diameter - knobD) / 2
        let active = knob != .zero
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.055))
                .overlay(
                    Circle()
                        .stroke(PadTheme.stroke, lineWidth: 1)
                )
            Circle()
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
                .frame(width: diameter * 0.76, height: diameter * 0.76)
            Circle()
                .fill(active ? PadTheme.accent.opacity(0.34) : Color.white.opacity(0.15))
                .overlay(
                    Circle()
                        .stroke(active ? PadTheme.accent.opacity(0.95) : Color.white.opacity(0.34), lineWidth: 1)
                )
                .frame(width: knobD, height: knobD)
                .shadow(color: active ? PadTheme.accent.opacity(0.45) : Color.black.opacity(0.35),
                        radius: active ? 12 : 6)
                .offset(knob)
        }
        .frame(width: diameter, height: diameter)
        .overlay(
            JoystickRepresentable { x, y in
                knob = CGSize(width: x * travel, height: y * travel)
                onChange(x, y)
            }
        )
    }
}

// MARK: - D-pad (round, translucent like NVIDIA overlay)

final class DPadUIView: UIView {
    var onBit: ((UInt32, Bool) -> Void)?
    var haptics = true

    private let upView = UIImageView()
    private let downView = UIImageView()
    private let leftView = UIImageView()
    private let rightView = UIImageView()
    private var activeTouch: UITouch?
    private var current: UInt32 = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = PadTheme.fillUI
        layer.borderWidth = 1
        layer.borderColor = PadTheme.strokeUI.cgColor
        layer.cornerCurve = .continuous
        for (view, name) in [(upView, "chevron.up"), (downView, "chevron.down"),
                             (leftView, "chevron.left"), (rightView, "chevron.right")] {
            view.image = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(weight: .heavy))
            view.contentMode = .center
            view.tintColor = PadTheme.iconUI
            addSubview(view)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.width, bounds.height) / 2
        let cx = bounds.midX
        let cy = bounds.midY
        let off = min(bounds.width, bounds.height) * 0.27
        let box = min(bounds.width, bounds.height) * 0.28
        upView.frame = CGRect(x: cx - box / 2, y: cy - off - box / 2, width: box, height: box)
        downView.frame = CGRect(x: cx - box / 2, y: cy + off - box / 2, width: box, height: box)
        leftView.frame = CGRect(x: cx - off - box / 2, y: cy - box / 2, width: box, height: box)
        rightView.frame = CGRect(x: cx + off - box / 2, y: cy - box / 2, width: box, height: box)
        let cfg = UIImage.SymbolConfiguration(pointSize: box * 0.62, weight: .heavy)
        upView.preferredSymbolConfiguration = cfg
        downView.preferredSymbolConfiguration = cfg
        leftView.preferredSymbolConfiguration = cfg
        rightView.preferredSymbolConfiguration = cfg
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let t = touches.first else { return }
        activeTouch = t
        update(t)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        update(t)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        activeTouch = nil
        set(0)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = activeTouch, touches.contains(t) else { return }
        activeTouch = nil
        set(0)
    }

    private func update(_ t: UITouch) {
        let p = t.location(in: self)
        let r = min(bounds.width, bounds.height) / 2
        let dx = p.x - bounds.midX
        let dy = p.y - bounds.midY
        let treshold = r * 0.20
        var bits: UInt32 = 0
        if dx < -treshold { bits |= PadButton.left }
        if dx > treshold { bits |= PadButton.right }
        if dy < -treshold { bits |= PadButton.up }
        if dy > treshold { bits |= PadButton.down }
        if bits != current && haptics {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        set(bits)
    }

    private func set(_ new: UInt32) {
        let changed = current ^ new
        current = new
        for bit in [PadButton.up, PadButton.down, PadButton.left, PadButton.right] where changed & bit != 0 {
            onBit?(bit, new & bit != 0)
        }
        applyIcons()
    }

    private func applyIcons() {
        let pairs: [(UIImageView, UInt32)] = [(upView, PadButton.up), (downView, PadButton.down),
                                              (leftView, PadButton.left), (rightView, PadButton.right)]
        for (view, bit) in pairs {
            let on = current & bit != 0
            view.tintColor = on ? PadTheme.accentUI : PadTheme.iconUI
            view.transform = on ? CGAffineTransform(scaleX: 1.12, y: 1.12) : .identity
        }
    }
}

struct DPadRepresentable: UIViewRepresentable {
    let model: PadModel

    func makeUIView(context: Context) -> DPadUIView {
        let v = DPadUIView()
        configure(v)
        return v
    }

    func updateUIView(_ v: DPadUIView, context: Context) {
        configure(v)
    }

    private func configure(_ v: DPadUIView) {
        v.haptics = model.hapticsEnabled
        v.onBit = { bit, down in
            if down {
                model.press(bit)
            } else {
                model.release(bit)
            }
        }
    }
}

struct DPadView: View {
    let model: PadModel
    let diameter: CGFloat

    var body: some View {
        DPadRepresentable(model: model)
            .frame(width: diameter, height: diameter)
    }
}
