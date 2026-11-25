# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Morning Cup is a personal daily reading issue (7–10 minutes) for iOS 17+, built with SwiftUI. The README and user-facing copy are in Turkish. Scope and delivery order live in `docs/mvp-scope.md`.

## Commands

```bash
# Build
xcodebuild -project MorningCup.xcodeproj -scheme MorningCup -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -derivedDataPath build build

# All tests
xcodebuild test -project MorningCup.xcodeproj -scheme MorningCup -destination 'platform=iOS Simulator,name=iPhone 17'

# Single test class / method
xcodebuild test -project MorningCup.xcodeproj -scheme MorningCup -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MorningCupTests/IssueComposerTests

# Supabase (needs Docker)
supabase start -x studio,logflare,vector,imgproxy,edge-runtime,storage-api,realtime,mailpit,supavisor,postgres-meta
supabase test db

# Regenerate seed after editing MorningCup/Resources/ContentPool.json
python3 scripts/generate_seed.py > supabase/seed.sql
```

The Xcode project uses folder synchronization: files added under `MorningCup/`, `MorningCupWidget/` and `Common/` are compiled automatically, so do not edit `project.pbxproj` to add sources. `Common/` is compiled into both the app and the widget extension. `build/` is the local derived-data directory.

```bash
# Content pipeline (see README "İçerik hattı")
python3 scripts/collect_candidates.py
python3 scripts/check_content.py            # lint the bundled pool; --supabase for pending drafts
python3 scripts/check_readiness.py          # will every day in the next 7 get an issue? exit 1 if not (--language de|…|all)
scripts/editor.sh                           # editor panel (tools/editor) on 127.0.0.1:8787, uses Backend.plist
```

Daily content is drafted by Claude in chat (no Anthropic API key): read each source page for real, write rows in DB shape to `scripts/drafts/<day>-<lang>.json` (`{"language", "stories", "today_i_learned", "question_templates", "notes"}`), run them through `scripts/quality.py`, and calibrate `reading_seconds` to the approved pool (~75 words/min). The user imports the file with the editor panel's **Taslak içe aktar** button and approves there; never insert or approve content yourself.

## Architecture

**Content flow.** Content is authored once into a shared pool (`ContentPool`: stories typed as major / for-you / curiosity / culture, plus Today I Learned and daily questions, each with topic tags, sources and a status of `draft`, `approved` or `withdrawn`). Only `approved` content may ever be selected. `ContentPoolProvider` supplies the pool from Supabase (`get_daily_pool(p_day)` RPC) with a per-day on-device cache for offline use; without a backend config (and in tests) the bundled `Resources/ContentPool.json` is used.

