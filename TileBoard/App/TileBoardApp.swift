import SwiftUI
import Combine

@main
struct TileBoardApp: App {
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        MenuBarExtra("TileBoard", systemImage: "rectangle.split.3x1") {
            MenuBarView(appModel: appModel)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsRootView(appModel: appModel)
                .frame(minWidth: 920, minHeight: 640)
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    let config: ConfigManager
    let controller: LayoutController
    private var cancellables = Set<AnyCancellable>()

    init() {
        let config = ConfigManager()
        self.config = config
        self.controller = LayoutController(config: config)

        config.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        controller.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        #if DEBUG
        FrameMathTests.runSmokeChecks()
        #endif
    }
}
