# Invoicor iOS — Roadmap

Single place to track what we're doing, what's planned, ideas, and what's shipped.
Item IDs (I11, I22, …) come from the journey audits in `~/GitHub/Gin/invoicor_audit/`.
Full specs live in `docs/handoffs/` — this file is the checklist, the handoff is the detail.

**How to use**
- Tick `[x]` when merged, add the commit hash, then move finished releases to **Done**.
- New idea? Add it to **Ideas / Backlog** with a one-liner. Promote to a release when it's committed to.
- Decisions go in **Decisions log** with the date, so we don't re-discuss them.

_Last updated: 2026-12-20_

---

## Status at a glance

| Release | Theme | Status |
|---|---|---|
| 1.6.7 | Fix activation leak + measurement | 🔜 Next |
| 1.7.0 | Server-driven onboarding | 📋 Planned (blocked on API contract) |
| P2 | Polish from audit | 💡 Backlog |

Why: activation (registered → first invoice) dropped from **44% (Oct)** to **~8% (Nov 23 – Dec 20)**, 0 new payers on 91 installs. Likely cause: 1.6.6 (`7a4712e`) put the paywall between the wizard and the first invoice. Details: [`docs/handoffs/IOS_HANDOFF_2026-12-20.md` §1](docs/handoffs/IOS_HANDOFF_2026-12-20.md).

---

## 🔜 1.6.7 — Fix the leak and the measurement

Spec: handoff §2.

### User flow
- [ ] **I24** First invoice comes first: "Send/create my first invoice" opens `CreateInvoiceScreen` directly; empty dashboard gets a "Create your first invoice" button; onboarding paywall behind local flag `paywall_position` (default `after_first_invoice`). — 🧪 built 2026-12-20, needs simulator test (`AppConfig.onboardingPaywallPosition`)
- [ ] **I11** Amounts accept comma ("12,50" → 12.50), locale-aware parsing; show a message instead of silently disabling Add Item.
- [ ] **I14 + I34** Keyboard: Done key on decimal pad; Add Item & Create Account scroll above keyboard.
- [ ] **I23** Onboarding paywall doesn't return every launch: set `seen_trial_offer` on first appear / close; sync to API (contract 4.6), read on login.
- [ ] **I22** Returning users skip the wizard: `await verifyBusinessProfile()` before `.authenticated` (email, Apple, Google); use `has_business_profile` from `/onboarding/link/`; wizard never overwrites a named profile.
- [ ] **I28** Refresh Home + `auth.refreshMe()` after the first invoice (`fullScreenCover(onDismiss:)`).

### Measurement
- [ ] **I25** Onboarding paywall events: `paywall_viewed`, `paywall_closed`, `trial_started`, `purchase_failed`, `restore_tapped` (+ PostHog `paywall_shown`).
- [ ] **I26** Fix OnboardingSession tracking:
  - [ ] (a) no `registered` on "Create my first invoice" tap (only `linkToUser()`)
  - [ ] (b) step-viewed per screen with `step_id` / `step_index` / `step_count` — list step ids in PR
  - [ ] (c) stop calling `markCompleted()` (API sets `completed_at` on first sent invoice)
  - [ ] (d) stop sending empty `icp`
- [ ] Send missing AppEvents: `business_wizard_started`, `business_wizard_completed`, `invoice_sent`.
- [ ] **I30** Event meanings: `invoice_started` + Meta `CompleteRegistration` fire once; `app_opened` from `scenePhase == .active`.
- [ ] Remove Mixpanel SDK + calls (PostHog + API are the analytics). Don't fix I27.
- [ ] **I20** Debug builds don't hit production analytics / API: Debug config w/ staging URL + test keys; meanwhile send `X-Invoicor-Test: 1`.

### Acceptance
- [ ] Fresh install, Dutch simulator: onboarding → register → first invoice → share, no paywall / empty screen in between.
- [ ] "12,50" saved as 12.50.
- [ ] Django admin shows step events, paywall view, registration, `completed_at` after share for one test run.

---

## 📋 1.7.0 — Server-driven onboarding

**Contract: [`docs/handoffs/ONBOARDING_FLOW_API_2026-12-21.md`](docs/handoffs/ONBOARDING_FLOW_API_2026-12-21.md). It wins over everything else.** Background: ONBOARDING_V1 and IOS_HANDOFF §3. Agree the contract with the API agent before coding.
Decisions: English first, tap-only (no keyboard), no time promises, business type is the key question.

