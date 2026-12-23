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

## [Unreleased]
- Nothing yet.

---

## [1.7.0] — 2026-12-21 (build 18, git tag `v1.7.0`)
Includes the unreleased 1.6.7 work (I24).

### What's New (App Store text)
**EN**
> Invoicing just got smoother.
> • New start: tell us what work you do and go straight to your first invoice.
> • A fresh, calmer design.
> • Amounts look the way you write them, and you can type prices with a comma.
> • New businesses start with invoices in their own language.
> • Go Pro and finish the invoice you're working on right away.
> • See when your monthly invoices reset, and manage your plan in Settings.
> Thanks for your feedback. Keep it coming!

**NL**
> Factureren gaat nu nog soepeler.
> • Nieuwe start: vertel wat voor werk je doet en ga direct naar je eerste factuur.
> • Een fris, rustiger ontwerp.
> • Bedragen zien eruit zoals jij ze schrijft, en je kunt prijzen met een komma invoeren.
> • Nieuwe bedrijven beginnen met facturen in hun eigen taal.
> • Stap over op Pro en maak de factuur waar je mee bezig bent meteen af.
> • Zie wanneer je maandelijkse facturen weer op nul gaan, en beheer je abonnement in Instellingen.
> Bedankt voor je feedback. Blijf het sturen!

**DA**
> Fakturering er blevet nemmere.
> • Ny start: fortæl os, hvilket arbejde du laver, og gå direkte til din første faktura.
> • Et friskt og roligere design.
> • Beløb vises, som du skriver dem, og du kan skrive priser med komma.
> • Nye virksomheder starter med fakturaer på deres eget sprog.
> • Opgrader til Pro, og gør den faktura, du arbejder på, færdig med det samme.
> • Se, hvornår dine månedlige fakturaer nulstilles, og administrer dit abonnement under Indstillinger.
> Tak for din feedback. Bliv endelig ved med at sende den!

**DE**
> Rechnungen schreiben ist jetzt noch einfacher.
> • Neuer Start: Sag uns, welche Arbeit du machst, und leg direkt mit deiner ersten Rechnung los.
> • Ein frisches, ruhigeres Design.
> • Beträge sehen so aus, wie du sie schreibst, und du kannst Preise mit Komma eingeben.
> • Neue Unternehmen starten mit Rechnungen in ihrer eigenen Sprache.
> • Wechsle zu Pro und schließ die Rechnung, an der du gerade arbeitest, sofort ab.
> • Sieh, wann deine monatlichen Rechnungen zurückgesetzt werden, und verwalte dein Abo in den Einstellungen.
> Danke für dein Feedback. Schreib uns gern weiter!

**NB**
> Fakturering har blitt enklere.
> • Ny start: fortell oss hva slags arbeid du gjør, og gå rett til din første faktura.
> • Et friskt og roligere design.
> • Beløp vises slik du skriver dem, og du kan skrive priser med komma.
> • Nye bedrifter starter med fakturaer på sitt eget språk.
> • Oppgrader til Pro og fullfør straks fakturaen du jobber med.
> • Se når de månedlige fakturaene dine nullstilles, og administrer abonnementet ditt i Innstillinger.
> Takk for tilbakemeldingen. Fortsett å sende den!

**SV**
> Fakturering har blivit smidigare.
> • Ny start: berätta vilket arbete du gör och gå direkt till din första faktura.
> • En fräsch, lugnare design.
> • Belopp visas som du skriver dem, och du kan skriva priser med komma.
> • Nya företag börjar med fakturor på sitt eget språk.
> • Uppgradera till Pro och gör klart fakturan du arbetar med direkt.
> • Se när dina månatliga fakturor nollställs och hantera ditt abonnemang i Inställningar.
> Tack för din feedback. Fortsätt gärna att skicka den!

### Changes (internal)
- **Release check fixes (2026-12-23):**
  - **Login no longer opens the setup wizard for existing customers.** `login()`, `loginWithApple()` and `loginWithGoogle()` now await `verifyBusinessProfile()` before `.authenticated` (shared `finishSignIn`). If that request fails, there or in `checkSession()`, the app shows "Connection Issue" instead of the wizard (`verifyBusinessProfile` now throws). `hasBusinessProfile` is reset on logout. The wizard never saves over a profile that already has a company name. Before, an existing customer who logged in again had name, currency, language, tax rate, terms and template overwritten (also in 1.6.6).
  - **"Activating your plan…" really shows.** `DirectPaywallView` sets `.onRequestedDismissal` and only closes when nothing is activating (RevenueCat 5.90.2 closed the paywall itself after a purchase). A purchase waits for the plan bought (`tierId`), a restore for the highest active plan. Hard stop after 15 s, also when a request hangs → "Your purchase went through".
  - **iPad share sheet:** `presentShareSheet()` gives the `UIActivityViewController` a popover anchor (crashed on iPad, N6, also in 1.6.6).
  - **Trial offer after the first invoice** closes itself when the offering can't load (was a spinner with no way out).
