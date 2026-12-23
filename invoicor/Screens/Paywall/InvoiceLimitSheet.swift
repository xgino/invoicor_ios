// Screens/Paywall/InvoiceLimitSheet.swift
// Shown when the invoice limit is reached (403 LIMIT_REACHED with "usage", or the form's banner).
// Says what happened instead of a generic paywall (limit case 2026-12-22):
//   - Free:    "You've used your 3 free invoices" → "See plans" (plan choice)
//   - Starter: "You've used all 10 invoices this month. Your limit resets on 1 January." → "Upgrade to Pro"
//   - Pro:     the message only
// Numbers come from `usage`, the upgrade from the user's plan. It opens on top of the invoice
// form, so closing it (or buying) leaves the filled-in invoice as it was.

import SwiftUI

struct InvoiceLimitSheet: View {
    let usage: UsageInfo
    /// The API's own text, used when the numbers don't explain it (no known limit kind).
    var apiMessage: String? = nil
    /// Called after a purchase went through, before the sheet closes.
    var onPurchased: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    var auth = AuthManager.shared

    @State private var showPaywall = false
    @State private var purchased = false
    /// The sheet is as tall as its content (no empty gap above the buttons).
    @State private var contentHeight: CGFloat = 360

    private var isFree: Bool { usage.limitKind == .lifetime || !auth.isPaid }
    private var upgradeTier: String? { isFree ? nil : auth.upgradeTier }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 16).padding(.top, 16)

            VStack(spacing: 14) {
                Image(systemName: isFree ? "gift.fill" : "calendar.badge.clock")
                    .font(.system(size: 44))
                    .foregroundStyle(Theme.Colors.brand)
                    .padding(.bottom, 4)
                Text(usage.limitTitle)
                    .appText(.title)
                    .multilineTextAlignment(.center)
                Text(message)
                    .appText(.detail)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)

            Spacer().frame(height: 28)

            VStack(spacing: 10) {
                if isFree {
                    Button("See plans") { showPaywall = true }
                        .buttonStyle(.primary)
                } else if let upgradeTier {
                    Button("Upgrade to \(upgradeTier.capitalized)") { showPaywall = true }
                        .buttonStyle(.primary)
                }
                // The only button for Pro, so then it's the main one.
                if isFree || upgradeTier != nil {
                    Button("Close") { dismiss() }.buttonStyle(.secondary)
                } else {
                    Button("Close") { dismiss() }.buttonStyle(.primary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .themeSheet()
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
        // Bought → close the paywall and this sheet, back to the filled-in invoice.
        .fullScreenCover(isPresented: $showPaywall, onDismiss: {
            if purchased { onPurchased?(); dismiss() }
        }) {
            PaywallScreen(tier: upgradeTier, onPurchased: { purchased = true })
        }
    }

    private var message: String {
        let text = usage.limitMessage()
        if text.isEmpty, let apiMessage { return apiMessage }
        return text
    }
}

#Preview("Starter 10/10") {
    Color.clear.sheet(isPresented: .constant(true)) {
        InvoiceLimitSheet(usage: UsageInfo(invoicesThisMonth: 10, invoicesMonthlyLimit: 10,
                                           invoicesTotal: 24, invoicesLifetimeLimit: nil, invoicesPaid: 3))
    }
}
