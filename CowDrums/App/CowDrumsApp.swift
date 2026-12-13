import SwiftUI

@main
struct CowDrumsApp: App {
    @StateObject private var vm = DrumMachineViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(vm)
                .preferredColorScheme(.dark)
        }
    }
}
