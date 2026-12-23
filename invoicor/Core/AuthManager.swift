// =================================================================
// FILE: Core/AuthManager.swift
// =================================================================
// Observable auth state manager. Drives the root navigation:
// .loading → show splash, .authenticated → show main, .unauthenticated → show login.
//
// PRODUCTION NOTES:
// - Entire class is @MainActor since all state drives SwiftUI.
// - Session check distinguishes auth failures (→ logout) from network
//   errors (→ stay on splash, let user retry). No more "flaky wifi = logout".
// - RevenueCat integration is fire-and-forget with error logging.

import Foundation
import Observation
import RevenueCat
import PostHog

// MARK: - Auth State

/// Drives root navigation. Equatable for SwiftUI conditional views.
enum AuthState: Equatable, Sendable {
    case loading
    case authenticated
    case unauthenticated
    /// Network or server error during session check. User can retry.
    case error(String)

    static func == (lhs: AuthState, rhs: AuthState) -> Bool {
        switch (lhs, rhs) {
        case (.loading, .loading): return true
        case (.authenticated, .authenticated): return true
        case (.unauthenticated, .unauthenticated): return true
        case (.error(let a), .error(let b)): return a == b
        default: return false
        }
    }
}

// MARK: - Auth Manager

@MainActor
@Observable
final class AuthManager {
    // MARK: Singleton
    static let shared = AuthManager()

    // MARK: Published State
    var state: AuthState = .loading
    private(set) var meResponse: MeResponse?
    var hasBusinessProfile: Bool = false

    /// One-shot signal: open CreateInvoiceScreen as soon as the main tabs appear.
    /// Set at the end of onboarding ("Let's create your first invoice"), consumed by MainTabView.
    var pendingFirstInvoice: Bool = false

    // MARK: Convenience Accessors
    var currentUser: User?           { meResponse?.user }
    var subscription: SubscriptionInfo? { meResponse?.subscription }
    var usage: UsageInfo?            { meResponse?.usage }
    var limits: LimitsInfo?          { meResponse?.limits }

    /// Whether the user is currently on a paid plan.
    var isPaid: Bool {
        guard let tier = currentUser?.tier else { return false }
        return tier != "free"
    }

    // MARK: Init

    private init() {
        if TokenStorage.hasToken {
            state = .loading
            Task { await checkSession() }
        } else {
            state = .unauthenticated
        }
    }

    // MARK: - Session Check (App Launch / Foreground)

