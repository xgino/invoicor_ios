# Simulator test report — 2026-12-21

Scope, as Gin asked: only what this branch built. That is the dynamic onboarding (1.7.0 steps 1–3) and I24 (the first invoice comes first, the trial paywall shows once, the dashboard card). Items this branch doesn't build were not retested: I11, I14/I34, I22, N13, N6 and the smoke test. They are marked ⏭️.

## 1. Summary
- **Overall:** the dynamic onboarding works end to end on the Pro:
  - Page count, the trade page, Back, Skip, the shuffle, the result text and Register/Login all behave as specified.
  - I24 works: the wizard leads straight to the invoice form, and the trial paywall appears once after the first invoice and not after a relaunch.
- **Problem 1 (high, new): a sideways swipe that starts on an option also selects it.** This changes answers without the user noticing: "Construction & trades" turned into "Auto & transport", and the result page then said "Your mechanic invoice is ready". It happens in both swipe directions, at normal text size too.
- **Problem 2 (high):** right after the first invoice and the paywall, the dashboard says "1/3 free invoices" and also "No invoices yet · Create your first invoice". The invoice only shows after a pull-to-refresh. The cause is I28, which is still open, combined with the new I24 card.
- **Problem 3 (medium):** on the iPhone SE the category grid doesn't fit. "Shop & products" and "Something else" are below the fold, and it stays a grid. The roadmap says it fits.
- **Also:** the result page promises "Your plumber invoice is ready · example items for plumbers". The preview, however, shows design-studio items in $, and the form opens empty with the Classic template (prefill is build step 4, not done yet).

