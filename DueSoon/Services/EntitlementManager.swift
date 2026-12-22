import Foundation
import Observation
import StoreKit

/// StoreKit 2 subscriptions. In the simulator, purchases are served by DueSoon.storekit
/// (wired into the Run scheme), so no Apple Developer account is needed to test.
@MainActor @Observable
final class EntitlementManager {
    static let productIDs = ["duesoon.pro.monthly", "duesoon.pro.yearly"]

    private(set) var products: [Product] = []
    private(set) var isPro = false
    var purchaseError: String?
    private var updatesTask: Task<Void, Never>?

    func start(store: DueStore) async {
        if Pricing.everythingFree { return }
        if CommandLine.arguments.contains("-pro") { isPro = true; return }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let t) = update { await t.finish() }
                await self?.refreshEntitlements(store: store)
            }
        }
        do {
            products = try await Product.products(for: Self.productIDs).sorted { $0.price < $1.price }
        } catch {
            products = []
        }
        await refreshEntitlements(store: store)
    }

    func refreshEntitlements(store: DueStore) async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, Self.productIDs.contains(t.productID), t.revocationDate == nil {
                active = true
            }
        }
        isPro = active
        store.setSubscribed(active)
    }

    func purchase(_ product: Product, store: DueStore) async -> Bool {
        purchaseError = nil
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification {
                    await t.finish()
                    await refreshEntitlements(store: store)
                    return true
                }
                purchaseError = "Purchase couldn't be verified."
            case .userCancelled, .pending: break
            @unknown default: break
            }
        } catch {
            purchaseError = error.localizedDescription
        }
        return false
    }

    func restore(store: DueStore) async {
        try? await AppStore.sync()
        await refreshEntitlements(store: store)
    }

    var monthly: Product? { products.first { $0.id == "duesoon.pro.monthly" } }
    var yearly: Product? { products.first { $0.id == "duesoon.pro.yearly" } }
}
