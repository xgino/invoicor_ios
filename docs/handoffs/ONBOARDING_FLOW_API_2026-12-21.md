# The onboarding the app draws from the API: everything the iPhone app needs

_2026-12-21. Received from the API agent (API `main`, `3894307c`). This is the **authoritative contract for iOS 1.7.0**. Where it differs from `ONBOARDING_V1_2026-12-20.md` or `IOS_HANDOFF_2026-12-20.md` §3–4, this file wins. The API repo holds the plan it refers to (`ONBOARDING_PLAN.md`)._

**In one paragraph:** the app asks `GET /api/accounts/onboarding/flow/` for the active onboarding and draws one page per step from the answer. There are three kinds of step, all tap-only (no keyboard). If anything goes wrong (no network, any status other than 200, nothing it can draw), it shows the built-in onboarding it has today. After sign-in it calls `/link/` exactly as today. The taps go back to the API later through `POST /onboarding/events/` (phase 3, not built yet: §8).

---

## 1. What's live, what isn't

| Address | Login | State | 1.7.0 uses it for |
|---|---|---|---|
| `GET /api/accounts/onboarding/flow/` | no | ✅ live since 2026-12-21. Answers **404 until an onboarding is made active**, which happens only once this app version is ready | The new onboarding |
| `POST /api/accounts/onboarding/events/` | no (a token is used when sent) | ⬜ planned (phase 3), **404 today** | Sending taps and answers (§8) |
| `POST /api/accounts/onboarding/link/` | yes | ✅ unchanged | After every sign-in, as today (§7) |
| `GET /api/accounts/onboarding/config/` | no | ✅ unchanged, kept for old versions | Only in the built-in fallback, as today |
| `POST /api/accounts/onboarding/session/` | no | ✅ unchanged, kept for old versions | Only in the built-in fallback, as today |
| `GET /api/invoices/templates/<slug>/preview/` | no | ✅ unchanged | The template preview on an info step (the existing `TemplateCard`) |

All addresses are under `https://invoicor.com/api`. In the app's `APIClient`, the path is `/accounts/onboarding/flow/`.

**Never test against production.** The Debug build talks to production by default (`AppConfig.swift`). Every `/flow/` call writes an onboarding session there, and that session counts in Gin's funnel numbers. Point the Debug build at a local API instead (§10).

---

## 2. `GET /api/accounts/onboarding/flow/`: the request

Call it **once, when the onboarding starts**: on first launch, when the user isn't signed in and hasn't finished onboarding. Don't call it on every launch. Each call records an onboarding start, and the first call with a new `session_id` creates the session. Use a short timeout (5 seconds is suggested), then fall back.

| Query parameter | Required | What to send | If it doesn't fit |
|---|---|---|---|
| `session_id` | **yes** | The UUID in `UserDefaults` `onboarding_session_id`, the same one `/link/` sends later. Upper or lower case both work | **400** (the only refusal) |
| `app_version` | no, but send it | `CFBundleShortVersionString`, e.g. `1.7.0` (digits and dots, at most 3 parts, at most 20 characters) | Ignored. Without a valid version, steps that need a minimum app version are left out |
| `locale` | no, but send it | The phone's language, e.g. `Locale.preferredLanguages.first` → `nl-NL` (2–3 letters, then up to 3 parts joined by `-` or `_`, at most 20 characters). `Locale.current.identifier` can carry `@rg=…`, which doesn't fit | Ignored |
| `platform` | no | `ios` (the default) | Any other value: **404**, as if nothing were active |
| `install_id` | no | A UUID the app makes once and keeps in the Keychain, so it survives a reinstall | Ignored |

- **No login:** send no token. A token that is sent is ignored, so a stale token can't turn this into a 401.
- **What the API stores:** on the session it stores which onboarding it served, plus `app_version`, `locale`, `platform` and `install_id`. It sets each one once: a later call with the same `session_id` only fills fields that are still empty. It never changes the session's status. A call that ends in 404 still records the session (as a start without an onboarding).

## 3. The answers

