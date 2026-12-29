import StoreKit
import SwiftUI

/// Kernel Pro: unlimited books, natural voices, summaries and Ask. Three books in the device voice are free, with
/// highlights, notes, search, Goodreads, sync and export. StoreKit draws the plans, the trial line, Restore and the terms; the server checks Apple's signed proof of the purchase.
struct ProView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: API.subIDs) {
            VStack(spacing: 12) {
                Image(systemName: "waveform").font(.system(size: 44)).foregroundStyle(amber).accessibilityHidden(true)
                Text("Kernel Pro").font(.kernel(.largeTitle, weight: .bold))
                Text("As many books as you like, natural voices, summaries and Ask. Three books in the device voice are free.")
                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                // Said before anyone pays: what the natural voices read and how much (a subscription's own allowance:
                // proCaps in speak.js, the table in docs/MONEY.md; a change there changes these numbers), and what a trial turns into.
                Text("Natural voices read summaries: about 24 chapters a month, or 6 in the free trial. Settings shows what is left. The plan renews until you cancel, any time, in your Apple Account.")
                    .font(.kernel(.footnote)).multilineTextAlignment(.center).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            .padding(24)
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
            guard case .success(.success(let purchase)) = result, case .verified(let t) = purchase else { return }
            await t.finish()
            ProOffer.shared.bought()
            dismiss()
        }
        .onChange(of: ProOffer.shared.unlocked) { _, now in if now == true { dismiss() } }   // Restore
    }
}
