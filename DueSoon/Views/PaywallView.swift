import SwiftUI
import StoreKit

struct PaywallView: View {
    @Environment(DueStore.self) private var store
    @Environment(EntitlementManager.self) private var entitlements
    @Environment(\.dismiss) private var dismiss
    @State private var choice = "duesoon.pro.yearly"
    @State private var buying = false

    private let perks: [(String, String, String)] = [
        ("rectangle.3.group.fill", "Every widget size", "Medium & large home-screen widgets with your whole week"),
        ("bell.and.waves.left.and.right.fill", "Stacked reminders", "2 days before, the morning of, 3 hours before — your call"),
        ("link.badge.plus", "Unlimited feeds", "Two schools, a TA calendar, club events — all in one list"),
        ("function", "Final grade calculator", "Know exactly what you need on the final"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Image(systemName: "sparkles")
                    .font(.system(size: 50)).foregroundStyle(Palette.brandGradient)
                    .padding(.top, 36)
                Text("DueSoon Pro").font(.system(size: 34, weight: .heavy, design: .rounded))
                Text("Less than a coffee a month to never miss a deadline.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 16) {
                    ForEach(perks, id: \.1) { icon, title, sub in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: icon).font(.title3).foregroundStyle(Palette.brand).frame(width: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title).font(.headline)
                                Text(sub).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)

                VStack(spacing: 12) {
                    plan(id: "duesoon.pro.yearly", title: "Yearly",
                         price: entitlements.yearly?.displayPrice ?? "$14.99", per: "/ year",
                         badge: "1 WEEK FREE • SAVE 37%")
                    plan(id: "duesoon.pro.monthly", title: "Monthly",
                         price: entitlements.monthly?.displayPrice ?? "$1.99", per: "/ month", badge: nil)
                }

                if let err = entitlements.purchaseError {
                    Text(err).font(.footnote).foregroundStyle(.red)
                }

                Button {
                    Task { await buy() }
                } label: {
                    Group {
                        if buying { ProgressView().tint(.white) }
                        else { Text(choice.hasSuffix("yearly") ? "Start free week" : "Continue") }
                    }
                    .font(.headline).frame(maxWidth: .infinity).padding()
                    .background(Palette.brandGradient, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(.white)
                }
                .disabled(buying)

                HStack(spacing: 16) {
                    Button("Restore") { Task { await entitlements.restore(store: store); if store.state.isPro { dismiss() } } }
                    Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    Button("Not now") { dismiss() }
                }
                .font(.footnote).foregroundStyle(.secondary)

                Text("Cancel anytime in Settings. Subscriptions renew automatically unless cancelled at least 24 hours before the end of the period.")
                    .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 24)
        }
    }

    private func plan(id: String, title: String, price: String, per: String, badge: String?) -> some View {
        let selected = choice == id
        return Button { choice = id } label: {
            HStack {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(selected ? Palette.brand : .secondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    if let badge {
                        Text(badge).font(.caption2.weight(.bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Palette.brand.opacity(0.15), in: Capsule())
                            .foregroundStyle(Palette.brand)
                    }
                }
                Spacer()
                Text(price).font(.headline) + Text(" \(per)").font(.caption).foregroundColor(.secondary)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 16).stroke(selected ? Palette.brand : Color.secondary.opacity(0.3), lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func buy() async {
        guard let product = entitlements.products.first(where: { $0.id == choice }) else {
            entitlements.purchaseError = "Store unavailable. Run from Xcode to use the test StoreKit config."
            return
        }
        buying = true
        defer { buying = false }
        if await entitlements.purchase(product, store: store) { dismiss() }
    }
}
