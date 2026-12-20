// Dev vs Prod: uses Swift compiler flags.
//
// HOW IT WORKS:
// - When you hit "Run" in Xcode (simulator) → DEBUG mode → uses localhost
// - When you "Archive" for App Store → RELEASE mode → uses production URL
// - Xcode sets the DEBUG flag automatically, you don't configure anything.
//
// To verify: Xcode → Build Settings → search "Swift Compiler - Custom Flags"
// You should see -DEBUG under "Other Swift Flags" for the Debug configuration.
// (Xcode adds this by default for new projects.)
import Foundation
enum AppConfig {
    /// Debug only: point the app at a local API (`manage.py runserver 8000`).
    /// When false, Debug builds use production but skip `/onboarding/flow/`
    /// (built-in onboarding instead), so test runs don't count in the funnel.
    static let useLocalAPI = false

    static var apiBaseURL: String {
        #if DEBUG
        if useLocalAPI { return "http://localhost:8000/api" }
        return "https://invoicor.com/api"
        #else
        return "https://invoicor.com/api"
        #endif
    }

    static var revenueCatAPIKey: String {
        // This is a PUBLIC api key — safe to embed in client code
        // Find it: RevenueCat dashboard → Project Settings → API Keys
        return "appl_LjyOfPrcxhqTgDvadATfkQGfsDw"
        // return "test_HvkBRckkUmOsrFZNsGfBDokvXbu"
    }

    static var isDebug: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }
    
    
    // MARK: - Onboarding

    /// Where the onboarding trial paywall appears for new users.
    /// - beforeFirstInvoice: right after the business wizard (1.6.6 behaviour)
    /// - afterFirstInvoice: after the user closes the create flow with their first invoice saved
    /// Local constant in 1.6.7; comes from the onboarding config in 1.7.0.
    enum PaywallPosition {
        case beforeFirstInvoice
        case afterFirstInvoice
    }

    static let onboardingPaywallPosition: PaywallPosition = .afterFirstInvoice

    // MARK: - Network Timeouts (used by APIClient)

    /// How long to wait for the server to start responding (seconds).
    static let requestTimeout: TimeInterval = 30

    /// How long to allow for the full resource download (seconds).
    static let resourceTimeout: TimeInterval = 60
    
    // MARK: - Mixpanel Analytics

    /// Public project token — safe to embed in client code (like RevenueCat key)
    /// Find it: Mixpanel dashboard → Settings → Project Settings → Project Token
    /// NOTE: Do NOT add the API Secret here — that's for server-side (Django) only
    static let mixpanelToken = "b0019ec749ec382f074059ac739ad297"

    /// EU data residency endpoint (we're EU-based)
    static let mixpanelServerURL = "https://api-eu.mixpanel.com"
    
    // MARK: - Meta SDK (App Events tracking for ad campaigns)

    /// Public App ID — find at developers.facebook.com > Your App > Settings > Basic
    static let facebookAppID = "1701646444453106"

    /// Client Token — find at developers.facebook.com > Your App > Settings > Advanced
    static let facebookClientToken = "e53f22c1c54c0c7ab0e058a82f43918c"
    
    // MARK: - GoMarketMe Affiliate
    static let goMarketMeApiKey = "0Xe8B4BrqH2pDCyRdPUXP8kkOg4zOWsB8YKW5tlO"
    
    /// Google iOS OAuth client ID (public — safe to ship, identifies the app).
    static let googleClientID = "708624999020-9fi7t2po7hsnvbfh9e5aal5ug8ctpmkd.apps.googleusercontent.com"
    
    /// Posthog
    static let posthogAPIKey = "phc_Pc8MPW957gjYlwUzKVdGBfcWXc2k7Oy8aM7BHZsI0EV"
    static let posthogHost = "https://us.i.posthog.com"
    
}


