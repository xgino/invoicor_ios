// Screens/PaywallScreen.swift
// Two entry points:
//   1. PaywallScreen()              → plan choice for Free; Starter goes straight to Pro;
//                                     Pro has nothing to buy (shown as "You're on Pro")
//   2. PaywallScreen(tier: "pro")   → Direct to that tier's RevenueCat paywall (no quiz)
//
// Used from:
//   - Settings subscription row     → Free: PaywallScreen(), Starter: PaywallScreen(tier: "pro")
//   - Template lock "Upgrade to X"  → PaywallScreen(tier: "pro")  (direct)
//   - Invoice limit sheet           → Free: PaywallScreen(), Starter: PaywallScreen(tier: "pro")
//
// After a purchase or restore the paywall stays open with "Activating your plan…" until
// /accounts/me/ shows the new plan (I38), so the next Preview isn't refused again.
// `onPurchased` runs once the purchase/restore is done (also when it's still on its way).

import SwiftUI
import RevenueCat
import RevenueCatUI
import GoMarketMe

struct PaywallScreen: View {
    var onPurchased: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    /// Decided once when the screen opens. The plan changes during a purchase, and the screen
    /// must not switch away while it shows "Activating your plan…".
    @State private var route: Route

    private enum Route { case direct(String), choice, highest }

    init(tier: String? = nil, onPurchased: (() -> Void)? = nil) {
        self.onPurchased = onPurchased
        let auth = AuthManager.shared
        if let tier {
            _route = State(initialValue: .direct(tier))
        } else if let upgrade = auth.upgradeTier {
            _route = State(initialValue: .direct(upgrade))   // Starter only sees Pro
        } else if auth.isPaid {
            _route = State(initialValue: .highest)
        } else {
            _route = State(initialValue: .choice)
        }
    }

    var body: some View {
        switch route {
        case .direct(let tier):
            DirectPaywallView(tierId: tier, onDismiss: { dismiss() }, onPurchased: onPurchased)
        case .highest:
            HighestPlanView(onDismiss: { dismiss() })
        case .choice:
            UpgradeQuizView(onDismiss: { dismiss() }, onPurchased: onPurchased)
        }
    }
}

// MARK: - Direct Paywall (no quiz)

struct DirectPaywallView: View {
    let tierId: String
    let onDismiss: () -> Void
    var onPurchased: (() -> Void)? = nil
    var auth = AuthManager.shared

    @State private var offering: Offering? = nil
    @State private var isLoading = true
    @State private var activation: Activation? = nil

    /// What the screen shows after the store said yes.
    private enum Activation: Equatable { case activating, pending, nothingToRestore }

    var body: some View {
        Group {
            if let activation {
                activationView(activation)
            } else if isLoading {
                ZStack {
                    Theme.Colors.background.ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading plan…").appText(.detail)
                    }
                }
            } else if let offering {
                PaywallView(offering: offering, displayCloseButton: true)
                    .onPurchaseCompleted { customerInfo in
                        activate(customerInfo, isRestore: false)
                    }
                    .onRestoreCompleted { customerInfo in
                        activate(customerInfo, isRestore: true)
                    }
                    // Without this, RevenueCat closes the paywall itself right after a purchase and
                    // "Activating your plan…" never shows. Close only when nothing is activating.
                    .onRequestedDismissal {
                        if activation == nil { onDismiss() }
                    }
            } else {
                planNotAvailableView
            }
        }
        .interactiveDismissDisabled(activation == .activating)
        .task {
            Analytics.shared.track(.paywallShown)
            await loadOffering()
        }
    }

    /// I38: wait until the API shows the plan, then close. GoMarketMe's sync can be slow, so it
    /// runs after (in the background) instead of before.
    private func activate(_ customerInfo: CustomerInfo, isRestore: Bool) {
        withAnimation { activation = .activating }
        Task {
            // A purchase waits for the plan bought here; a restore for whatever is active.
            let result = await auth.activatePurchase(customerInfo, tier: isRestore ? nil : tierId)
            if !isRestore {
                Task.detached(priority: .utility) { _ = await GoMarketMe.shared.syncAllTransactions() }
            }
            switch result {
            case .active:
                onPurchased?()
                onDismiss()
            case .pending:
                withAnimation { activation = .pending }
            case .nothingActive:
                withAnimation { activation = .nothingToRestore }
            }
        }
    }

    private func activationView(_ state: Activation) -> some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            VStack(spacing: 16) {
                switch state {
                case .activating:
                    ProgressView().controlSize(.large)
                    Text("Activating your plan…").appText(.headline)
                case .pending:
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 48)).foregroundStyle(Theme.Colors.success)
                    Text("Your purchase went through").appText(.headline)
                    Text("Your plan can take a moment to update.")
                        .appText(.detail).multilineTextAlignment(.center)
                    Button("OK") { onPurchased?(); onDismiss() }
                        .buttonStyle(.primary).padding(.top, 8)
                case .nothingToRestore:
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 48)).foregroundStyle(Theme.Colors.textSecondary)
                    Text("No active plan found").appText(.headline)
                    Text("We couldn't find an active subscription on this Apple ID.")
                        .appText(.detail).multilineTextAlignment(.center)
                    Button("Close") { onDismiss() }
                        .buttonStyle(.primary).padding(.top, 8)
                }
            }
            .padding(40)
        }
    }

    private func loadOffering() async {
        do {
            let offerings = try await Purchases.shared.offerings()
            await MainActor.run {
                offering = offerings.offering(identifier: tierId) ?? offerings.current
                isLoading = false
            }
        } catch {
            await MainActor.run { isLoading = false }
        }
    }

    private var planNotAvailableView: some View {
        VStack(spacing: 20) {
            Image(systemName: "clock").font(.system(size: 48)).foregroundStyle(Theme.Colors.textSecondary)
            Text("Plan not available yet").appText(.headline)
            Text("We're setting up subscription options.\nPlease check back shortly.")
                .appText(.detail).multilineTextAlignment(.center)
            Button("Close") { onDismiss() }.buttonStyle(.primary).padding(.top, 8)
        }
        .padding(40)
    }
}