**Issue selection.** `IssueComposer` (pure, deterministic) fills a fixed layout (2 major, 1 for-you, 1 curiosity, 1 culture, TIL, question) by scoring candidates on interest match, accumulated more/less-like-this feedback per tag, day-bound vs. evergreen, already-read demotion and tag diversity; ties break on a stable day+id hash. `IssueService` orchestrates it, and `DailyIssueStore` persists the day's issue as story **ids only** so editor corrections and withdrawals propagate into already-composed issues. If a slot has no approved content, no issue is produced and the "delayed" screen is shown; the app reports it once per day as an `issue_delayed` event, and `public.pool_readiness` (editor panel banner, `scripts/check_readiness.py`) warns editors about such days in advance. The slot rules there must match `IssueComposer.slots`. When composing, the composer also stores per-story `SelectionReasons` (derived only from score components that contributed) in the record; the reader's "Bu yazı neden karşımda?" sheet (`WhyThisStoryView`) shows them. Scoring is a weighted sum of named components (`ScoreBreakdown`, weights in `IssueComposer.Weights`) driven by interests (18 topics in 5 families; same-family topics count as neighbours), the onboarding `ReaderProfile` (motivation, news appetite, surprise level) and what the reader does. Behaviour is learned on-device by `InterestModel` (more/less feedback, saves, deep dives, read-through and quick skips from `InterestSignalStore`, decayed with a 21-day half-life counted in whole days so a day's issue is stable), topics shown in the last 3 days get a fatigue penalty, and readers without interests fall back to their motivation's topics. `docs/personalization.md` documents every weight and example readers; `docs/launch-gaps.md` lists what is missing for launch and how much content each tier needs (`python3 scripts/content_coverage.py --tier pilot|launch`). Approved content that fails a blocking `ContentQuality` rule is never selected. Changes to scoring must keep `IssueComposerTests`, `PersonalizationTests` and `ContentPoolTests` passing; the latter asserts every approved story is sourced and that every interest combination can yield a full 7–10 minute issue for a week.

**Content quality.** The same rules live in `Data/ContentQuality.swift`, `scripts/quality.py` (used by `draft_stories.py` and `check_content.py`) and the `*_approved_complete` constraints in `supabase/migrations`; change them together. `ContentPoolTests` requires the bundled approved pool to pass with no warnings.

**Languages.** The UI ships in 10 languages (tr source, en, de, fr, es, it, pt-BR, nl, ar, ja) via String Catalogs: `MorningCup/Resources/Localizable.xcstrings` and `MorningCupWidget/Localizable.xcstrings` (widget has its own bundle). User-facing text is either a SwiftUI literal (`Text("…")`, `Button("…")`) or `String(localized: "…")`; never pass a bare Turkish `String` to a view. Analytics/readiness names stay Turkish and unlocalized (`StoryKind.reportName`, `"Today I Learned"`, `"Günün sorusu"`). Brand phrases ("Good morning.", "Your cup is ready.", "Today’s Cup", "Today I learned", "Today’s curiosity", "Go Deeper") are marked do-not-translate. Use `.forward`/`.backward` SF Symbols so arrows flip in Arabic (RTL). `Common/AppLocale` is the single source of the app language (dates, uppercasing, content language); never hard-code `tr_TR`. Content is per language too: every story, TIL and question has a `language` (`public.content_language`, must equal `AppLocale.contentLanguages`, checked by `AppLocaleTests`), the app asks `get_daily_pool(p_day, p_language)` in its own language (pt-BR UI reads `pt` content), a language's empty slot is never filled from another language, and an issue record stores its language so switching language mid-day recomposes. Translations of new strings must be added to the catalog for all 9 languages; readiness, coverage and drafting are per language (`pool_readiness(p_language)`, editor panel language picker, `draft_stories.py --language`).

**Widget.** `MorningCupWidget/` is a WidgetKit extension that never touches the pool or backend: `AppModel.updateWidget()` writes a `WidgetSnapshot` (in `Common/`) to the `group.com.ebrarsismen.MorningCup` App Group and reloads the timeline when it changes. The widget links to `morningcup://today/continue`, which `AppModel.handle(_:)` turns into opening the reader. Entitlements and the extra Info.plist keys (URL scheme, NSExtension) are in `Config/`.

**Local state.** `AppModel` (App/) is the root observable object wiring the stores in `Data/` (preferences, reading progress, saved, feedback, event log). Finishing onboarding goes through `AppModel.completeOnboarding()`, which sends the answers as an `onboarding_completed` event (`OnboardingAnswers`, read by `analytics.onboarding_answers`).

**Morning reminder.** Local notifications only (no push). `ReminderSettings` (device-only, not synced) holds on/off and time (default 08:00); `AppModel.refreshReminders()` (on foreground and after finishing an issue) schedules the next 7 mornings individually via `MorningReminderPlanner`, skipping today once the issue is finished and the rest of a week whose free credits are spent; if the app is not opened for a week, reminders stop. `AppDelegate` is the notification delegate; tapping a reminder opens the Today tab (it never starts an issue or spends a credit). UI: Profile → `ReminderSection`, and a one-time offer on the end-of-issue screen. `EventLog` queues analytics events on-device and flushes them in batches via the `record_events` RPC, deduplicated and retried when offline.

**Membership.** `IssueAccessStore` enforces the free plan (3 new issues per Monday-started week): a credit is spent only when an issue is first started via `AppModel.beginReading`, reopening never spends one, an opened (or already started) issue never locks, and unused credits don't roll over. `SubscriptionStore` wraps StoreKit 2 (`com.ebrarsismen.MorningCup.premium.monthly` and `.premium.yearly` in one subscription group, both with a one-week free trial; `Plans` exposes them with trial eligibility and the yearly saving): it listens to `Transaction.updates` from launch, derives `isPremium` from `Transaction.currentEntitlements` (cached in UserDefaults for launch) and restores via `AppStore.sync()`. Purchases start from SwiftUI's `purchase` environment action in `PaywallView`. Local testing uses `MorningCupTests/MorningCup.storekit`, referenced from the scheme's Run action; the `SubscriptionStoreTests` suite is opt-in (`TEST_RUNNER_RUN_STOREKIT_TESTS=1`) because StoreKitTest needs the simulator's StoreKit service.

**Accounts.** Reading works anonymously; signing in with Apple (Profile → `AccountSection`) moves the Supabase session to that account (`SupabaseClient.signInWithApple`, `AuthSession.isAnonymous`). While signed in, `AppModel.syncAccount()` (on launch, foreground and background) merges the device with the account's `reader_state` row via `ReaderStateDocument.merged(with:)`: preferences, saved items and feedback go to the newest change (stores keep an `updatedAt` and apply synced data without touching it); read stories, free-quota unlocks and reading signals are unioned so switching devices never gives credits back; progress keeps the furthest page; the first issue of a day wins. Signing out syncs, then clears the device and restarts onboarding. Deleting the account (App Store rule 5.1.1(v)) re-authenticates with Apple for a fresh one-time `authorizationCode` (`AppleReauthentication`) and calls the `delete-account` Edge Function (`supabase/functions/delete-account`): it exchanges the code for an Apple token, revokes it, and only then deletes the auth user, which cascades to `reader_state` and events; if revocation fails nothing is deleted. There is deliberately no SQL path that deletes an account without revocation. The function needs the `APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` and `APPLE_BUNDLE_ID` secrets (`supabase secrets set …`, then `supabase functions deploy delete-account`).

**Backend (`supabase/`).** `Backend/SupabaseClient.swift` talks to Supabase using an anonymous session stored in the Keychain. The backend is optional at runtime: it is enabled only if `MorningCup/Resources/Backend.plist` exists (gitignored; copy `supabase/Backend.example.plist` and fill in `API_URL` / `PUBLISHABLE_KEY` from `supabase start`). Without it the app runs on the bundled pool and on-device events. Authorization is enforced in SQL (`migrations/`, tested in `supabase/tests/database`): readers see only approved, published content; only users in `editors` can approve or edit approved rows; the AI-draft service account can insert drafts but not approve; stories without sources cannot be approved; there are no deletes, only `withdrawn`. Events are write-only for users; analytics read from the `analytics.*` views.

**UI.** `Features/` holds one folder per flow (Onboarding → TodaysCup → Reader → EndOfIssue, plus GoDeeper, Saved, Membership (paywall) and Profile). Shared theme, components and font registration are in `Shared/`; Inter is bundled; headings use the system serif New York (semibold) via `Font.display`.
