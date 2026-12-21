import SwiftUI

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
        ZStack {
            content
                .opacity(model.controlOpacity)
                .allowsHitTesting(!model.editMode)

            if model.editMode {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.035))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(PadTheme.accent.opacity(0.9),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    )
                    .allowsHitTesting(false)
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.45))
                    .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(dragGesture)
            }
        }
        .frame(width: size.width, height: size.height)
        .position(center)
        .zIndex(model.editMode ? 20 : 1)
    }

    private var center: CGPoint {
        if let p = model.layout[id] {
            return CGPoint(x: p.x * bounds.width, y: p.y * bounds.height)
        }
        return defaultCenter
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? center
                if dragStart == nil { dragStart = start }
                let x = Double((start.x + value.translation.width) / max(bounds.width, 1))
                let y = Double((start.y + value.translation.height) / max(bounds.height, 1))
                model.setPosition(id, x: x, y: y)
            }
            .onEnded { _ in dragStart = nil }
    }
}
