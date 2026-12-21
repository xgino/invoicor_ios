// Screens/MyFeedbackScreen.swift
// Shows the user's submitted feedback with status updates.
// Uses SubPageLayout for consistent sub-page navigation.

import SwiftUI

struct MyFeedbackScreen: View {
    @Environment(\.dismiss) private var dismiss

    @State private var items: [FeedbackResponse] = []
    @State private var isLoading = true

    var body: some View {
        SubPageLayout(title: "My Submissions", onBack: { dismiss() }) {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
            } else if items.isEmpty {
                emptyView
            } else {
                feedbackList
            }
        }
        .task { await load() }
    }

    // MARK: - Empty State

    private var emptyView: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 44))
                .foregroundStyle(Theme.Colors.textSecondary)
            Text("No submissions yet")
                .appText(.headline)
            Text("Your feedback and bug reports will appear here.")
                .appText(.detail)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    // MARK: - Feedback List

    private var feedbackList: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 10) {
                    // Type + Status badges
                    HStack {
                        badge(
                            icon: typeIcon(item.type),
                            text: item.type.capitalized,
                            color: typeColor(item.type)
                        )
                        Spacer()
                        badge(
                            text: statusLabel(item.status),
                            color: statusColor(item.status)
                        )
                    }

                    // Subject
                    Text(item.subject)
                        .appText(.bodyStrong)
                        .lineLimit(2)

                    // Message preview
                    Text(item.message)
                        .appText(.detail)
                        .lineLimit(2)

                    // Date
                    Text(formatDate(item.createdAt))
                        .appText(.caption, color: Theme.Colors.textTertiary)
                }
                .padding(16)

                if item.id != items.last?.id {
                    Divider()
                        .padding(.leading, 16)
                }
            }
        }
        .themeCard(radius: Theme.Radius.m)
    }

    // MARK: - Badge Component

    private func badge(icon: String? = nil, text: String, color: Color) -> some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption2)
            }
            Text(text)
                .font(.caption2.weight(.medium))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.1))
        .clipShape(Capsule())
    }

    // MARK: - Load

    private func load() async {
        do {
            let fetched = try await APIClient.shared.request(
                [FeedbackResponse].self, method: "GET",
                path: "/feedback/mine/"
            )
            await MainActor.run {
                items = fetched
                isLoading = false
            }
        } catch {
            await MainActor.run { isLoading = false }
        }
    }

    // MARK: - Helpers

    private func typeIcon(_ type: String) -> String {
        switch type {
        case "bug":       return "ladybug.fill"
        case "feature":   return "lightbulb.fill"
        case "question":  return "questionmark.circle.fill"
        case "complaint": return "exclamationmark.bubble.fill"
        default:          return "ellipsis.circle.fill"
        }
    }

    private func typeColor(_ type: String) -> Color {
        switch type {
        case "bug":       return Theme.Colors.danger
        case "feature":   return Theme.Colors.warning
        case "question":  return Theme.Colors.brand
        case "complaint": return Theme.Colors.warning
        default:          return Theme.Colors.textSecondary
        }
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "new":         return "New"
        case "seen":        return "Seen"
        case "in_progress": return "In Progress"
        case "resolved":    return "Resolved"
        case "wont_fix":    return "Closed"
        default:            return status.capitalized
        }
    }

    private func statusColor(_ status: String) -> Color {
        switch status {
        case "new":         return Theme.Colors.brand
        case "seen":        return Theme.Colors.warning
        case "in_progress": return Theme.Colors.brand
        case "resolved":    return Theme.Colors.success
        case "wont_fix":    return Theme.Colors.textSecondary
        default:            return Theme.Colors.textSecondary
        }
    }

    private func formatDate(_ iso: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        parser.locale = Locale(identifier: "en_US_POSIX")
        guard let date = parser.date(from: String(iso.prefix(19))) else { return iso }
        let display = DateFormatter()
        display.dateStyle = .medium
        display.timeStyle = .short
        return display.string(from: date)
    }
}
