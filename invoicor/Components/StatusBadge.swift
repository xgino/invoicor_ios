// Components/StatusBadge.swift
// Colored pill showing invoice status.
//
// Usage:
//   StatusBadge(status: invoice.status)
//   StatusBadge(status: "paid")
import SwiftUI

struct StatusBadge: View {
    let status: String

    var body: some View {
        Text(status.capitalized)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.vertical, 3)
            .background(color.opacity(0.18))   // F-18: a bit stronger so "Sent" reads in dark mode
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    private var color: Color {
        switch status.lowercased() {
        case "draft":     return Theme.Colors.textSecondary
        case "sent":      return Theme.Colors.brand
        case "paid":      return Theme.Colors.success
        case "overdue":   return Theme.Colors.danger
        case "cancelled": return Theme.Colors.textTertiary
        default:          return Theme.Colors.textSecondary
        }
    }
}