// MARK: - Highest plan (nothing to buy)

/// Shown if a Pro (or Business) user reaches the plan choice anyway.
private struct HighestPlanView: View {
    let onDismiss: () -> Void
    var auth = AuthManager.shared

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 48)).foregroundStyle(Theme.Colors.brand)
                Text("You're on \(auth.currentUser?.tier.capitalized ?? "Pro")").appText(.headline)
                Text("You already have our biggest plan.")
                    .appText(.detail).multilineTextAlignment(.center)
                Button("Close") { onDismiss() }.buttonStyle(.primary).padding(.top, 8)
            }
            .padding(40)
        }
    }
}

// MARK: - Quiz Flow

struct UpgradeQuizView: View {
    let onDismiss: () -> Void
    var onPurchased: (() -> Void)? = nil
    var auth = AuthManager.shared
    
    @State private var selectedTier = "starter"
    @State private var showPaywall = false
    
    var body: some View {
        if showPaywall {
            DirectPaywallView(tierId: selectedTier, onDismiss: onDismiss, onPurchased: onPurchased)
        } else {
            pickScreen
        }
    }
    
    private var pickScreen: some View {
        ZStack {
            Theme.Colors.background
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { onDismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(width: 32, height: 32)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                
                Spacer()
                
                VStack(spacing: 12) {
                    // Only Free users reach this screen (PaywallScreen sends paid users elsewhere);
                    // "outgrown" only when they really used up their free invoices.
                    Text(auth.usage?.isAtLimit == true ? "You've outgrown Free" : "Pick your plan")
                        .appText(.title)

                    Text("Which fits you best?")
                        .appText(.detail)
                }
                .padding(.bottom, 32)
                
                VStack(spacing: 14) {
                    tierCard(
                        tier: "starter",
                        icon: "paperplane.fill",
                        color: Theme.Colors.brand,
                        title: "Starter",
                        subtitle: "For freelancers and side projects"
                    )
                    
                    tierCard(
                        tier: "pro",
                        icon: "bolt.fill",   // "rocket.fill" isn't an SF Symbol (rendered empty)
                        color: Theme.Colors.brand,
                        title: "Pro",
                        subtitle: "For growing businesses"
                    )
                }
                .padding(.horizontal, 24)
                
                Spacer()
                
                Button {
                    withAnimation { showPaywall = true }
                } label: {
                    Text("See Plan")
                }
                .buttonStyle(.primary)
                .padding(.horizontal, 24)
                .padding(.bottom, 48)
            }
        }
        .task {
            Analytics.shared.track(.paywallShown)
        }
    }
    
    private func tierCard(
        tier: String,
        icon: String,
        color: Color,
        title: String,
        subtitle: String
    ) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedTier = tier
            }
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 48, height: 48)
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(color)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .appText(.bodyStrong)
                    Text(subtitle)
                        .appText(.caption)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                Spacer()
                
                ZStack {
                    Circle()
                        .stroke(
                            selectedTier == tier ? color : Theme.Colors.stroke,
                            lineWidth: 2
                        )
                        .frame(width: 24, height: 24)
                    
                    if selectedTier == tier {
                        Circle()
                            .fill(color)
                            .frame(width: 14, height: 14)
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous)
                    .fill(selectedTier == tier
                        ? Theme.Colors.brandSoft
                        : Theme.Colors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous)
                            .stroke(
                                selectedTier == tier
                                    ? color.opacity(0.5)
                                    : Theme.Colors.stroke,
                                lineWidth: 1.5
                            )
                    )
            )
        }
    }
}
