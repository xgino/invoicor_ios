// Components/Cards.swift
// All card/row components for lists and dashboards.
//
// Usage:
//   StatCard(title: "Paid", value: "$4,500", color: Theme.Colors.success)
//   InvoiceRow(invoice: someInvoice)
//   ClientRow(client: someClient)
import SwiftUI

// MARK: - Stat Card (dashboard number cards)

struct StatCard: View {
    let title: String
    let value: String
    var color: Color = Theme.Colors.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .appText(.caption)
            Text(value)
                .appText(.headline, color: color)
        }
        .frame(minWidth: 100, alignment: .leading)
        .padding(Theme.Spacing.m)
        .themeCard(radius: Theme.Radius.m)
    }
}

// MARK: - Invoice Row (used in Home, InvoiceList, ClientDetail)

struct InvoiceRow: View {
    let invoice: Invoice

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(invoice.clientName)
                    .appText(.body)
                    .lineLimit(1)
                Text(invoice.invoiceNumber)
                    .appText(.caption)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(invoice.totalFormatted)
                    .appText(.bodyStrong)
                StatusBadge(status: invoice.status)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Client Row (used in ClientList, ClientPicker)

struct ClientRow: View {
    let client: Client

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(client.displayName)
                .appText(.body)
                .lineLimit(1)
            if !client.email.isEmpty {
                Text(client.email)
                    .appText(.caption)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}
