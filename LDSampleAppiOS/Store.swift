// ToggleWear Mini: sample data and the LaunchDarkly calls.
//
// What to look for in this file:
//   1. Building a context                  -> buildContext()
//   2. Listening for flag changes          -> observeFlags()
//   3. Reading flag values                 -> showAnnouncement(), showEarlyAccess(), showProducts()
//   4. Switching to a different context    -> switchShopper()

import Foundation
import LaunchDarkly
import Observation

// ---------------------------------------------------------------------------
// Sample data
// ---------------------------------------------------------------------------

struct Shopper: Hashable {
    let key: String
    let name: String
    let role: String
    let tier: String
    let anonymous: Bool
}

struct Product: Identifiable {
    let name: String
    let price: Int          // whole US dollars
    let image: String
    let earlyAccess: Bool
    var memberPrice: Int?   // nil when there is no member price

    var id: String { name }
}

// The people you can "shop as". The first one (Guest) starts selected.
let SHOPPERS = [
    Shopper(key: "guest", name: "Guest", role: "shopper", tier: "none", anonymous: true),
    Shopper(key: "alex-rivera", name: "Alex Rivera", role: "shopper", tier: "gold", anonymous: false),
    Shopper(key: "diane-whitaker", name: "Diane Whitaker", role: "shopper", tier: "platinum", anonymous: false),
    Shopper(key: "megan-caldwell", name: "Megan Caldwell", role: "beta", tier: "none", anonymous: false),
    Shopper(key: "chris-donovan", name: "Chris Donovan", role: "developer", tier: "none", anonymous: false),
]

let PRODUCTS = [
    Product(name: "ToggleWear Hoodie", price: 68, image: "hoodie", earlyAccess: true),
    Product(name: "ToggleWear Tee", price: 34, image: "tee", earlyAccess: true),
    Product(name: "Bucket Hat", price: 34, image: "bucket-hat", earlyAccess: true),
    Product(name: "Checkerboard Socks", price: 18, image: "socks", earlyAccess: true),
    Product(name: "ToggleWear Cap", price: 32, image: "cap", earlyAccess: false),
    Product(name: "Enamel Mug Set", price: 28, image: "mugs", earlyAccess: false),
    Product(name: "Sticker Pack", price: 12, image: "stickers", earlyAccess: false),
    Product(name: "Canvas Tote", price: 24, image: "tote", earlyAccess: false),
]

// ---------------------------------------------------------------------------
// LaunchDarkly
// ---------------------------------------------------------------------------

// A context tells LaunchDarkly who a flag is being evaluated for.
// Targeting rules match on its attributes (here: role and tier).
func buildContext(_ shopper: Shopper) -> LDContext {
    var builder = LDContextBuilder(key: shopper.key)
    builder.kind("user")
    builder.name(shopper.name)
    builder.anonymous(shopper.anonymous)
    builder.trySetValue("role", .string(shopper.role))
    builder.trySetValue("tier", .string(shopper.tier))

    // build() only fails for a context with no key, and every shopper has one.
    switch builder.build() {
    case .success(let context):
        return context
    case .failure(let error):
        fatalError("Could not build the context for \(shopper.key): \(error)")
    }
}

// The values the screen shows. SwiftUI draws a view again when a value it
// uses changes, so the functions below only have to set these.
@Observable
final class Store {
    var shopper = SHOPPERS[0]
    var switching = false            // true while a shopper switch is running
    var message: String?             // a problem to show in the bar at the top

    var announcementOffer = "free-shipping"
    var earlyAccessDrop = false
    var memberPricing = false
    var products = PRODUCTS

    var context = ""                 // the current context, as JSON
    var changeLog: [String] = []     // newest first

    // The flag values we saw last, for the change log.
    private var lastValues: [LDFlagKey: LDValue] = [:]

