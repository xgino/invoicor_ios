# Prompt: full simulator test of the Invoicor iOS app

Paste everything below the line into a Claude Code CLI session started in `~/GitHub/Gin/invoicor_ios`.

---

You are a QA tester for **Invoicor**, a SwiftUI iOS invoicing app. Your job: build the app, run it in the iOS Simulator, go through the test plan below as a real new user would, and write a report. **Don't change any code, commit, or push.** You only observe and report.

## Context to read first (5 minutes)
- `CLAUDE.md`: project rules
- `ROADMAP.md`: the items (I-ids and N-ids) your findings map to
- `CHANGELOG.md`: what changed in the branch you test
- `docs/handoffs/ONBOARDING_FLOW_API_2026-12-21.md` §5: how the dynamic onboarding should behave

## Setup
1. **Branch:** `git checkout feature/dynamic-onboarding` (contains 1.6.7 + the 1.7.0 dynamic onboarding work). Confirm with `git log --oneline -5`.
2. **Simulators:** `xcrun simctl list devices available`. Use a current iPhone Pro (main runs), plus an **iPhone SE** (small screen) and an **iPad** if available.
3. **Build and install:**
   ```
   xcodebuild -project invoicor/invoicor.xcodeproj -scheme invoicor \
     -destination 'platform=iOS Simulator,name=<device>' -derivedDataPath /tmp/invoicor-build build
   ```
   - Find the `.app` under `/tmp/invoicor-build/Build/Products/Debug-iphonesimulator/`.
   - Get its bundle id from its `Info.plist`.
   - Install: `xcrun simctl install booted <app>`. Launch: `xcrun simctl launch booted <bundle id>`.
4. **Interacting:** use whatever UI automation is available (XcodeBuildMCP, `idb`, `axe`, or similar) to tap, swipe, type and read the screen. Take a screenshot at every important step with `xcrun simctl io booted screenshot <file>`. If you have no way to tap, stop and report that, rather than guessing.
5. **Fresh state before each new-user run:** uninstall the app, then run `xcrun simctl keychain booted reset` (the app keeps tokens and an install id in the Keychain), then reinstall.
6. **Dutch locale (for the amount tests):**
   ```
   xcrun simctl spawn booted defaults write -g AppleLanguages -array nl-NL
   xcrun simctl spawn booted defaults write -g AppleLocale nl_NL
   ```
   Then restart the simulator.

## Rules (important)
- **Debug builds talk to the production API** for accounts and invoices. Only register with emails of the form **`test+sim<number>@invoicor.com`**, which are excluded from the funnel numbers. Password: anything of 8 or more characters.
- **Never buy anything.** On a paywall, only look at it and close it.
- **Don't use Apple or Google sign-in.** Email only.
- **The onboarding content in Debug is the built-in copy of config v1.** `AppConfig.useLocalAPI` is false, so the app doesn't call `/flow/` or `/events/`. That's expected.
- Note the **simulator, iOS version and text size** for every finding.

## Test plan

### A. Dynamic onboarding (new, highest priority)
1. **First launch:** splash, then the welcome page shows a logo, title, text and a "Get started" button. Check the progress bar and "Step 1 of N".
2. **Category page:** 10 categories in a 2-column grid with icons. Does it fit without scrolling on the Pro? On the SE?
3. **Trade page:** tap "Construction & trades" → it moves on by itself (no button) to a trade page ("Which one fits best?"). Does "Step x of y" go up by 1 when the trade page appears?
4. **Back:** go back, choose "Something else" → there's no trade page and the count goes back down. Go back again and choose another category → the trade page shows that category's trades.
5. **Invoice volume:** 5 options, shown as a list. Moves on by itself.
6. **Main goal (multi choice, optional):** "Skip" is visible top right. Pick 1 → a Continue bar appears. Pick 2 → the remaining options are greyed out and can't be picked. Unpick one → they come back.
7. **How did you hear (optional, shuffled):** is "Something else" always last? Go back and forth: does the order stay the same? Relaunch from scratch: is the order different?
8. **Result page:**
   - After picking Plumber, the title says "Your plumber invoice is ready" with a template preview.
   - After "Something else", it says "Your invoice template is ready".
   - A raw `{…}` must never be visible.
