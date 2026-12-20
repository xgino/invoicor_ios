# Onboarding v1: content + contract additions (2026-12-20)

For: **iOS agent and API agent**. This adds to `IOS_HANDOFF_2026-12-20.md` / `API_HANDOFF_2026-12-20.md` (section 3, server-driven onboarding, and section 4, shared contract). Where this file and section 4 differ, **this file wins**; update section 4 in both repos accordingly.

> **iOS agent notes** (added 2026-12-20, see the end of this file): field names `vat_number` → the app's existing `tax_id`; answers to the §7 iOS questions.

Decisions from Gin (2026-12-20):
- **English first.** The app is worldwide. `en` is the default locale; other languages come later with the app translation work. Config texts are written in English now.
- **No keyboard in onboarding.** Every onboarding step is tap-only. The `text` step type stays in the contract but isn't used in v1.
- **No time promises** like "in 30 seconds". The first invoice takes longer; later ones are fast.
- **The onboarding paywall is a soft paywall** with an X that appears after a delay (not a hard paywall).
- **Business type is the most important question** for marketing (where do users come from, what to focus on) and for personalizing the first invoice.
- **Invoice volume is asked**, for personalization and segments. No tier recommendation for now (the limit-reached upgrade flow stays).
- **Testimonials on the paywall stay as placeholders for now** (Gin's call; replace with real quotes when available).

---

## 1. The flow (v1)

All steps are tap-only. Progress bar shows "Step x of y" with y = the actual number of pages (sub-steps included).

| # | Step id | Type | Content | Used for |
|---|---|---|---|---|
| 1 | `welcome` | info | Title: "Professional invoices from your iPhone". Body: "Your logo, your style, sent as a PDF your clients take seriously." CTA: "Get started" | First impression, no promise of speed |
| 2 | `business_category` | single_choice with sub-options | "What kind of work do you do?" (10 categories, section 2) → second page with the trades in that category | Template, sample items, marketing segments |
| 3 | `invoice_volume` | single_choice | "How many invoices do you send per month?" Options: "1–5", "6–20", "21–50", "More than 50", "Just starting out" | Segments; later reminders/upsell timing |
| 4 | `main_goal` | multi_choice (max 2, optional) | "What matters most to you?" Options: "Getting paid faster", "Looking professional", "Saving time", "Keeping track of who paid" | Wording of the result screen and paywall headline |
| 5 | `heard_about` | single_choice (shuffled, optional) | "How did you hear about Invoicor?" Options: "Instagram", "Facebook", "TikTok", "YouTube", "Google search", "App Store", "My accountant or bookkeeper", "A friend or colleague", "An article or blog", "Something else" | Attribution; the accountant/article options make the app feel established (they're real possibilities; never claim them anywhere as fact) |
| 6 | `personal_result` | info (templated) | Title: "Your {sub:business_category} invoice is ready". Body: "We set up a template with example items for {sub_plural:business_category}. Make it yours in a minute." + preview image of the matching template. CTA: "Create my account" | Commitment before registration |

Then: native **registration** (Apple first, then Google, then email) → **wizard (1 screen, section 4)** → **first invoice, prefilled** with the sample items for their trade → share → **soft paywall / trial offer** (`paywall_position = after_first_invoice` by default).

Rules:
- Steps 4 and 5 have "Skip". Steps 2 and 3 are required (one tap each).
- Gin can reorder, remove or reword any step in Django admin; the app follows the config.
- Expected size: 7 pages (welcome, category, trade, volume, goal, source, result). All one-tap; this is fine for conversion as long as every page is quick and the result page shows something personal.

---

## 2. Business category: two levels without a huge list

Problem: a detailed list is too long for one screen; a short list is too vague for marketing and personalization. Solution: **10 categories on page 1 (grid with icons), the trades of that category on page 2**. Page 2 is only shown when the chosen category has sub-options. "Something else" ends the question without page 2.

The categories match the industry SEO pages on invoicor.com where possible, so marketing, SEO and onboarding use the same segments. Use the industry page slugs as `option_id` where one exists.

| Category (`option_id`) | Sub-options (`option_id`) |
|---|---|
| Construction & trades (`trades`) | Plumber / HVAC (`plumbers-hvac`), Electrician (`electricians`), Carpenter (`carpenter`), Painter (`painters`), Roofer (`roofers`), Handyman (`handyman`), General contractor (`general-contractors`) |
| Cleaning & home (`home-services`) | Cleaning (`cleaning-services`), Landscaping & gardening (`landscaping-lawn-care`), Window cleaning (`window-cleaning`), Moving (`moving`), Pest control (`pest-control`) |
| Creative & media (`creative`) | Graphic / web designer (`freelance-designers`), Photographer / videographer (`photographers-videographers`), Writer / copywriter (`writers`), Musician / DJ (`musicians`) |
| Tech & marketing (`tech`) | Developer (`web-developers`), IT support (`it-support`), Marketing / social media (`social-media-managers`) |
| Consulting & coaching (`consulting`) | Consultant / coach (`consultants-coaches`), Tutor / teacher (`tutors`), Translator (`translators`) |
| Beauty & wellness (`beauty-wellness`) | Hairdresser / barber (`hairdressers`), Beautician / nails (`beauticians`), Personal trainer (`personal-trainers`), Massage therapist (`massage-therapists`), Tattoo artist (`tattoo-artists`) |
| Food & events (`food-events`) | Catering (`caterers`), Bakery (`bakers`), Event planner (`event-planners`) |
| Auto & transport (`auto-transport`) | Mechanic / auto detailing (`auto-detailing-mechanics`), Courier / delivery (`couriers`), Driver (`drivers`) |
| Shop & products (`retail`) | Shop (`shop`), Webshop (`webshop`), Wholesale (`wholesale`) |
| Something else (`other`) | (no page 2) |

API agent: check the real slugs in `sitemaps/industries.xml` and use those; add missing ones as new slugs. Gin edits this list in admin.

Each sub-option (and each category, as fallback) carries in the API:
- `template_id`: the invoice template to preselect
- `sample_items`: 2–3 example line items (name, quantity, unit price in the user's currency), e.g. Plumber → "Call-out fee", "Labour (per hour)", "Materials"
- `label_singular` / `label_plural` for the result screen ("plumber" / "plumbers")

---

## 3. Contract additions (update section 4 in both handoffs)

### 3.1 Sub-options on choice steps
```json
{
  "id": "business_category",
  "type": "single_choice",
  "required": true,
  "title": "What kind of work do you do?",
  "layout": "grid",
  "sub_title": "Which one fits best?",
  "options": [
    {
      "id": "trades",
      "label": "Construction & trades",
      "icon": "hammer",
      "label_singular": "tradesperson",
      "label_plural": "tradespeople",
      "template_id": "classic",
      "sample_items": [
        { "name": "Labour (per hour)", "quantity": 4, "unit_price": 45 },
        { "name": "Materials", "quantity": 1, "unit_price": 120 }
      ],
      "sub_options": [
        {
          "id": "plumbers-hvac",
          "label": "Plumber / HVAC",
          "label_singular": "plumber",
          "label_plural": "plumbers",
          "template_id": "ocean_blue",
          "sample_items": [
            { "name": "Call-out fee", "quantity": 1, "unit_price": 45 },
            { "name": "Labour (per hour)", "quantity": 2, "unit_price": 55 },
            { "name": "Materials", "quantity": 1, "unit_price": 85 }
          ]
        }
      ]
    },
    { "id": "other", "label": "Something else", "icon": "ellipsis" }
  ]
}
```
- `layout`: `list` (default) or `grid` (2 columns, icon + label).
- If the chosen option has `sub_options`, the app shows them as the next page (title from `sub_title`), counted in "Step x of y" (`step_count` increases by 1 when page 2 appears).
- Events: the sub-page sends `step_viewed` with `step_id = "business_category.sub"`; the answer is one `answer_submitted` for `business_category` with `option_ids: ["trades", "plumbers-hvac"]` (category first, then sub-option).
- `unit_price` is in the user's currency; the app doesn't convert, it only uses the number.

### 3.2 Templated text
- Info steps can use tokens that the app fills from earlier answers:
  - `{answer:<step_id>}`: label of the chosen option
  - `{sub:<step_id>}`: `label_singular` of the chosen sub-option (falls back to the category)
  - `{sub_plural:<step_id>}`: `label_plural`
- If a token can't be filled (skipped step, "other"), the app uses the step's `fallback_title` / `fallback_body`. Example fallback title: "Your invoice template is ready".
- `image_url` on the result step may contain `{template_id}`; the API serves a preview image per template.

### 3.3 Personalization after registration
- The app keeps the chosen `template_id` and `sample_items` and uses them to prefill the **first invoice** (template, line items). The user can change everything.
- `/accounts/onboarding/link/` stores `business_category` and `business_trade` on the business profile (new fields, API).

### 3.4 Required invoice fields per country (for section 4 below)
`GET /accounts/invoice-requirements/?country=NL` (or included in `/me/`):
```json
{
  "country": "NL",
  "fields": [
    { "field": "vat_number", "label": "VAT number (btw-id)", "required": true },
    { "field": "registration_number", "label": "Chamber of Commerce number (KvK)", "required": true }
  ],
  "note": "Required on invoices in the Netherlands."
}
```
- The API keeps this table per country (admin-editable). Start with NL and BE; other countries return `fields: []` until checked. Gin verifies the legal requirements per country before turning a field to `required`.

---

## 4. Business wizard: one screen, no friction, still complete invoices

Goal (Gin): people see their first invoice fast, but they're aware of what's set and complete the legally required fields before an invoice goes out.

- **Wizard = 1 screen:** business name (required), logo (optional, "Add later" is fine). Below it, a read-only summary of the defaults: "We set: EUR · 21% VAT · payment within 14 days. You can change this anytime." with a small "Change" link. No other inputs.
- Defaults from region: currency, tax rate, payment terms (NL → EUR, 21%, 14 days). Never 0% tax for NL.
- **No VAT/KvK number in the wizard.** Instead, a **"Complete your invoice" check before the first send/share**:
  - If the country has required fields (3.4) and they're empty, show a sheet before the share sheet: "Your invoice is missing your VAT number and KvK number. These are required on invoices in the Netherlands." with the two fields inline (keyboard is fine here; the user is already committed) and buttons "Add and send" / "Send without".
  - "Send without" is allowed (worldwide app, user's responsibility), but the invoice detail then shows a small warning badge until the fields are filled.
  - Show the same check once on the 2nd and 3rd invoice if still empty; after that only the badge.
- The address is asked after the first share: "Add your address so clients know who's billing them", one card on the dashboard, dismissable.
- Events: `profile_completion_prompt_shown`, `profile_completion_saved`, `profile_completion_skipped` with `fields_missing`.

---

## 5. Soft paywall (replaces "hard paywall" wording anywhere)
- The onboarding paywall is **soft**: the X appears after ~3 seconds. Closing it leads to the free plan ("3 invoices on us"), which already exists.
- Relative price with real numbers only: yearly €49.99 → "less than €0.14 a day"; monthly €4.99 → "about €0.17 a day". Don't compare to "a coffee per month" (a coffee costs less than €4.99, so the comparison would be wrong). Use the store's localized price to calculate, not a hard-coded euro amount.
- Headline variant from `main_goal`: e.g. "Get paid faster" when that was chosen; default "Unlock unlimited invoices".
- Track `paywall_viewed`, `paywall_close_visible` (when the X appears), `paywall_closed`, `trial_started` (contract 4.4).
- Check the close-and-reopen bypass (from Gin's Notion): reopening the app must put the user on the free tier with the right "3 invoices on us" state, not show the paywall again (I23).

---

## 6. Keeping track of what changed (so we know what works)
Gin can't tell today whether the old 5-screen onboarding (October, ~44% activation) or the current 2-page one (~8%) is better, because the paywall placement changed at the same time.
- **API:** add a simple **Change log** model in admin: date, app version, onboarding config version, paywall position, free text ("moved paywall after first invoice"). Show it as markers on the onboarding funnel report and the Funnel Periods list.
- Every onboarding session already stores `config_version`, `variant` and `app_version` (contract 4.4), so periods can be compared per version.
- One change at a time, 2–3 weeks each (about 90 installs per 4 weeks is too little for split tests on small differences).

---

## 7. Questions for the agents to answer (add to your roadmap)
iOS agent:
1. Can the existing template previews be rendered as an image per `template_id` for the result screen, or should the API serve static images?
2. Grid layout for 10 categories: does it fit on the smallest supported iPhone without scrolling? If not, use `list` for small screens.
3. Where exactly does the share flow start, so the "Complete your invoice" sheet can appear before the share sheet?
4. Which RevenueCat SDK version is installed (for future multi-step paywalls)?

API agent:
1. Which industry slugs exist now (`sitemaps/industries.xml`), and which sub-options need new slugs?
2. Can the old onboarding question config (from the 5-screen version, still served today and ignored by the app) be retired, or does any app version still read it?
3. Business profile: add `business_category`, `business_trade`; confirm `vat_number` and `registration_number` fields exist.
4. Seed config v1 with the content of sections 1 and 2 (English only), status draft, so Gin can review it in admin before publishing.

---

## iOS agent answers and contract notes (2026-12-20)

**Answers to the iOS questions in §7**
1. **Template image:** previews are server HTML (`/invoices/templates/{slug}/preview/`), shown in a WKWebView. Turning that into an image in the app means an off-screen WebView plus a snapshot, which is slow and flaky during onboarding. **The API should serve a static PNG per template** (`/static/onboarding/templates/{template_id}.png`). The app shows it with `AsyncImage` and a neutral placeholder.
2. **Grid on a small iPhone:** the minimum is iOS 17.6, so the smallest screen is the iPhone SE (375×667 pt). 10 tiles in 2 columns means 5 rows at about 76 pt, roughly 430 pt including spacing. That fits below the title and progress bar at default text size, but not at large Dynamic Type sizes. The app will **switch to a scrollable list automatically** at accessibility text sizes or when the grid doesn't fit. The config can stay `grid`.
3. **Share flow:** it starts in `InvoiceDetailScreen.sharePDF()` (Share button, about line 155 → `sharePDF()` line 184 → `generatePDF` → `UIActivityViewController` line 253). The "Complete your invoice" sheet goes **before `generatePDF`** in `sharePDF()`. The same check is needed when the status is set to "Sent".
4. **RevenueCat:** `purchases-ios` **5.90.2**.

**Contract notes**
- **Field names:** the business profile already has `tax_id` and `registration_number` (`Models.swift`). Use **`tax_id`** in `/invoice-requirements/` instead of `vat_number`, or the API maps one to the other.
- **Same path, old apps:** 1.6.x apps call `GET /accounts/onboarding/config/` without `app_version` and expect the old `screens` format (they ignore the result). Keep serving the old format when `app_version` is missing or below 1.7.0, and the new format otherwise. Old apps then keep working, and the old config can be retired once 1.6.x usage is gone.
- **Prefill:** `sample_items[].unit_price` is used as a plain number in the profile's default currency, as the contract says.
