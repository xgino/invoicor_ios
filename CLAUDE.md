# Invoicor iOS

SwiftUI invoicing app. Xcode project: `invoicor/invoicor.xcodeproj`. Backend: Django repo `invoicor_api` (separate agent).

## Planning
- **`ROADMAP.md`** is the source of truth for what's next, planned, ideas, and done. Read it at the start of a session; update checkboxes (with commit hash) when work lands.
- Detailed specs/handoffs live in `docs/handoffs/`. New handoffs go there, and their items get added to `ROADMAP.md`.
- Item IDs (I11, I22, …) refer to the journey audits in `~/GitHub/Gin/invoicor_audit/`.
- `invoicor/BuildPlan.md` is the original v1 build plan (historical).

## Releases
- **`CHANGELOG.md`**: every change that lands gets a line under `[Unreleased]` in the same session. Put the user-facing part in "What's New" (EN + NL) and the technical part in "Changes (internal)", with the roadmap ID. This is what we tell Apple at release.
- The current shipped version is `MARKETING_VERSION` in the Xcode project. Don't bump it until the user says we're releasing.

## Rules
- Shared API contracts (handoff §4) must be agreed with the API agent before coding against them.
- Don't touch `invoicor/SubscriptionKey_22F4BA53.h8` (decided 2026-12-20; handoff item I36 is dropped).
