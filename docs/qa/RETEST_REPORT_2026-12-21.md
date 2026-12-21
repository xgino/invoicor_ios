# Re-test report: 2026-12-21 changes

Focused re-test of commits `7b88b3c`, `d5fe304`, `5462af4`, `e30327f` and `e887f22`, following `docs/qa/RETEST_PROMPT_2026-12-21.md`.
Observation only: no code changes, commits or pushes. No purchases. Email sign-up only.

**Build:** branch `feature/dynamic-onboarding` at `5fa7141`, Debug, built with `xcodebuild` into `/tmp/invoicor-build`. Clean install (uninstall + keychain reset) before each account.

**Devices**

| Device | iOS | Language / region | Used for |
|---|---|---|---|
| Dev Sim: iPhone 17 Pro (402×874 pt) | 27.0 | English, region Netherlands (`en_US@rg=nlzzzz`) | Main run, light + dark, Large text and AX5 |
| Temporary iPhone SE 3rd gen (375×667 pt) | 27.0 | `nl-NL` / `nl_NL` | Small screen, NL checks #3 and #16 (deleted afterwards) |
| Temporary iPad Pro 11" (M5) | 27.0 | default (en-US) | Splash only (deleted afterwards) |

Unless a finding says otherwise, text size is **Large (default)**.

Screenshots: `docs/qa/screenshots/retest/`. Files named `*_light` / `*_dark` are the same screen in both appearances. Files named `*_sequence` are frame strips from screen recordings.

---

## 1. Summary

**Verdict: mostly fixed, with a few real gaps.** 14 of the 17 fix-list items pass. The new design system holds up well on the main screens (Home, Invoices, Library, Settings, invoice form, paywall quiz), with good light/dark behaviour. The three open problem areas:

