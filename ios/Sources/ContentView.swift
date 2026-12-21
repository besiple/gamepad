import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var model: PadModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false

    private let neon = PadTheme.accent

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let bounds = geo.size
            let stick = h * 0.40           // each joystick diameter
            let dpad = h * 0.30            // D-pad diameter
            let face = h * 0.14            // single ABXY button diameter
            let abxy = face * 2.88         // ABXY diamond size (default)
            let sys = h * 0.085            // Back/Guide/Start circle
            let pillW = h * 0.20           // shoulder pill width
            let pillH = h * 0.078          // shoulder pill height
            let edgeX = h * 0.045
            let edgeTop = h * 0.035
            let edgeBottom = h * 0.045
            let gap = h * 0.02
            let faceOff = face * 0.94

            // Default centers
            let lsC = CGPoint(x: edgeX + stick / 2, y: h - edgeBottom - stick / 2)
            let rsC = CGPoint(x: w - edgeX - stick / 2, y: h - edgeBottom - stick / 2)
            let dpadC = CGPoint(x: lsC.x, y: lsC.y - stick / 2 - gap - dpad / 2)
            let abxyC = CGPoint(x: rsC.x, y: rsC.y - stick / 2 - gap - abxy / 2)
            let sysY = h * 0.13 + sys / 2
            let sysStep = sys + h * 0.04
            let backC = CGPoint(x: w / 2 - sysStep, y: sysY)
            let guideC = CGPoint(x: w / 2, y: sysY)
            let startC = CGPoint(x: w / 2 + sysStep, y: sysY)
            let lbC = CGPoint(x: edgeX + pillW / 2, y: edgeTop + pillH / 2)
            let ltC = CGPoint(x: edgeX + pillW + gap + pillW / 2, y: edgeTop + pillH / 2)
            let rbC = CGPoint(x: w - edgeX - pillW / 2, y: edgeTop + pillH / 2)
            let rtC = CGPoint(x: w - edgeX - pillW - gap - pillW / 2, y: edgeTop + pillH / 2)

            // A/B/X/Y are separate items. Migrate layouts saved by older builds
            // where the whole diamond was one "abxy" item.
            let legacy = model.layout["abxy"]
            let aC = faceCenter("a", legacy: legacy, diamond: abxyC, offset: faceOff, w: w, h: h)
            let bC = faceCenter("b", legacy: legacy, diamond: abxyC, offset: faceOff, w: w, h: h)
            let xC = faceCenter("x", legacy: legacy, diamond: abxyC, offset: faceOff, w: w, h: h)
            let yC = faceCenter("y", legacy: legacy, diamond: abxyC, offset: faceOff, w: w, h: h)

            ZStack {
                PadBackgroundView(style: model.background)

                // Joysticks: left = movement, right = camera
                StickItemView(id: "lstick", baseDiameter: stick, defaultCenter: lsC,
                              bounds: bounds, model: model, isLeft: true)
                StickItemView(id: "rstick", baseDiameter: stick, defaultCenter: rsC,
                              bounds: bounds, model: model, isLeft: false)

                // D-pad
                DPadItemView(baseDiameter: dpad, defaultCenter: dpadC, bounds: bounds, model: model)

                // ABXY: four independent, resizable buttons
                FaceButtonItem(id: "y", title: "Y", bit: PadButton.y, color: FaceButtonItem.yellow,
                               baseSize: face, defaultCenter: yC, bounds: bounds, model: model)
                FaceButtonItem(id: "x", title: "X", bit: PadButton.x, color: FaceButtonItem.blue,
                               baseSize: face, defaultCenter: xC, bounds: bounds, model: model)
                FaceButtonItem(id: "b", title: "B", bit: PadButton.b, color: FaceButtonItem.red,
                               baseSize: face, defaultCenter: bC, bounds: bounds, model: model)
                FaceButtonItem(id: "a", title: "A", bit: PadButton.a, color: FaceButtonItem.green,
                               baseSize: face, defaultCenter: aC, bounds: bounds, model: model)

                // Shoulders
                LabeledPadItem(id: "lb", title: "LB", symbol: nil, bit: PadButton.lb,
                               baseWidth: pillW, baseHeight: pillH, baseCorner: pillH / 2,
                               baseText: h * 0.036, defaultCenter: lbC, bounds: bounds, model: model)
                LabeledPadItem(id: "lt", title: "LT", symbol: nil, bit: PadButton.lt,
                               baseWidth: pillW, baseHeight: pillH, baseCorner: pillH / 2,
                               baseText: h * 0.036, defaultCenter: ltC, bounds: bounds, model: model)
                LabeledPadItem(id: "rt", title: "RT", symbol: nil, bit: PadButton.rt,
                               baseWidth: pillW, baseHeight: pillH, baseCorner: pillH / 2,
                               baseText: h * 0.036, defaultCenter: rtC, bounds: bounds, model: model)
                LabeledPadItem(id: "rb", title: "RB", symbol: nil, bit: PadButton.rb,
                               baseWidth: pillW, baseHeight: pillH, baseCorner: pillH / 2,
                               baseText: h * 0.036, defaultCenter: rbC, bounds: bounds, model: model)

                // System buttons
                LabeledPadItem(id: "back", title: "Back", symbol: "rectangle.on.rectangle",
                               bit: PadButton.back, baseWidth: sys, baseHeight: sys, baseCorner: sys / 2,
                               baseText: h * 0.032, defaultCenter: backC, bounds: bounds, model: model)
                LabeledPadItem(id: "guide", title: "Guide", symbol: "smallcircle.filled.circle",
                               bit: PadButton.guide, baseWidth: sys, baseHeight: sys, baseCorner: sys / 2,
                               baseText: h * 0.034, defaultCenter: guideC, bounds: bounds, model: model)
                LabeledPadItem(id: "start", title: "Start", symbol: "line.3.horizontal",
                               bit: PadButton.start, baseWidth: sys, baseHeight: sys, baseCorner: sys / 2,
                               baseText: h * 0.034, defaultCenter: startC, bounds: bounds, model: model)

                // Edit mode: size bar at the bottom
                if model.editMode {
                    EditBottomBar(model: model, h: h)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, h * 0.018)
                        .zIndex(65)
                }

                // Top center: status pill or edit-mode controls
                topBar(h: h)
            }
            .frame(width: w, height: h)
            .coordinateSpace(name: padCanvasSpace)
        }
        .ignoresSafeArea()
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            model.start()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                model.becameActive()
            } else {
                model.suspend()
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(model: model)
        }
    }

    private func faceCenter(_ id: String, legacy: PadPosition?, diamond: CGPoint,
                            offset: CGFloat, w: CGFloat, h: CGFloat) -> CGPoint {
        let base: CGPoint
        if let p = legacy, model.layout[id] == nil {
            base = CGPoint(x: p.x * w, y: p.y * h)
        } else {
            base = diamond
        }
        switch id {
        case "y": return CGPoint(x: base.x, y: base.y - offset)
        case "x": return CGPoint(x: base.x - offset, y: base.y)
        case "b": return CGPoint(x: base.x + offset, y: base.y)
        default:  return CGPoint(x: base.x, y: base.y + offset)
        }
    }

    // MARK: - Top bar

    @ViewBuilder
    private func topBar(h: CGFloat) -> some View {
        if model.editMode {
            HStack(spacing: h * 0.02) {
                Button {
                    model.resetLayout()
                } label: {
                    Text("Сброс")
                        .font(.system(size: h * 0.028, weight: .semibold))
                        .foregroundColor(.white.opacity(0.8))
                        .padding(.horizontal, h * 0.03)
                        .padding(.vertical, h * 0.014)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    model.editMode = false
                } label: {
                    HStack(spacing: h * 0.012) {
                        Image(systemName: "checkmark")
                            .font(.system(size: h * 0.026, weight: .bold))
                        Text("Готово")
                            .font(.system(size: h * 0.028, weight: .bold))
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, h * 0.035)
                    .padding(.vertical, h * 0.014)
                    .background(Capsule().fill(PadTheme.accent))
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, h * 0.022)
            .zIndex(60)
        } else {
            statusPill(h: h)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, h * 0.022)
                .zIndex(60)
        }
    }

    private func statusPill(h: CGFloat) -> some View {
        let color: Color
        if model.serverIP.isEmpty {
            color = model.beaconIP.isEmpty ? .orange : .yellow
        } else {
            color = model.ackAlive ? neon : .red
        }
        let text: String
        if model.serverIP.isEmpty {
            text = model.beaconIP.isEmpty ? "поиск ПК…" : "найден \(model.beaconIP) · тапни"
        } else if model.ackAlive {
            text = "PC \(model.serverIP)"
        } else {
            text = "PC \(model.serverIP) · нет ответа"
        }
        return Button {
            showSettings = true
        } label: {
            HStack(spacing: h * 0.012) {
                Circle()
                    .fill(color)
                    .frame(width: h * 0.013, height: h * 0.013)
                    .shadow(color: color.opacity(model.ackAlive ? 0.8 : 0), radius: 4)
                Text(text)
                    .font(.system(size: h * 0.027, weight: .medium))
                    .foregroundColor(.white.opacity(0.82))
                Image(systemName: "gearshape.fill")
                    .font(.system(size: h * 0.026, weight: .semibold))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.horizontal, h * 0.024)
            .padding(.vertical, h * 0.013)
            .background(Capsule().fill(Color.white.opacity(0.055)))
            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Pad items (move with PadItem; size comes from model.scales)

struct StickItemView: View {
    let id: String
    let baseDiameter: CGFloat
    let defaultCenter: CGPoint
    let bounds: CGSize
    @ObservedObject var model: PadModel
    let isLeft: Bool

    var body: some View {
        let d = baseDiameter * model.scale(for: id)
        PadItem(id: id, size: CGSize(width: d, height: d),
                defaultCenter: defaultCenter, bounds: bounds, model: model) {
            JoystickView(diameter: d) { x, y in
                if isLeft {
                    model.setLeftStick(x, y)
                } else {
                    model.setRightStick(x, y)
                }
            }
        }
    }
}

struct DPadItemView: View {
    let baseDiameter: CGFloat
    let defaultCenter: CGPoint
    let bounds: CGSize
    @ObservedObject var model: PadModel

    var body: some View {
        let d = baseDiameter * model.scale(for: "dpad")
        PadItem(id: "dpad", size: CGSize(width: d, height: d),
                defaultCenter: defaultCenter, bounds: bounds, model: model) {
            DPadView(model: model, diameter: d)
        }
    }
}

struct FaceButtonItem: View {
    static let green = UIColor(red: 0.30, green: 0.80, blue: 0.34, alpha: 1.0)
    static let red = UIColor(red: 0.97, green: 0.38, blue: 0.34, alpha: 1.0)
    static let blue = UIColor(red: 0.32, green: 0.62, blue: 0.98, alpha: 1.0)
    static let yellow = UIColor(red: 0.97, green: 0.80, blue: 0.30, alpha: 1.0)

    let id: String
    let title: String
    let bit: UInt32
    let color: UIColor
    let baseSize: CGFloat
    let defaultCenter: CGPoint
    let bounds: CGSize
    @ObservedObject var model: PadModel

    var body: some View {
        let size = baseSize * model.scale(for: id)
        PadItem(id: id, size: CGSize(width: size, height: size),
                defaultCenter: defaultCenter, bounds: bounds, model: model) {
            PadButtonView(title, width: size, height: size, corner: size / 2,
                          textSize: size * 0.46,
                          labelColor: Color(color),
                          pressed: color.withAlphaComponent(0.50),
                          pressedStroke: color.withAlphaComponent(0.95),
                          glow: color, bit: bit, model: model)
        }
    }
}

struct LabeledPadItem: View {
    let id: String
    let title: String
    let symbol: String?
    let bit: UInt32
    let baseWidth: CGFloat
    let baseHeight: CGFloat
    let baseCorner: CGFloat
    let baseText: CGFloat
    let defaultCenter: CGPoint
    let bounds: CGSize
    @ObservedObject var model: PadModel

    var body: some View {
        let s = model.scale(for: id)
        let width = baseWidth * s
        let height = baseHeight * s
        PadItem(id: id, size: CGSize(width: width, height: height),
                defaultCenter: defaultCenter, bounds: bounds, model: model) {
            PadButtonView(title, symbol: symbol, width: width, height: height,
                          corner: baseCorner * s, textSize: baseText * s,
                          bit: bit, model: model)
        }
    }
}

// MARK: - Edit bar (selected item size)

struct EditBottomBar: View {
    @ObservedObject var model: PadModel
    let h: CGFloat

    var body: some View {
        Group {
            if let id = model.selectedItem {
                let s = Double(model.scale(for: id))
                HStack(spacing: h * 0.022) {
                    Text(PadItemNames.title(id))
                        .font(.system(size: h * 0.032, weight: .semibold))
                        .foregroundColor(.white.opacity(0.92))
                        .lineLimit(1)
                        .frame(minWidth: h * 0.26, alignment: .leading)
                    stepButton("minus") {
                        model.setScale(id, s - 0.05)
                    }
                    Slider(value: Binding(get: { Double(model.scale(for: id)) },
                                          set: { model.setScale(id, $0) }),
                           in: 0.5...2.0, step: 0.05)
                        .tint(PadTheme.accent)
                        .frame(width: h * 0.38)
                    stepButton("plus") {
                        model.setScale(id, s + 0.05)
                    }
                    Text("\(Int((s * 100).rounded()))%")
                        .font(.system(size: h * 0.03, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.9))
                        .frame(width: h * 0.11, alignment: .trailing)
                }
                .padding(.horizontal, h * 0.03)
                .padding(.vertical, h * 0.016)
                .background(Capsule().fill(Color(red: 0.07, green: 0.075, blue: 0.09).opacity(0.94)))
                .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
            } else {
                Text("Тапни элемент → размер · тяни → переместить")
                    .font(.system(size: h * 0.03, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, h * 0.035)
                    .padding(.vertical, h * 0.016)
                    .background(Capsule().fill(Color(red: 0.07, green: 0.075, blue: 0.09).opacity(0.88)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
            }
        }
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: h * 0.03, weight: .bold))
                .foregroundColor(.black)
                .frame(width: h * 0.085, height: h * 0.085)
                .background(Circle().fill(PadTheme.accent))
        }
        .buttonStyle(.plain)
    }
}
