import SwiftUI

struct ContentView: View {
    @StateObject private var holder = GameHolder()

    var body: some View {
        GameRootView(controller: holder.controller, hud: holder.controller.hud)
    }
}

private struct GameRootView: View {
    let controller: GameController
    @ObservedObject var hud: GameHUDModel

    var body: some View {
        ZStack {
            SceneViewContainer(controller: controller)
                .ignoresSafeArea()

            if hud.isStarted && !hud.isPaused {
                TouchControlsView(
                    controller: controller,
                    inVehicle: hud.inVehicle,
                    nearCarHighlight: hud.nearVehicleHighlight
                )
                .ignoresSafeArea()
            }

            GameHUDView(hud: hud, controller: controller)
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }
}

private final class GameHolder: ObservableObject {
    let controller = GameController()
}

#if DEBUG
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .preferredColorScheme(.dark)
    }
}
#endif

