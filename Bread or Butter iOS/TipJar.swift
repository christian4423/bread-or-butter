//
//  TipJar.swift
//  Bread or Butter (iOS companion)
//
//  An optional "tip jar" — three consumable In-App Purchases that unlock
//  nothing. Bread or Butter is free; tips are purely a thank-you. Kept
//  deliberately simple (finish the transaction, show gratitude) so there's no
//  entitlement to restore and nothing for App Review to second-guess.
//
//  The product IDs below must match the Consumable IAPs created in App Store
//  Connect (and in the bundled BreadOrButter.storekit file for simulator
//  testing).
//

import SwiftUI
import StoreKit

@MainActor
final class TipJar: ObservableObject {

    // Product IDs use underscores, not hyphens — App Store Connect product IDs
    // allow letters, numbers, periods, and underscores only (no "-").
    static let smallID = "com.matsoukis.bread_and_butter.tip.small"    // $0.99
    static let mediumID = "com.matsoukis.bread_and_butter.tip.medium"  // $2.99
    static let largeID = "com.matsoukis.bread_and_butter.tip.large"    // $4.99

    /// Consumable product IDs, smallest → largest. Must match App Store Connect.
    static let productIDs = [smallID, mediumID, largeID]

    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoading = false
    @Published private(set) var purchasing: Product.ID?
    @Published private(set) var didTip = false
    @Published var errorMessage: String?

    /// A long-lived listener for transactions that arrive outside of a direct
    /// `purchase()` call — Ask to Buy approvals, purchases interrupted last
    /// session, or a tip made on another device. Started at launch so no
    /// successful purchase is ever missed (StoreKit best practice). Consumables
    /// unlock nothing, so we simply finish each one.
    private var updatesListener: Task<Void, Never>?

    init() {
        updatesListener = Task { [weak self] in
            for await update in Transaction.updates {
                guard self != nil else { return }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
            }
        }
    }

    deinit {
        updatesListener?.cancel()
    }

    /// Load products once. Safe to call repeatedly (e.g. from `.task`).
    func load() async {
        guard products.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { $0.price < $1.price }
        } catch {
            errorMessage = "Couldn't load tips. Please try again."
        }
    }

    /// Purchase a tip. Consumable → finish immediately; nothing to unlock.
    func tip(_ product: Product) async {
        purchasing = product.id
        defer { purchasing = nil }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    didTip = true
                }
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = "Something went wrong with that tip."
        }
    }
}

struct TipJarView: View {
    @ObservedObject var jar: TipJar
    @Environment(\.dismiss) private var dismiss

    private let butter = Color(red: 0.953, green: 0.792, blue: 0.376)
    private let bread = Color(red: 0.910, green: 0.604, blue: 0.235)

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [butter.opacity(0.25), bread.opacity(0.25)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                if jar.didTip {
                    thankYou
                } else {
                    jarContents
                }
            }
            .navigationTitle("Tip jar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await jar.load() }
            .alert("Hmm", isPresented: Binding(
                get: { jar.errorMessage != nil },
                set: { if !$0 { jar.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(jar.errorMessage ?? "")
            }
        }
    }

    private var jarContents: some View {
        VStack(spacing: 18) {
            Text("🧈")
                .font(.system(size: 60))
                .padding(.top, 24)

            Text("Bread or Butter is free.")
                .font(.title3.bold())
            Text("If it made you smile, you can leave a tip. Nothing gets unlocked — it's just a thank-you that keeps the butter melting. 🍞")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            if jar.isLoading && jar.products.isEmpty {
                ProgressView().padding(.top, 12)
            } else if jar.products.isEmpty {
                Text("Tips aren't available right now.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)
            } else {
                VStack(spacing: 10) {
                    ForEach(jar.products, id: \.id) { product in
                        tipButton(product)
                    }
                }
                .padding(.top, 8)
            }

            Spacer()
        }
        .padding(24)
    }

    private func tipButton(_ product: Product) -> some View {
        Button {
            Task { await jar.tip(product) }
        } label: {
            HStack {
                Text(tipLabel(for: product))
                    .fontWeight(.medium)
                Spacer()
                if jar.purchasing == product.id {
                    ProgressView()
                } else {
                    Text(product.displayPrice)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.bordered)
        .tint(bread)
        .disabled(jar.purchasing != nil)
    }

    /// A playful label per tier, falling back to the store display name.
    private func tipLabel(for product: Product) -> String {
        switch product.id {
        case TipJar.smallID:  return "A pat of butter"
        case TipJar.mediumID: return "A warm slice"
        case TipJar.largeID:  return "The whole loaf"
        default:              return product.displayName
        }
    }

    private var thankYou: some View {
        VStack(spacing: 16) {
            Text("🎉")
                .font(.system(size: 64))
            Text("Thank you!")
                .font(.largeTitle.bold())
            Text("You're the butter to our bread. 🧈🍞")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Done") { dismiss() }
                .buttonStyle(.borderedProminent)
                .tint(bread)
                .padding(.top, 8)
        }
        .padding(32)
    }
}

#Preview {
    TipJarView(jar: TipJar())
}