| Status | When | Body |
|---|---|---|
| **200** | An onboarding is active | §4. Header `Cache-Control: no-store` |
| 400 | `session_id` missing | `{"error": "session_id is required"}` |
| 400 | `session_id` isn't a UUID | `{"error": "session_id must be a UUID"}` |
| 404 | Nothing active (today, in production), or an unknown `platform` | `{"error": "No onboarding is active"}`. Header `Cache-Control: no-store` |
| 405 | Any method other than GET | `{"detail": "Method \"POST\" not allowed."}` |
| 429 | More than 60 calls a minute from one address | `{"detail": "Request was throttled. Expected available in 60 seconds."}`, header `Retry-After` |

**Every answer other than 200 means: show the built-in onboarding, and don't retry.** The same goes for a 200 the app can't use: `steps` empty, or no step of a type it knows. Don't keep the 200 answer between onboardings (`no-store`); one onboarding uses the answer it got from start to finish, even if a new one is made active meanwhile.

## 4. The 200 answer

A real answer (version 1 as it stands, made by the API's code; cut to 4 of its 6 steps, 2 of its 10 categories and 2 of their trades):

```json
{
  "config_version": 1,
  "config_name": "Onboarding v1",
  "session_id": "7e452255-8a97-45f9-9f84-40129e1eb50f",
  "locale": "en",
  "paywall_position": "after_first_invoice",
  "steps": [
    {
      "id": "welcome", "type": "info", "required": true,
      "title": "Professional invoices from your iPhone",
      "body": "Your logo, your style, sent as a PDF your clients take seriously.",
      "cta": "Get started", "image_url": null,
      "template_preview": false, "fallback_title": null, "fallback_body": null
    },
    {
      "id": "business_category", "type": "single_choice", "required": true,
      "title": "What kind of work do you do?", "body": null, "cta": null, "image_url": null,
      "layout": "grid", "shuffle_options": false,
      "options": [
        {
          "id": "trades", "label": "Construction & trades", "icon": "hammer",
          "label_singular": "tradesperson", "label_plural": "tradespeople", "template_id": "classic",
          "sample_items": [
            {"name": "Labour (per hour)", "quantity": "4.00", "unit_price": "45.00"},
            {"name": "Materials", "quantity": "1.00", "unit_price": "120.00"}
          ],
          "sub_options": [
            {
              "id": "plumbers-hvac", "label": "Plumber / HVAC", "icon": null,
              "label_singular": "plumber", "label_plural": "plumbers", "template_id": "ocean-blue",
              "sample_items": [
                {"name": "Call-out fee", "quantity": "1.00", "unit_price": "45.00"},
                {"name": "Labour (per hour)", "quantity": "2.00", "unit_price": "55.00"},
                {"name": "Materials", "quantity": "1.00", "unit_price": "85.00"}
              ]
            },
            {
              "id": "electricians", "label": "Electrician", "icon": null,
              "label_singular": "electrician", "label_plural": "electricians", "template_id": "classic",
              "sample_items": [
                {"name": "Call-out fee", "quantity": "1.00", "unit_price": "45.00"},
                {"name": "Labour (per hour)", "quantity": "3.00", "unit_price": "55.00"},
                {"name": "Electrical materials", "quantity": "1.00", "unit_price": "90.00"}
              ]
            }
          ]
        },
        {
          "id": "other", "label": "Something else", "icon": "ellipsis",
          "label_singular": null, "label_plural": null, "template_id": "classic",
          "sample_items": [
            {"name": "Service", "quantity": "1.00", "unit_price": "100.00"},
            {"name": "Hours worked", "quantity": "2.00", "unit_price": "40.00"}
          ],
          "sub_options": []
        }
      ],
      "auto_advance": true, "sub_title": "Which one fits best?"
    },
    {
      "id": "main_goal", "type": "multi_choice", "required": false,
      "title": "What matters most to you?", "body": "Choose up to 2.", "cta": "Continue", "image_url": null,
      "layout": "list", "shuffle_options": false,
      "options": [
        {"id": "paid_faster", "label": "Getting paid faster", "icon": null, "label_singular": null,
         "label_plural": null, "template_id": null, "sample_items": [], "sub_options": []},
        {"id": "look_professional", "label": "Looking professional", "icon": null, "label_singular": null,
         "label_plural": null, "template_id": null, "sample_items": [], "sub_options": []}
      ],
      "min_selections": 1, "max_selections": 2
    },
    {
      "id": "personal_result", "type": "info", "required": true,
      "title": "Your {sub:business_category} invoice is ready",
      "body": "We set up a template with example items for {sub_plural:business_category}. Make it yours in a minute.",
      "cta": "Create my account", "image_url": null, "template_preview": true,
      "fallback_title": "Your invoice template is ready",
      "fallback_body": "We set up a template with example items. Make it yours in a minute."
    }
  ]
}
```

Version 1 in full: `welcome` (info) → `business_category` (single choice, grid, 10 categories with 36 trades as sub-options) → `invoice_volume` (single choice, list, 5 options) → `main_goal` (multiple choice, optional, 1–2) → `heard_about` (single choice, optional, shuffled, 10 options, the last `other`) → `personal_result` (info with tokens and the template preview). The content can change in the admin at any time, and Gin is about to replace some of it. The shape doesn't change: **build from the shape, never from these ids or texts.**

### 4.1 Every key

**Every key is always present** for its step type. Empty text is `null` (never `""`); an empty list is `[]`.

**Top level**

| Key | Type | Meaning |
|---|---|---|
| `config_version` | Int ≥ 1 | The onboarding's version. Another onboarding made active means another number. Keep it with the session; send it with events (§8) |
| `config_name` | String (≤ 100) | Gin's name for it, for logs. Don't show it to users |
| `session_id` | String | The `session_id` sent, in lower case. Compare without regard to case |
| `locale` | String | The language of the texts: `"en"` for now (translations come later). Not the phone's language |
| `paywall_position` | `"after_first_invoice"` \| `"before_first_invoice"` | Where the trial offer comes (§5.6). Any other value: treat as `after_first_invoice` |
| `steps` | Array | In the order to show them. Already left out: switched-off steps and options, and steps that need a newer app than `app_version` |

**Every step**

| Key | Type | Meaning |
|---|---|---|
| `id` | String (≤ 50; letters, digits, `_`, `-`) | Unique in the onboarding. Stable: the numbers are counted by it |
| `type` | `"info"` \| `"single_choice"` \| `"multi_choice"` | **Unknown type: skip the step** (and report it, §8). New types may come later |
| `required` | Bool | `false`: show "Skip" |
| `title` | String (≤ 200), never empty | The page title |
| `body` | String or null | Text under the title. Plain text (no Markdown, no HTML); may contain line breaks (`\n`) |
| `cta` | String (≤ 60) or null | The button text. Always set on info steps. On choice steps, `null` means "Continue" |
| `image_url` | String (URL, ≤ 500) or null | An image above the title. Not used in version 1. If it fails to load, show the page without it |

**Info steps add**

| Key | Type | Meaning |
|---|---|---|
| `template_preview` | Bool | `true`: show the preview of the chosen template (§5.4) |
| `fallback_title` | String (≤ 200) or null | Use it instead of `title` when a token in `title` can't be filled (§5.3). Set whenever the title has tokens |
| `fallback_body` | String or null | The same for `body` |

**Choice steps (`single_choice`, `multi_choice`) add**

| Key | Type | Meaning |
|---|---|---|
| `layout` | `"list"` \| `"grid"` | `grid`: 2 columns, icon and label. `list`: one row per option. Any other value: `list` |
| `shuffle_options` | Bool | Show the top-level options in a random order (§5.2) |
| `options` | Array of options, at least 2 | In order |

**`single_choice` adds**

| Key | Type | Meaning |
|---|---|---|
| `auto_advance` | Bool | `true`: go on as soon as an option is tapped. `false`: the user taps the button (`cta`, or "Continue") |
| `sub_title` | String (≤ 200) or null | The title of the second page, for an option with sub-options. `null`: use `title` |

**`multi_choice` adds**

| Key | Type | Meaning |
|---|---|---|
| `min_selections` | Int or null | The fewest to choose before the button works. `null`: 1 |
| `max_selections` | Int or null | The most that can be chosen. `null`: no limit |

**Every option**

| Key | Type | Meaning |
|---|---|---|
| `id` | String (≤ 60; letters, digits, `_`, `-`; can start with a digit: `1-5`) | Unique in its step, sub-options included. Trades use the website's industry slugs |
| `label` | String (≤ 100) | What the user taps |
| `icon` | String (≤ 60) or null | An SF Symbol name (`hammer`, `fork.knife`). If `UIImage(systemName:)` doesn't know it on this iOS version: no icon |
| `label_singular` | String (≤ 100) or null | Fills `{sub:…}` (§5.3), e.g. `plumber` |
| `label_plural` | String (≤ 100) or null | Fills `{sub_plural:…}`, e.g. `plumbers` |
| `template_id` | String or null | An invoice template slug (with hyphens: `ocean-blue`). **Always one that free users can use**, so use it as it is (§5.4) |
| `sample_items` | Array, 0–10 | Example lines for the first invoice (§5.5) |
| `sub_options` | Array of options | **Top-level options only** (sub-options don't have this key). Either `[]` or at least 2. Only `single_choice` steps have any; on `multi_choice` it is always `[]` |

**Every sample item**

| Key | Type | Meaning |
|---|---|---|
| `name` | String (1–255) | The line's name |
| `quantity` | String, 2 decimals (`"4.00"`) | More than 0, at most `99999999.99` |
| `unit_price` | String, 2 decimals (`"45.00"`) | 0 or more, at most `9999999999.99`. A plain number in the user's own currency: no conversion |

### 4.2 What the API guarantees

The admin refuses to make an onboarding active unless all of these hold, so the app can count on them in every 200 answer:
- At least one step. Every step has a title. Every info step has a `cta`.
- Every choice step has at least 2 options. `min_selections` ≤ `max_selections` ≤ the number of options.
- Sub-options go one level deep, appear only on `single_choice` steps, and come at least 2 at a time.
- Every `template_id` exists and is free.
- Tokens appear only in an info step's `title` and `body`, and point to an earlier `single_choice` step. A step with tokens has the matching fallback, and fallbacks have no tokens.
- At most 10 sample items per option (the free plan's items per invoice), and all of them fit an invoice.

Version filtering can still leave out a step that later tokens point to, or leave no steps at all. The rules in §5.3 and §3 cover both.

---

## 5. How to draw it

### 5.1 The pages
- **One page per step**, in order. A `single_choice` option with `sub_options` adds a second page right after its step: `sub_title` on top, the sub-options below, in the same `layout`. "Something else" (`sub_options: []`) has no second page.
- **`required: false`**: show "Skip". A skipped step has no answer.
- **`single_choice` + `auto_advance: true`**: tapping an option goes on (to the sub-option page if it has sub-options; tapping a sub-option then goes on as well). With `auto_advance: false`, a tap selects and the button goes on.
- **`multi_choice`**: tapping toggles. Once `max_selections` options are chosen, the others can't be chosen. The button works from `min_selections` (default 1). Version 1's `main_goal` is optional with min 1 and max 2: "Skip", or 1–2 options and "Continue".
- **Back** keeps the earlier answer selected. Changing it replaces it, and the pages after it follow the new answer (a different category means a different trade page).
- **If you show progress** ("Step 2 of 7"), count the pages this user will see, including the sub-option page. Version 1 is 7 pages for most users.

### 5.2 Shuffled options
Shuffle once per onboarding, and keep that order when the user comes back to the page. **An option with the id `other` stays last** (`heard_about` ends with "Something else"). Only top-level options are shuffled.

### 5.3 Tokens in info pages
An info step's `title` and `body` can contain:

| Token | Becomes |
|---|---|
| `{answer:<step id>}` | The `label` of the option chosen on that step |
| `{sub:<step id>}` | The `label_singular` of the chosen sub-option; without one, of the chosen option |
| `{sub_plural:<step id>}` | The same with `label_plural` |

If any token in the title can't be filled, use `fallback_title` for the whole title; the same goes for the body with `fallback_body`. A token can't be filled when the step was skipped or left out, or when the label it needs is `null`. Example: "Something else" has no `label_singular`, so version 1's result page then reads "Your invoice template is ready". Never show a raw `{…}` to a user.

### 5.4 The template
The template for this user is the chosen sub-option's `template_id`; if that is null, the chosen option's; if that is null too, the app's own default. When several earlier `single_choice` steps have one, the last step wins. `template_preview: true` shows it with the existing `TemplateCard` (`GET /invoices/templates/<slug>/preview/`, no login, HTML). The first invoice starts with that template. Every `template_id` the API sends is free, so no paywall check is needed for it.

### 5.5 The first invoice
Prefill the first invoice with the chosen sub-option's `sample_items`; if it has none, the chosen option's. They go into the existing create call (`POST /api/invoices/`) as ordinary lines: `{"name", "description": "", "quantity", "unit_price", "sort_order"}`, with the user's own currency. The user can change or delete every line. At most 10 lines, which is within the free plan's limit.

### 5.6 The trial offer (`paywall_position`)
- `after_first_invoice` (the default, and version 1's): register → business wizard → first invoice, prefilled → share → the trial offer.
- `before_first_invoice`: the trial offer comes before the first invoice, right after the business wizard.

---

## 6. The session through the whole journey
1. **The app makes `session_id`** once (as today, `UserDefaults` `onboarding_session_id`). It also makes `install_id` once, in the Keychain.
2. **`GET /flow/`** creates the session (status `started`) and records the onboarding, app version, language, platform and install id.
3. **The pages** send their taps and answers to `/events/` (§8).
4. **Sign-in** → `POST /link/` with the same `session_id` (§7). That links the session, and its answers from phase 3 on, to the account.
5. **The first invoice sent** (draft → sent, which the share sheet already does) is recorded by the API itself. The app sends nothing extra.

A returning user on a new phone, or after a reinstall, gets a new session. That's expected: a user can have several sessions, and `/link/` links each one.

## 7. `POST /api/accounts/onboarding/link/` (unchanged)
After every sign-in, as `AuthManager` does today: body `{"session_id": "<uuid>", "status": "registered"}`, with the login token. The answer has the same keys as today:

```json
{"onboarding": {"session_id": "…", "icp": "", "status": "registered", "plan_viewed": "", "started_at": "…",
  "icp_selected_at": null, "pain_viewed_at": null, "solution_viewed_at": null, "templates_viewed_at": null,
  "plan_viewed_at": null, "registered_at": "…", "completed_at": null, "user_linked": true},
 "has_business_profile": false}
```

`has_business_profile: true` means this user already filled in a business. **Skip the business wizard then**, so it can't overwrite their profile (ROADMAP O7). From phase 3, `/link/` also copies the `business_category` answer (category and trade) onto the business profile, only where it's empty. The app does nothing for that.

## 8. `POST /api/accounts/onboarding/events/` (planned, phase 3: 404 today)
Build the queue against this shape. Until the address is live it answers 404: drop the batch, don't retry. **1.7.0 shouldn't go to the App Store before this address is live**, or every answer of its users is lost; Gin decides the timing. The full proposal is in the API repo's `ONBOARDING_PLAN.md` §3.3.

```json
{
  "session_id": "7e452255-8a97-45f9-9f84-40129e1eb50f",
  "install_id": "3b2f0c9e-…",
  "config_version": 1,
  "app_version": "1.7.0",
  "locale": "nl-NL",
  "events": [
    {"event_id": "c1f7…", "type": "step_viewed", "step_id": "business_category", "step_type": "single_choice",
     "step_index": 1, "step_count": 7, "client_ts": "2026-12-28T10:15:03.120Z"},
    {"event_id": "a93e…", "type": "answer_submitted", "step_id": "business_category", "step_type": "single_choice",
     "step_index": 1, "step_count": 7, "client_ts": "2026-12-28T10:15:06.480Z",
     "answer": {"option_ids": ["trades", "plumbers-hvac"]}}
  ]
}
```
- Types: `onboarding_started`, `step_viewed`, `answer_submitted`, `step_skipped`, `step_back`, `onboarding_finished`, `paywall_viewed`, `paywall_close_visible`, `paywall_closed`, `trial_started`, `purchase_failed`, `restore_tapped`, `step_skipped_unsupported` (a step of an unknown type).
- The sub-option page is `step_viewed` with `step_id` `business_category.sub`. Its answer is a single `answer_submitted` for `business_category`, with the category first and then the trade. A `multi_choice` answer lists every chosen id.
- `step_index` counts from 0 over the pages this user sees, the sub-option page included. `step_count` is that number of pages.
- `event_id` is a new UUID per event. A repeated one is stored once, so resending after a failure is safe. Up to 100 events per batch. With a login token the API fills in the user.

## 9. What Gin can change in the admin, and what that means for the app
Without an app update, Gin can change texts, the order, switch steps and options off, add steps and options, and change icons, templates, sample items and the paywall setting. Gin can also set a minimum app version on a step, so a step only reaches apps that can draw it. Each change is a new onboarding (a new `config_version`); the one that has been active stays as it was, for the numbers.

| In the admin | Sent as | Note |
|---|---|---|
| Onboarding: name, paywall position | `config_name`, `paywall_position` | The version number is given by the API |
| Step: Step id, type, required, title, body, button text, image URL | `id`, `type`, `required`, `title`, `body`, `cta`, `image_url` | |
| Step: layout, shuffle, auto advance, min/max selections, sub-option page title | `layout`, `shuffle_options`, `auto_advance`, `min_selections`, `max_selections`, `sub_title` | Per type, as in §4.1 |
| Step: template preview, fallback title/body | `template_preview`, `fallback_title`, `fallback_body` | Info steps |
| Step: order, active, minimum app version | not sent | They decide which steps come, in which order |
| Option: Option id, label, icon, singular, plural, template | `id`, `label`, `icon`, `label_singular`, `label_plural`, `template_id` | |
| Option: parent | the option sits in its parent's `sub_options` | |
| Option: order, active | not sent | |
| Sample item: name, quantity, unit price | `name`, `quantity`, `unit_price` | Order: not sent, the list is in order |

What the app must never do: depend on a particular step id or text, or on the number of steps. Version 1's ids are examples. (The one id with a meaning on the API side is `business_category`, which `/link/` reads in phase 3. The app treats it like any other step.)

## 10. Trying it on the simulator (local API only)
1. In `invoicor_api/API`: `../venv/bin/python -c "import core.env as e; print(e.settings_module())"` must print `core.settings.dev` (local Postgres); anything else, stop. Then `../venv/bin/python manage.py migrate` (it adds "Onboarding v1" as an inactive draft) and `../venv/bin/python manage.py runserver 8000`.
2. Make it active, locally: `../venv/bin/python manage.py createsuperuser`, then open `http://localhost:8000/admin/` → **Onboardings** → tick "Onboarding v1" → action **"Make active"**. This also locks it locally, which is fine for testing. Gin's production copy stays a draft.
3. In `AppConfig.swift`, inside `#if DEBUG` only, use `http://localhost:8000/api`. Never change the `#else` (App Store) line, and put the file back afterwards.
4. Check the answer the app will get: `curl "http://localhost:8000/api/accounts/onboarding/flow/?session_id=$(uuidgen)&app_version=1.7.0"`, or the admin's **"Preview what the app gets"** link on the onboarding (`?app_version=` for an older app).
5. Try the cases that must fall back: stop the server (no network), call with `platform=android` (404), and a slow answer (the timeout). To try other content, use **"Duplicate"** in the local admin, edit the copy and make it active.