    /// Validates the stored token by calling /me.
    /// - Auth errors (401) → logout (token is invalid/expired beyond refresh).
    /// - Network/server errors → `.error` state so user can retry without losing tokens.
    func checkSession() async {
        state = .loading
        do {
            let me = try await APIClient.shared.request(
                MeResponse.self, method: "GET", path: "/accounts/me/"
            )
            meResponse = me
            // Must succeed before the app opens: a failed request used to look like "no profile"
            // and sent an existing customer to the wizard. Errors go to the catch below.
            try await verifyBusinessProfile()

            state = .authenticated
            linkRevenueCat(userId: me.user.publicId)
            
            // Sync subscription in case webhook was missed
            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                await syncSubscriptionFromRevenueCat()
            }
            
        } catch let error as APIError {
            switch error {
            case .unauthorized:
                // Token is truly invalid — clean logout
                performLogout()
            case .networkError(let msg):
                // Don't destroy tokens for a network blip
                state = .error(msg)
            default:
                // Server error, decoding error, etc. — don't logout
                state = .error(error.errorDescription ?? "Something went wrong")
            }
        } catch {
            state = .error(error.localizedDescription)
        }
    }

    // MARK: - Login

    /// Authenticate with email and password.
    /// - Throws: `APIError` on failure (bad credentials, network, etc.)
    func login(email: String, password: String) async throws {
        let tokens = try await APIClient.shared.request(
            LoginResponse.self,
            method: "POST",
            path: "/accounts/login/",
            body: ["email": email, "password": password],
            auth: false
        )
        TokenStorage.accessToken = tokens.access
        TokenStorage.refreshToken = tokens.refresh

        let me = try await APIClient.shared.request(
            MeResponse.self, method: "GET", path: "/accounts/me/"
        )
        await finishSignIn(me)
    }

    // MARK: - Register

    /// Create a new account and immediately log in.
    /// - Throws: `APIError` on failure (duplicate email, validation, network, etc.)
    func register(email: String, password: String) async throws {
        _ = try await APIClient.shared.request(
            RegisterResponse.self,
            method: "POST",
            path: "/accounts/register/",
            body: ["email": email, "password": password],
            auth: false
        )
        // login() handles token storage, /me fetch, and RevenueCat linking
        try await login(email: email, password: password)

    }

    // MARK: - Apple Sign In

    /// Authenticate with Apple identity token.
    /// Backend verifies the token with Apple, creates or links the account,
    /// and returns JWT access/refresh tokens.
    func loginWithApple(identityToken: String, fullName: String?, email: String?) async throws {
        var body: [String: Any] = ["identity_token": identityToken]
        if let name = fullName { body["full_name"] = name }
        if let email = email { body["email"] = email }

        let tokens = try await APIClient.shared.request(
            LoginResponse.self,
            method: "POST",
            path: "/accounts/auth/apple/",
            body: body,
            auth: false
        )
        TokenStorage.accessToken = tokens.access
        TokenStorage.refreshToken = tokens.refresh

        let me = try await APIClient.shared.request(
            MeResponse.self, method: "GET", path: "/accounts/me/"
        )
        await finishSignIn(me)
    }

    // MARK: - Google Sign In (placeholder)

    /// Authenticate with Google ID token.
    func loginWithGoogle(identityToken: String, fullName: String?, email: String?) async throws {
        var body: [String: Any] = ["identity_token": identityToken]
        if let name = fullName { body["full_name"] = name }
        if let email = email { body["email"] = email }

        let tokens = try await APIClient.shared.request(
            LoginResponse.self,
            method: "POST",
            path: "/accounts/auth/google/",
            body: body,
            auth: false
        )
        TokenStorage.accessToken = tokens.access
        TokenStorage.refreshToken = tokens.refresh

        let me = try await APIClient.shared.request(
            MeResponse.self, method: "GET", path: "/accounts/me/"
        )
        await finishSignIn(me)
    }
    
    // MARK Business Wizzard
    /// Whether the user already has a business (a profile with a company name).
    /// Throws when the request fails: "unknown" must never be treated as "no profile",
    /// or an existing customer gets the setup wizard.
    func verifyBusinessProfile() async throws {
        let profiles = try await APIClient.shared.request(
            [BusinessProfile].self,
            method: "GET",
            path: "/accounts/business-profiles/"
        )
        hasBusinessProfile = profiles.contains {
            !$0.companyName.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    /// Shared end of email, Apple and Google sign-in: load the business profile first, then open
    /// the app. If that request fails: the "Connection Issue" screen (Try Again runs
    /// checkSession), never the wizard.
    private func finishSignIn(_ me: MeResponse) async {
        meResponse = me
        do {
            try await verifyBusinessProfile()
        } catch APIError.unauthorized {
            performLogout()
            return
        } catch {
            state = .error((error as? APIError)?.errorDescription ?? error.localizedDescription)
            return
        }
        state = .authenticated
        Task { await OnboardingManager.shared.linkToUser() }
        linkRevenueCat(userId: me.user.publicId)
    }

    // MARK: - Sync Subscription from RevenueCat
    /// Checks RevenueCat for active subscription and syncs tier to API.
    /// Handles: code redemption, restore purchases, trial conversion.
    func syncSubscriptionFromRevenueCat() async {
        do {
            let customerInfo = try await Purchases.shared.customerInfo()
            
            // I39: with more than one active product, send the highest plan (pro before starter).
            // activeSubscriptions is a Set, so `.first` was a random pick.
            guard let (productId, newTier) = Self.highestPlan(in: customerInfo.activeSubscriptions) else {
                #if DEBUG
                print("⚠️ [RC Sync] No active (known) subscriptions: \(customerInfo.activeSubscriptions)")
                #endif
                return
            }
            
            // Only sync if tier is different from what API knows
            if currentUser?.tier != newTier {
                let _ = try await APIClient.shared.request(
                    [String: String].self,
                    method: "POST",
                    path: "/subscriptions/sync/",
                    body: ["product_id": productId]
                )
                #if DEBUG
                print("✅ [RC Sync] Synced tier to: \(newTier)")
                #endif
            }
        } catch {
            #if DEBUG
            print("⚠️ [RC Sync] Error: \(error)")
            #endif
        }
    }
    
    // MARK: - Plans

    /// Product → plan, the same mapping as the Django webhook.
    static let productTiers: [String: String] = [
        "starter_monthly": "starter",
        "starter_yearly": "starter",
        "pro_monthly": "pro",
        "pro_yearly": "pro",
    ]

    /// Plan order, lowest first (same as the API's TIER_ORDER).
    static func tierLevel(_ tier: String?) -> Int {
        ["free", "starter", "pro", "business"].firstIndex(of: tier ?? "free") ?? 0
    }

    /// The highest plan among active products, with its product id. Unknown products are ignored.
    static func highestPlan(in activeProducts: Set<String>) -> (productId: String, tier: String)? {
        activeProducts
            .compactMap { id in productTiers[id].map { (productId: id, tier: $0) } }
            .max { a, b in
                tierLevel(a.tier) != tierLevel(b.tier)
                    ? tierLevel(a.tier) < tierLevel(b.tier)
                    : a.productId > b.productId   // stable pick between monthly/yearly of one plan
            }
    }

    /// The plan above the user's, if we sell one (Starter → Pro). Free has a choice, Pro has none.
    var upgradeTier: String? {
        currentUser?.tier == "starter" ? "pro" : nil
    }

    // MARK: - After a purchase or restore (I38)

    enum ActivationResult: Equatable {
        case active          // /me shows the new plan
        case nothingActive   // restore found no plan
        case pending         // paid, but the API doesn't show it yet
    }

    /// Sync the purchase to the API and wait until /accounts/me/ shows it, so a quick Preview
    /// right after paying isn't refused again.
    /// - `tier`: the plan that was bought (the paywall's tier). Without it (restore, onboarding
    ///   offer) we wait for the highest active plan in the callback's `customerInfo`.
    /// - Stops after `timeout` even when a request hangs, and then returns `.pending`.
    func activatePurchase(_ customerInfo: CustomerInfo, tier: String? = nil,
                          timeout: Duration = .seconds(15)) async -> ActivationResult {
        let target: String
        if let tier, Self.productTiers.values.contains(tier) {
            target = tier
        } else if let highest = Self.highestPlan(in: customerInfo.activeSubscriptions) {
            target = highest.tier
        } else {
            Task { await refreshMe() }
            return .nothingActive
        }
        // Race the polling against a timer. A continuation (not a task group) so a hanging
        // request can't keep us waiting: whoever finishes first answers, the other is ignored.
        return await withCheckedContinuation { continuation in
            let once = OnceResult(continuation)
            let poll = Task { once.resume(await self.pollUntilPlan(target)) }
            Task {
                try? await Task.sleep(for: timeout)
                poll.cancel()
                once.resume(.pending)
            }
        }
    }

    /// Sync + /me every 2 s until /me shows `tier` (or higher).
    private func pollUntilPlan(_ tier: String) async -> ActivationResult {
        while !Task.isCancelled {
            await syncSubscriptionFromRevenueCat()
            await refreshMe()
            if Self.tierLevel(currentUser?.tier) >= Self.tierLevel(tier) { return .active }
            try? await Task.sleep(for: .seconds(2))
        }
        return .pending
    }

    // MARK: - Refresh User Data

    /// Re-fetch /me after profile updates, invoice creation, purchases, etc.
    /// Silently fails — caller should handle their own error state if needed.
    func refreshMe() async {
        do {
            let me = try await APIClient.shared.request(
                MeResponse.self, method: "GET", path: "/accounts/me/"
            )
            meResponse = me
        } catch {
            #if DEBUG
            print("⚠️ [Auth] refreshMe failed: \(error)")
            #endif
        }
    }

    // MARK: - Logout

    /// Clear local state, tokens, and RevenueCat session.
    func logout() {
        logOutRevenueCat()
        performLogout()
    }

    // MARK: - Delete Account

    /// Permanently delete the user's account on the server, then clean up locally.
    /// - Throws: `APIError` if the server rejects the deletion.
    func deleteAccount() async throws {
        try await APIClient.shared.requestNoContent(
            method: "DELETE", path: "/accounts/me/delete/"
        )
        logOutRevenueCat()
        performLogout()
    }

    // MARK: - Private: Local Cleanup

    private func performLogout() {
        PostHogSDK.shared.reset()
        TokenStorage.clear()
        meResponse = nil
        hasBusinessProfile = false
        pendingFirstInvoice = false
        state = .unauthenticated
    }

    // MARK: - Private: RevenueCat

    /// Link RevenueCat to the Django user. Fire-and-forget.
    private func linkRevenueCat(userId: String) {
        PostHogSDK.shared.identify(userId)
        Task.detached(priority: .utility) {
            do {
                let (_, _) = try await Purchases.shared.logIn(userId)
                #if DEBUG
                print("✅ [RC] Linked to user: \(userId)")
                #endif
            } catch {
                #if DEBUG
                print("⚠️ [RC] logIn error: \(error)")
                #endif
            }
        }
    }

    /// Disconnect RevenueCat. Fire-and-forget.
    private func logOutRevenueCat() {
        Task.detached(priority: .utility) {
            do {
                _ = try await Purchases.shared.logOut()
                #if DEBUG
                print("✅ [RC] Logged out")
                #endif
            } catch {
                #if DEBUG
                print("⚠️ [RC] logOut error: \(error)")
                #endif
            }
        }
    }
}

/// Hands a result to a continuation exactly once (the first caller wins).
@MainActor
private final class OnceResult {
    private var continuation: CheckedContinuation<AuthManager.ActivationResult, Never>?
    init(_ continuation: CheckedContinuation<AuthManager.ActivationResult, Never>) {
        self.continuation = continuation
    }
    func resume(_ result: AuthManager.ActivationResult) {
        continuation?.resume(returning: result)
        continuation = nil
    }
}