## 2. Environment
| | |
|---|---|
| Branch / commit | `feature/dynamic-onboarding` @ `79168b6` (Debug build, `-derivedDataPath /tmp/invoicor-build`) |
| Main simulator | **Dev Sim**, iPhone 17 Pro, **iOS 27.0**, 402×874 pt. Language en-US, region NL (`en_US@rg=nlzzzz`). Text size **Large (default)** and **light** mode, unless a row says otherwise |
| Small screen | iPhone SE (3rd gen), iOS 27.0, a temporary simulator used only for test 2, deleted afterwards |
| iPad | none available; not created (N6 isn't on this branch) |
| API | **production** (Debug). Built-in onboarding config v1 (`useLocalAPI = false`), so no `/flow/` or `/events/` calls |
| Accounts | `test+sim4@invoicor.com` (main run), `test+sim5@invoicor.com` (dashboard card before the first invoice) |
| Tools | Maestro **CLI** for taps, swipes and the accessibility tree. The Maestro MCP `inspect_screen` failed with "Device became unreachable during deviceInfo". Screenshots and screen recording via `xcrun simctl io` |
| Fresh state | uninstall, then `simctl keychain reset`, then install, before each new-user run |

## 3. Results

| # | Test | Result | What happened | Severity | Roadmap id | Screenshot |
|---|---|---|---|---|---|---|
| 1 | First launch | ✅ | Splash, then welcome: logo, "Professional invoices from your iPhone", body text, "Get started", "Log in" top right. 6-segment bar, "Step 1 of 6" | — | 1.7.0 | [A01a](screenshots/2026-12-21/A01a_splash.png), [A01](screenshots/2026-12-21/A01_welcome.png) |
| 2 | Category grid | ⚠️ | **Pro:** 10 categories in a 2-column grid with icons; fits ("1 page", last row ends at y=756 of 874). **SE:** doesn't fit. The last row ("Shop & products", "Something else") is below the fold, the page scrolls ("2 pages"), and it stays a grid. On both, cards in the same row have different heights when one label wraps to 2 lines | medium (SE) | 1.7.0 | [A02](screenshots/2026-12-21/A02_category_grid.png), [A02c SE](screenshots/2026-12-21/A02c_se_category.png) |
| 3 | Trade page | ✅ | "Construction & trades" moved on by itself to "Which one fits best?" (7 trades). The count went from "Step 2 of 6" to "Step 3 of 7" | — | 1.7.0 | [A03](screenshots/2026-12-21/A03_trade_page.png) |
| 4 | Back / other category | ✅ | Back kept "Construction & trades" selected ("Step 2 of 7"). "Something else" led to the volume page as "Step 3 of 6", with no trade page. Back, then "Beauty & wellness", showed Hairdresser/barber, Beautician/nails, Personal trainer, Massage therapist, Tattoo artist | — | 1.7.0 | [A04a](screenshots/2026-12-21/A04a_back_to_category.png), [A04b](screenshots/2026-12-21/A04b_something_else_no_trade_page.png), [A04c](screenshots/2026-12-21/A04c_other_category_trades.png) |
| 5 | Invoice volume | ✅ | 5 options in a list; moved on by itself | — | 1.7.0 | [A05](screenshots/2026-12-21/A05_invoice_volume_list.png) |
| 6 | Main goal (multi) | ✅ | "Skip" top right and "Choose up to 2.". 1 pick shows the Continue bar. 2 picks grey out the others, and tapping "Saving time" did nothing. Unpicking one let "Saving time" be picked again | — | 1.7.0 | [A06b](screenshots/2026-12-21/A06b_main_goal_one_picked.png), [A06c](screenshots/2026-12-21/A06c_main_goal_two_picked.png) |
| 7 | Heard about (shuffle) | ✅ | "Something else" was last every time. Back/forward, even all the way back to the category page, kept the order. After a force-quit and relaunch the order was different. Run 1: YouTube, An article or blog, TikTok, App Store, My accountant…, Facebook, A friend…, Instagram, Google search, Something else. Run 2: My accountant…, Instagram, An article…, TikTok, A friend…, Google search, YouTube, App Store, Facebook, Something else | — | 1.7.0 | [A07a](screenshots/2026-12-21/A07a_heard_about_order1.png), [A07c](screenshots/2026-12-21/A07c_heard_about_after_relaunch.png) |
| 8 | Result page | ✅ | Plumber gave "Your plumber invoice is ready" / "…example items for plumbers. Make it yours in a minute." with a template preview. "Something else" gave "Your invoice template is ready" / "…example items. Make it yours in a minute.". With main goal and heard-about skipped it still said plumber. No raw `{…}` anywhere. The preview doesn't match (see §4 NEW-4) | — | 1.7.0 | [A08a](screenshots/2026-12-21/A08a_result_plumber.png), [A08b](screenshots/2026-12-21/A08b_result_something_else.png) |
| 9 | Swipe | ❌ | These worked: left on the welcome page goes forward, left on an unanswered trade page does nothing, right goes back. **Bug:** a horizontal swipe that starts on an option row also taps that option, in both directions. On the volume page, a swipe left starting on "6–20" changed the answer from "Just starting out" to "6–20" and moved on. A swipe right starting on "More than 50" went back and changed the answer to "More than 50". At AX5 it changed the category from Construction to Auto & transport, and the result then read "Your mechanic invoice is ready" | **high** | NEW-1 | [A09c](screenshots/2026-12-21/A09c_after_swipe_volume_answer_changed.png), [A12d](screenshots/2026-12-21/A12d_ax5_trade.png), [A09d](screenshots/2026-12-21/A09d_result_after_swipe_changed_answers.png) |
| 10 | Create my account | ✅ | Opens Register (Apple / Google / Email, X). Closing it kept the last page ("Step 6 of 6") | — | 1.7.0 | [A10a](screenshots/2026-12-21/A10a_register_sheet.png), [A10b](screenshots/2026-12-21/A10b_after_closing_register.png) |
| 11 | "Log in" on page 1 | ✅ | Opens the **Login** screen ("Don't have an account? Create one"), not Register. The Login sheet has no close button; you can only swipe it down | low (no X) | I29 (part) | [A11](screenshots/2026-12-21/A11_login_from_page1.png) |
| 12 | Largest text (AX5) | ⚠️ | The grid turns into a 1-column list and no text is cut off. But the option **icons are clipped** by their fixed box (hammer, house, bag). Labels are hyphenated ("Con-struction", "trans-port", "prod-ucts"). Only the category, trade and main goal pages were checked | low | 1.7.0 Dynamic Type | [A12 set](screenshots/2026-12-21/A12_ax5_set1.png) |
| 13 | Dark mode | ✅ | All 7 pages are readable. Minor: on the main goal page there is a lighter band behind the Continue bar | low | 1.7.0 | [A13 all pages](screenshots/2026-12-21/A13_dark_all_pages.png) |
| 14 | Airplane mode | ⏭️ | Couldn't test: the simulator has no airplane mode, and its network can't be cut separately from the Mac. Debug never calls `/flow/` anyway; the built-in copy loaded on every launch with no hang | — | 1.7.0 | — |
| 15 | VoiceOver | ⚠️ | VoiceOver doesn't run in the Simulator, so I checked the accessibility tree instead. Good: Back = "Back", progress = "Step x of y", options labelled and exposing their selected state, "Skip" and "Log in" labelled. Issues: the progress label is exposed twice (bar and text). Decorative icons are separate elements with SF Symbol names ("Build", "Cut", "Two People", "Circle", "Selected"). The template preview exposes about 70 tiny text elements of the sample invoice | low | 1.7.0 VoiceOver | [A08a](screenshots/2026-12-21/A08a_result_plumber.png) |
| 16 | Register + wizard | ⚠️ | Email registration worked. The wizard has 3 pages ("1 of 3"). With an empty company name, a swipe left went to page 2 "Where are you based?" (N1 is still open). Also seen: after the first password character, iOS showed its "Use Strong Password?" sheet (fresh keychain), and the keyboard covered "Create Account" (I34) | medium (N1) | N1, I34 | [B16f](screenshots/2026-12-21/B16f_wizard_page1.png), [B16g](screenshots/2026-12-21/B16g_wizard_swipe_attempt.png), [B16b](screenshots/2026-12-21/B16b_register_filled.png) |
| 17 | After the wizard | ✅ | "Create My Profile" led to "You're all set! Let's create your first invoice" (about 1.5 s), then the **New Invoice form opened directly**. No paywall and no stop on the dashboard. For about 0.25 s the dashboard is visible behind the cover as it slides up. Same for test+sim5 | — | I24 | [B17c frames](screenshots/2026-12-21/B17c_wizard_to_form_frames.png), [B17b](screenshots/2026-12-21/B17b_after_create_profile_5s.png) |
| 18 | Prefill (not built) | ✅ as expected | The form opens with template **Classic** and "No items yet". EUR, 21% tax, payment terms 30 days and invoice language English come from the wizard. This comes right after "Your plumber invoice is ready" | — | build step 4 | [B17b](screenshots/2026-12-21/B17b_after_create_profile_5s.png) |
| 19 | Create invoice | ✅ | Client "Testklant BV" (New Client → Save & Select) and item "Call-out fee" 1 × €45 gave a total of €54.45. "Preview & Save" created INV-00001 (Draft). Right after saving, the notification permission prompt appeared (I31) | — | I24, I31 | [B19g](screenshots/2026-12-21/B19g_form_with_item.png), [B19h](screenshots/2026-12-21/B19h_after_preview_save.png), [B19i](screenshots/2026-12-21/B19i_invoice_detail.png) |
| 20 | Comma amounts | ⏭️ | Not on this branch. I typed "45" so the known bug wouldn't block the run | — | I11 | — |
| 21 | Keyboard | ⏭️ | Not on this branch. Seen anyway: the keyboard covers "Create Account" on Register, so I had to use Return | — | I14/I34 | [B16e](screenshots/2026-12-21/B16e_after_create_account.png) |
| 22 | Share | ✅ | The share sheet showed "INV-00001 · PDF Document · 33 KB". Copy set the status to **Sent**. My first tap missed the Copy cell; the sheet closed and the invoice stayed Draft, which is correct because nothing was shared. A long invoice wasn't tested | — | — | [B22a](screenshots/2026-12-21/B22a_share_sheet.png), [B22c](screenshots/2026-12-21/B22c_after_share_copy.png) |
| 23 | Trial paywall once | ✅ | Back from the invoice opened the trial paywall ("Get paid faster", Starter yearly free for 7 days then **$49.99/year**, monthly **$4.99/month**, X). X led to the dashboard. After a force-quit and relaunch: dashboard, **no paywall**. test+sim5: canceling the form without an invoice showed **no paywall** | — | I23, I24 | [B23a](screenshots/2026-12-21/B23a_after_closing_create.png), [B23b](screenshots/2026-12-21/B23b_after_closing_paywall.png), [B23c](screenshots/2026-12-21/B23c_relaunch_no_paywall.png) |
| 24 | Dashboard | ❌ | **Before the first invoice:** ✅ The card ("No invoices yet · Your first one takes about a minute. · Create your first invoice") is at the top with "0/3 free invoices", and it opens the form. **After the first invoice and the paywall:** ❌ "1/3 free invoices" but still "No invoices yet · Create your first invoice", Paid "$0". A quick pull-down didn't refresh; a slow pull-to-refresh showed INV-00001 and removed the card. After a relaunch it was correct | **high** | I28 + I24 (NEW-2) | [B23b](screenshots/2026-12-21/B23b_after_closing_paywall.png), [B24b](screenshots/2026-12-21/B24b_dashboard_after_real_refresh.png), [B24c](screenshots/2026-12-21/B24c_dashboard_before_first_invoice.png), [B24d](screenshots/2026-12-21/B24d_card_opens_form.png) |
| 25 | iPad share | ⏭️ | Not on this branch, and no iPad simulator | — | N6 | — |
| 26 | Log in again | ⏭️ | Not built yet (build step 4) | — | I22 | — |
| 27 | Second account | ⏭️ | Not built. test+sim5 got the wizard, but after a fresh install, so this doesn't test N13 | — | N13 | — |
| 28–31 | Smoke test | ⏭️ | Skipped to keep the scope. Incidentally, none of these appeared during the runs: crash, frozen spinner, blank screen | — | — | — |

## 4. New issues not in the roadmap

**NEW-1 · A swipe selects the option under the finger (high)**
- **Steps:**
  1. Answer the volume page with "Just starting out".
  2. Swipe left, starting on the "6–20" row.
  3. Tap Back.
- **Expected:** the swipe goes forward and the answer stays "Just starting out".
- **Actual:**
  - The answer is now "6–20".
  - A swipe right that starts on a row also changes the answer while going back.
  - On the category page this silently changes the category. The trade page, the result title ("Your mechanic invoice is ready") and the stored answers and template follow the wrong choice.
- **Where:** iPhone 17 Pro, iOS 27.0, Large and AX5 text.
- **Likely cause:** the option buttons fire on a touch that turns into a horizontal drag. This is not checked in code.

**NEW-2 · Dashboard contradicts itself after the first invoice (high)**
- **Steps:** new account → wizard → form → save → share → Back → close the trial paywall.
- **Expected:** INV-00001 is listed with "1/3 free invoices", and there's no "first invoice" card.
- **Actual:** "1/3 free invoices" next to "No invoices yet · Create your first invoice". A user who just sent the first invoice is told they have none and is asked to create the "first" one again.
- **Code:** `HomeScreen.swift:343` shows the card when `invoices.isEmpty`. `invoices` is only reloaded in `loadData()`, not when the create cover closes. I28 (refresh on `fullScreenCover(onDismiss:)`) would fix both.
- **Where:** iPhone 17 Pro, iOS 27.0, Large text.

**NEW-3 · The category grid doesn't fit on the iPhone SE (medium)**
- **Steps:** fresh install on an iPhone SE (3rd gen), then Get started.
- **Expected:** the roadmap says the grid fits on the SE at the default size, and switches to a list if not.
- **Actual:** it stays a 2-column grid. The last row ("Shop & products", "Something else") is below the fold. "Something else" is the way out for users who don't fit a category, so it shouldn't be hidden.
- **Where:** SE, iOS 27.0, Large text.

**NEW-4 · The result page promise doesn't match what follows (medium, UX)**
- The page says "Your plumber invoice is ready · We set up a template with example items for plumbers".
- The preview shows "Invoicor Design Studio" with Website Redesign, Logo Design and Consulting in **$**.
- The next screen after the wizard is an empty Classic form.
- Prefill is build step 4. The preview mismatch is separate: it's the server's sample data for the template.

**NEW-5 · Option icons clipped at AX5 (low)**
- The SF Symbols are cut by their fixed-size box. Examples: the hammer and house icons on the category page, and the bag on "Shop & products".

**NEW-6 · Accessibility noise (low)**
- Decorative icons are exposed with SF Symbol names.
- "Step x of y" is exposed twice.
- The template preview exposes the whole sample invoice as about 70 elements.

**NEW-7 · Time promises in the copy (low)**
- Examples:
  - "Make it yours in a minute." (result page, from the config v1 copy)
  - "Your first one takes about a minute." (the new dashboard card)
  - "Start invoicing in seconds" (Register)
- These go against the decision "no time promises" (`ONBOARDING_V1_2026-12-20.md:10`).

**NEW-8 · Small layout issues (low)**
- Grid cards in the same row have different heights.
- Dark mode shows a lighter band behind the main goal Continue bar.
- The Login sheet has no X, while Register does.

## 5. UX notes
- The page count starts at "Step 1 of 6" and becomes "of 7" after a trade is chosen. That's correct per the contract, but the end moves away once. Consider counting 7 from the start for the default path.
- From "Get started" to the invoice form a new user sees:
  - 7 onboarding pages
  - Register: method choice, then the email form
  - 3 wizard pages
  - "You're all set" for 1.5 s
  - the form

  That's about 13 screens before the invoice form. The wizard is the slowest part and asks for things the onboarding just asked about (business type).
- Several US defaults on an NL region:
  - The trial paywall shows **USD** prices ($49.99/year).
  - The dashboard shows "$0" and "USD".
  - The client form uses a "+1 555 1234" placeholder.

  These are I18/I33, but users see them right next to the new onboarding.
- The notification permission prompt appears right after the first save, before the user has seen their invoice (I31).
- The welcome page has a lot of empty space above the logo on the Pro. The grid page looks good.

## 6. What I couldn't test, and why
- **iPad / N6:** no iPad simulator, and not on this branch.
- **Airplane mode:** the Simulator can't go offline separately from the Mac. Debug doesn't call `/flow/` anyway.
- **VoiceOver:** not available in the Simulator. I used the accessibility tree instead (test 15).
- **Event queue and `/onboarding/events/`:** Debug has `useLocalAPI = false`, so nothing is sent. That needs the local-API run (build step 6).
- **Dutch language:** not switched. The amount tests (I11) are out of scope, and a simulator restart had broken Maestro's connection before. The region was already NL.
- **AX5** on the welcome page, the result page and the SE.
- **I11, I14/I34, I22, N13, N6 and the smoke test (28–31):** not built on this branch, or left out to keep the focus.
- **App console logs:** `simctl launch --stdout` produced no files this time, so there are no logs to attach.

## Test data left behind (production)
- `test+sim4@invoicor.com`: profile "QA Loodgieter Sim4", client "Testklant BV", INV-00001 (Sent).
- `test+sim5@invoicor.com`: profile "QA Monteur Sim5", no invoices.
- Both used a random password that wasn't saved, so nobody can log in to them. Delete them, or check that `ExcludedEmail` covers them; it matches exact addresses only (audit handoff A7).
- Dev Sim is left on the dashboard, logged in as test+sim5, light mode, default text size. The temporary SE simulator was deleted.
