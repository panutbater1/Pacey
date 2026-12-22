import SwiftUI

// Pacey on the iPhone: a thin native shell around the same web app as web-dist/.
// The web files are copied into the app at build time (see the "Build web app" step in Xcode).
@main
struct PaceyApp: App {
    var body: some Scene {
        WindowGroup {
            PaceyWebView()
                .ignoresSafeArea() // the web page keeps clear of the notch and home bar itself (env(safe-area-inset-*))
                .background(Color("LaunchBackground").ignoresSafeArea())
                .preferredColorScheme(.dark)
        }
    }
}
