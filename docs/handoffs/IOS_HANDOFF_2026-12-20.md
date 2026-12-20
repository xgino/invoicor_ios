# iOS handoff: activation leak + dynamic onboarding (2026-12-20)

For: iOS agent (repo `invoicor_ios`). Add these items to your roadmap / `IOS_HANDOFF.md`.
Counterpart: `API_HANDOFF_2026-12-20.md` (API agent). Section 4 ("Shared contract") is identical in both files. **Agree on it with the API agent before writing code.**

Sources:
- Journey audit 2026-12-20: `~/GitHub/Gin/invoicor_audit/2026-12-20/` (journey.md, report.md, screenshots, items I22–I36)
- Read-only analytics check on 2026-12-20: PostHog, Django admin (AppEvents, OnboardingSessions, Funnel Periods), RevenueCat, Mixpanel, Meta Ads

---

## 1. Why this matters

Last 4 weeks (Nov 23 – Dec 20):

| Step | Number | Source |
|---|---|---|
| Installs | 91 | PostHog |
| Onboarding completed | 53 (58%) | Django AppEvent |
| Registered | 49 (54%) | Django AppEvent |
| First invoice created | ~4 (~4%) | Django AppEvent per user |
| New paying users | 0 | RevenueCat |

- Activation (registered → first invoice) was **44% in October** and is **~8% now**. The drop lines up with 1.6.6 (7a4712e), which put the paywall between the wizard and the first invoice. That isn't proven, but the timing fits.
- Meta ads now cost ~€2.35 per install. The ads are no longer the problem; the app is. To break even we need roughly 1 payer per 13 installs.
- **We can't see where onboarding loses people.** Since Nov 22 every OnboardingSession shows only "Registered" (I26), the onboarding paywall logs nothing (I25), and Mixpanel gets no events.

Goals:
1. **Release 1.6.7:** a new user reaches a sent first invoice without a dead end, and every step is measured.
2. **Release 1.7.0:** onboarding becomes **server-driven**. Screens and questions come from the API as JSON, so Gin can add, remove, reorder or reword questions in Django admin without an App Store release. Every screen view and every answer is stored per user.

---

## 2. Release 1.6.7: fix the leak and the measurement

### P0: today, before anything else
- [ ] **I36: a private key is committed** (`invoicor/SubscriptionKey_22F4BA53.h8`, since 488e972). Remove it from the repo **and git history**, add `*.h8` and `*.p8` to `.gitignore`. Gin revokes the key and creates a new one in App Store Connect / RevenueCat himself. Don't do that part.

### P1: the user flow
- [ ] **I24: the first invoice comes first.** "Send my first invoice" / "Let's create your first invoice" opens `CreateInvoiceScreen` directly. The empty dashboard gets a clear "Create your first invoice" button. Put the onboarding paywall behind a flag `paywall_position = before_first_invoice | after_first_invoice` (default: whatever Gin decides; read it from the onboarding config in 1.7.0, a local constant in 1.6.7).
- [ ] **I11: accept a comma in amounts.** "12,50" must work. Parse with the user's locale (accept both `,` and `.`), and show a short message instead of silently disabling Add Item.
- [ ] **I14 + I34: keyboard.** Done key on the decimal pad; Add Item and Create Account scroll above the keyboard.
- [ ] **I23: the onboarding paywall must not come back on every launch.** Set `seen_trial_offer` when the paywall first appears (or on X), not on the last CTA. Also write it to the API per user (contract 4.6), and read it on login.
- [ ] **I22: returning users who log in skip the wizard.** In email, Apple and Google login, `await verifyBusinessProfile()` before `state = .authenticated`. Use `has_business_profile` from `POST /accounts/onboarding/link/`. The wizard must never overwrite an existing named profile.
- [ ] **I28: refresh the dashboard after the first invoice** (`fullScreenCover(onDismiss:)` → refresh Home + `auth.refreshMe()`), so "0/3 free invoices" doesn't stay visible.

