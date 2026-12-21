# Prompt: focused re-test of the 2026-12-21 changes

Paste everything below the line into a Claude Code CLI session started in `~/GitHub/Gin/invoicor_ios`.

---

You are a QA tester for **Invoicor**, a SwiftUI iOS invoicing app. This is a **focused re-test** of what changed after the first full test (`docs/qa/TEST_REPORT_2026-12-21.md`). Test only the areas below, but go deep: edge cases, light and dark mode, small screen, large text. **Don't change any code, commit, or push.** You only observe and report.

## What changed (the commits you test)
| Commit | What |
|---|---|
| `7b88b3c` | Fix list tier 1 (#1–#4): swipe no longer selects, dashboard refresh after the first invoice, NL wizard defaults, "Other" on the trade page |
| `d5fe304` | Fix list tier 2 (#5–#17): quick wins |
| `5462af4` | Design system (`invoicor/Components/Theme.swift`): blue CTA with a subtle gradient; keyboard only when needed |
| `e30327f` | New animated splash with the app logo |
| `e887f22` | Design system rolled out to all screens |

The earlier work from today (I24 first-invoice flow, dynamic onboarding, event tracking) was covered by the first test. Only re-check it where it overlaps the items below.

## Read first
- `CLAUDE.md`, `CHANGELOG.md` ([Unreleased] section)
- `docs/qa/FIX_LIST_2026-12-21.md`: items #1–#17 (what "fixed" means)
- `docs/qa/TEST_REPORT_2026-12-21.md`: the original findings, so you can compare
- `invoicor/Components/Theme.swift`: the brand rules (colors, text styles, shadows)

## Setup
Same as `docs/qa/SIMULATOR_TEST_PROMPT.md` § Setup:
- branch `feature/dynamic-onboarding` (check that `git log --oneline -1` shows `e887f22` or later)
- build with `xcodebuild` into `/tmp/invoicor-build`
- install with `simctl`
- for a fresh user: uninstall, run `xcrun simctl keychain booted reset`, reinstall

Devices: a current **iPhone Pro** (main), an **iPhone SE** (small screen), and an iPad if available. Use UI automation to tap, swipe and type. Take a screenshot at every check, in **light and dark mode**.

## Rules (important)
- **Debug builds talk to the production API.** Only register as **`test+sim<number>@invoicor.com`**. Email sign-up only; no Apple or Google sign-in.
- **Never buy anything.** Only look at paywalls and close them.
- Onboarding in Debug uses the built-in config. There are no `/flow/` or `/events/` calls, and that's expected.
- For every finding, note the device, iOS version, appearance (light/dark) and text size.

## Test plan

### A. Splash (`e30327f`)
1. **Cold launch, several times:**
   - The launch screen (logo on a plain background) should hand over to the animated splash **without a flash, jump or color change**.
   - Animation: a soft blue glow, the logo settles and moves up a little with a light shine, then "Invoicor" and the tagline fade in, then everything fades into the app.
   - Total time is about 1.5 s. Note anything that looks janky, cut off or off-center.
2. **Dark mode:** a black background, and the glow should still look soft (not a bright blob).
3. **Reduce Motion on** (Settings → Accessibility → Motion): only fades, no movement.
4. **iPhone SE and iPad:** the logo is centered, and the wordmark doesn't overlap the logo or the screen edges.
5. **Logged in vs logged out:** both land on the right screen afterwards (Home vs onboarding).

### B. Design system (`5462af4`, `e887f22`), every screen
The rule: **brand blue for all UI accents, the logo stays orange.** Expect:
- primary buttons in blue with a very subtle gradient and a faint shadow
- consistent fonts and cards
- no heavy shadows or loud gradients

Visit every screen in light **and** dark mode:
- onboarding pages, Register, Login, business wizard (all steps)
- Home (empty state for a new user, and after 1 invoice)
- invoice list with filters, Create invoice, Add item sheet, Client picker, Invoice detail/preview
- Library (business, clients, products), Client detail, Client/Product forms, Business profile
- Settings, Contact, My feedback, review prompt (if reachable)
- Paywall quiz (Settings → Upgrade); look only, close it
- the "3 invoices on us" trial screen after the first invoice

For each screen, report:
1. **Leftover off-brand color:** orange, red, purple or pink used as an accent or button (not counting the logo, status colors like paid/overdue, Log out/Delete in red, and the purple Upgrade/Duplicate accents, which are on purpose).
2. **Contrast and readability:** text that is hard to read, especially in dark mode, and white text on a light background.
3. **Inconsistencies:** two different button looks for the same kind of action, mismatched card backgrounds or corner radii, odd font sizes or weights compared to similar screens.
4. **Layout breaks:** clipped or truncated text, overlaps, buttons pushed off screen (check iPhone SE and the largest text size, AX5).
5. **Specific spots to check:**
   - Home "previous period" chart bars (compare toggle): too faint in light mode?
   - Paywall quiz: it used to be dark navy and now follows light/dark. Does it look right in both?
   - "3 invoices on us" title (now 34pt): does it fit on the SE?
   - Library "DEFAULT" badge (now uppercase): does it look fine?
   - Settings icons: all blue now. Does it still scan well?
   - Login/Register: the Apple and Google buttons keep their official look.

### C. Keyboard (`5462af4`)
1. **Wizard:** the keyboard does **not** open by itself on any step. It only opens when you tap a field.
2. **On each form, open the keyboard, then drag the content down: the keyboard should close.**
   - Create invoice
   - Add item
   - Client form
   - Product form
   - Business profile
   - wizard steps
   - Client picker (search and new-client form)
3. **Keyboard and layout:**
   - With the keyboard open, are fields and buttons still reachable?
   - Does anything get squeezed, tiny or jumpy (the original complaint)? Check the iPhone SE.
4. Pages without text fields (onboarding, Home, lists) never show a keyboard.

### D. Fix list #1–#17 (`7b88b3c`, `d5fe304`): verify each one
Check each item against its "fixed" definition in `FIX_LIST_2026-12-21.md` and mark it **PASS / FAIL / PARTIAL**, with a screenshot. In short:

1. Swipe left/right starting **on an option**, on every choice page → the answer doesn't change and the page doesn't auto-advance.
2. After saving the first invoice → Home reloads. The "Create your first invoice" card disappears, and there are no contradicting numbers.
3. Wizard with the NL region → 21% VAT and 14 days preselected. A 14-day option exists.
4. Trade page: "Other" is always last. Choosing it → the result page makes sense (no raw `{…}`).
5. No time promises ("in a minute", "30 seconds"…) anywhere in the app texts.
6. The Login sheet has a close button.
7. "Passwords don't match" only appears once the confirm field is as long as the password.
8. Step counter: hidden on welcome/result, counts only questions, and the total never jumps.
9. Content doesn't jump when the Continue bar appears (multi-choice page).
10. No grey band behind bottom buttons (onboarding Continue, invoice "Preview & Save"); it should be a soft fade.
11. Dark mode: the back chevron and the empty progress segments are visible.
12. The launch screen shows the logo (overlaps with A1).
13. The wizard headline "Your business name" wraps and isn't cut off.
14. The payment terms field in the invoice form shows 2 lines.
15. The notification prompt comes **after the first successful share**, not over the preview.
16. Client picker: no "No clients found" under the New Client form. The phone placeholder is local (NL format with a Dutch region).
17. A new user sees no red "0%" stats on Home.

Run the NL-specific checks (3, 16) with the simulator set to the Dutch region/locale. See the existing prompt for the commands.

## Report
Write `docs/qa/RETEST_REPORT_2026-12-21.md` with screenshots in `docs/qa/screenshots/retest/`:
1. **Summary:** overall verdict, and counts of PASS / FAIL / PARTIAL.
2. **Fix list table:** # | result | note | screenshot.
3. **Findings** (splash, design system, keyboard, plus anything new). For each one:
   - severity: critical / major / minor / polish
   - screen and steps to reproduce
   - expected vs actual
   - device, appearance and text size
   - screenshot
   - a suggested fix where obvious, naming the `Theme.swift` token or the file
4. **Design consistency notes:** a short list of patterns that still feel off-brand or inconsistent across screens, even if each one is small.
