import SwiftUI

/// Named coordinate space of the full-screen pad canvas. Drag translations are
/// measured in this fixed space so moving an item never feeds back into the gesture.
let padCanvasSpace = "padCanvas"

/// A control placed at its normalized saved/default center; draggable in edit mode.
struct PadItem<Content: View>: View {
    let id: String
    let size: CGSize
    let defaultCenter: CGPoint
    let bounds: CGSize
    @ObservedObject var model: PadModel
    let content: Content
    @State private var dragStart: CGPoint?

    init(id: String, size: CGSize, defaultCenter: CGPoint, bounds: CGSize,
         model: PadModel, @ViewBuilder content: () -> Content) {
        self.id = id
        self.size = size
        self.defaultCenter = defaultCenter
        self.bounds = bounds
        self.model = model
        self.content = content()
    }

    var body: some View {
        let selected = model.editMode && model.selectedItem == id
        ZStack {
            content
                .opacity(model.controlOpacity)
                .allowsHitTesting(!model.editMode)

            if model.editMode {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? PadTheme.accent.opacity(0.20) : Color.white.opacity(0.035))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(selected ? PadTheme.accent : PadTheme.accent.opacity(0.8),
                                    style: StrokeStyle(lineWidth: selected ? 2.5 : 1.5,
                                                        dash: selected ? [CGFloat]() : [6, 4]))
                    )
                    .allowsHitTesting(false)
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(selected ? PadTheme.accent : Color.white.opacity(0.5))
                    .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(dragGesture)
            }
        }
        .frame(width: size.width, height: size.height)
        .position(center)
        .zIndex(model.editMode ? (selected ? 30 : 20) : 1)
    }

    private var center: CGPoint {
        if let p = model.layout[id] {
            return CGPoint(x: p.x * bounds.width, y: p.y * bounds.height)
        }
        return defaultCenter
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(padCanvasSpace))
            .onChanged { value in
                let start: CGPoint
                if let existing = dragStart {
                    start = existing
                } else {
                    start = center
                    dragStart = start
                    if model.selectedItem != id {
                        model.selectedItem = id
                    }
                }
                // Keep the whole control inside the screen.
                let halfW = size.width / 2
                let halfH = size.height / 2
                let marginX = min(halfW, bounds.width / 2)
                let marginY = min(halfH, bounds.height / 2)
                let px = min(max(start.x + value.translation.width, marginX), bounds.width - marginX)
                let py = min(max(start.y + value.translation.height, marginY), bounds.height - marginY)
                model.setPosition(id,
                                  x: Double(px / max(bounds.width, 1)),
                                  y: Double(py / max(bounds.height, 1)))
            }
            .onEnded { _ in dragStart = nil }
    }
}
