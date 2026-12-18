//
//  TipJarManager.swift
//  Purgio
//
//  Created by ZeynepMüslim on 18.04.2026.
//

import Foundation
import StoreKit
import UIKit

// MARK: - Strings

private enum Strings {
    static let verificationFailed = NSLocalizedString(
        "tipJar.verificationFailed", comment: "Error when the App Store couldn't verify a tip purchase")
}

@MainActor
final class TipJarManager: ObservableObject {

    static let shared = TipJarManager()

    enum PurchaseState: Equatable {
        case idle
        case purchasing
        case success
        case failed(String)
    }

    enum StoreError: LocalizedError {
        case verificationFailed

        var errorDescription: String? {
            Strings.verificationFailed
        }
    }

    private let productIDs: [String] = [
        "com.zeynepmuslim.purgio.tip.small",
        "com.zeynepmuslim.purgio.tip.medium",
        "com.zeynepmuslim.purgio.tip.large"
    ]

    @Published private(set) var products: [Product] = []
    @Published private(set) var purchaseState: PurchaseState = .idle

    private var updateListenerTask: Task<Void, Never>?

    private init() {
        updateListenerTask = listenForTransactions()
    }

    deinit {
        updateListenerTask?.cancel()
    }

    func loadProducts() async {
        do {
            let storeProducts = try await Product.products(for: productIDs)
            products = storeProducts.sorted { $0.price < $1.price }
            if storeProducts.count != productIDs.count {
                AppLog.error(.tipJar, "loaded \(storeProducts.count) of \(productIDs.count) products")
            }
        } catch {
            AppLog.error(.tipJar, "products failed: \(Self.describe(error))")
            products = []
        }
    }

    /// Buys `product`. `scene` is the window scene the payment sheet confirms in: StoreKit asks UIKit apps
    /// for it from iOS 18.2 on, and guesses one without it.
    func purchase(_ product: Product, confirmIn scene: UIScene?) async {
        purchaseState = .purchasing
        AppLog.breadcrumb(.tipJar, "purchase started")
        do {
            let result: Product.PurchaseResult
            if #available(iOS 18.2, *), let scene {
                result = try await product.purchase(confirmIn: scene)
            } else {
                result = try await product.purchase()
            }
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                AppLog.breadcrumb(.tipJar, "purchase succeeded")
                purchaseState = .success
            case .userCancelled:
                AppLog.breadcrumb(.tipJar, "purchase cancelled")
                purchaseState = .idle
            case .pending:
                AppLog.breadcrumb(.tipJar, "purchase pending")
                purchaseState = .idle
            @unknown default:
                AppLog.breadcrumb(.tipJar, "purchase ended with an unknown result")
                purchaseState = .idle
            }
        } catch {
            AppLog.error(.tipJar, "purchase failed: \(Self.describe(error))")
            purchaseState = .failed(error.localizedDescription)
        }
    }

    func resetPurchaseState() {
        purchaseState = .idle
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                guard let self else { continue }
                await self.handleTransactionUpdate(result)
            }
        }
    }

    private func handleTransactionUpdate(_ result: VerificationResult<Transaction>) async {
        do {
            let transaction = try checkVerified(result)

            if transaction.revocationDate != nil {
                AppLog.breadcrumb(.tipJar, "background transaction refunded (reason \(transaction.revocationReason?.rawValue ?? -1))")
                #if DEBUG
                print("[TipJar] Transaction refunded — productID: \(transaction.productID), date: \(String(describing: transaction.revocationDate))")
                #endif
                // NotificationCenter.default.post(
                //     name: .tipJarTransactionRefunded,
                //     object: nil,
                //     userInfo: [
                //         "productID": transaction.productID,
                //         "revocationDate": revocationDate
                //     ]
                // )
            } else {
                AppLog.breadcrumb(.tipJar, "background transaction completed")
                #if DEBUG
                print("[TipJar] Background transaction update — productID: \(transaction.productID)")
                #endif
                // NotificationCenter.default.post(
                //     name: .tipJarTransactionCompleted,
                //     object: nil,
                //     userInfo: ["productID": transaction.productID]
                // )
            }

            await transaction.finish()
        } catch {
            AppLog.error(.tipJar, "background transaction failed: \(Self.describe(error))")
        }
    }

    /// The error's kind and codes, never its text: a StoreKit error's case, its domain and code, and the
    /// underlying error's, enough to tell a sandbox account, network or agreement problem apart.
    private static func describe(_ error: Error) -> String {
        var parts: [String] = []
        if let storeKitError = error as? StoreKitError {
            switch storeKitError {
            case .unknown: parts.append("StoreKitError.unknown")
            case .userCancelled: parts.append("StoreKitError.userCancelled")
            case .networkError(let urlError): parts.append("StoreKitError.networkError(URLError \(urlError.code.rawValue))")
            case .systemError(let underlying):
                let nsError = underlying as NSError
                parts.append("StoreKitError.systemError(\(nsError.domain) \(nsError.code))")
            case .notAvailableInStorefront: parts.append("StoreKitError.notAvailableInStorefront")
            case .notEntitled: parts.append("StoreKitError.notEntitled")
            default: parts.append("StoreKitError.other")
            }
        } else if let purchaseError = error as? Product.PurchaseError {
            parts.append("PurchaseError.\(purchaseError)")
        } else if let storeError = error as? StoreError {
            parts.append("StoreError.\(storeError)")
        }
        let nsError = error as NSError
        parts.append("\(nsError.domain) \(nsError.code)")
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            parts.append("underlying \(underlying.domain) \(underlying.code)")
        }
        return parts.joined(separator: ", ")
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.verificationFailed
        case .verified(let safe):
            return safe
        }
    }
}

// extension Notification.Name {
//     static let tipJarTransactionRefunded = Notification.Name("tipJarTransactionRefunded")
//     static let tipJarTransactionCompleted = Notification.Name("tipJarTransactionCompleted")
// }