### Files (keep it simple: same structure as the rest of the app, no new files)
| File | Change |
|---|---|
| `Core/OnboardingManager.swift` | Extend: `/flow/` models, load once (5 s timeout), page list + answers + Back, shuffle (`other` last), tokens + fallback text, template/sample-item choice, event queue (§8), `install_id` |
| `Screens/Onboarding/OnboardingFlow.swift` | **Replace** the 2 static pages with the dynamic renderer: container (segmented progress, swipe, Skip), info page, choice page (list/grid/big cards by content size) |
| `RootView.swift` | `paywall_position` from the flow instead of `AppConfig` |
| `Core/AuthManager.swift` | Use `has_business_profile` from `/link/` on every login (I22) |
| `Screens/Invoices/CreateInvoiceScreen.swift` | Prefill the first invoice with `template_id` + `sample_items` |
| `Config/AppConfig.swift` | Debug-only switch to `localhost:8000` (never the `#else` line) |

**Fallback:** when `/flow/` fails, the same renderer draws a **built-in copy of config v1** that lives in `OnboardingManager`. The old static screens go away completely; only one onboarding design is left to maintain.

### Build steps
- [x] 1. `OnboardingManager`: models + loader + built-in fallback config _(2026-12-21; decode against the local API still to check in step 6)_
- [x] 2. `OnboardingFlow`: container + info page + choice page (adaptive density, auto-advance, segmented progress, swipe back/forward)
- [x] 3. Tokens, shuffle, sub-option page, Back that swaps the trade page; "x of y" counts the pages this user sees
- [ ] 4. After sign-in: `/link/` → skip the wizard if a profile exists; prefill the first invoice; `paywall_position` _(skip-the-wizard done via `verifyBusinessProfile` on every login, 2026-12-23; prefill dropped by Gin; `/link/` and `paywall_position` from the flow not used)_
- [x] 5. Event queue (drops batches while `/events/` returns 404) _(2026-12-21)_
  - Every page view, answer, skip, back, start/finish and unsupported step is queued, saved, and sent in batches of up to 100; retried with backoff; flushed on background
  - Onboarding paywall: `paywall_viewed`, `paywall_close_visible`, `paywall_closed`, `trial_started`, `purchase_failed`, `restore_tapped` (covers I25 on this branch)
  - PostHog mirror of `step_viewed` / `answer_submitted` in Release builds only
  - ❓ For the API agent: built-in fallback sessions send `config_version: 0`. Please accept and label them as "built-in"
- [ ] 6. Manual test against the local API (contract §10), including the fallback cases. Set `AppConfig.useLocalAPI = true` (Debug only); `http://localhost` may need `NSAllowsLocalNetworking` in the Debug Info.plist
- [ ] Dynamic Type + VoiceOver on both page types

### After the steps
- [ ] Registration: Apple first, then Google, then email; link the session (`/onboarding/link/`)
- [ ] **Wizard: 1 screen** with business name (required), optional logo, and a read-only defaults summary ("We set: EUR · 21% VAT · 14 days" plus "Change"); region defaults, never 0% for NL
- [ ] **First invoice prefilled** with `template_id` and `sample_items` (new prefill entry in `CreateInvoiceScreen`)
- [ ] **"Complete your invoice" sheet** before the first share (in `sharePDF()` before `generatePDF`, and on "Mark as Sent"); fields from `/invoice-requirements/`; "Add and send" / "Send without"; warning badge; shown again on invoices 2–3
- [ ] Dashboard card after the first share: "Add your address…" (dismissable)
- [ ] Events: `profile_completion_prompt_shown` / `_saved` / `_skipped` (`fields_missing`)
- [ ] Remove the old `trackStep` / `/config/` calls and the 3-page `BusinessWizard` (the wizard is replaced by the 1-screen version)

### Answered (iOS questions in ONBOARDING_V1 §7)
- Template image → the API serves a static PNG per `template_id`.
- Grid → fits on iPhone SE at default text size; the app switches to a list automatically.
- Share hook → `InvoiceDetailScreen.sharePDF()`, before `generatePDF`.
- RevenueCat SDK → 5.90.2.
- Field name → use the existing `tax_id` (not `vat_number`).

