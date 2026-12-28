import StoreKit
import SwiftUI

/// Kernel Pro: unlimited books, natural voices, summaries and Ask. Three books in the device voice are free, with
/// highlights, notes, search, Goodreads, sync and export. StoreKit draws the plans, the trial line, Restore and the terms; the server checks Apple's signed proof of the purchase.
struct ProView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: API.subIDs) {
            VStack(spacing: 10) {
                Image(systemName: "waveform").font(.system(size: 44)).foregroundStyle(amber).accessibilityHidden(true)
                Text("Kernel Pro").font(.kernel(.largeTitle, weight: .bold))
                Text("As many books as you like, natural voices, summaries and Ask. Three books in the device voice are free.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            .padding(.top, 24).padding(.horizontal, 24)
        }
        .subscriptionStoreControlStyle(.picker)
        .subscriptionStoreButtonLabel(.multiline)
        .subscriptionStorePolicyDestination(url: URL(string: "https://kernel.jaybulb.com/privacy.html")!, for: .privacyPolicy)
        .subscriptionStorePolicyDestination(url: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!, for: .termsOfService)
        .storeButton(.visible, for: .restorePurchases)
        .storeButton(.visible, for: .cancellation)
        .tint(amber)
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 720)   // a Mac sheet takes its smallest size, and the buttons then covered the plans
        #endif
        .onInAppPurchaseCompletion { _, result in
            if case .success(.success) = result { ProOffer.shared.bought(); dismiss() }
        }
    }
}
