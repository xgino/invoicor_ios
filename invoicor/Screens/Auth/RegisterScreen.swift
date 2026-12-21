// Screens/Auth/RegisterScreen.swift
// Registration: Apple + Google Sign In + email (collapsed until tapped).

import SwiftUI
import AuthenticationServices

struct RegisterScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    @State private var showEmailForm = false      // collapsed by default, like LoginScreen

    private var isValid: Bool {
        !email.isEmpty && password.count >= 8 && password == confirmPassword
    }
    private var passwordMismatch: Bool {
        // U12: only judge once the confirm field is as long as the password.
        confirmPassword.count >= password.count && !confirmPassword.isEmpty && password != confirmPassword
    }

    var body: some View {
        NavigationStack {
            // F-07: scrollable so the email form and "Create Account" stay reachable above the
            // keyboard on small phones; min height keeps the centered layout when it fits.
            GeometryReader { geo in
            ScrollView {
            VStack(spacing: 0) {
                Spacer()

                // Header
                VStack(spacing: 12) {
                    Image("AppLogo")
                        .resizable().scaledToFit()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous))
                        .themeShadow(.subtle)

                    Text("Create Account").appText(.title)
                    Text("Create your account to send your first invoice")
                        .appText(.detail)
                }
                .padding(.bottom, 32)

                // Apple + Google Sign In
                VStack(spacing: 12) {
                    AppleSignInButton()
                    GoogleSignInButton(
                        onSuccess: { dismiss() },
                        onError: { msg in errorMessage = msg }
                    )
                }
                .padding(.horizontal, 24)

                // Divider
                HStack {
                    Rectangle().fill(Theme.Colors.stroke).frame(height: 1)
                    Text("or").appText(.caption).padding(.horizontal, 12)
                    Rectangle().fill(Theme.Colors.stroke).frame(height: 1)
                }
                .padding(.horizontal, 24).padding(.vertical, 20)

                // Email — collapsed behind a button until tapped
                if showEmailForm {
                    emailForm
                } else {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { showEmailForm = true }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "envelope.fill").font(.body)
                            Text("Continue with Email")
                        }
                    }
                    .buttonStyle(.secondary)
                    .padding(.horizontal, 24)
                }

                Spacer()

                // Footer
                HStack(spacing: 4) {
                    Text("Already have an account?").foregroundStyle(Theme.Colors.textSecondary)
                    Button("Sign In") { dismiss() }.fontWeight(.medium)
                        .foregroundStyle(Theme.Colors.brand)
                }
                .font(.subheadline).padding(.bottom, 32)
            }
            .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .formKeyboard()  // Theme.swift: close on scroll + Done key
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.body.weight(.medium)).foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
            }
        }
        .themeSheet()   // Theme.swift: solid background so inputs stay visible
    }

    private var emailForm: some View {
        VStack(spacing: 14) {
            StyledFormField("Email", text: $email, placeholder: "you@email.com", keyboard: .emailAddress, autocap: .never)
            SecureFormField(label: "Password", text: $password, placeholder: "Minimum 8 characters")
            SecureFormField(label: "Confirm Password", text: $confirmPassword, placeholder: "Re-enter password")

            if passwordMismatch {
                hint(icon: "exclamationmark.circle", text: "Passwords don't match", color: Theme.Colors.danger)
            } else if !password.isEmpty && password.count < 8 {
                hint(icon: "info.circle", text: "At least 8 characters", color: Theme.Colors.textSecondary)
            }

            if !errorMessage.isEmpty {
                hint(icon: "exclamationmark.circle", text: errorMessage, color: Theme.Colors.danger)
            }

            ButtonPrimary(title: "Create Account", isLoading: isLoading, isDisabled: !isValid) {
                doRegister()
            }
        }
        .padding(.horizontal, 24)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func hint(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.caption)
            Text(text).font(.caption)
        }
        .foregroundStyle(color).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func doRegister() {
        isLoading = true; errorMessage = ""
        Task {
            do {
                try await AuthManager.shared.register(email: email, password: password)
                await MainActor.run { dismiss() }
            } catch {
                await MainActor.run {
                    errorMessage = (error as? APIError)?.errorDescription ?? "Registration failed"
                    isLoading = false
                }
            }
        }
    }
}
