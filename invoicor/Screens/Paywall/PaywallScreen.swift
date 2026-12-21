// Screens/PaywallScreen.swift
// Two entry points:
//   1. PaywallScreen()              → Quiz flow → recommendation → RevenueCat paywall
//   2. PaywallScreen(tier: "pro")   → Direct to that tier's RevenueCat paywall (no quiz)
//
// Used from:
//   - Settings "Upgrade" button     → PaywallScreen()  (quiz)
//   - Template lock "Upgrade to X"  → PaywallScreen(tier: "pro")  (direct)
//   - Limit reached errors          → PaywallScreen(tier: "starter")  (direct)

import SwiftUI
import RevenueCat
import RevenueCatUI
import GoMarketMe

struct PaywallScreen: View {
    var tier: String? = nil

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let tier {
            DirectPaywallView(tierId: tier, onDismiss: { dismiss() })
        } else {
            UpgradeQuizView(onDismiss: { dismiss() })
        }
    }
}

// MARK: - Direct Paywall (no quiz)

struct DirectPaywallView: View {
    let tierId: String
    let onDismiss: () -> Void
    var auth = AuthManager.shared

    @State private var offering: Offering? = nil
    @State private var isLoading = true

    var body: some View {
        Group {
            if isLoading {
                ZStack {
                    Theme.Colors.background.ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading plan…").appText(.detail)
                    }
                }
            } else if let offering {
                PaywallView(offering: offering, displayCloseButton: true)
                    .onPurchaseCompleted { _ in
                        Task {
                            _ = await GoMarketMe.shared.syncAllTransactions()
                            await auth.refreshMe()
                        }
                        onDismiss()
                    }
                    .onRestoreCompleted { _ in
                        Task { await auth.refreshMe() }
                        onDismiss()
                    }
            } else {
                planNotAvailableView
            }
        }
        .task {
            Analytics.shared.track(.paywallShown)
            await loadOffering()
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

// MARK: - Quiz Flow

struct UpgradeQuizView: View {
    let onDismiss: () -> Void
    
    @State private var selectedTier = "starter"
    @State private var showPaywall = false
    
    var body: some View {
        if showPaywall {
            DirectPaywallView(tierId: selectedTier, onDismiss: onDismiss)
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
                    Text("You've outgrown Free")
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
