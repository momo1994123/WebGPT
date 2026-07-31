import SwiftUI

@main
struct WebGPTApp: App {
    var body: some Scene {
        WindowGroup {
            WebViewContainer()
                .background(Color(UIColor.systemBackground).ignoresSafeArea())
        }
    }
}
