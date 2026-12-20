# Invoicor onboarding brief (2026-12-20)

This brief can be handed to a strategist or planner. It describes what a new user sees today (app version 1.6.6, plus the I24 change), what we ask them, what the numbers say, and what limits a redesign has to work within.

---

## 1. Context

- **Product:** Invoicor, an iOS app for making and sending invoices as PDFs. Templates, logo, multi-currency, 6+ invoice languages, clients and products library, paid/unpaid tracking.
- **Target users:** freelancers and small business owners. Most traffic comes from **Meta ads in the Netherlands**, at about €2.35 per install.
- **Business model:** free plan with **3 invoices** (lifetime). Paid plans **Starter** ("for freelancers and side projects") and **Pro** ("for growing businesses") through RevenueCat. There's a trial offer called `onboarding_trail`.
- **Funnel, Nov 23 – Dec 20:**

| Step | Users | Share of installs |
|---|---|---|
| Installs | 91 | 100% |
| Onboarding done | 53 | 58% |
| Registered | 49 | 54% |
| First invoice | about 4 | about 4% |
| Paid | 0 | 0% |

- **Activation** (registered → first invoice) was **44% in October**. It dropped after 1.6.6 put a paywall between the business wizard and the first invoice.
- **Break-even** needs about 1 payer per 13 installs.
- **The UI is English only** today, even though the audience is mostly Dutch.

---

## 2. What a new user sees today (in order)

### Screen 0 — Splash
An animated logo, about 1 second.

### Onboarding page 1 — "Value"
- A progress bar with 2 dots, and a "Log in" link at the top right.
- **Headline:** "Send professional invoices / and get paid faster"
- **Visual:** a fake sample invoice card in the device currency (Bathroom renovation 1,850 · Kitchen fitting 2,400 · Boiler service 350 · Total 4,600 · badge "SENT").
- **Proof points:**
  - "Stop formatting in Word, Docs, or Excel"
  - "Multi currencies. 6+ languages. Your client reads it in theirs"
  - "Reuse clients and products. Repeating invoice takes seconds"
  - "30+ templates. Add your logo. Look professional instantly"
- **Button:** "See how it works". Despite the label, it doesn't show how anything works; it just moves to page 2.

### Onboarding page 2 — "Start free"
- **Badge:** "3 FREE INVOICES"
- **Headline:** "Create your first invoice". **Sub:** "No card needed. Takes about a minute."
- **Feature list:**
  - "30+ professional templates with your logo"
  - "Tax, discounts, and totals auto-calculated"
  - "Export PDF or share via any app"
  - "Track sent, draft, and paid invoices"
  - "GDPR compliant. Data in Europe. No ads."
- **Button:** "Create my first invoice" opens the Register sheet.
- **Link:** "Already have an account? Log in". Bug: it opens Register, not Login.

### Register sheet
- "Create Account · Start invoicing in seconds"
- Sign in with Apple, Sign in with Google, or "Continue with Email". Email needs a password of at least 8 characters, typed twice.

### Business wizard (3 pages, swipeable, "1 of 3")
1. **"What's your business called?"** ("This appears at the top of every invoice")
   - Company or business name, **required**
   - Your name, optional
2. **"Where are you based?"** ("Clients see this on your invoices")
   - Street address, city, postal code, country and invoice email, all optional
   - Buttons: "Continue" or "Skip for now"
3. **"One last thing"** ("Set your defaults. Change anytime in settings.")
   - **Currency:** USD, EUR, GBP, CAD, AUD, CHF, SEK, NOK, DKK, PLN. Pre-selected from the device region.
   - **Default tax rate:** chips for 0, 5, 10, 19 and 21%, or a custom value. Empty means 0.
   - **Payment terms:** Immediate, 15, 30 or 60 days. The default is 30 days.
   - Buttons: "Create My Profile" or "Skip for now". Both save the profile.
- **Success screen:** "You're all set! Let's create your first invoice" (1.5 seconds).

### Trial paywall
- **In 1.6.6:** shown right after the wizard. It's the RevenueCat paywall `onboarding_trail` with an X button. Closing it shows "3 invoices on us · Try it out for free. Send real invoices, get paid first. Then decide." and the button "Send my first invoice", which landed on the **empty dashboard**.
- **With the I24 change (built, not yet shipped):** the wizard opens the invoice form directly. The trial paywall appears once, after the user closes the create flow with their first invoice saved.

### Upgrade quiz (only when the user hits a limit or taps Upgrade)
- "You've outgrown Free · Which fits you best?"
- Choices: Starter ("For freelancers and side projects") or Pro ("For growing businesses"), then "See Plan" opens the RevenueCat paywall for that tier.

---

## 3. Questions we ask today

