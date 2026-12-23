// Screens/Settings/SettingsScreen.swift
import SwiftUI
import StoreKit // Critical for native reviews and internal redemption

struct SettingsScreen: View {
    var auth = AuthManager.shared
    
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    @State private var showFinalDeleteConfirm = false
    @State private var showPaywall = false
    @State private var showManageSubscription = false
    @State private var showInvoiceSettings = false
    @State private var showRedeemSheet = false // Controls the native internal redeem UI
    @State private var copiedCode = false // NEW: Visual feedback for copy
    
    // MARK: - App Links & Constants
    private let appStoreID = "6761840276"
    private let universalPromoCode = "VIPGIFT"
    private let shareURL = "https://apps.apple.com/app/id6761840276"

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Title
                HStack {
                    Text("Settings").appText(.display)
                    Spacer()
                }
                .padding(.horizontal, hp).padding(.top, 8)

                accountSection
                inviteSection
                subscriptionSection
                invoiceSettingsSection
                supportSection
                legalSection
                dangerSection

                // App version & Strong Sales Pitch
                VStack(spacing: 6) {
                    Text("Invoicor v\(appVersion)")
                        .appText(.caption, color: Theme.Colors.textTertiary)
                    Text("Invoices that get you paid. Faster.")
                        .appText(.caption, color: Theme.Colors.textTertiary)
                }
                .padding(.top, 8).padding(.bottom, 40)
            }
        }
        // MARK: - Internal Native Redemption
        // This keeps users in the app and allows us to refresh the tier immediately.
        .offerCodeRedemption(isPresented: $showRedeemSheet) { result in
            if case .success = result {
                Task {
                    // Wait for RevenueCat webhook to reach our API
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    await auth.syncSubscriptionFromRevenueCat()
                    await auth.refreshMe()
                }
            }
        }
        .alert("Log Out?", isPresented: $showLogoutConfirm) {
            Button("Log Out", role: .destructive) { auth.logout() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("You'll need to sign in again.") }
        .alert("Delete Account?", isPresented: $showDeleteConfirm) {
            Button("Yes, Delete Everything", role: .destructive) { showFinalDeleteConfirm = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently delete your account, all invoices, clients, and business data. This cannot be undone.")
        }
        .alert("Are you absolutely sure?", isPresented: $showFinalDeleteConfirm) {
            Button("Permanently Delete", role: .destructive) { Task { try? await auth.deleteAccount() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Last chance. All your data will be gone forever.")
        }
        // Free: plan choice. Starter: straight to Pro. Pro has no plan choice (the row isn't tappable).
        .fullScreenCover(isPresented: $showPaywall) { PaywallScreen(tier: auth.upgradeTier) }
        // Apple's own screen: switch to yearly, change plan, cancel. Afterwards the plan may differ.
        .manageSubscriptionsSheet(isPresented: $showManageSubscription)
        .onChange(of: showManageSubscription) { _, isOpen in
            guard !isOpen else { return }
            Task {
                await auth.syncSubscriptionFromRevenueCat()
                await auth.refreshMe()
            }
        }
        .sheet(isPresented: $showInvoiceSettings) { InvoiceNumberSheet() }
    }

    // MARK: - Account

    private var accountSection: some View {
        group(title: "ACCOUNT") {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Theme.Colors.brandSoft)
                    Text(initials).appText(.bodyStrong, color: Theme.Colors.brand)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(auth.currentUser?.email ?? "—").appText(.body)
                    Text("Signed in").appText(.caption)
                }
                Spacer()
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
    }

    private var initials: String {
        let email = auth.currentUser?.email ?? "?"
        let parts = email.split(separator: "@").first ?? "?"
        return String(parts.prefix(2)).uppercased()
    }

    // MARK: - Invite Section (Growth)

    private var inviteSection: some View {
        let shareMessage = "I use Invoicor to manage my business. Use code \(universalPromoCode) for 1 month of Pro free! \(shareURL)"
        
        return group(title: "GROWTH") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    icon("gift.fill", color: Theme.Colors.brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Gift 1 Month of Pro").appText(.bodyStrong)
                        Text("Friends get a free month with your link").appText(.caption)
                    }
                }
                
                HStack(spacing: 10) {
                    // 1. Copy CODE ONLY with Visual Feedback
                    Button {
                        UIPasteboard.general.string = universalPromoCode
                        withAnimation { copiedCode = true }
                        Task {
                            try? await Task.sleep(nanoseconds: 2_000_000_000)
                            withAnimation { copiedCode = false }
                        }
                    } label: {
                        actionButton(
                            icon: copiedCode ? "checkmark" : "tag",
                            text: copiedCode ? "Copied!" : "Copy Code",
                            bg: copiedCode ? Theme.Colors.success.opacity(0.15) : Theme.Colors.background,
                            fg: copiedCode ? Theme.Colors.success : Theme.Colors.textPrimary
                        )
                    }

                    // 2. Share URL
                    ShareLink(item: URL(string: shareURL)!, message: Text(shareMessage)) {
                        actionButton(icon: "square.and.arrow.up", text: "Share", bg: Theme.Colors.brand, fg: Theme.Colors.onBrand)
                    }
                }
            }
            .padding(12)
        }
    }
    
    private func actionButton(icon: String, text: String, bg: Color, fg: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(text)
        }
        .appText(.label, color: fg)
        .textCase(nil)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(bg)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
    }

    // MARK: - Subscription

    private var subscriptionSection: some View {
        group(title: "SUBSCRIPTION") {
            Button { if canUpgrade { showPaywall = true } } label: {
                HStack(spacing: 12) {
                    icon("crown.fill", color: Theme.Colors.brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(planName).appText(.body)
                        if let usage = auth.usage {
                            // I40: same line as Home ("Limit reached · resets on 1 January").
                            Text(usage.statusLine())
                                .appText(.caption, color: usage.isAtLimit ? Theme.Colors.warning : nil)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    Spacer()
                    if canUpgrade {
                        Text(auth.isPaid ? "Upgrade to Pro" : "Upgrade")
                            .appText(.label, color: Theme.Colors.onBrand).textCase(nil)
                            .lineLimit(1).fixedSize()
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Theme.Colors.brand).clipShape(Capsule())
                    }
                }
            }
            // Pro: nothing to choose, so the row does nothing (no chevron, no button).
            .padding(.horizontal, 12).padding(.vertical, 10)

            if auth.isPaid {
                Divider().padding(.leading, 52)
                Button { showManageSubscription = true } label: {
                    row(icon: "creditcard.fill", color: Theme.Colors.brand, title: "Manage subscription",
                        subtitle: "Switch to yearly or cancel")
                }
            }
            
            Divider().padding(.leading, 52)
            
            // INTERNAL REDEEM CODE (Stays in app)
            Button {
                showRedeemSheet = true
            } label: {
                row(icon: "tag.fill", color: Theme.Colors.brand, title: "Redeem Offer Code")
            }
        }
    }

    // MARK: - Invoice Settings

    private var invoiceSettingsSection: some View {
        group(title: "INVOICING") {
            Button { showInvoiceSettings = true } label: {
                HStack(spacing: 12) {
                    icon("number", color: Theme.Colors.brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Invoice Numbering").appText(.body)
                        Text("Prefix: \(auth.currentUser?.invoicePrefix ?? "INV") • Next: #\(auth.currentUser?.nextInvoiceNumber ?? 1)")
                            .appText(.caption)
                    }
                    Spacer()
                    chevron
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
    }

    // MARK: - Support

    private var supportSection: some View {
        group(title: "SUPPORT") {
            // Ask ReviewGate Manager popup
            Button {
                ReviewManager.requestReview()
            } label: {
                row(icon: "star.fill", color: Theme.Colors.brand, title: "Rate on App Store")
            }
            
            Divider().padding(.leading, 52)
            
            NavigationLink { ContactScreen() } label: {
                row(icon: "bubble.left.and.text.bubble.right", color: Theme.Colors.brand, title: "Send Feedback")
            }
            Divider().padding(.leading, 52)
            NavigationLink { MyFeedbackScreen() } label: {
                row(icon: "clock.arrow.circlepath", color: Theme.Colors.brand, title: "My Submissions")
            }
            Divider().padding(.leading, 52)
            Button {
                if let url = URL(string: "https://invoicor.com/help") {
                    UIApplication.shared.open(url)
                }
            } label: {
                row(icon: "questionmark.circle", color: Theme.Colors.brand, title: "Help & FAQ")
            }
        }
    }

    // MARK: - Legal

    private var legalSection: some View {
        group(title: "LEGAL") {
            Button {
                if let url = URL(string: "https://invoicor.com/terms") {
                    UIApplication.shared.open(url)
                }
            } label: {
                row(icon: "doc.text", color: Theme.Colors.textSecondary, title: "Terms of Service")
            }
            Divider().padding(.leading, 52)
            Button {
                if let url = URL(string: "https://invoicor.com/privacy") {
                    UIApplication.shared.open(url)
                }
            } label: {
                row(icon: "lock.shield", color: Theme.Colors.textSecondary, title: "Privacy Policy")
            }
        }
    }

    // MARK: - Danger Zone

    private var dangerSection: some View {
        VStack(spacing: 0) {
            Button { showLogoutConfirm = true } label: {
                row(icon: "rectangle.portrait.and.arrow.right", color: Theme.Colors.danger, title: "Log Out", titleColor: Theme.Colors.danger)
            }
            Divider().padding(.leading, 52)
            Button { showDeleteConfirm = true } label: {
                row(icon: "trash", color: Theme.Colors.danger, title: "Delete Account", titleColor: Theme.Colors.danger)
            }
        }
        .padding(4)
        .themeCard(radius: Theme.Radius.m)
        .padding(.horizontal, hp)
    }

    // MARK: - Reusable Pieces

    private func group(title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).appText(.label)
                .padding(.horizontal, hp + 4).padding(.bottom, 8)
            VStack(spacing: 0) { content() }
                .padding(4)
                .themeCard()
                .padding(.horizontal, hp)
        }
    }

    private func row(icon iconName: String, color: Color, title: String, subtitle: String? = nil, titleColor: Color? = nil) -> some View {
        HStack(spacing: 12) {
            icon(iconName, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).appText(.body, color: titleColor)
                if let subtitle, !subtitle.isEmpty { Text(subtitle).appText(.caption) }
            }
            Spacer()
            chevron
        }
        .padding(.horizontal, 12).padding(.vertical, 12)
    }

    private func icon(_ name: String, color: Color) -> some View {
        Image(systemName: name).font(.system(size: 14, weight: .bold)).foregroundStyle(color)
            .frame(width: 32, height: 32).background(color.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.Colors.textTertiary)
    }

    // MARK: - Helpers

    private var planName: String {
        switch auth.currentUser?.tier ?? "free" {
        case "free": return "Free Plan"
        case "starter": return "Starter Plan"
        case "pro": return "Pro Plan"
        case "business": return "Business Plan"
        default: return "Free Plan"
        }
    }

    /// Free can pick a plan, Starter can go to Pro, Pro (and Business) has nothing above it.
    private var canUpgrade: Bool { !auth.isPaid || auth.upgradeTier != nil }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    
    private var hp: CGFloat {
        let w = UIScreen.main.bounds.width; if w > 430 { return 24 }; if w > 390 { return 20 }; return 16
    }
}

