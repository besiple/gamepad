import SwiftUI
import UIKit

struct ContentView: View {
    @ObservedObject var model: PadModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false

    private let accent = Color(red: 0.13, green: 0.75, blue: 0.82)

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let face = h * 0.185
            let cell = h * 0.115
            let pillW = h * 0.22
            let pillH = h * 0.10
            let stick = h * 0.58
            let padH = h * 0.07
            let padV = h * 0.05
            let gap = h * 0.025
            let dark = Color(white: 0.11)

            ZStack {
                Color.black

                // LB / LT (top left)
                HStack(spacing: gap) {
                    PadButtonView(title: "LB", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.042, normal: dark, pressed: accent,
                                  bit: PadButton.lb, model: model)
                    PadButtonView(title: "LT", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.042, normal: dark, pressed: accent,
                                  bit: PadButton.lt, model: model)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.leading, padH)
                .padding(.top, padV)

                // RT / RB (top right)
                HStack(spacing: gap) {
                    PadButtonView(title: "RT", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.042, normal: dark, pressed: accent,
                                  bit: PadButton.rt, model: model)
                    PadButtonView(title: "RB", width: pillW, height: pillH, corner: pillH / 2,
                                  textSize: h * 0.042, normal: dark, pressed: accent,
                                  bit: PadButton.rb, model: model)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.trailing, padH)
                .padding(.top, padV)

                // Left stick (bottom left)
                JoystickView(model: model, diameter: stick)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, padH)
                    .padding(.bottom, padV)

                // Status pill (top center)
                statusPill(h: h)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, padV * 0.55)

                // Back / Guide / Start + D-pad (bottom center)
                VStack(spacing: h * 0.03) {
                    HStack(spacing: h * 0.022) {
                        PadButtonView(title: "BACK", width: h * 0.17, height: h * 0.075,
                                      corner: h * 0.0375, textSize: h * 0.028,
                                      normal: dark, pressed: accent, bit: PadButton.back, model: model)
                        PadButtonView(title: "GUIDE", width: h * 0.17, height: h * 0.075,
                                      corner: h * 0.0375, textSize: h * 0.028,
                                      normal: dark, pressed: accent, bit: PadButton.guide, model: model)
                        PadButtonView(title: "START", width: h * 0.17, height: h * 0.075,
                                      corner: h * 0.0375, textSize: h * 0.028,
                                      normal: dark, pressed: accent, bit: PadButton.start, model: model)
                    }
                    DPadView(model: model, cell: cell)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, padV)

                // A / B / X / Y (bottom right)
                ABXYView(model: model, btn: face)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, padH)
                    .padding(.bottom, padV)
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
            color = model.ackAlive ? .green : .red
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
            HStack(spacing: 7) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                Text(text)
                    .font(.system(size: h * 0.032, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
                Image(systemName: "gearshape.fill")
                    .font(.system(size: h * 0.032, weight: .semibold))
                    .foregroundColor(.white.opacity(0.55))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.white.opacity(0.08)))
            .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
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
        let off = btn * 0.95
        ZStack {
            face("Y", bit: PadButton.y, color: Color(red: 0.95, green: 0.76, blue: 0.25), x: 0, y: -off)
            face("X", bit: PadButton.x, color: Color(red: 0.30, green: 0.62, blue: 0.95), x: -off, y: 0)
            face("B", bit: PadButton.b, color: Color(red: 0.95, green: 0.36, blue: 0.33), x: off, y: 0)
            face("A", bit: PadButton.a, color: Color(red: 0.45, green: 0.85, blue: 0.36), x: 0, y: off)
        }
        .frame(width: off * 2 + btn, height: off * 2 + btn)
    }

    private func face(_ title: String, bit: UInt32, color: Color, x: CGFloat, y: CGFloat) -> some View {
        PadButtonView(title: title, width: btn, height: btn, corner: btn / 2,
                      textSize: btn * 0.42,
                      normal: Color(white: 0.11), pressed: color,
                      bit: bit, model: model)
            .offset(x: x, y: y)
    }
}

// MARK: - D-pad

struct DPadView: View {
    let model: PadModel
    let cell: CGFloat
    private let gap: CGFloat = 4

    var body: some View {
        let size = cell * 3 + gap * 2
        ZStack {
            RoundedRectangle(cornerRadius: cell * 0.35, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .frame(width: size, height: size)
            arrow("chevron.up", bit: PadButton.up, x: 0, y: -(cell + gap))
            arrow("chevron.left", bit: PadButton.left, x: -(cell + gap), y: 0)
            arrow("chevron.right", bit: PadButton.right, x: cell + gap, y: 0)
            arrow("chevron.down", bit: PadButton.down, x: 0, y: cell + gap)
            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: cell * 0.45, height: cell * 0.45)
                .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
    }

    private func arrow(_ name: String, bit: UInt32, x: CGFloat, y: CGFloat) -> some View {
        ZStack {
            TouchButtonRepresentable(
                normal: UIColor(white: 0.11, alpha: 1.0),
                pressed: UIColor(red: 0.13, green: 0.75, blue: 0.82, alpha: 1.0),
                corner: cell * 0.28,
                onDown: { model.press(bit) },
                onUp: { model.release(bit) }
            )
            Image(systemName: name)
                .font(.system(size: cell * 0.42, weight: .bold))
                .foregroundColor(.white.opacity(0.9))
                .allowsHitTesting(false)
        }
        .frame(width: cell, height: cell)
        .offset(x: x, y: y)
    }
}