**Onboarding asks no questions about the user.** Pages 1 and 2 are pure marketing. We don't know:
- their trade or industry
- how many invoices they send
- what they use now (Word, Excel, another app, nothing)
- what bothers them most
- how they found us

The business wizard collects invoice data (name, address, currency, tax, terms), not insight. The only choice the user makes about themselves is the upgrade quiz (Starter vs Pro), and that only appears later.

**History:**
- Earlier versions (up to 1.5) had a 5-screen onboarding with an ICP / business-type question.
- The API still serves that old config at `/accounts/onboarding/config/`: screens, ICP options, content per ICP, free features and upgrade text. The app downloads it but **doesn't use it**.
- It was cut to 2 screens in 1.5.1 / 1.6.0 to reduce drop-off.

---

## 4. Problems with the current flow

1. **About 8 screens before value.** The user only sees the invoice form after the splash, 2 marketing pages, register, 3 wizard pages and a success screen. In 1.6.6 a paywall came on top of that.
2. **Broken promise.** "No card needed. Takes about a minute" was followed by a trial paywall.
3. **The wizard asks for things that aren't needed for invoice #1.** Address, email and payment terms add friction, and tax and terms could come from the device region (NL → EUR, 21%, 14 days).
4. **The wizard can be swiped past** the required company name. The user then gets an error only on page 3.
5. **"See how it works"** doesn't show how anything works.
6. **We learn nothing about the user.** That means no personalisation (template, tax, sample items, wording) and no way to tell which segments convert.
7. **Measurement is broken.** The onboarding records only "Registered", the paywall logs nothing, and Meta "CompleteRegistration" fires every time the invoice form opens. Fixes are planned in 1.6.7.
8. **English UI for a Dutch audience.**

---

## 5. What the redesign can use (constraints)

**Release 1.7.0 adds server-driven onboarding.** Gin edits steps in Django admin, with no App Store release. The supported step types are:

| Type | Fields |
|---|---|
| `info` | title, body, optional image, CTA |
| `single_choice` | options with id, label and SF Symbol icon; `auto_advance`; `shuffle_options` |
| `multi_choice` | `min_selections` / `max_selections` |
| `text` | placeholder, `max_length`, keyboard type |
| `paywall` | RevenueCat `offering_id` |

- Steps can be `required` or skippable, and the progress bar shows "Stap x van y".
- Answers are stored per user and can map to profile fields through `answers_to_profile`, for example a business name, or a business type that preselects a template or tax rate.
- A/B variants per install are possible (`variant`, deterministic per `install_id`).
- **Fixed parts (native, not in the config):** registration, the business wizard, then the first invoice.
- **Drop-off is measured per step** (`step_viewed`, `answer_submitted`, `step_skipped`).

**Open decisions (current defaults):**
- Paywall after the first invoice.
- Keep a business-type question.
- No paywall step in config v1.

---

## 6. Recommendations so far (from the code review)

- Shrink the wizard to **one screen: business name**. Get currency, tax and terms from the region, and ask for the address later ("Add your address so clients can pay you", after the first share).
- Show the trial **after the first invoice is shared**: "Nice, your first invoice is out — try Pro free for 7 days".
- Add **at most 2–3 quick questions** before registration, and only ones we use. For example:
  - business type → preselect a template and sample items
  - "how many invoices per month?" → recommend Starter or Pro later
  - "how did you find us?" → ad attribution
- Each question needs a stated reason and a place in the app where the answer is used.
- Translate to Dutch.
- Report a custom `first_invoice_shared` event to Meta, so ads optimise on activation.

---

## 7. Prompt to give another Claude

> You are a product strategist for a small iOS invoicing app (Invoicor). Read the brief below. Then:
> 1. Write the jobs-to-be-done and the 2–3 most likely user segments for Dutch freelancers and small business owners coming from Meta ads.
> 2. Propose a new onboarding (pre-registration steps using only the step types `info`, `single_choice`, `multi_choice`, `text`, `paywall`) of **at most 5 steps**. For every question, state: why we ask it, how the answer changes the app experience, and which metric it helps us learn. Cut any question that fails that test.
> 3. Propose a minimal business wizard (what is truly needed for invoice #1, what moves to later, what can be inferred from the region).
> 4. Decide where the trial paywall goes and what it says, in line with the "3 free invoices, no card" promise.
> 5. Write all copy in **Dutch and English**, short and concrete.
> 6. Design 2 A/B variants for config v1 and v2, with a hypothesis, the primary metric (registered → first invoice shared) and the sample size we can realistically reach at about 90 installs per 4 weeks.
> 7. List the risks and what we should measure in the first 2 weeks.
> Push back if anything in the brief looks wrong. Prefer fewer steps over more data.
>
> _(paste sections 1–6 of this document here)_
