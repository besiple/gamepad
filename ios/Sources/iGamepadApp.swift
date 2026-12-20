import SwiftUI

@main
struct iGamepadApp: App {
    @StateObject private var model = PadModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .preferredColorScheme(.dark)
        }
    }
}
