// ToggleWear Mini: the screen.
//
// These views only show the values in the Store. There are no LaunchDarkly
// calls in this file. SwiftUI draws a view again when a Store value it uses
// changes, so the screen updates as soon as a flag changes.

import SwiftUI

// The colours of the ToggleWear web page.
extension Color {
    static let lime = Color(red: 0xDD / 255, green: 0xFF / 255, blue: 0x46 / 255)
    static let brandBlue = Color(red: 0x40 / 255, green: 0x5B / 255, blue: 0xFF / 255)
    static let sky = Color(red: 0x3D / 255, green: 0xD6 / 255, blue: 0xF5 / 255)
    static let ink = Color(red: 0x19 / 255, green: 0x19 / 255, blue: 0x19 / 255)
    static let navBar = Color(red: 0x10 / 255, green: 0x10 / 255, blue: 0x10 / 255)
    static let darkPanel = Color(red: 0x2C / 255, green: 0x2C / 255, blue: 0x2C / 255)
    static let grayText = Color(red: 0x6D / 255, green: 0x6E / 255, blue: 0x71 / 255)
    static let mutedText = Color(red: 0xA7 / 255, green: 0xA9 / 255, blue: 0xAC / 255)
}

struct ContentView: View {
    let store: Store

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 10) {
                    VStack(spacing: 0) {
                        AnnouncementBar(store: store)
                        NavBar(store: store)
                        Hero { withAnimation { scroll.scrollTo("best-sellers", anchor: .top) } }
                    }

                    // Flag: earlyAccessDrop. The section is only shown when it is true.
                    if store.earlyAccessDrop {
                        Panel(background: .lime) {
                            Eyebrow("Early access")
                            Heading("The new drop, before everyone else.")
                            ProductGrid(products: store.products.filter(\.earlyAccess), addToCart: store.addToCart)
                        }
                        .accessibilityIdentifier("early-access")
                    }

                    // Flag: memberPricing. It decides whether products have a member price.
                    Panel(background: .white) {
                        Heading("Best sellers")
                        ProductGrid(products: store.products, addToCart: store.addToCart)
                    }
                    .id("best-sellers")

                    UnderTheHood(store: store)

                    Text("ToggleWear Mini is a LaunchDarkly sample app. Nothing here is really for sale.")
                        .font(.footnote)
                        .foregroundStyle(Color.mutedText)
                        .multilineTextAlignment(.center)
                        .padding(32)
                }
            }
        }
        .background(Color.ink)
    }
}

// --- Flag: announcementOffer (string) ---------------------------------------

struct AnnouncementBar: View {
    let store: Store

    var body: some View {
        Text(text)
            .font(.caption.monospaced())
            .multilineTextAlignment(.center)
            .foregroundStyle(store.announcementOffer == "member-message" ? Color.white : Color.ink)
            .padding(.vertical, 8)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(background)
            .accessibilityIdentifier("announcement")
    }

    // What each value of the announcementOffer flag looks like on the screen.
    var text: String {
        if let message = store.message {
            return message
        }
        switch store.announcementOffer {
        case "first-order-discount": return "New customer, new perks: 10% off your first order. Use code WELCOME"
        case "member-message": return "Loyalty status: activated. Enjoy early access and member-only pricing."
        default: return "Free shipping on swag orders over $75 USD"
        }
    }

    var background: Color {
        switch store.announcementOffer {
        case "first-order-discount": return .sky
        case "member-message": return .brandBlue
        default: return .lime
        }
    }
}

// --- The "Shop as" menu -----------------------------------------------------

struct NavBar: View {
    let store: Store

