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
            let face = h * 0.14            // ABXY button diameter
            let abxy = face * 2.88         // ABXY diamond size
            let sys = h * 0.085            // Back/Guide/Start circle
            let pillW = h * 0.20           // shoulder pill width
            let pillH = h * 0.078          // shoulder pill height
            let edgeX = h * 0.045
            let edgeTop = h * 0.035
            let edgeBottom = h * 0.045
            let gap = h * 0.02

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

            ZStack {
                // Background: soft radial vignette
                RadialGradient(colors: [PadTheme.bgCenter, PadTheme.bgEdge],
                               center: .center, startRadius: 0,
                               endRadius: max(w, h) * 0.72)

                // Joysticks: left = movement, right = camera
                PadItem(id: "lstick", size: CGSize(width: stick, height: stick),
                        defaultCenter: lsC, bounds: bounds, model: model) {
                    JoystickView(diameter: stick) { x, y in model.setLeftStick(x, y) }
                }
                PadItem(id: "rstick", size: CGSize(width: stick, height: stick),
                        defaultCenter: rsC, bounds: bounds, model: model) {
                    JoystickView(diameter: stick) { x, y in model.setRightStick(x, y) }
                }

                // D-pad
                PadItem(id: "dpad", size: CGSize(width: dpad, height: dpad),
                        defaultCenter: dpadC, bounds: bounds, model: model) {
                    DPadView(model: model, diameter: dpad)
                }

                // ABXY
                PadItem(id: "abxy", size: CGSize(width: abxy, height: abxy),
                        defaultCenter: abxyC, bounds: bounds, model: model) {
                    ABXYView(model: model, btn: face)
                }

                // Shoulders
                PadItem(id: "lb", size: CGSize(width: pillW, height: pillH),
                        defaultCenter: lbC, bounds: bounds, model: model) {
                    PadButtonView("LB", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.036, bit: PadButton.lb, model: model)
                }
                PadItem(id: "lt", size: CGSize(width: pillW, height: pillH),
                        defaultCenter: ltC, bounds: bounds, model: model) {
                    PadButtonView("LT", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.036, bit: PadButton.lt, model: model)
                }
                PadItem(id: "rt", size: CGSize(width: pillW, height: pillH),
                        defaultCenter: rtC, bounds: bounds, model: model) {
                    PadButtonView("RT", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.036, bit: PadButton.rt, model: model)
                }
                PadItem(id: "rb", size: CGSize(width: pillW, height: pillH),
                        defaultCenter: rbC, bounds: bounds, model: model) {
                    PadButtonView("RB", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.036, bit: PadButton.rb, model: model)
                }

                // System buttons
                PadItem(id: "back", size: CGSize(width: sys, height: sys),
                        defaultCenter: backC, bounds: bounds, model: model) {
                    PadButtonView("Back", symbol: "rectangle.on.rectangle",
                                  width: sys, height: sys, corner: sys / 2,
                                  textSize: h * 0.032, bit: PadButton.back, model: model)
                }
                PadItem(id: "guide", size: CGSize(width: sys, height: sys),
                        defaultCenter: guideC, bounds: bounds, model: model) {
                    PadButtonView("Guide", symbol: "smallcircle.filled.circle",
                                  width: sys, height: sys, corner: sys / 2,
                                  textSize: h * 0.034, bit: PadButton.guide, model: model)
                }
                PadItem(id: "start", size: CGSize(width: sys, height: sys),
                        defaultCenter: startC, bounds: bounds, model: model) {
                    PadButtonView("Start", symbol: "line.3.horizontal",
                                  width: sys, height: sys, corner: sys / 2,
                                  textSize: h * 0.034, bit: PadButton.start, model: model)
                }

                // Top center: status pill or edit-mode controls
                topBar(h: h)
            }
            .frame(width: w, height: h)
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

// MARK: - ABXY diamond

struct ABXYView: View {
    let model: PadModel
    let btn: CGFloat

    var body: some View {
        let off = btn * 0.94
        let green = UIColor(red: 0.30, green: 0.80, blue: 0.34, alpha: 1.0)
        let red = UIColor(red: 0.97, green: 0.38, blue: 0.34, alpha: 1.0)
        let blue = UIColor(red: 0.32, green: 0.62, blue: 0.98, alpha: 1.0)
        let yellow = UIColor(red: 0.97, green: 0.80, blue: 0.30, alpha: 1.0)
        ZStack {
            face("Y", bit: PadButton.y, color: yellow, x: 0, y: -off)
            face("X", bit: PadButton.x, color: blue, x: -off, y: 0)
            face("B", bit: PadButton.b, color: red, x: off, y: 0)
            face("A", bit: PadButton.a, color: green, x: 0, y: off)
        }
        .frame(width: off * 2 + btn, height: off * 2 + btn)
    }

    private func face(_ title: String, bit: UInt32, color: UIColor, x: CGFloat, y: CGFloat) -> some View {
        PadButtonView(title,
                      width: btn, height: btn, corner: btn / 2,
                      textSize: btn * 0.46,
                      labelColor: Color(color),
                      pressed: color.withAlphaComponent(0.50),
                      pressedStroke: color.withAlphaComponent(0.95),
                      glow: color,
                      bit: bit, model: model)
            .offset(x: x, y: y)
    }
}