- **Invoice limit case (2026-12-22), I37–I40** (API handoff `invoicor_api/docs/IOS_HANDOFF.md`):
  - `APIError.limitReached(message, usage:)`: only a refusal with `usage` is the invoice limit; item/template refusals stay a plain message.
  - `UsageInfo` limit logic in `Models.swift` (`isAtLimit`, `isOverLimit`, `statusLine`, `limitTitle`, `limitMessage`, reset on the 1st in Europe/Amsterdam; Free never resets). Numbers only from `usage`.
  - New `Screens/Paywall/InvoiceLimitSheet.swift` replaces the paywall in `CreateInvoiceScreen` (on Preview & Save and Save Draft, plus a banner at the top of the form); the form keeps its input.
  - `PaywallScreen` decides its screen once: Free → plan choice ("outgrown Free" only at the limit), Starter → Pro, Pro → "You're on Pro". `onPurchased` callback.
  - I38: `AuthManager.activatePurchase` (sync + `/me` until it shows the plan, max 15 s); `DirectPaywallView` shows "Activating your plan…", GoMarketMe sync runs after. Onboarding paywall uses it in the background.
  - I39: `syncSubscriptionFromRevenueCat` sends the highest active plan (`AuthManager.highestPlan`).
  - I40: Home and Settings use `statusLine()`. Settings: Free → plans, Starter → Pro, Pro → nothing; "Manage subscription" (`manageSubscriptionsSheet`, then sync + `/me`); paywall full screen.
  - I37: `Products.storekit` plan levels 1 pro_yearly, 2 pro_monthly, 3 starter_yearly, 4 starter_monthly.
- **I24:** after the business wizard, the user goes straight to the invoice form.
  - The trial paywall appears once, after the first saved invoice, and never for paying users. It's controlled by `AppConfig.onboardingPaywallPosition`.
  - The empty dashboard gets a "Create your first invoice" card.

- The onboarding is now drawn from the API (`GET /accounts/onboarding/flow/`). Steps, texts and order are edited in Django admin; the app shows one page per step. The old static 2-page onboarding is removed.
- Built-in copy of config v1 is used when the API has no usable onboarding (offline, 404, timeout). Debug builds always use it unless `AppConfig.useLocalAPI` is on, so test runs don't count in the funnel.
- Layout adapts to the content (big cards / list / 2-column grid). Single choice moves on by itself; segmented progress with "Step x of y"; swipe back and forward.
- Category → trade sub-page, `{sub:…}` tokens with fallback text, shuffled options with "Something else" last.
- The chosen template and sample items are saved for the first invoice (used in build step 4).
- Onboarding events are recorded in the app: every page view, answer, skip, back, start/finish and the onboarding paywall (viewed, closed, trial started, purchase failed, restore). They're queued and sent to `POST /accounts/onboarding/events/` (contract §8); while the API returns 404 the batches are dropped.
- QA fix list tier 1 (`docs/qa/FIX_LIST_2026-12-21.md`):
  - #1 a swipe no longer selects an option
  - #2 the dashboard reloads after the first invoice, and the "Create your first invoice" card only shows with 0 invoices
  - #3 wizard defaults from the region (NL: 21% VAT, 14 days; new 14-day option)
  - #4 "Other" is always offered last on the trade page