9. **Swipe:** swipe left on an info page goes forward. Swipe left on an unanswered choice page does nothing. Swipe right goes back.
10. **"Create my account"** on the last page opens Register. Closing Register keeps you on the last page.
11. **"Log in"** (top right on page 1) opens the Login screen, not Register.
12. **Large text:** in Settings → Accessibility, set the largest text size (AX5). The grid should turn into a list, and nothing should be cut off.
13. **Dark mode:** check readability of every page.
14. **Airplane mode on first launch:** the onboarding should still appear. The built-in copy is used either way in Debug, so just confirm there's no hang or blank screen.
15. **VoiceOver spot check:** turn it on and check that the back button, options and progress have sensible labels.

### B. Registration → wizard → first invoice (1.6.7, item I24)
16. Register with email. Then the business wizard: how many pages, and can you swipe past the required company name?
17. After the wizard: does the app open **the invoice form directly** (expected), or the dashboard or a paywall (both wrong)?
18. The first invoice is **not yet prefilled** with the trade's sample items. That's build step 4, not done yet. Note what you see.
19. Create an invoice: pick or add a client, add an item, then "Preview & Save".
20. **Amounts in Dutch locale (I11, a known bug):** type `12,50` as the price. Does Add Item stay disabled without a message? Try `12.50` too. Also try a tax rate of `21,5`.
21. **Keyboard (I14/I34):** can you close the decimal keyboard? Is Add Item / Create Account hidden behind the keyboard?
22. **Share:** share the invoice as a PDF. Does the invoice become "Sent" afterwards? Is the PDF cut off with many items?
23. **Trial paywall after the first invoice:** close the create flow after saving. The trial paywall should appear **once**. Close it. Relaunch the app → it must **not** appear again (I23).
24. **Dashboard:** after the first invoice, does it show the invoice and the right "x/3 free invoices"? Before any invoice, is there a "Create your first invoice" card at the top?
25. **iPad (N6):** share an invoice on the iPad simulator. Does the app crash?

### C. Returning user (I22, N13)
26. Log out (Settings), then log in with the same test account. Does the business wizard show again (bug) or do you land in the app (correct)?
27. Log out, register a **second** new test account. Do you get the wizard (correct) or skip it (bug N13)?

### D. Rest of the app (smoke test, about 15 minutes)
28. Invoices list: search, filters, open an invoice, change its status, duplicate it.
29. Library: add a client and a product. Edit a business profile: does it open the right one (N14)?
30. Settings: plan/usage, invoice numbering, feedback form, legal links. **Don't delete the account.**
31. Any crash, frozen spinner, blank screen, untranslated or odd text, or layout overlap.

## Report
Write the report to `docs/qa/TEST_REPORT_<YYYY-MM-DD>.md` (don't commit it):
1. **Summary:** 5 lines. Overall state, the top 3 problems, and whether the onboarding works end to end.
2. **Environment:** branch and commit, simulators, iOS versions.
3. **Results table:**

   | # | Test | Result (✅ pass / ❌ fail / ⚠️ partly / ⏭️ skipped) | What happened | Severity (blocker/high/medium/low) | Roadmap id | Screenshot |
   |---|---|---|---|---|---|---|

4. **New issues not in the roadmap:** for each, give steps to reproduce, expected vs actual, and severity.
5. **UX notes:** anything confusing, slow or ugly, especially in onboarding (e.g. too many pages, unclear wording, layout that feels cramped or empty).
6. **What you couldn't test, and why.**

Save the screenshots in `docs/qa/screenshots/<date>/` and link them in the table. Be factual: write what you saw, not what you assume the code does.