// MARK: - Invoice Number Settings Sheet
struct InvoiceNumberSheet: View {
    @Environment(\.dismiss) private var dismiss
    var auth = AuthManager.shared

    @State private var prefix = ""
    @State private var nextNumber = ""
    @State private var isSaving = false
    @State private var errorMessage = ""
    @State private var successMessage = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 6) {
                        Text("Preview").appText(.caption)
                        Text("\(prefix.isEmpty ? "INV" : prefix)-\(String(format: "%05d", Int(nextNumber) ?? 1))")
                            .appText(.number)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .themeCard(radius: Theme.Radius.m)

                    FormSection(title: "Invoice Number Format") {
                        StyledFormField("Prefix", text: $prefix, placeholder: "INV", autocap: .characters)
                        StyledFormField("Next Number", text: $nextNumber, placeholder: "1", keyboard: .numberPad)
                    }

                    Text("The next invoice you create will use this number. Change the prefix to match your previous system.")
                        .appText(.caption, color: Theme.Colors.textTertiary).padding(.horizontal, 4)

                    if !errorMessage.isEmpty { InlineBanner(message: errorMessage, style: .error) }
                    if !successMessage.isEmpty { InlineBanner(message: successMessage, style: .success) }

                    ButtonPrimary(title: "Save", isLoading: isSaving, isDisabled: prefix.isEmpty) { save() }
                }
                .padding(20)
            }
            .navigationTitle("Invoice Numbering")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onAppear {
                prefix = auth.currentUser?.invoicePrefix ?? "INV"
                nextNumber = "\(auth.currentUser?.nextInvoiceNumber ?? 1)"
            }
        }
    }

    private func save() {
        isSaving = true; errorMessage = ""; successMessage = ""
        var body: [String: Any] = [:]
        body["invoice_prefix"] = prefix.trimmingCharacters(in: .whitespaces).uppercased()
        if let num = Int(nextNumber), num > 0 { body["next_invoice_number"] = num }

        Task {
            do {
                _ = try await APIClient.shared.request(User.self, method: "PUT", path: "/accounts/invoice-settings/", body: body)
                await auth.refreshMe()
                await MainActor.run { isSaving = false; withAnimation { successMessage = "Saved" } }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                await MainActor.run { dismiss() }
            } catch {
                await MainActor.run {
                    errorMessage = (error as? APIError)?.errorDescription ?? "Failed to save"
                    isSaving = false
                }
            }
        }
    }
}