### P1: measurement (same release)
- [ ] **I25: the onboarding paywall sends events.** On appear `paywall_viewed`; also `paywall_closed`, `trial_started`, `purchase_failed`, `restore_tapped`. Use the event contract in 4.4 (`step_type = paywall`), plus PostHog `paywall_shown`.
- [ ] **I26: fix the current OnboardingSession tracking** so 1.6.7 already measures something, even before 1.7.0:
  - (a) Don't send `registered` on the "Create my first invoice" tap. `linkToUser()` already sends `registered` after a real account exists.
  - (b) Send a step-viewed event for every current onboarding screen with `step_id`, `step_index`, `step_count` (contract 4.4). Use step ids `welcome`, `icp`, `pain`, `solution`, `templates`, `plan`, or whatever the screens are now; list them in the PR.
  - (c) Don't call `markCompleted()` from the app anymore. The API sets `completed_at` when the first invoice is sent (contract 4.5).
  - (d) Stop sending an empty `icp`.
- [ ] **AppEvents that are defined but never sent:** send `business_wizard_started`, `business_wizard_completed`, `invoice_sent` (when an invoice is shared or marked Sent). The API agent removes the other dead types.
- [ ] **I30: fix event meanings.** `invoice_started` and Meta `CompleteRegistration` fire once: CompleteRegistration after registration, not on every form load. `app_opened` comes from `scenePhase == .active`, not every Home `onAppear`.
- [ ] **Mixpanel:** it gets no events and has only 5 event types. **Remove the Mixpanel SDK and calls** (PostHog + our API are the analytics), unless Gin says otherwise. Don't fix I27.
- [ ] **I20: Debug builds must not send to production** analytics (PostHog, Meta, RevenueCat) or the production API. Add a Debug config with a staging API URL and test keys. Until staging exists, use the test-user header from contract 4.7.

### Acceptance for 1.6.7
- Fresh install on a Dutch simulator: onboarding → register → first invoice → share, with no paywall or empty screen in between (when `paywall_position = after_first_invoice`).
- "12,50" can be entered and is saved as 12.50.
- In Django admin, one test run shows a step event per screen, the paywall view, registration, and `completed_at` after sharing the invoice.

---

## 3. Release 1.7.0: server-driven onboarding

### 3.1 What the user sees
- A paged onboarding (swipe or Continue button) with a progress bar: "Stap 2 van 5".
- **The number of pages = the number of steps in the config.** 2 questions means 2 pages; Gin adds a third question in Django admin, and the next app launch shows 3 pages. No release needed.
- Step types (contract 4.2):
  - `info`: title, text, optional image, Continue button
  - `single_choice`: one answer from a list (tap selects and moves on, or Continue, per `auto_advance`)
  - `multi_choice`: several answers, with `min_selections` / `max_selections`
  - `text`: free text with placeholder and max length
  - `paywall`: shows the RevenueCat paywall for `offering_id` (optional step)
- After the last step comes the **native registration screen** (not part of the config), then the business wizard, then the first invoice (I24).
- Back button on every step except the first. Answers stay filled in when going back.
- Optional steps (`required: false`) show "Overslaan".

### 3.2 Loading the config
- On first launch (before onboarding), call `GET /accounts/onboarding/config/` with `locale` (device language, e.g. `nl`), `app_version`, `install_id` (contract 4.3).
- **Timeout 2.5 s.** On timeout or error, use the **last cached config**; if there is none, use a **bundled fallback** `onboarding_fallback.json` in the app (a copy of config v1). Onboarding must never block on the network.
- Cache the config with its `config_version`. Show one config version for the whole onboarding, even if a new one is published halfway.
- **Unknown step types are skipped** (and reported with `step_skipped_unsupported`), so old app versions don't break when a new type is added. Steps with `min_app_version` above the current version are skipped the same way.
- Validate on load: no steps → use the fallback; a step without options for a choice type → skip it.