- QA fix list tier 2 (#5–#17):
  - no time promises in app texts
  - close button on Login
  - "Passwords don't match" only once the confirm field is complete
  - progress counts questions only, hidden on the welcome/result pages, no jumping total
  - Continue bar no longer moves the content; soft fade instead of a grey band (also on "Preview & Save")
  - dark-mode contrast
  - logo on the launch screen
  - wizard headline wraps
  - payment terms field allows 2 lines
  - notification prompt after the first share
  - client picker: no "No clients found" under the new-client form, NL phone placeholder
  - no stat cards (red 0%) before anything is sent
- **Design system** (`Components/Theme.swift`): one place for brand colors (light/dark), the blue CTA gradient, text styles, spacing, radius, shadows and the `.primary` / `.secondary` / `.pressable` button styles. Applied to onboarding, the wizard, the paywall wrapper, the Home first-invoice card and the shared buttons; app tint is brand blue. Orange/red CTA gradients and the shimmer are gone.
- **Design system rolled out to all screens:** Home, invoices, library, settings, auth, paywall quiz, sheets and shared components now use the Theme text styles, colors, cards and buttons. The settings icons are brand blue, destructive actions use `danger`, and the paywall quiz follows light/dark instead of navy.
- **Splash:** new animated splash with the app logo. It continues seamlessly from the launch screen: a soft glow, the logo settles with a light shine, and the name fades in. Reduce Motion gets a fade only.
- **Keyboard:** the wizard no longer opens the keyboard by itself; dragging any form (invoice, item, client, product, business profile, wizard, client picker) closes it.
- **Re-test fixes** (`docs/qa/RETEST_REPORT_2026-12-21.md`):
  - **Launch screen (#12, F-01):** `Info.plist` now sets `UILaunchStoryboardName = LaunchScreen`. The nested `UILaunchScreen` dict is removed, so the logo shows at launch. The splash is centered on the full screen so the logo doesn't shift.
  - **Keyboard (F-04 to F-10):**
    - New `formKeyboard()` in Theme: any scroll closes the keyboard, and a Done key sits above number and phone pads.
    - Applied to all forms, including `SubPageLayout` (Business Profile and client edit, which had no keyboard handling) and Register (now scrollable on the SE).
    - The client picker scrolls as one page.
    - The Product, Client and picker New Client sheets can't be swiped away while they have input.
    - The invoice "Preview & Save" bar no longer covers the field you're typing in.
  - **Wizard (F-06, F-09, F-11, F-12, F-19, F-21):**
    - All brand blue, with one selected style for the currency and tax chips and the payment terms.
    - Readable unselected payment terms, including in dark mode.
    - A brand border on the focused field.
    - Step 1 scrolls, and Return moves to the next field.
    - The custom tax rate opens with one tap.
    - The header no longer overlaps scrolled content.
  - **Tap outside to close the keyboard, app-wide:** `KeyboardDismissOnTap` in Theme, installed once in `InvoicorApp`. It's a window-level tap recognizer that never blocks other touches, so buttons and the next field still work on the first tap. Checked in the simulator: tap on empty space, field to field, Cancel with the keyboard up, and the Done key all pass.
  - **New Invoice:** the Tax Rate and Discount fields scroll to the middle of the screen when focused, instead of hiding behind the keyboard's Done bar.
  - **New Invoice:** Cancel asks "Discard this invoice?" (Discard changes / Keep editing) when the form has unsaved edits. Untouched forms close right away. It's an alert, because on iOS 26 a confirmation dialog from a toolbar button becomes a popover without "Keep editing".
  - **New Invoice:** the Payment Link field uses the URL keyboard, with no auto-capitalisation.
  - **Input style in Theme:** new `Theme.Input` tokens (fill, border, focus border, radius, padding) with `.themeInput(focused:)` and `.themeTextInput()`. Every field, picker, search bar and text editor uses it: a soft fill, no border, and a blue border while typing. `FormSection` no longer puts a grey card behind the fields (the "box in a box" look). Form sheets get a solid background (`.themeSheet()`), because the iOS 26 sheet glass was nearly the same color as the fields. The invoice totals use an outline so they don't look editable.
  - **One money format (#19, I11, I18, F-14):** new `Core/Money.swift` is the single place for showing and reading amounts.
    - **Shown** in the invoice's currency, the way the user's region writes it ("€ 54,45" for NL). Short forms like "€ 1,2k" on Home.
    - **Replaces** the hard-coded "$" on client detail, "EUR 54.45" in lists, and three separate symbol tables.
    - **Typed** amounts accept "45,50" and "45.50". Before, `Double("45,50")` was nil, so the price became 0.
    - **Sent** to the API always as "45.50". Before, a comma tax rate was sent raw.
    - **Dates** in invoice rows on client detail follow the region ("21 dec 2026").
  - **Invoice language from the region (#20, U21/I33):** the wizard now sends `default_language`. It was never sent, so every new profile got "en". NL → nl, DE/AT → de, FR → fr, and so on. BE and CH use the phone language (nl/fr/de/it). Other regions use the phone language if the API supports it, else en.
  - **Final test fixes:**
    - The wizard writes the default payment terms in the invoice language. A Dutch invoice printed "Please remit payment within 14 days". nl, de, fr and es are covered; others use English.
    - The template the onboarding showed is saved as the business's `default_template`.
    - The built-in result page no longer promises example items ("We picked a template for plumbers. Add your client and your items, and send it."). **Gin:** update the same text in Django admin before activating the server onboarding.
  - **Grey bands (#10):** `SubPageLayout` uses a page-colored bottom bar with a fade, and has no empty bar on screens without a button.
  - **Smaller fixes:**
    - #5: no "30 seconds" in notifications.
    - F-13: the Home revenue card uses the profile or region currency instead of "USD".
    - F-16: the Pro icon shows (`bolt.fill`), and the tier texts are aligned.
    - F-17: the feedback chip is blue.
    - F-18: stronger status pills.
- _Status at release: production `/flow/` answers 404 until Gin activates the onboarding in Django admin, so the built-in copy is used. `/onboarding/events/` isn't built yet (phase 3), so event batches are dropped; the same events go to PostHog. Release check 2026-12-23 (simulator, iOS 27.0, local API): update from 1.6.6, log out/in, new customer, limits and upgrade path, iPad share all passed; dark mode on the main screens, iOS 17.6 and a real purchase not re-tested._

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
