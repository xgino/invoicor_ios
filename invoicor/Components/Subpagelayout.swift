// Components/SubPageLayout.swift
// Consistent layout for all sub-pages (pushed from tabs).
//
// Features:
// - Hides the tab bar and navigation bar chrome
// - Custom back button (top-left) + centered title
// - Optional trailing button (top-right)
// - Optional sticky bottom action area (save button, etc.)
// - Responsive horizontal padding that adapts to screen width
//
// Usage:
//   SubPageLayout(title: "Business Profile", onBack: { dismiss() }) {
//       // scrollable content
//   } bottomBar: {
//       ButtonPrimary(title: "Save") { save() }
//   }

import SwiftUI

struct SubPageLayout<Content: View, BottomBar: View>: View {
    let title: String
    var subtitle: String? = nil
    var trailingButton: AnyView? = nil
    let onBack: () -> Void
    @ViewBuilder let content: Content
    @ViewBuilder let bottomBar: BottomBar

    var body: some View {
        VStack(spacing: 0) {
            // MARK: - Top Bar
            header
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, 12)

            // MARK: - Scrollable Content
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    content
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 4)
                .padding(.bottom, hasBottomBar ? 24 : 40)
            }
            .formKeyboard()  // Theme.swift: close on scroll + Done key

            // MARK: - Sticky Bottom Bar
            // Page-colored with a soft fade above it (no grey material band), and only
            // when there is something in it.
            if hasBottomBar {
                VStack(spacing: 8) {
                    bottomBar
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, 16)
                .background(Theme.Colors.background)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [Theme.Colors.background.opacity(0), Theme.Colors.background],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 20)
                        .offset(y: -20)
                        .allowsHitTesting(false)
                }
            }
        }
        .background(Theme.Colors.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            // Back button
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(Theme.Colors.surface)
                    .clipShape(Circle())
            }

            // Title
            VStack(spacing: 1) {
                Text(title)
                    .appText(.headline)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .appText(.caption)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)

            // Trailing button or spacer for centering
            if let trailing = trailingButton {
                trailing
                    .frame(width: 36, height: 36)
            } else {
                Color.clear
                    .frame(width: 36, height: 36)
            }
        }
    }

    private var hasBottomBar: Bool { BottomBar.self != EmptyView.self }

    // MARK: - Responsive Padding

    private var horizontalPadding: CGFloat {
        // Wider screens get more breathing room
        let screenWidth = UIScreen.main.bounds.width
        if screenWidth > 430 { return 24 }      // Pro Max / Plus
        if screenWidth > 390 { return 20 }      // Standard Pro
        return 16                                 // SE / Mini / older
    }
}

// MARK: - Convenience Init (No Bottom Bar)

extension SubPageLayout where BottomBar == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        trailingButton: AnyView? = nil,
        onBack: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailingButton = trailingButton
        self.onBack = onBack
        self.content = content()
        self.bottomBar = EmptyView()
    }
}

// MARK: - Form Section

/// Consistent grouped section used across all form screens.
///
/// Usage:
///   FormSection(title: "Company", footer: "Only company name is required.") {
///       FormField(label: "Name", text: $name)
///   }
struct FormSection<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .appText(.label)

            // No card behind the fields: the inputs carry their own fill (Theme.Input),
            // so a grey box around them only added a second frame.
            VStack(spacing: 14) {
                content
            }

            if let footer {
                Text(footer)
                    .appText(.caption, color: Theme.Colors.textTertiary)
                    .padding(.horizontal, 4)
            }
        }
    }
}

// MARK: - Inline Banner

/// Success / error feedback banner, typically placed inside a bottom bar.
struct InlineBanner: View {
    let message: String
    let style: BannerStyle

    enum BannerStyle {
        case success, error
        var icon: String {
            switch self {
            case .success: return "checkmark.circle.fill"
            case .error: return "exclamationmark.triangle.fill"
            }
        }
        var color: Color {
            switch self {
            case .success: return Theme.Colors.success
            case .error: return Theme.Colors.danger
            }
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: style.icon)
                .foregroundStyle(style.color)
            Text(message)
                .appText(.body, color: style.color)
            Spacer()
        }
        .padding(12)
        .background(style.color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