### 3.3 Architecture (suggested)
```
Onboarding/
  OnboardingConfig.swift        Codable models (contract 4.2)
  OnboardingConfigLoader.swift  fetch + cache + bundled fallback
  OnboardingFlowView.swift      paging container, progress bar, back/continue
  Steps/
    InfoStepView.swift
    SingleChoiceStepView.swift
    MultiChoiceStepView.swift
    TextStepView.swift
    PaywallStepView.swift       wraps RevenueCatUI PaywallView(offering:)
  OnboardingState.swift         current index, answers [step_id: Answer]
  OnboardingTracker.swift       event queue + send (contract 4.4)
Resources/
  onboarding_fallback.json
```
- One generic `StepView` switch on `step.type`; all styling (colors, fonts, spacing) stays in the app, the config only sends content. Gin wants it to look good regardless of how many questions there are, so design the 4 step views once, nicely, with Dynamic Type and VoiceOver support.
- Option icons: `icon` is an SF Symbol name; if it doesn't exist, show no icon.

### 3.4 Tracking (the part Gin cares most about)
Every event carries `session_id`, `config_id`, `config_version`, `variant`, `step_id`, `step_type`, `step_index` (0-based), `step_count`, `client_ts` (contract 4.4). With that, the API can show "of the people who saw step 3 of 5, 40% left there", per config version and per variant.

Send:
- `onboarding_started`: when the first step is shown
- `step_viewed`: every time a step appears (also after Back)
- `answer_submitted`: when a choice/text step is confirmed, with the answer
- `step_skipped`: when "Overslaan" is tapped
- `step_back`: when Back is tapped
- `onboarding_finished`: after the last step, before registration
- Paywall step: `paywall_viewed`, `paywall_closed`, `trial_started`, `purchase_failed`, `restore_tapped`
- `step_skipped_unsupported`: unknown type or too-old app

**Don't send an "abandoned" event.** The API works out where someone stopped from their last `step_viewed`.

Delivery:
- Queue events locally (persisted, e.g. a small JSON file), send in batches to `POST /accounts/onboarding/events/` right away and on `scenePhase == .background`. Retry with backoff; the API ignores duplicate `event_id`s.
- After registration, `POST /accounts/onboarding/link/` with `session_id` (exists already) links the session, its events and answers to the user.
- Also send `step_viewed` and `answer_submitted` to PostHog with the same properties, for quick charts. The API is the source of truth.

### 3.5 Using the answers in the app (optional, after the basics work)
- The config response includes `answers_to_profile` hints (contract 4.2), e.g. a business-type answer that preselects a template or the tax rate. Only use hints the app understands; ignore the rest.

### 3.6 Migration from the current onboarding
- Gin (with the API agent) creates **config v1** in Django that copies the current screens as closely as possible, so the first data is a fair baseline.
- Remove the old hard-coded onboarding screens and the old `trackStep` calls once 1.7.0 ships. The API keeps the old endpoints working for users on older versions.
- `seen_trial_offer`, `paywall_position` and the I22/I23/I24 fixes from 1.6.7 stay.

### 3.7 Acceptance for 1.7.0
- Config with 2 questions → 2 pages; Gin adds a question in Django admin → after relaunch (new install or cache refresh), 3 pages, without a new build.
- Flight mode on first launch → bundled fallback onboarding works.
- One test run shows in Django: every `step_viewed` with the right `step_index`/`step_count`, every answer, the session linked to the test user after registration.
- Unknown step type in the config → skipped, onboarding still finishes.
- Dutch and English texts come from the config; the UI chrome (buttons, "Stap x van y") is localized in the app.

---

## 4. Shared contract (identical in both handoffs; agree before coding)