1. **Launch screen (#12) still fails.** It is plain white (black in dark) with no logo, so the new animated splash does not continue seamlessly from it. Root cause found: `invoicor-Info.plist` has a nested `UILaunchScreen` dict and no `UILaunchStoryboardName`, so `LaunchScreen.storyboard` (which has the logo) is never used.
2. **Drag-to-close the keyboard fails on 6 of the 10 forms checked.** On two of them (Product form, and the picker's New Client form on the SE) the drag closes the **whole sheet and loses the typed input**. On the iPhone SE the keyboard also covers the main button on several forms.
3. **Onboarding wizard is still off-brand.** It uses indigo/purple, light blue and green instead of `Theme.Colors.brand`, plus low-contrast payment-term options.

| Result | Fix list #1–#17 |
|---|---|
| PASS | **14** (1, 2, 3, 4, 6, 7, 8, 9, 11, 13, 14, 15, 16, 17) |
| PARTIAL | **2** (5, 10) |
| FAIL | **1** (12) |

| Area | Result |
|---|---|
| A. Splash | Animation, dark mode, Reduce Motion, iPad and landing screens are good. The hand-over from the launch screen **fails** (same root cause as #12). On the SE, the first launch after install cut straight to Welcome. |
| B. Design system | Good on the main tabs, invoice form and paywall quiz. **Major:** wizard colours, AX5 layout breaks, `$` shown for EUR on client detail. Minor and polish items in §3 and §4. |
| C. Keyboard | **PASS:** it never opens by itself (all forms). **FAIL:** drag-to-close on 6 of 10 forms. **SE squeeze:** the keyboard covers Continue / Create Account / Save & Select. |

Also new: the Home revenue card says **"USD" for a EUR profile** when there are no invoices (cause found, §3 F-13).

---

## 2. Fix list table

| # | Result | Note | Screenshot |
|---|---|---|---|
| 1 | PASS | Swipes starting on an option on the category, trade, volume, goal and heard pages never changed the answer and never auto-advanced. Checked via `selected=true` in the view hierarchy, with and without an existing answer. Run at default text size only (not at AX5). | B02, B04, B05, B06, B08, B11, B12, B14 |
| 2 | PASS | After saving + sending the first invoice and closing the paywall: Home shows 1/3 free invoices, Recent INV-00001 "Sent", €54 unpaid, and the "Create your first invoice" card is gone. No contradicting numbers. | G01_home_after_first_invoice, G01_home_light/dark |
| 3 | PASS | Wizard step 3 has EUR, 21% and **14 Days** preselected, and a 14-day option exists. The New Invoice due date is +14 days (21 Dec → 4 Jan 2027). Checked on the Pro (NL region) **and** the SE (`nl_NL`). Invoice language still defaults to English (that's open item #20, not part of #3). | D07_wizard_step3_light/dark, K24_se_wizard3, K30_se_new_invoice |
| 4 | PASS | "Other" is last on the trade page. The result page reads "Your plumber invoice is ready" with no raw `{…}` tokens (Pro and SE). Choosing "Other" itself was not tested. | B03_trade_light, B15_result_light, K10_se_result |
| 5 | PARTIAL | Register subtitle ("Create your account to send your first invoice"), result text and the dashboard empty state ("Pick a client, add your items, send.") are clean. **Left in the app:** two local notification texts, `Core/NotificationManager.swift:42` "It takes 30 seconds…" and `:82` "…Takes 30 seconds." **Outside the app:** the RevenueCat trial paywall says "Professional invoices **in seconds**" (Gin/RevenueCat dashboard). | C01_register_light, K36_se_home_new_user_light, F01_trial_paywall_light |
| 6 | PASS | The Login sheet has a close X (top-right), checked on the SE. Note: the Register sheet's X is top-left, which is inconsistent (§4). | K01_se_login_sheet_light/dark |
| 7 | PASS | No message with 5 of 14 characters typed. "Passwords don't match" appears at full length when wrong. It disappears and the button enables when the passwords match. | C05, C06, C07 |
| 8 | PASS | Hidden on Welcome and Result. Counts "Step 1 of 5" → 5 of 5 over the question pages only. The total never jumped (Pro and SE). | B01, B03, B15, K03, K08 |
| 9 | PASS | Goal page element bounds are identical before and after the Continue bar appears. | B09_goal_light, B10_goal_one_picked |
| 10 | PARTIAL | Onboarding Continue and the invoice "Preview & Save" now have a soft fade. **Still a grey band:** Business Profile "Save Changes" when the keyboard is up. Also an empty grey strip above the keyboard in the client inline edit form, and a grey bottom strip (where the hidden tab bar was) on Send Feedback and My Submissions. | B10, E01, H06, H07b, H14, I03_send_feedback_light, I04_my_submissions_light |
| 11 | PASS | Dark mode: the back chevron and empty progress segments are clearly visible. | B15_result_dark, B16–B19 *_dark |
| 12 | **FAIL** | The launch screen is plain white (dark: black) with no logo, on Pro, SE and iPad. See F-01. | A1a_launchscreen_light_white, A2a_launchscreen_dark_black, A4c, A4d |
| 13 | PASS | "Your business name" fits on one line on the Pro and the SE (not cut off). | D01_wizard_step1_light, K17_se_wizard1 |
| 14 | PASS (note) | The payment terms field shows 2 lines. With longer text it scrolls inside the field and the first line goes out of view, so the start of the text is hidden. | E02, E03 |
| 15 | PASS | No prompt over the preview after save. The notification prompt appeared only after Share → Copy (first successful share). Answered "Don't Allow"; the status changed to Sent. | E16, E17_*, E19b, E20 |
| 16 | PASS | Picker → New Client: no "No clients found" underneath, and the phone placeholder is "06 12345678" (Pro NL region and SE `nl_NL`). Note: Business Profile and the client edit form use "+31 6 1234 5678", which is inconsistent (§4). | E07_new_client_form_light/dark, K32_se_new_client_form |
| 17 | PASS (note) | A new user's Home (SE, after cancelling the first-invoice form) shows the "No invoices yet" empty state and no red stats. Note: right after the **first send**, the Collection card shows a red "0% paid" (G01). That is correct data, but harsh for an invoice sent a minute ago. Consider neutral styling until the due date. | K36_se_home_new_user_light/dark, G01_home_after_first_invoice |

---

## 3. Findings

Severity: **critical** = blocks a core task · **major** = clearly wrong or loses data · **minor** = noticeable, has a workaround · **polish** = visual nit.

### Splash

**F-01 · major · The launch screen has no logo, so the splash doesn't hand over seamlessly (#12, A1)**
- Steps: cold-launch the app (logged in or out).
- Expected: the launch screen shows the logo where the animated splash starts, so there's no visible change.
- Actual: plain white (dark: black) screen with no logo. On this Mac it lasted roughly 1–7 s, depending on load (the Mac was under heavy load, so treat the duration as rough). Then the splash fades the logo in from nothing: blue glow, shine, "Invoicor" + tagline, hold, fade out. A brief empty frame follows, then Welcome/Home fades in with the logo at a slightly different height.
- Device: Pro, SE, iPad, light and dark.
- Screenshots: A1a_launchscreen_light_white, A1b_splash_light_peak, A1c_splash_dark_sequence, A2a_launchscreen_dark_black, A4c_splash_se_relaunch_sequence, A4d_splash_ipad_sequence.
- Cause: `invoicor/invoicor-Info.plist:32` has a nested `UILaunchScreen → UILaunchScreen → UIColorName AccentColor`, and there is no `UILaunchStoryboardName`. So `LaunchScreen.storyboard` (which has `AppLogo` on systemBackground) is compiled but never used. The nested key also means the launch colour isn't applied.
- Suggested fix: set `UILaunchStoryboardName = LaunchScreen` (and remove the `UILaunchScreen` dict), **or** flatten it to `UILaunchScreen → { UIImageName: AppLogo, UIColorName: <bg> }`. Then make the splash's first frame match it exactly: same logo size/position, fully visible, no fade-in.

**F-02 · minor · SE: on the first launch after install, the splash cut straight to Welcome (A4)**
- Steps: fresh install on the SE, launch.
- Actual: white launch screen, the logo fades in, then a hard cut to Welcome (no glow, no wordmark, no fade; the logo jumps). On a later relaunch the full animation played correctly (A4c). Seen once; might be load-related.
- Device: SE, light. Screenshots: A4a_splash_se_sequence, A4c_splash_se_relaunch_sequence.

**F-03 · polish · Splash details**
- The tagline "Professional invoicing made simple" is very faint and small (A1b, A2b).
- The logo is a few points higher or lower on Welcome than on the splash, so it visibly moves (A1c, A4d).

Passing splash checks: dark mode (soft navy glow, readable, A2b). **Reduce Motion** (logo and wordmark just fade in place, no movement, A3_reduce_motion_sequence). **iPad** (logo and wordmark centred, no overlap, A4d). **Landing** (logged out → Welcome, A0_now; logged in → Home, A5_logged_in_cold_launch, K37).

### Keyboard

Never opens by itself: **PASS** on wizard steps 1–3, Register, New Invoice, Add Item, client picker, Product form and Client form.

Drag-to-close per form:

| Form | Pro | SE | Notes / screenshots |
|---|---|---|---|
| Wizard step 1 | FAIL | FAIL | No ScrollView, so a drag does nothing. Return closes it. D02, D03, D03b, K18, K19 |
| Wizard step 2 | PASS | PASS | D05, D06, K21, K22 |
| Wizard step 3 | PASS | PASS | Custom rate needs **two taps** to open the keypad (F-09). D08b, D09c, K27, K28 |
| Register (email) | – | n/a | SE: the keyboard covers Confirm Password and Create Account (F-07). K13 |
| New Invoice | PASS | – | The Preview & Save bar covers the focused field (F-08). E02, E03 |
| Add Item | PASS (note) | – | A short drag fails; a long drag ending in the keyboard works. The decimal pad covers "Add Item" (no Done key). E13, E14, E14b |
| Client picker, search (no clients) | FAIL | – | The drag closes the **whole picker sheet**. E05, E06 |
| Picker → New Client form | FAIL | FAIL | Pro: the keyboard stays. SE: the drag closed the whole sheet and the typed phone number was lost (F-05). E08, E09, E09b, K33, K34 |
| Business Profile | FAIL | – | Two drags, the keyboard stays, despite `.scrollDismissesKeyboard(.interactively)` (`BusinessProfileScreen.swift:417`). H06, H07, H07b, H07c |
| Product form | FAIL | – | The drag closes the **whole sheet** and the typed name ("Labour per hour") is lost. Happened twice, from the top and mid-form (F-04). H10, H11, H11b |
| Client inline edit | FAIL | – | The content scrolls but the keyboard stays. H14, H15 |

**F-04 · major · Product form: a drag closes the sheet and loses the input**
- Steps: Library → Products → add → type a name → drag down on the form to close the keyboard.
- Expected: the keyboard closes and the form stays.
- Actual: the whole sheet is dismissed and the typed name is gone (2 of 2 attempts).
- Device: Pro, light, Large. Screenshots: H10_product_form_keyboard, H11_product_form_after_drag, H11b_product_form_after_middrag.
- Suggested fix: `ProductFormSheet.swift` already has `.scrollDismissesKeyboard(.interactively)` (line 65). Make sure the content is a scrolling `ScrollView` that can absorb the drag (its content must be taller than the sheet or use `.scrollBounceBehavior(.always)`). Add `.interactiveDismissDisabled(hasUnsavedChanges)` so a stray drag can never throw input away.

**F-05 · major · Picker → New Client form: keyboard issues (worst on the SE)**
- Steps: New Invoice → Select Client → New Client → tap Phone → type.
- Actual (SE): the phone pad covers "Save & Select" and has no Return/Done key. A downward drag dismissed the **whole picker**, losing the typed number (K33 → K34). Pro: the drag does nothing (E09). On both, the search field slides up under the "Cancel / Select Client" header and overlaps it (E08, K33).
- Device: SE `nl_NL` and Pro, light, Large.
- Suggested fix: in `ClientPickerSheet.swift`, put the search field + `newClientForm` in a `ScrollView` with `.scrollDismissesKeyboard(.interactively)` (today only the client list has it, line 83). Add a keyboard toolbar "Done" for the phone pad, and `.interactiveDismissDisabled` while the form has text.

**F-06 · minor · Wizard step 1: no drag-to-close, and Continue is hidden on the SE**
- Steps: wizard step 1 → tap the company name field.
- Actual: drag does nothing (no ScrollView). On the SE the keyboard covers the Continue button except for a thin blue strip. Return closes the keyboard (it doesn't move to "Your Name").
- Device: Pro + SE. Screenshots: D03b, K18, K19.
- Suggested fix: `BusinessWizard.swift` step 1 → wrap it in a `ScrollView` like steps 2/3 (lines 386 / 502) with `.scrollDismissesKeyboard(.interactively)`. Make Return go to the next field (`.onSubmit` + `@FocusState`).

**F-07 · minor · Register on the SE: the keyboard covers Confirm Password and Create Account (#26 open)**
- Steps: SE → Register → Continue with Email → tap Email.
- Actual: Confirm Password sits at the keyboard's top edge and Create Account is under the keyboard. The form can't scroll further, and taps on the confirm field land on the keyboard. Return closes the keyboard (doesn't go to the next field). The floating X overlaps the title/subtitle when scrolled (also on the Pro, C03).
- Device: SE, light. Screenshot: K13_se_register_keyboard.
- Suggested fix: let the scroll content extend under the keyboard (no `.ignoresSafeArea(.keyboard)` on the scroll content), and use Return → next field → submit. The X needs a background, or the content should start below it (tier-3 #26).

**F-08 · minor · New Invoice: the floating "Preview & Save" bar covers the focused Payment Terms field**
- Steps: New Invoice → scroll down → tap Payment Terms.
- Actual: the field you are typing in sits behind the floating bar. On the SE the bar also covers that field when the keyboard is closed, until you scroll.
- Device: Pro, light, Large. Screenshot: E02_payment_terms_long_keyboard.
- Suggested fix: `CreateInvoiceScreen.swift`: hide the floating bar while a field is focused, or add bottom content inset equal to the bar height.

**F-09 · minor · Wizard step 3: the Custom rate field needs two taps**
- Steps: wizard step 3 → tap "Custom rate".
- Actual: the first tap does nothing. The decimal pad opens on the second tap (reproduced on Pro and SE). The pad has no Done key; drag works.
- Screenshots: K25_se_wizard3_keyboard (after 1st tap), K27_se_wizard3_keyboard_2nd_tap, D08b.
- Suggested fix: `BusinessWizard.swift` custom-rate field: probably a tap gesture on the row is eating the first tap. Use `.focused()` + `.contentShape` on the row so one tap focuses it.

**F-10 · minor · Business Profile and client inline edit: drag doesn't close the keyboard**
- See the table above. Business Profile has the modifier but the drag still doesn't work, so check that the content is actually a scrolling ScrollView. With the keyboard up, Business Profile also shows the grey "Save Changes" band (#10).
- Screenshots: H06, H07b, H07c, H14, H15.

### Design system

**F-11 · major · Onboarding wizard ignores the brand colour**
- Screens: wizard steps 1–3, light and dark.
- Expected: brand blue (`Theme.Colors.brand` / `brandSoft`) for icons, selection and filled states, per the fix-list rule.
- Actual:
  - Step 1: indigo/purple building icon and ring, purple field icons and filled-field border, lavender background blob (D01).
  - Step 2: light-blue icon (D04).
  - Step 3: **purple-gradient EUR chip**, **green 21% chip**, green seal icon (D07, K24).
- Code: `BusinessWizard.swift` lines 41, 300–309, 336/346 (`.indigo`), 392–396 (`Color.blue`), 508 (green), 568–574 (selected currency, indigo gradient), 605 (selected tax, green), 658–662 (payment terms, `Color.blue`), 738 (filled border uses `iconColor`).
- Suggested fix: replace all of these with `Theme.Colors.brand` / `brandSoft` / `stroke`. Use one selected style for chips (the same as onboarding question options).
- Screenshots: D01_wizard_step1_light/dark, D04_wizard_step2, D07_wizard_step3_light/dark, K24_se_wizard3.

**F-12 · major · Wizard step 3: unselected payment terms are hard to read**
- Actual: unselected options ("Immediate", "30 Days"…) are pale blue on a pale background. Weak in light mode, very poor in dark mode.
- Screenshots: D07_wizard_step3_light/dark, K24_se_wizard3.
- Likely cause: `BusinessWizard.swift:640–662` already uses `.secondary` / `.tertiary` for unselected rows, but inside a default-styled `Button` those hierarchical styles take the button's blue tint, so they render pale blue.
- Suggested fix: `.buttonStyle(.plain)` on the row (or explicit `Color.primary` / `Color.secondary`). Use `Theme.Colors.brand` only for the selected row's check and border (it currently uses `.blue`, lines 652, 658, 662).

**F-13 · minor (new) · Home revenue card shows "USD" for a EUR business**
- Steps: new NL user → wizard picks EUR → Home (no invoices yet).
- Expected: "EUR" (or €).
- Actual: the Revenue card label says **USD**, also after a relaunch. The business profile itself is saved with EUR (K39).
- Device: SE `nl_NL`, light and dark. Screenshots: K36_se_home_new_user_light/dark, K37_se_home_relaunch_usd, K39_se_profile_currency_eur.
- Cause: `HomeScreen.swift:121` falls back to `selectedProfile?.defaultCurrency ?? "USD"`, but `selectedProfileId` starts as `nil` ("all profiles", line 17), so `selectedProfile` is nil and the hard-coded "USD" wins whenever the period has no invoices.
- Suggested fix: fall back to the default profile's (or the only profile's) `defaultCurrency`, then `Locale.current.currency`.

**F-14 · major (known #19) · Currency and number formats are mixed**
- Client detail shows **"$0 / $54" for a EUR invoice** and an ISO date "2026-12-21" (H12_client_detail_light/dark).
- Home mixes "€54" and "EUR 54.45" (G01).
- Suggested fix: one shared currency formatter using the invoice's currency (tier-3 #19).

**F-15 · major · Largest text size (AX5) breaks layouts**
- Home: the period control splits words mid-word ("We|ek", "Qu|art|er") and "Collec-tion" is hyphenated (J01_ax5_home).
- New Invoice: the "Issue Date" label is squeezed into a one-letter-wide column, and "Preview & Save" is huge (J02, J03).
- Device: Pro, light, AX5.
- Suggested fix: at accessibility sizes (`dynamicTypeSize.isAccessibilitySize`) switch the period control to a Menu/Picker, and stack label + date vertically in the date rows (`ViewThatFits` or a VStack). Cap the button text with `.dynamicTypeSize(...DynamicTypeSize.accessibility2)`.

**F-16 · minor · Paywall quiz: the Pro tier icon is missing**
- The Pro card's icon circle is empty. `PaywallScreen.swift` `tierCard` uses `"rocket.fill"`, which renders nothing here (likely not an available SF Symbol). Also: Starter's description is centred while Pro's is left-aligned, and "You've outgrown Free" shows at only 1/3 used.
- Screenshots: I01_paywall_quiz_light/dark, I02_paywall_quiz_pro_selected.
- Suggested fix: use an existing symbol (e.g. `"bolt.fill"`, `"star.fill"`), align both descriptions the same way, and soften the headline when the limit isn't reached.

**F-17 · minor · Off-brand orange/amber accents left**
- Send Feedback: the selected "Feature" chip is orange/amber (I03_send_feedback_light/dark), so use `Theme.Colors.brand`.
- RevenueCat trial paywall: orange CTA and badges (F01_trial_paywall_light/dark). That's set in the RevenueCat dashboard (Gin), not iOS.

**F-18 · minor · "Sent" status pill has low contrast in dark mode**
- Invoices list, dark (H01_invoices_list_dark). Suggested fix: use a stronger tint or text colour from Theme for status pills in dark mode.

**F-19 · minor · Onboarding small-screen layout (SE)**
- Category page: the last row of cards ("Shop & products", "Something else") is cut off at the bottom, but it can be scrolled into view (K03_se_category, K04).
- When the page is scrolled, the title slides **under "Step 1 of 5"**, and the two texts overlap because the header has no background (K04_se_category_scrolled). Same on wizard step 2 ("Where are you based?" under the progress dots, K23).
- The two columns of cards have different heights and are staggered (K03). Tier-3 #21 / #27.
- Suggested fix: give the fixed header a background (`.background(.bar)` or the page colour) or clip the scroll content below it, and use equal-height cards in the grid.

**F-20 · polish · iPad welcome**
- "Get started" stretches across the full iPad width, and the headline says "…from your **iPhone**" on an iPad (L02_ipad_welcome).
- Suggested fix: cap button and content width (e.g. `.frame(maxWidth: 500)`), and make the copy device-neutral.

**F-21 · polish · Wizard fields have no focus state**
- The coloured border shows when a field has text, not when it has focus (`BusinessWizard.swift:738`). An empty focused field looks the same as an unfocused one (K23b).
- Suggested fix: border = `Theme.Colors.brand` when focused, `Theme.Colors.stroke` otherwise.

### Not tested / couldn't test
- **"3 invoices on us"** screen: can't be reached with the current config (`AppConfig.onboardingPaywallPosition = .afterFirstInvoice`; it only shows for `.beforeFirstInvoice`).
- **Chart "previous period" bars**: no paid revenue on the test accounts, so the faint compare bars couldn't be judged.
- **Review prompt**: not reached.
- **Help & FAQ**: opens invoicor.com/help in Safari (outside the app), not reviewed.
- **#1 at AX5**: swipe test only at default text size.
- **Choosing "Other"** on the trade page (#4): not chosen.
- The temporary SE and iPad had no visible Simulator window (Simulator.app couldn't be opened on this Mac). The Dev Sim was visible throughout.

---

## 4. Design consistency notes

- **Brand colour:** the main tabs, invoice form, paywall quiz, Settings icons and the "DEFAULT" badge (H04, fine in light and dark) all use brand blue. The **wizard** (indigo/blue/green), the **feedback chip** (amber) and the **RevenueCat paywall** (orange) are the leftovers.
- **App logo vs brand:** the logo and splash are orange-red, while every CTA is blue. Not a bug, but worth a deliberate decision, since the splash and welcome page put the two side by side.
- **Avatar colours:** business "QL" is green and client "TB" is magenta (H02, H04). They're random per name, not from Theme. Consider brand-tinted avatars.
- **Selected states differ:** onboarding options (blue border + soft blue), wizard currency (purple gradient), wizard tax (green), wizard payment terms (light blue), feedback chip (amber). Pick one selected style.
- **Close buttons:** Register has its X top-left, while Login has it top-right (K01 vs C01). Sheets elsewhere use a text "Cancel" (picker, New Invoice).
- **Tab titles at different heights:** Settings' large title sits at the top (y≈28 pt on the SE), while Dashboard/Library sit at y≈77 pt with an empty band above (H03 vs G01/H02).
- **Question titles:** the goal page title ("What matters most to you?") uses a bigger font than the other question titles (B09 vs B07/B13). "Saving time" loses its icon background when selected. The trade page's "Other" card has an icon while the other cards are text-only (#27).
- **Phone placeholders:** "06 12345678" in the picker, but "+31 6 1234 5678" in Business Profile and the client edit form.
- **Grey bands behind bottom areas:** Business Profile "Save Changes" (keyboard up), client inline edit, Send Feedback / My Submissions bottom strip (#10).
- **Return key behaviour:** Return closes the keyboard everywhere checked (Register, wizard), instead of moving to the next field.

---

## Test notes

- **Test accounts (production API):** `test+sim6@invoicor.com` (Pro run) and `test+sim7@invoicor.com` (SE run). Passwords are kept only in the tester's local scratchpad, not in this report or the screenshots.
- **Data created:**
  - sim6: profile "QA Loodgieter Sim6" (Utrecht), client "Testklant BV", INV-00001 (Call-out fee €45 + 21% = €54.45, status Sent). Its payment terms text got mangled while testing the field ("…within 14  by bank transfer to NL00 BANK 0123 4567 89days").
  - sim7: profile "QA Schilder Sim7" (Utrecht, EUR), no clients, no invoices.
- **No purchases.** The paywalls were only viewed and closed.
- **Apple/Google sign-in not used.** Once, a coordinate tap on the Register sheet hit "Continue with Google" after the layout shifted. The system prompt "invoicor Wants to Use accounts.google.com" appeared and was **cancelled**, so no Google sign-in happened.
- The Dev Sim was reset to light mode, Large text and Reduce Motion off. The temporary SE and iPad were deleted.