### Acceptance
- [ ] Config with 2 steps → 2 pages; add one in Django → 3 pages after relaunch, no build
- [ ] Choosing "Construction & trades" adds the trade page and raises "Step x of y" by 1; choosing "Something else" doesn't
- [ ] Result screen shows "Your plumber invoice is ready"; skipping falls back to the generic text
- [ ] First invoice opens with the plumber template and sample items
- [ ] Flight mode, 404, 429 or a slow answer (over 5 s) → the built-in onboarding works
- [ ] Django shows every `step_viewed` (right index and count, including `.sub`), every answer, and the session linked to the user
- [ ] Unknown step type → skipped, onboarding still finishes

### Invoice limit case (2026-12-22, in 1.7.0)
A Starter user at 10/10 got "You've outgrown Free" and didn't know why he was blocked. Starter → Pro then waited for his renewal (plan levels in the wrong order).
- [x] Limit sheet that says what happened: Free "used your 3 free invoices" → plans; Starter "all 10 this month, resets on 1 January" → Upgrade to Pro; Pro message only. Numbers from `usage`, date in Amsterdam time. Form keeps its input; banner at the top of the form when already blocked.
- [x] Plan choice never says "outgrown Free" to a paying user and never offers their own plan; Settings: Free → plans, Starter → Pro, Pro → nothing; "Manage subscription" row (Apple's screen, sync + `/me` afterwards)
- [x] I38 After purchase/restore: "Activating your plan…", sync + `/me` until it shows the plan (max 15 s), GoMarketMe after
- [x] I39 Sync sends the highest active plan
- [x] I40 "Limit reached · resets on 1 <month>" / "All 3 free invoices used" on Home and in Settings
- [x] I37 `Products.storekit` in the App Store Connect order (1 pro_yearly … 4 starter_monthly)
- [ ] 1.7.1: warning before the limit (≤ 2 left), "Pro starts on <date>" from StoreKit `renewalInfo.autoRenewPreference`, refresh `/me` when the app returns to the foreground
- [x] ~~1.7.1~~ moved into 1.7.0: all three logins await `verifyBusinessProfile()`; a failed request shows "Connection Issue", never the wizard; the wizard never saves over a set-up profile (release check 2026-12-23)

### Release check (2026-12-23, in 1.7.0)
- [x] Login/Apple/Google: business profile loaded before the app opens; reset on logout; wizard can't overwrite a profile
- [x] Paywall: `.onRequestedDismissal`, wait for the plan bought, hard 15 s stop (also when a request hangs)
- [x] iPad: share sheet popover anchor (N6)
- [x] Trial offer after the first invoice closes when the offering can't load
- [x] Simulator, iOS 27.0, local API, signed builds (2026-12-23): update 1.6.6 → 1.7.0 keeps login, invoice, client and every business detail; log out/in goes straight to Home; new customer (API onboarding, register, setup, first invoice, share); limits + Upgrade to Pro opens the Pro paywall and returns to the filled-in form; Free "See plans"; iPad share popover, no crash. After-payment wait with fake server answers (at once / after 5 s / never / hanging request).
- [ ] Not re-run: main screens in dark mode, onboarding 404/slow in the app (API side checked), iOS 17.6 (runtime not installed; oldest here 26.3), a real purchase (TestFlight on Gin's iPhone)
- [ ] 1.7.1: "seen the trial offer" is stored per device, not per account, so a second account on the same phone never sees it (same in 1.6.6)
- [ ] 1.7.1: the API onboarding's result page promises "example items", but the first invoice has none (prefill dropped). Change the text in Django admin before activating the onboarding.
- [ ] Amount input: "1.250" (NL/DE/DK) and "1,250" (US/GB) are read as 1.25 (1000× too small) when pasted or typed on a hardware keyboard; the on-screen decimal pad can't produce it. Same in 1.6.6.

---

## 💡 Ideas / Backlog (P2, after 1.7.0)

- [x] **Design system rollout** (2026-12-21): every screen and shared component uses `Components/Theme.swift` (text styles, colors, cards, radius, shadows, button styles). Left raw on purpose: invoice-template thumbnails, avatar colors, the official Apple/Google sign-in looks, tiny badge fonts, the purple Upgrade/Duplicate accents.
- [ ] **Re-test 2026-12-21 leftovers** (`docs/qa/RETEST_REPORT_2026-12-21.md`):
  - F-15: at the largest text size, the Home period control breaks words, and the New Invoice date rows get squeezed. Use a Menu at accessibility sizes, and stack the date rows.
  - ~~F-14: "$0 / $54" for EUR on client detail, and mixed "€54" / "EUR 54.45". This is fix list #19.~~ Done with `Core/Money.swift`.
  - F-19: category grid on the SE: staggered card heights, and the onboarding header overlaps the title when scrolled. This is #21/#27.
  - F-20: on the iPad, cap the welcome button width, and the copy says "iPhone".
  - F-02: on the SE's first launch the splash once cut straight to Welcome. Watch for it.
  - F-03: the logo height differs between the splash and Welcome.
  - Not tested yet: the "3 invoices on us" screen, the chart compare bars, the review prompt, and choosing "Other" on the trade page.
  - ~~New Invoice: when the Tax Rate field gets focus, it stays behind the keyboard's Done bar~~ (fixed). ~~Cancel after editing doesn't ask "Discard changes?"~~ (fixed).
  - New Invoice: tapping a filled number field puts the cursor before the value ("5" + "21.00" → "521.00"). Select all on focus.
  - iOS 26: the floating keyboard "Done" button covers the right end of a text field that sits just above the keyboard (Payment Terms).
  - Design: the New Invoice date pickers are system pills, so they look different from the other fields. In Library, business rows are cards and client rows are plain.
  - Polish: one close-button style (X vs Cancel), one phone placeholder, Return goes to the next field on Login/Register.
- [ ] **Design QA pass:** look through every screen in light and dark mode after the migration. Things to check: Home "previous period" bars (may be too faint), the Paywall quiz (was dark, now follows light/dark), "3 invoices on us" at 34pt on small phones, and the "DEFAULT" badge (now uppercase).
- [ ] **Tests (deferred 2026-12-21):** add an `invoicorTests` target (Swift Testing), with the contract's example JSON as test data. Cover:
  - decoding, and skipping unknown step types
  - page count: 7 with a trade, 6 with "Something else"
  - Back + a new category swaps the trade page
  - shuffle keeps `other` last and keeps its order
  - tokens and their fallback text
  - which template and sample items win
  - multi-choice min/max
  - loader fallback on 404/400/429/timeout/empty `steps`
  - later: the amount parser (I11) and the money formatter (I18)
  - UI test (fix list #1): swipe left/right starting on an option on every choice page → the stored answer doesn't change

- [ ] **I33** Region defaults: NL → 21% tax, Dutch invoice language, local phone placeholder; shorter wizard headline; pin step-3 buttons
- [ ] **I18** Money format: no "$0"/USD before first invoice; "€14,52" not "EUR 14.52" / "€15"
- [ ] **I31** Ask notification permission after first successful share
- [ ] **I32** Build PDF in background after preview; rename "Copy" → "Duplicate"
- [ ] **I29** "Already have an account? Log in" → Login; "Sign In" on Register → Login
- [ ] **I21c** Blank preview for 2–3 s
- [ ] **I35** StoreKit config with 7-day / 3-day intro offers + shared Debug scheme
- [ ] 2-screen RevenueCat paywall (depends on SDK version check)

---

## ❓ Open decisions (Gin)

| Decision | Current default |
|---|---|
| Paywall before or after first invoice | `after_first_invoice` |
| Keep ICP / business-type question | yes, as `business_type` in config v1 |
| Remove Mixpanel | yes |
| Paywall as a step in dynamic onboarding | no in config v1 |

## 📝 Decisions log

- 2026-12-20 — Build our own server-driven onboarding instead of RevenueCat Funnels (RC paywall editor has no input components; no drop-off data on intro screens). RC stays for the paywall step only.
- 2026-12-20 — Data wording: your data is stored in the EU, while usage analytics may be processed in the US. Copy is in item 19 (N12).
- 2026-12-21 — Dynamic onboarding goes in the existing files (`OnboardingManager` + `OnboardingFlow`), with no new folders. It replaces the static screens; the fallback is a built-in copy of config v1 drawn by the same renderer. Tests are deferred to the backlog.
- 2026-12-21 — **No custom soft paywall in the app:** the paywall design (close button timing, price wording) is handled in RevenueCat.
- 2026-12-21 — **Design system:** all brand values live in `Components/Theme.swift`; screens use names, never raw values. **CTA is brand blue** with a subtle gradient and a faint shadow (replaces the fix list's "orange accent" rule). Light and dark values are set per color there. **The logo stays orange; all UI accents are blue.**
- 2026-12-21 — **Keyboard:** no autofocus on form fields; every form scroll view closes the keyboard when dragged.
- 2026-12-20 — **I36 dropped:** leave `SubscriptionKey_22F4BA53.h8` as is; don't touch it.

---

## ✅ Done (shipped)

| Version | Date | Highlights |
|---|---|---|
| 1.6.6 | 2026-09-20 | Paywall after business wizard (`7a4712e`) — ⚠️ suspected cause of activation drop |
| — | 2026-09-06 | Payment link option on create invoice (`35ffbdf`) |
| 1.6.4 | 2026-08-29 | Subscription sync fix (code redemption, trial conversion, restore) + fallback sync endpoint |
| 1.6.3 | 2026-08-24 | Build |
| 1.6.2 | 2026-08-21 | PostHog tracking, Google login, splash animation |
| 1.6.0 | 2026-08-10 | Redesigned onboarding, review gate, event tracking cleanup, invoice flow fixes, default template selection |
| 1.5.1 | 2026-07-29 | 2-screen onboarding, push notifications, tier questionnaire cleanup |
| — | 2026-07-20 | New icon/screenshots, GoMarketMe affiliate tracking |
| — | 2026-07-10 | Meta SDK, Mixpanel |
| 1.1 | 2026-05-14 | — |
| 1.0 | 2026-04-19 | First App Store submission |

---
---

# 🔍 Codebase analysis — current state (2026-12-20, v1.6.6)

Read of all ~10.5k lines of Swift in `invoicor/`. New findings get IDs **N1, N2, …** so they can be ticked off like the audit's I-items. The priority list below combines the N-items with the handoff items.

## How the app works today

**Launch → first invoice (as built)**
```
SplashScreen (animation)
 └─ AuthManager.state
     ├─ .unauthenticated → OnboardingFlow (2 pages, hard-coded)
     │     ValueScreen "See how it works" → StartFreeScreen "Create my first invoice"
     │     └─ RegisterScreen sheet (Apple / Google / email collapsed)
     ├─ .authenticated && !hasBusinessProfile → BusinessWizard (3 pages: name → address → currency/tax/terms)
     │     → "You're all set! Let's create your first invoice" (1.5 s) …
     ├─ .authenticated && !seen_trial_offer → OnboardingPaywallFlow (RevenueCat "onboarding_trail", custom X)
     │     → "3 invoices on us" → "Send my first invoice" … lands on the Home dashboard (not Create)
     └─ MainTabView: Home · Invoices · [Create] · Library · Settings
           Create → CreateInvoiceScreen (blocked if the profile has no company name) → save → InvoiceDetail → Share PDF
```
So a new user goes through **~8 screens and a paywall before seeing the invoice form**, and both "first invoice" CTAs end on the dashboard instead.

**Stack**
| Area | What's used |
|---|---|
| UI | SwiftUI, `NavigationStack`, `@Observable` singletons (`AuthManager`, `OnboardingManager`), per-screen `@State`; no view models, no shared data store or cache |
| Networking | `APIClient` (async/await, Keychain tokens, refresh serialized by an actor, 30 s timeout) → Django `https://invoicor.com/api` |
| Invoice render | Server HTML (`/invoices/{id}/render/`) in WKWebView; PDF = off-screen WKWebView + `createPDF`, single A4 page |
| Payments | RevenueCat + RevenueCatUI `PaywallView`; offerings `onboarding_trail`, `starter`, `pro`; tier quiz `UpgradeQuizView`; client-side tier sync fallback `/subscriptions/sync/` |
| Auth | Email/password, Sign in with Apple, Google Sign-In |
| Analytics | PostHog (lifecycle + screen views + session replay, **US host**), Mixpanel (EU, 5 events, `identify` never called), Meta SDK (`completedRegistration` on `invoice_started`), Django AppEvents (server side), `OnboardingManager.trackStep` → `/onboarding/session/` |
| Other | GoMarketMe affiliate SDK, local notifications (`NotificationManager`), review gate (`ReviewGateSheet`) |
| Targets | iOS 17.6 min, iPhone + iPad (`TARGETED_DEVICE_FAMILY = 1,2`), English only (no String Catalog) |
| Tests | None |

**Features**: invoices (create/edit/duplicate, 7-item cap, tax, discount, notes, payment link, 30+ templates, 6+ invoice languages, multi-currency, status Draft/Sent/Paid, share PDF and auto-mark Sent), dashboard (paid/unpaid, collection rate, revenue chart, top clients), library (clients, products, business profiles, multi-profile on paid tiers), settings (plan/usage, offer code redeem, "Gift 1 month" with a fixed `VIPGIFT` code, invoice numbering, feedback, delete account).

## New findings (not in the handoff)

### Hurt conversion / activation
- **N1** The **wizard can be swiped past**: it's a paged `TabView`, so swiping skips the company-name check and the user only gets an error on step 3 (`BusinessWizard.swift`).
- **N2** The wizard asks for **3 pages before any value** (address, email, currency, tax, terms). Only the company name is required. Every extra field is drop-off.
- **N3** The **message doesn't match**: onboarding says "3 FREE INVOICES · No card needed · Takes about a minute", then shows a trial paywall right after the wizard.
- **N4** **CreateInvoice blocks** when the default profile has no company name and sends the user to the full 8-section `BusinessProfileScreen`, which itself doesn't require a name. That's a possible loop (`CreateInvoiceScreen.swift:487-495`).
- **N5** **Free limit only shows on submit**: the user fills the whole form, POST returns `LIMIT_REACHED`, then the quiz paywall opens. There's no pre-check against `auth.usage`, and nothing resumes after purchase.
- **N6** **Share likely crashes on iPad**: `UIActivityViewController` has no popover source (`InvoiceDetailScreen.swift:253-261`). App Review tests on iPad. _(Read from the code, not run on a device.)_
- **N7** **English-only UI for a Dutch audience** (ads, +31/KVK/IBAN placeholders). There's no String Catalog, and most text goes through `String` parameters, so it can't be localized as-is.
- **N8** **Home shows zeros and "No invoices in this period"** while loading, on error, and for a new user's invoice outside the default **Week** filter. There's no Create button on Home and no button in the list empty state.
- **N9** **"Preview & Save" is disabled without saying why** (missing client or items), and **Cancel throws away the form** with no confirmation. `saveDraft()` exists but is never called.

### Break measurement
- **N10** `invoice_started` fires on **every form load** (edit, duplicate, blocked state, reloads). Through `Analytics.swift` that also sends **Meta `completedRegistration`** and runs `NotificationManager.onInvoiceCreated()`, so ad optimisation and the "first invoice" reminders are both wrong. _(Extends I30.)_
- **N11** **No client event** for invoice saved, PDF shared, or limit-paywall shown. The onboarding paywall fires nothing (I25). `OnboardingManager.fetchConfig()` downloads a config the UI **never uses**.
- **N12** **PostHog session replay runs on the US host**, while onboarding promises "GDPR compliant. Data in Europe". Check this with Gin (legal and trust).

### Correctness bugs
- **N13** `hasBusinessProfile` is **never reset on logout**. If user B logs in on the same device after user A, B skips the wizard. And on login it's still `false`, because `verifyBusinessProfile()` isn't awaited (that's I22).
- **N14** **Library profile editing is broken**: every card opens `BusinessProfileScreen()` without an id, so it always edits `profiles.first`. "Add profile" creates an empty profile on the server, then edits the first one (`LibraryScreen.swift:86-147`).
- **N15** **Edit or duplicate always sends the default profile** as `business_profile_id`, which silently changes the sender of invoices from a second profile.
- **N16** **Comma decimals break more than Add Item** (I11): tax "21,5" counts as 0 in totals but the raw string goes to the API. Same for discount, product price, the profile's default tax rate and the wizard's tax rate.
- **N17** **PDF is one A4 page** with a fixed 0.5 s wait, so long invoices get cut off (which probably explains the 7-item cap). If the WebView never calls back, the continuation never resumes and the spinner hangs.
- **N18** **Auto-mark Sent also fires** on Save to Files, Copy and Print. One shared `errorMessage` means a failed share or status change replaces the whole invoice view with an error.
- **N19** **Deletes use `try?`** and remove the item locally even when the server call fails. Invoices can't be deleted at all.
- **N20** **No pagination**: lists only ever see the API's first page (`hasMore` is ignored). Home totals will be wrong for heavy users.

### Store / policy risk
- **N21** **Review gate** sends happy users to the App Store and unhappy users to a private form. That conflicts with App Store guideline 5.6.1. "Rate on App Store" uses the deprecated `SKStoreReviewController` and can do nothing visible.
- **N22** `SubscriptionKey_22F4BA53.h8` is in **Copy Bundle Resources**, so it ships inside the app. _(Gin decided not to touch it; listed only so it's on record.)_

### Efficiency / code health (low priority)
- **N23** **Home reloads on every tab switch** with 3 sequential calls. Library makes 5–6 calls and fetches `/business-profiles/` twice. Detail fetches the invoice JSON and the HTML one after the other. There's no cache anywhere.
- **N24** **Home rebuilds a `DateFormatter` per invoice** on every render, and the chart data is computed twice per render. The template picker spins up one WKWebView plus one request per card each time it opens.
- **N25** **Duplicate code**: horizontal padding via `UIScreen.main` (4×), the A4 WebView (3×), the client form fields (3×), search bars (4×), avatar/base64 helpers (2×). Money formatting is hand-rolled `symbol + "%.2f"` in about 6 places (fold into I18).
- **N26** **Dead code**: `HTMLView`, `StatCard`, `ClientRow`, `ButtonSecondary`, `saveDraft`, the unused `config` models in `OnboardingManager`, Mixpanel `identify`/`reset`. Also leftover `print("DEBUG NOTIF…")`, `// ADD THIS LINE:` and `// REPLACE THE OLD COMPLETION LOGIC` comments.
- **N27** **Legacy APIs**: `UIScreen.main`, `connectedScenes.first`, `DispatchQueue.asyncAfter` mixed with async/await, `objc_setAssociatedObject`. `yyyy-MM-dd` formatters lack the `en_US_POSIX` locale. Avatar colours come from `String.hashValue`, so they change every launch.
- **N28** **Accessibility**: icon-only buttons have no `accessibilityLabel`, small badges use fixed `.system(size: 9)`, charts rely on colour only.
- **N29** **No unit or UI tests.** The amount parser, money formatter and config decoder (1.7.0) are the first candidates.

---

# 🎯 Prioritised plan

Ranking rule: **(1) does it get a new user to a shared first invoice → (2) can we measure it → (3) does it earn money → (4) correctness → (5) code health.** Handoff items keep their I-ids. ⭐ = my recommendation beyond the handoff.

### Priority 1 — Activation: the first invoice (target 1.6.7)
_Goal: install → shared first invoice in under 2 minutes, with no paywall and no dead end in between._
1. [ ] **I24** Both first-invoice CTAs open `CreateInvoiceScreen` directly; `paywall_position = after_first_invoice`. — 🧪 built, needs test
2. [ ] ⭐ **N2 + N1** Shrink the wizard to **one screen: company name** (your name optional). Currency/tax/terms come from the locale (NL → EUR, 21%, 14 days); address and email are asked later ("Add your address so clients can pay you", after the first share). Use a non-swipeable container.
3. [ ] **I22 + N13** Await `verifyBusinessProfile()` on every login path; reset `hasBusinessProfile` on logout; the wizard never overwrites a named profile.
4. [ ] **I11 + N16** One shared locale-aware `parseAmount()` used by every amount, tax and discount field, with a short inline message.
5. [ ] **I14 + I34** Keyboard Done key and scrolling above the keyboard (Add Item, Create Account, ClientPicker inline form).
6. [ ] ⭐ **N9** Tell the user what's missing on "Preview & Save" ("Add a client", "Add an item"); confirm before discarding a filled form.
7. [ ] ⭐ **N4** Remove the CreateInvoice profile gate, or make it ask for the company name inline.
8. [ ] ⭐ **N6** Give the share popover an anchor (iPad crash).
9. [ ] **I28 + N8** Refresh after the first invoice; add a "Create your first invoice" button on Home and in the list empty state; default the Home range to **Month**; show loading and error states instead of zeros.
10. [ ] **I23** `seen_trial_offer` set on first appear, synced per user.
11. [ ] **I29** "Already have an account? Log in" opens Login (it opens Register today). Small fix, so it moves up from P2.
12. [ ] ⭐ **N3** Align the copy: if the paywall stays in onboarding, drop "No card needed"; better, show the trial offer **after the first share** ("Nice! Your first invoice is out. Try Pro free for 7 days").

### Priority 2 — Measurement you can trust (same release, 1.6.7)
13. [ ] **I26 a–d** OnboardingSession fixes plus a step-viewed event per screen (`welcome`/`value`, `start_free`, `register`, `wizard_name`, `paywall`).
14. [ ] **I25** Paywall events (onboarding paywall + `DirectPaywallView` + quiz).
15. [ ] **I30 + N10** `invoice_started` once, on the first real interaction in create mode only; Meta `CompleteRegistration` after registration; ⭐ send Meta a **custom `first_invoice_shared`** event, so ads optimise for activation instead of registration.
16. [ ] Missing AppEvents: `business_wizard_started`, `business_wizard_completed`, `invoice_sent`; ⭐ plus `limit_paywall_shown` (**N11**).
17. [ ] **I20 + 4.7** Debug builds use a staging URL or `X-Invoicor-Test: 1` and test keys. Today Debug points at production (`AppConfig.swift:15`).
18. [ ] Remove Mixpanel (and with it the dead `identify`/`reset`).
19. [ ] ⭐ **N12** Make the data claim accurate. Your data (account, invoices, clients) is stored in the EU; app usage analytics (PostHog, Meta, RevenueCat) is processed in the US.
    - Onboarding trust row (`OnboardingFlow.swift`): "GDPR compliant. Your invoices are stored in the EU. No ads."
    - Privacy policy line: "Your account, invoices and client details are stored on servers in the EU. To improve the app we use analytics services (PostHog, Meta, RevenueCat) that may process anonymous usage data in the US."
    - Optional, to make "Data in Europe" fully true: move PostHog to a new EU project (`eu.i.posthog.com`). History doesn't migrate.

### Priority 3 — Server-driven onboarding (1.7.0)
20. [ ] Everything in the **1.7.0** section above. ⭐ Ship the 1.6.7 wizard shrink first, so config v1 is measured against a flow that already works.

### Priority 4 — Dutch market fit and monetisation (1.7.x)
21. [ ] ⭐ **N7** Add a String Catalog and change the shared components (`ButtonPrimary`, `FormSection`, `StyledFormField`, `EmptyState`, …) to take `LocalizedStringKey` / `LocalizedStringResource`. Translate to **Dutch** first. The 1.7.0 "Stap x van y" chrome needs this anyway.
22. [ ] **I33 / I18** Region defaults and money format (one `MoneyFormatter`, replaces N25 money code).
23. [ ] ⭐ **N5** Check the free limit before starting ("1 of 3 free invoices left"); on `LIMIT_REACHED` open `PaywallScreen(tier: "starter")` and **keep the filled form**, so it saves after purchase.
24. [ ] ⭐ Referral: replace the fixed `VIPGIFT` with a per-user code (needs the API), so referrals can be measured.
25. [ ] **I31** Notification permission after the first successful share. Today it's 3 s after the first save, on top of the preview.

### Priority 5 — Correctness and store risk (1.7.x)
26. [ ] **N21** Make the review gate compliant: always offer the App Store, keep feedback as an extra option; use `@Environment(\.requestReview)`.
27. [ ] **N14 / N15** Multi-profile editing and keeping the sender on edit/duplicate (affects paying users).
28. [ ] **N17 / I32** Multi-page PDF, no fixed delay, resume on failure; then raise or remove the 7-item cap.
29. [ ] **N18 / N19** Auto-mark Sent only for real sends; separate error states; real delete error handling; invoice delete.
30. [ ] **N20** Pagination.

### Priority 6 — Code health and performance (as time allows, alongside the above)
31. [ ] **N23** Small shared store/cache for profiles, clients and invoices; Home loads with `.task` + refresh instead of every `onAppear`; parallel requests.
32. [ ] **N24** Cache formatters, compute chart data once, reuse one WebView for template previews.
33. [ ] **N25 / N26 / N27** Remove duplicated and dead code; modern replacements (`@Environment(\.horizontalSizeClass)` or `containerRelativeFrame` instead of `UIScreen.main`, `Task.sleep` instead of `asyncAfter`).
34. [ ] **N28** Accessibility labels and Dynamic Type on badges (also needed for the 1.7.0 step views).
35. [ ] **N29** Add a Swift Testing target: amount parser, money formatter, onboarding config decoding and step filtering.
36. [ ] **I21c, I35** from P2.

## Recommended order
1. **1.6.7a (this week):** items 1–12. A pure flow fix, mostly small changes.
2. **1.6.7b (same release if possible):** items 13–19, so the 1.6.7 numbers can be compared with October's 44%.
3. **Measure 1–2 weeks**: registered → first invoice shared, per step.
4. **1.7.0:** server-driven onboarding (item 20), together with the String Catalog (item 21), since the new step views need localized chrome anyway.
5. **1.7.x:** monetisation (22–25), then correctness (26–30), with code-health work done alongside in the files being touched anyway.