    // Listen for flag changes. Each listener runs when someone changes that
    // flag in LaunchDarkly and the change affects the current context. The
    // SDK calls the listeners on the main thread.
    func observeFlags() {
        guard let ldClient = LDClient.get() else { return }

        ldClient.observe(key: "announcementOffer", owner: self) { [weak self] _ in self?.showAnnouncement() }
        ldClient.observe(key: "earlyAccessDrop", owner: self) { [weak self] _ in self?.showEarlyAccess() }
        ldClient.observe(key: "memberPricing", owner: self) { [weak self] _ in self?.showProducts() }

        // This listener hears about every flag change. We use it for the log.
        ldClient.observeAll(owner: self) { [weak self] changedFlags in self?.logChanges(changedFlags) }
    }

    // Tell LaunchDarkly we are now a different shopper. The SDK fetches the
    // flag values for the new context, then we show them.
    func switchShopper(_ newShopper: Shopper) {
        guard let ldClient = LDClient.get() else { return }
        shopper = newShopper

        // Lock the menu until this switch finishes. Two switches at the same
        // time could finish in the wrong order and show the wrong shopper.
        switching = true

        ldClient.identify(context: buildContext(newShopper)) { [weak self] result in
            // If LaunchDarkly cannot be reached, identify() does not
            // complete. The flags then use their fallback values.
            if result != .complete {
                fputs("LaunchDarkly could not switch shoppers. Using fallback values. (\(result))\n", stderr)
            }
            self?.switching = false
            self?.showEverything()
        }
    }

    func showEverything() {
        showAnnouncement()
        showEarlyAccess()
        showProducts()
        showContext()
    }

    // --- Flag: announcementOffer (string) ----------------------------------

    func showAnnouncement() {
        // defaultValue is the fallback value, used when the flag does not
        // exist or LaunchDarkly cannot be reached.
        announcementOffer = LDClient.get()?.stringVariation(forKey: "announcementOffer", defaultValue: "free-shipping") ?? "free-shipping"
    }

    // --- Flag: earlyAccessDrop (boolean) -----------------------------------

    func showEarlyAccess() {
        earlyAccessDrop = LDClient.get()?.boolVariation(forKey: "earlyAccessDrop", defaultValue: false) ?? false
    }

    // --- Flag: memberPricing (boolean) -------------------------------------

    func showProducts() {
        memberPricing = LDClient.get()?.boolVariation(forKey: "memberPricing", defaultValue: false) ?? false

        // Members pay 15% less.
        products = PRODUCTS.map { product in
            var product = product
            product.memberPrice = memberPricing ? Int((Double(product.price) * 0.85).rounded()) : nil
            return product
        }
    }

    // --- "What LaunchDarkly sees" panel ------------------------------------

    func showContext() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(buildContext(shopper)) {
            context = String(decoding: data, as: UTF8.self)
        }
    }

    // `changedFlags` has one entry for each flag that has a new value.
    //
    // Each entry has an oldValue too, but it is empty after a switch to a
    // shopper the SDK has not seen before. So we remember the last value of
    // each flag ourselves, and only use oldValue until we have one.
    func logChanges(_ changedFlags: [LDFlagKey: LDChangedFlag]) {
        let time = Date().formatted(date: .omitted, time: .standard)
        for (key, change) in changedFlags.sorted(by: { $0.key < $1.key }) {
            let previous = lastValues[key] ?? change.oldValue
            lastValues[key] = change.newValue

            // The first value of a flag is not a change, and a switch can
            // report a flag whose value is the same as before.
            if previous == .null || previous == change.newValue {
                continue
            }
            changeLog.insert("\(time)  \(key): \(describe(previous)) → \(describe(change.newValue))", at: 0)
        }
    }
}

// Flag values arrive as LDValue, which can hold any JSON type.
func describe(_ value: LDValue) -> String {
    switch value {
    case .bool(let bool): return String(bool)
    case .string(let string): return string
    case .number(let number): return String(number)
    default: return String(describing: value)
    }
}