### 4.1 Endpoints
| Method | Path | Purpose |
|---|---|---|
| GET | `/accounts/onboarding/config/` | The onboarding config for this install |
| POST | `/accounts/onboarding/events/` | Batch of onboarding events (no auth needed; tied to `session_id`) |
| POST | `/accounts/onboarding/link/` | Exists: link session to user after registration; returns `has_business_profile`, `seen_trial_offer` |
| PATCH | `/accounts/me/` (or existing profile endpoint) | Set `seen_trial_offer: true` |

Paths can follow the existing URL style in `invoicor_api`; agree on them.

### 4.2 Config response
```json
{
  "config_id": "default",
  "config_version": 3,
  "variant": "A",
  "locale": "nl",
  "session_id": "7e452255-8a97-45f9-9f84-40129e1eb50f",
  "paywall_position": "after_first_invoice",
  "steps": [
    {
      "id": "welcome",
      "type": "info",
      "required": true,
      "title": "Facturen maken in 30 seconden",
      "body": "Met je eigen logo, direct als PDF.",
      "image_url": "https://invoicor.com/static/onboarding/welcome.png",
      "cta": "Verder"
    },
    {
      "id": "business_type",
      "type": "single_choice",
      "required": true,
      "auto_advance": true,
      "title": "Wat voor werk doe je?",
      "options": [
        { "id": "trades", "label": "Klussen & installatie", "icon": "hammer" },
        { "id": "creative", "label": "Creatief & design", "icon": "paintpalette" },
        { "id": "consulting", "label": "Advies & coaching", "icon": "person.2" },
        { "id": "other", "label": "Iets anders", "icon": "ellipsis" }
      ]
    },
    {
      "id": "pain",
      "type": "multi_choice",
      "required": false,
      "min_selections": 1,
      "max_selections": 3,
      "title": "Wat kost je nu de meeste tijd?",
      "options": [
        { "id": "formatting", "label": "Facturen opmaken" },
        { "id": "chasing", "label": "Achter betalingen aan" },
        { "id": "overview", "label": "Overzicht houden" }
      ]
    },
    {
      "id": "heard_about",
      "type": "single_choice",
      "required": false,
      "shuffle_options": true,
      "title": "Hoe heb je ons gevonden?",
      "options": [
        { "id": "instagram", "label": "Instagram / Facebook" },
        { "id": "tiktok", "label": "TikTok" },
        { "id": "google", "label": "Google" },
        { "id": "app_store", "label": "App Store" },
        { "id": "friend", "label": "Via iemand anders" }
      ]
    },
    {
      "id": "business_name",
      "type": "text",
      "required": false,
      "title": "Hoe heet je bedrijf?",
      "placeholder": "Bijv. Bakker Klus & Renovatie",
      "max_length": 60,
      "keyboard": "default"
    },
    {
      "id": "plan",
      "type": "paywall",
      "required": false,
      "offering_id": "onboarding_trail",
      "min_app_version": "1.7.0"
    }
  ],
  "answers_to_profile": [
    { "step_id": "business_name", "field": "business_name" }
  ]
}
```
Rules:
- `steps` is ordered; the app shows them in this order. `step_count` = number of steps the app actually shows (after skipping unsupported ones).
- Step `id` and option `id` are stable slugs. Changing a label keeps the id; a new meaning gets a new id. This keeps the data comparable.
- Allowed `type` values: `info`, `single_choice`, `multi_choice`, `text`, `paywall`. Anything else is skipped by the app.
- All texts are already in the requested `locale` (fallback `en`).
- `session_id` is created by the API on the config request (or by the app as a UUID if offline; the API accepts it on the first event).

### 4.3 Config request
`GET /accounts/onboarding/config/?locale=nl&app_version=1.7.0&install_id=<uuid>&platform=ios`
- `install_id`: a UUID the app creates on first launch and keeps in the Keychain (so the same device gets the same variant).
- The API picks the active config + variant (deterministic per `install_id`).

