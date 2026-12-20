import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var model: PadModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false

    private let neon = PadTheme.accent

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let face = h * 0.165          // ABXY diameter
            let dpad = h * 0.38           // D-pad diameter
            let stick = h * 0.60          // left joystick diameter
            let pillW = h * 0.21          // shoulder pill width
            let pillH = h * 0.092         // shoulder pill height
            let sys = h * 0.092           // back/guide/start circle
            let edge = h * 0.042
            let gap = h * 0.022

            ZStack {
                // Background: soft radial vignette
                RadialGradient(colors: [PadTheme.bgCenter, PadTheme.bgEdge],
                               center: .center, startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.72)

                // LB / LT (top left)
                HStack(spacing: gap) {
                    PadButtonView("LB", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.038, bit: PadButton.lb, model: model)
                    PadButtonView("LT", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.038, bit: PadButton.lt, model: model)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.leading, edge)
                .padding(.top, edge)

                // RT / RB (top right)
                HStack(spacing: gap) {
                    PadButtonView("RT", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.038, bit: PadButton.rt, model: model)
                    PadButtonView("RB", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.038, bit: PadButton.rb, model: model)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.trailing, edge)
                .padding(.top, edge)

                // Left stick (bottom left)
                JoystickView(model: model, diameter: stick)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, edge)
                    .padding(.bottom, edge * 0.9)

                // Status pill (top center)
                statusPill(h: h)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, h * 0.022)

                // Back / Guide / Start + D-pad (bottom center)
                VStack(spacing: h * 0.035) {
                    HStack(spacing: h * 0.04) {
                        PadButtonView("Back", symbol: "rectangle.on.rectangle",
                                      width: sys, height: sys, corner: sys / 2,
                                      textSize: h * 0.034, bit: PadButton.back, model: model)
                        PadButtonView("Guide", symbol: "smallcircle.filled.circle",
                                      width: sys, height: sys, corner: sys / 2,
                                      textSize: h * 0.036, bit: PadButton.guide, model: model)
                        PadButtonView("Start", symbol: "line.3.horizontal",
                                      width: sys, height: sys, corner: sys / 2,
                                      textSize: h * 0.036, bit: PadButton.start, model: model)
                    }
                    DPadView(model: model, diameter: dpad)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, edge * 0.9)

                // A / B / X / Y (bottom right)
                ABXYView(model: model, btn: face)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, edge * 1.1)
                    .padding(.bottom, edge * 0.9)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            model.start()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                model.becameActive()
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(model: model)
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
                      textSize: btn * 0.44,
                      labelColor: Color(color),
                      pressed: color.withAlphaComponent(0.50),
                      pressedStroke: color.withAlphaComponent(0.95),
                      glow: color,
                      bit: bit, model: model)
            .offset(x: x, y: y)
    }
}
