// ToggleWear Mini: starting the app.
//
// What to look for in this file:
//   1. Reading the mobile key              -> readKey()
//   2. Starting the SDK with a context     -> init()
//
// The flags are read in Store.swift. The screen is in ContentView.swift.

import LaunchDarkly
import SwiftUI

@main
struct LDSampleAppiOS: App {
    private let store = Store()

    init() {
        // The mobile key comes from the Config.xcconfig file.
        guard let mobileKey = readKey("LD_MOBILE_KEY") else {
            let message = "LD_MOBILE_KEY is not set. Add it to the Config.xcconfig file."
            fputs(message + "\n", stderr)
            store.message = message
            return
        }

        // autoEnvAttributes can add details about the app and the device to
        // every context. It is off here so that LaunchDarkly sees exactly
        // the context built in buildContext().
        var config = LDConfig(mobileKey: mobileKey, autoEnvAttributes: .disabled)

        // evaluationReasons asks LaunchDarkly to also send the reason for
        // each flag value. The SDK leaves reasons out unless you ask.
        config.evaluationReasons = true

        // Start the SDK. It opens a streaming connection to LaunchDarkly,
        // and waits up to 5 seconds for the first set of flag values. The
        // first shopper (Guest) is the context it starts with.
        LDClient.start(config: config, context: buildContext(SHOPPERS[0]), startWaitSeconds: 5) { [store] timedOut in
            if timedOut {
                fputs("LaunchDarkly SDK failed to initialize. Flags will use fallback values.\n", stderr)
            } else {
                print("LaunchDarkly SDK successfully initialized!")
            }
            store.showEverything()
        }

        // Listen for flag changes. This can be done as soon as start() has
        // been called.
        store.observeFlags()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
        }
    }
}

// Xcode copies LD_MOBILE_KEY from Config.xcconfig into the app's Info.plist
// when it builds the app. This reads it back.
func readKey(_ name: String) -> String? {
    let value = Bundle.main.object(forInfoDictionaryKey: name) as? String
    return (value ?? "").isEmpty ? nil : value
}