### 4.4 Events request
`POST /accounts/onboarding/events/`
```json
{
  "session_id": "7e452255-8a97-45f9-9f84-40129e1eb50f",
  "install_id": "3b2f0c9e-...",
  "config_id": "default",
  "config_version": 3,
  "variant": "A",
  "app_version": "1.7.0",
  "locale": "nl",
  "events": [
    {
      "event_id": "c1f7…(uuid)",
      "type": "step_viewed",
      "step_id": "business_type",
      "step_type": "single_choice",
      "step_index": 1,
      "step_count": 6,
      "client_ts": "2026-12-28T10:15:03.120Z"
    },
    {
      "event_id": "a93e…(uuid)",
      "type": "answer_submitted",
      "step_id": "business_type",
      "step_type": "single_choice",
      "step_index": 1,
      "step_count": 6,
      "client_ts": "2026-12-28T10:15:06.480Z",
      "answer": { "option_ids": ["trades"], "text": null }
    }
  ]
}
```
- Event `type` values: `onboarding_started`, `step_viewed`, `answer_submitted`, `step_skipped`, `step_back`, `onboarding_finished`, `paywall_viewed`, `paywall_closed`, `trial_started`, `purchase_failed`, `restore_tapped`, `step_skipped_unsupported`.
- `answer` for `single_choice` / `multi_choice`: `option_ids`; for `text`: `text`.
- The API returns `200 {"accepted": n}`; duplicates (same `event_id`) are ignored.

### 4.5 Meaning of the milestones
- `registered`: set by the API in `/accounts/onboarding/link/`, only after a real account exists.
- `completed_at` (= **activated**): set by the API when the user's **first invoice is marked Sent or shared**. The app does not call `markCompleted()`.
- Where someone stopped = their last `step_viewed` in a session without `onboarding_finished`; computed by the API.

### 4.6 seen_trial_offer
- Stored per user in the API, returned by `/accounts/onboarding/link/` and `/accounts/me/`.
- The app sets it (PATCH) the first time the onboarding paywall appears or is closed. Before login it is kept locally and sent after `link`.

### 4.7 Test traffic
- Debug builds send the header `X-Invoicor-Test: 1` on every request. The API marks those sessions/users as test and leaves them out of all funnel numbers. Test emails (`test+sim*@invoicor.com`) are also in Excluded Emails.

---

## 5. Notes from the RevenueCat check (why we build our own onboarding)
Checked 2026-12-20 in the RevenueCat docs and the dashboard editor:
- The in-app Paywall Editor has no input components (no single choice, multiple choice or text). Questions with stored answers exist only in RevenueCat **Funnels**, which are web pages.
- In-app multi-step paywalls exist (up to 10 steps) and need a minimum SDK version; older SDKs show only the last step.
- RevenueCat counts impressions only on steps that show packages, so intro screens give no drop-off data.
- Conclusion: questions and onboarding screens come from our API (this document); RevenueCat stays for the paywall step only. Check the installed RevenueCat SDK version anyway, in case Gin wants a 2-screen paywall later.

## 6. Later (P2, after 1.7.0)
- **I33:** defaults from the region: NL → 21% tax, Dutch invoice language, local phone placeholder; shorter wizard headline; step-3 buttons pinned.
- **I18:** money format: no "$0"/USD before the first invoice; "€14,52", not "EUR 14.52" or "€15".
- **I31:** ask for notification permission after the first successful share.
- **I32:** build the PDF in the background after the preview; rename "Copy" to "Duplicate".
- **I29:** "Already have an account? Log in" opens Login; "Sign In" on Register switches to Login.
- **I21c:** blank preview for 2–3 s.
- **I35:** StoreKit config with the 7-day / 3-day intro offers + shared Debug scheme.

## 7. Open decisions for Gin (don't block on them; use the default)
| Decision | Default until Gin decides |
|---|---|
| Paywall before or after the first invoice | `after_first_invoice` |
| Keep the ICP/business-type question | yes, as `business_type` in config v1 |
| Remove Mixpanel | yes |
| Paywall as a step in the dynamic onboarding | no in config v1 (paywall stays where `paywall_position` says) |
