# Changelog

Every change that lands goes under **Unreleased** right away, written for users and not for developers.
When you ship:
1. Rename **Unreleased** to the version and date.
2. Paste the **What's New** block into App Store Connect (EN, and NL once the app has Dutch).
3. Bump `MARKETING_VERSION` in Xcode.
4. Start a new empty **Unreleased** section.

**Version rule**
- **Patch** (1.6.6 → 1.6.7): fixes and small flow changes.
- **Minor** (1.6 → 1.7): a new feature, for example server-driven onboarding.
- **Major** (1.x → 2.0): a redesign or a pricing change.
- The build number goes up on every upload. The version only changes per App Store release.

---

## [Unreleased] — planned as 1.6.7

### What's New (App Store text)
**EN**
> Getting started is faster: after setting up your business you go straight to your first invoice.

**NL**
> Sneller van start: na het instellen van je bedrijf ga je direct naar je eerste factuur.

### Changes (internal)
- **I24:** after the business wizard, the user goes straight to the invoice form.
  - The trial paywall now appears once, after the first saved invoice, and never for paying users. It's controlled by `AppConfig.onboardingPaywallPosition`.
  - The empty dashboard gets a "Create your first invoice" card.
  - _Status: built, not yet tested._

### Notes for App Review (only if needed)
- None yet.

---

## Released versions
Reconstructed from git history, so the details are rough.

| Version | Date | What changed |
|---|---|---|
| 1.6.6 | 2026-09-20 | Paywall after the business wizard; payment link on invoices |
| 1.6.4 | 2026-08-29 | Subscription sync fix (offer codes, trial conversion, restore) |
| 1.6.3 | 2026-08-24 | Maintenance build |
| 1.6.2 | 2026-08-21 | Google sign-in, new splash animation, PostHog |
| 1.6.0 | 2026-08-10 | Redesigned onboarding, review prompt, default template choice, invoice flow fixes |
| 1.5.1 | 2026-07-29 | 2-screen onboarding, push reminders, cleaner plan picker |
| 1.1 | 2026-05-14 | — |
| 1.0 | 2026-04-19 | First App Store release |