    var body: some View {
        HStack {
            Image("logo")
                .resizable()
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            Text("ToggleWear")
                .font(.title2.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer()
            Text("Shop as")
                .font(.subheadline)
                .foregroundStyle(Color.mutedText)

            // Choosing a name calls switchShopper(), which is in Store.swift.
            Picker("Shop as", selection: Binding(get: { store.shopper }, set: { store.switchShopper($0) })) {
                ForEach(SHOPPERS, id: \.self) { shopper in
                    Text(shopper.name).tag(shopper)
                }
            }
            .tint(.white)
            .fixedSize()
            .disabled(store.switching)
            .accessibilityIdentifier("shopper-select")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .frame(height: 64)
        .background(Color.navBar)
    }
}

// --- The rest of the screen -------------------------------------------------

struct Hero: View {
    let shopSwag: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Eyebrow("LaunchDarkly swag")
            Text("Official swag for all Control Freaks.")
                .font(.system(size: 36, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Button("Shop swag", action: shopSwag)
                .fontWeight(.semibold)
                .foregroundStyle(Color.ink)
                .padding(.vertical, 14)
                .padding(.horizontal, 28)
                .background(Color.lime, in: RoundedRectangle(cornerRadius: 12))
                .padding(.top, 28)
            Image("hero")
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 30))
                .padding(.top, 40)
                .accessibilityLabel("A person wearing a black ToggleWear hoodie")
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
    }
}

struct ProductGrid: View {
    let products: [Product]
    let addToCart: (Product) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 20, alignment: .top)], spacing: 20) {
            ForEach(products) { product in
                ProductCard(product: product) { addToCart(product) }
            }
        }
    }
}

struct ProductCard: View {
    let product: Product
    let addToCart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            details
                .accessibilityElement(children: .combine)

            // The button calls addToCart(), which is in Store.swift.
            Button("Add to cart", action: addToCart)
                .font(.footnote.weight(.semibold))
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.ink))
                .padding(.top, 10)
                .accessibilityIdentifier("add-to-cart-\(product.name)")
        }
        .font(.subheadline)
    }

    var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(product.image)
                .resizable()
                .aspectRatio(620 / 880, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .accessibilityLabel(product.name)
            Text(product.name)
                .font(.headline)
                .padding(.top, 8)
            if let memberPrice = product.memberPrice {
                Text("$\(product.price)").strikethrough().foregroundStyle(Color.grayText)
                    + Text(" $\(memberPrice) USD")
                Text("Member price")
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .padding(.vertical, 2)
                    .padding(.horizontal, 8)
                    .background(Color.brandBlue, in: Capsule())
            } else {
                Text("$\(product.price) USD")
            }
        }
    }
}

// --- "What LaunchDarkly sees" panel -----------------------------------------

struct UnderTheHood: View {
    let store: Store

    var body: some View {
        Panel(background: .darkPanel) {
            Eyebrow("Under the hood")
            Heading("What LaunchDarkly sees")

            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 12) {
                    SubHeading("Context")
                    Text(store.context)
                        .accessibilityIdentifier("context-view")
                }

                VStack(alignment: .leading, spacing: 12) {
                    SubHeading("Flags")
                    Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                        GridRow {
                            Text("Flag key").bold()
                            Text("Value").bold()
                            Text("Reason").bold()
                        }
                        ForEach(store.flags) { flag in
                            FlagRow(flag: flag)
                        }
                    }
                    // Small enough for the longest row to fit on an iPhone.
                    .font(.system(size: 9, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 12) {
                    SubHeading("Change listener log")
                    ForEach(Array(store.changeLog.enumerated()), id: \.offset) { _, line in
                        Text(line)
                    }
                    Text("Change a flag in LaunchDarkly, or switch shoppers, and the changes show up here.")
                        .foregroundStyle(Color.mutedText)
                }

                VStack(alignment: .leading, spacing: 12) {
                    SubHeading("Custom event log")
                    ForEach(Array(store.eventLog.enumerated()), id: \.offset) { _, line in
                        Text(line)
                    }
                    Text("Add something to your cart, and the event sent to LaunchDarkly shows up here.")
                        .foregroundStyle(Color.mutedText)
                }
            }
            .font(.caption.monospaced())
        }
        .foregroundStyle(.white)
    }
}

struct FlagRow: View {
    let flag: FlagDetail

    var body: some View {
        GridRow {
            Text(flag.key)
            Text(flag.value)
            Text(flag.reason)
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("flag-\(flag.key)")
    }
}

// --- Small building blocks --------------------------------------------------

struct Panel<Content: View>: View {
    let background: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .foregroundStyle(background == .darkPanel ? Color.white : Color.ink)
        .background(background, in: RoundedRectangle(cornerRadius: 30))
        .padding(.horizontal, 10)
    }
}

struct Eyebrow: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(.caption.monospaced())
            .kerning(1)
            .padding(.bottom, 12)
    }
}

struct Heading: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.title.bold())
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 24)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SubHeading: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.footnote.monospaced().bold())
            .foregroundStyle(Color.lime)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    ContentView(store: Store())
}
