// Components/Buttons.swift
// All reusable button styles in one place.
//
// Usage:
//   ButtonPrimary(title: "Sign In", isLoading: loading) { doLogin() }
//   ButtonSecondary(title: "Cancel") { dismiss() }
import SwiftUI

// MARK: - Primary Button (brand blue, main actions). Look is defined in Theme.swift

struct ButtonPrimary: View {
    let title: String
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView().tint(Theme.Colors.onBrand)
                } else {
                    Text(title)
                }
            }
        }
        .buttonStyle(.primary)   // Theme.swift: brand blue, subtle gradient
        .disabled(isDisabled || isLoading)
    }
}

// MARK: - Secondary Button (outlined, secondary actions)

struct ButtonSecondary: View {
    let title: String
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
        }
        .buttonStyle(.secondary)   // Theme.swift
        .disabled(isDisabled)
    }
}
