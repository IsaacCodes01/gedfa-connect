# GEDFA Connect: notes for Claude Code

Flutter + Firebase app for the **Gomoa East District Football Association (GEDFA)** league in Ghana.
Built by Isaac (IT diploma student), step by step. Read `docs/ROADMAP.md` (what is done and what is next)
and `docs/DATA_MODEL.md` (every collection, field and rule) before changing anything.

## How Isaac works (follow this every time)

1. **One small step at a time** (like `2.10a`, `2.10b`). Never start the next step before Isaac says so.
2. **Mockup before code** for anything with new screens or layout. Describe or draw it first; when Isaac
   approves a mockup, the code must match it exactly. Mockups can be simple HTML files in `docs/mockups/`.
3. **Ask before guessing** when a football / GEDFA rule is unclear (fees, ages, squad sizes, who approves).
   Isaac asks GEDFA. Record answers in `docs/DATA_MODEL.md` and the roadmap log.
4. **Explain the code.** Isaac wants to understand it. After each step give him:
   - "How it works" in plain words (analogies are welcome, e.g. his kitchen: domain = recipe card,
     data = storeroom, presentation = the dining room)
   - which files changed and why (a short table)
   - the key code snippets, and a reading order
   - test steps he can do himself in the app
5. **Before every commit, run only the checks for what changed; never the full `flutter test` locally** (Isaac,
   23 Dec 2026: GitHub runs everything on every push, and he checks the ✅ before deploying). Show the results, and
   always say which checks were run and which were left to GitHub:

   | What changed | Local checks |
   |---|---|
   | Only `web/`, docs, pictures, mockups (no Dart) | No analyze or Dart tests; look at it in the browser (Playwright, e.g. WebKit as an iPhone 8) |
   | Any Dart code (a feature, shared widgets, theme, router, `pubspec`, a big step's last commit) | `flutter analyze` (0 issues) + **only the test files for what changed** (the tests of the widgets / screens / logic touched, and any new ones). Never all of `flutter test` |
   | `firestore.rules` / `storage.rules` | Also `cd test/rules && npm test` (and `npm run test:storage` when `storage.rules` changed; all pass), because rules are deployed by hand after it |

   Then commit. **The full suite runs on GitHub after every push** (`.github/workflows/checks.yml`: `flutter analyze`,
   all of `flutter test`, and the rules tests in the emulator: `firebase emulators:exec --only firestore,storage --project
   demo-gedfa-rules "cd test/rules && npm test && npm run test:storage"`; Flutter 3.44.2, Node 22, Java 25, no secrets). Isaac pushes and
   **checks the ✅ on GitHub (Actions tab, or the tick beside the commit) before any deploy**. A ❌ is fixed first.

   **The web app deploys to DEV by itself** (Isaac, 23 Dec 2026): the `deploy-web` job in `checks.yml` runs only on a
   push to `main` and only when both checks pass: `flutter build web --release --dart-define=USE_EMULATORS=false`, then
   `FirebaseExtended/action-hosting-deploy` (Hosting only, `gedfa-connect-dev`, channel `live`, key = the GitHub secret
   `FIREBASE_SERVICE_ACCOUNT_GEDFA_CONNECT_DEV`; never print or commit it). It never deploys rules and never production.
   So don't deploy Hosting to dev by hand after a push; a ❌ means nothing was deployed. Isaac does every push himself.
6. **Commit after each step** with a clear message, e.g.
   `feat(teams): change requests for name, short name, logo and competitions; 250 rules tests; docs v2.12`
7. **Deploy rules only after the tests pass** (locally, and the ✅ on GitHub), and only to the dev project:
   `firebase deploy --only firestore:rules` (and `storage` when `storage.rules` changed). Rules are **always by hand**
   (Isaac), never from GitHub. Ask Isaac first. Never deploy anything to production without him saying so.
8. Update `docs/ROADMAP.md` (tick the step, add a log line) and `docs/DATA_MODEL.md`
   (bump the version, add a change-log line) in the same commit.

## Security (never break these)

- **Never commit secrets**: `.env`, service-account JSON (anything with `"private_key"`), passwords.
  `google-services.json` / `firebase_options.dart` are client config and are OK in this public repo.
- **Every write must be allowed by `firestore.rules`** and covered by a test in
  `test/rules/firestore.test.js` (one test that succeeds and at least one that must fail).
  The app checking something is friendly; the rules are the real lock.
- Rules functions must be **defined before they are used** (above the `match` that uses them).
- Team admins only touch their own team (`isTeamAdminOf`). FA-only actions use `isFaAdmin()`.
  Chairman-only settings use the chairman check.
- Counters (`settings/playerCounter`, `settings/juvenileCounter`, `settings/receiptCounter`) move by
  exactly +1, inside the same transaction or batch as the write that uses them.

## Stack and structure

- Flutter 3.44 / Dart 3.12, Android + web from one codebase. Riverpod 3 (`StreamProvider`, `.family`,
  `Provider<AsyncValue>`), go_router (`StatefulShellRoute`; full-screen pages use
  `parentNavigatorKey: rootNavigatorKey`; query params via `state.uri.queryParameters`).
- Feature folders: `lib/features/<feature>/{domain, data, presentation, presentation/widgets}`.
  Paths in `lib/core/constants/firestore_paths.dart` and `storage_paths.dart`. Routes in `lib/app/routes.dart`.
- Firestore writes that belong together go in **one batch or transaction** (e.g. a write + its
  notification). Notifications are grouped: one doc per audience, kind, team and day
  (`NotificationWriter.forFaInBatch` / `forTeamInBatch`).
- On **web**, an exception thrown inside a Firestore transaction loses its type ("Something went
  wrong"). Check things the user must be told about BEFORE the transaction too.
- `Season` holds the live season from `settings/league` (League settings, 2.13d).
- **MD-fix (22 Dec 2026):** repositories get the database with **`sessionFirestore(ref)`** (`app_user_repository.dart`), never
  `ref.watch(firestoreProvider)`: it starts every live list again when someone signs in or out, so nothing the rules refused for
  the last person is reused. Screens never turn a read error into "No sheet saved": show `LoadProblemLine` / `ErrorView(onRetry:)`.
  Locked views (officials, opponent) open at `Fixture.lockedViewsAt` (lock + 1 min, `lockMargin`) and use `RelistenAtLock`
  (`team_sheets/presentation/widgets/locked_views.dart`). Who may see sheets / checks: `mayReadTeamSheet`, `mayReadPlayerCheck`
  (user read once), `formerOfficialIds`, `fixtures.sheetsLockedAt`.

## Dart / lint gotchas we hit before

- Use null-aware elements: `?value` in lists, `'key': ?value` in maps.
- `when` cannot be a pattern variable name. Put `<…>` in doc comments inside backticks.
- A local `bool` does not promote a nullable variable; check `x != null` directly or use a
  `final y = cond ? x : null;` local.
- In a `bottomNavigationBar`, wrap a centred button in `Center(heightFactor: 1, …)`;
  a plain `Center` / `ResponsiveCenter` fills the whole screen there.
- **Fonts are bundled** (`assets/fonts/`, 24 Dec 2026), never fetched (`allowRuntimeFetching = false`): a new `GoogleFonts` weight needs its
  file there. `test/flutter_test_config.dart` loads them before every test file. Before a commit run a test file **plain, as GitHub does**,
  not only with a screenshot option such as `MATCH_REPORT_OUT`.
- `file_picker ^13.3.0` (12.x clashes with `connectivity_plus`).
- **A button that shares a row** (in `Expanded` / `Flexible`) gets its label as `OneLine(Text(…))` (`core/widgets/one_line.dart`), so
  its words never stack on a narrow phone (Isaac, 12 Nov 2026); `BusyButton` does it itself. Test: `test/refresh_theme_test.dart`.
- The theme's Filled / Outlined buttons are **full-width** (`minimumSize: Size.fromHeight`). A button in a `Row` (not in
  `Expanded`) needs `style: …styleFrom(minimumSize: const Size(0, 40))`, or the row breaks on the web. Screen tests use
  `AppTheme.light()` / `dark()` so this is caught.

## Running it

- Emulators: `firebase emulators:start --import=./emulator-data --export-on-exit`
  (Auth 9099, Firestore 8080, Storage 9199, UI 4000). `USE_EMULATORS` is on in debug.
- App: `flutter run -d chrome` (quit with `q`). After the laptop sleeps, if saves say
  "taking too long", restart the emulators and the app first.
- Port 8080 busy: `netstat -ano | findstr :8080` then `taskkill /PID <pid> /F`.
- After a step, make sure no flutter test / analyze run is left running. If one was stopped
  partway, end its dart processes before finishing.

## Steps left (Isaac, 11 Nov 2026), in order

Build one at a time, mockup first where it says so; details are in `docs/ROADMAP.md` and `docs/DATA_MODEL.md`.

| # | Step | What it is | Mockup | Notes |
|---|------|------------|--------|-------|
| ✓ | **3.2** Lock and visibility | The FA views any team sheet; the opponent from the lock | — | Done 11 Nov 2026 |
| ✓ | **3.1e** Player suspensions | 3.1e1 suspend / lift, Suspended list, the club's rows and bell; 3.1e2 locked row on the sheet + moving a ban when a match is postponed; unique note icons | Approved | Done 11 Nov 2026. **Next: 3.5** |
| ✓ | **3.5** Match officials + referee Home | ✓ **3.5a** the FA appoints (`fixtureOfficials`, notes to `person:<uid>`); **3.5b** referee Home, Matches, bell, Can't make it (RD1–RD3); **3.5c** officials see **both sheets from the lock, with player IDs** (MC1) | **Approved** (`3.5-match-officials.html`; MC1 in `3.6-match-day-check.html`) | Done 12 Nov 2026 (3.5a–c). **Next: 3.3**. Clubs see officials 24 h before |
| ✓ | **3.3** Official sheet as a PDF | Both teams' sheets with player IDs, kits, officials, captains' signature lines; `pdf` / `printing`; **no QR code** (Isaac) | MC4 approved | Done 12 Nov 2026 (3.3, 3.3b team copy + photo kits). Web: `web/index.html` gives older Safari pdf.js legacy; if the preview fails the screen offers Open the PDF. Deploy after `flutter clean` (a stale build left out the printing web plugin). **Next: 3.6** |
| ✓ | **3.6** Player check (✓ 3.6a photos, ✓ 3.6b Check players, ✓ 3.6c FA's view + note; MC3 later) | "Check players": the **commissioner only** checks each face (big photo, number, ID): Matches / Doesn't match (note) / Absent; a mismatch is **recorded** for the FA and the report, not struck off (MC2, MC5) | MC2, MC5 approved | Photos via a separate locked-down copy, Storage rules too |
| ✓ | **M1, M2** Sending and loading states | Start-up screen, `LoadingView(message:)` / `SkeletonList` / `LoadingLine`, `BusyButton`, `SendingSheet.run` (`core/widgets/loading.dart`, `sending.dart`) | Approved (`m1-m2-loading-and-sending.html`) | Done 12 Nov 2026. New loading / save code must use these. **Next: Refresh (light)**. Full manual tests: `docs/TEST_PLAN.md` |
| ✓ | **Refresh (light)** (done 18 Dec 2026) | App icon from **GEDFA's logo** (`flutter_launcher_icons`), app name **"Gedfa Connect"**, splash (`flutter_native_splash`) + intro before "Get started", **modern colours and styling**, **tab icons** (audit below) | **Approved** (`refresh-light.html`, R1–R7) | Isaac: icon **B** (whole logo on deep blue), intro words as drawn, intro **once per phone**, app bar **N1** (solid navy + 4 px Ghana stripe; replaced A, Isaac 12 Nov 2026), Fixtures keeps `calendar_month`. ✓ **R-a** icon, name, splash (`assets/branding/`, `dart run flutter_launcher_icons`, `dart run flutter_native_splash:create`; that one rewrites `web/index.html`: keep the pdf.js script, keep S10's plain viewport line (`width=device-width, initial-scale=1, interactive-widget=resizes-content` since S11g; drop only the no-zoom one it adds), the 182 px `#splash img`, `#splash-ball` (rolling football) and S11a's `#splash-line` + its script (`window.gedfaLine`; its words = `startupLines`, checked by `test/startup_test.dart`), leave `ios/Runner/Info.plist` as it was). ✓ **R-a2** smooth start-up (`app/startup_gate.dart`: the router holds `/startup` until the gate opens, at least `startupMinimum` 2.5 s + fonts/pictures; `StartupView` grow / breathe / glide to `AuthScaffold.heroCenterY`; `fadeInPage` for the intro, Log in and the shells). ✓ **R-c** theme (navy bar N1 + 4 px stripe, cards, dialogs, sheets, chips, snack bars, web fade) and `OneLine` buttons. ✓ **R-d** tab icons (`material_symbols_icons`, `TabIcon` filled when selected, `SelectedTabMark` gold bar; 18 Dec 2026). ✓ **R-e1** repeated colours named in `AppColors` (366 swaps, no visible change; guard `test/colour_tokens_test.dart`: new UI colours go in `AppColors`, never typed in a screen). ✓ **R-e2** the one-offs named or merged; guard at 0 (18 Dec 2026). **Refresh (light) finished. Next: 3.3c.** ✓ **R-b** intro (`features/onboarding/`, `Routes.intro`, `introSeen` on the device, `signedOutRedirect`).  Don't `dart format` `router.dart` / `routes.dart` (it reflows the whole file) |
| 7a | **SO** Start-up, offline and More | ✓ **SO-a** offline start-up (remembered role → Home; 8 s then "No internet connection" / "Connection dropped" + Try again); **SO-b** logo stays 182 px (only moves up; Log in untouched) + light breathing (glow drawn once); **SO-c** More screen (B's grid + C's solid icons, profile P1 banner); then **MS-a/b/c** every screen More opens. ✓ SO-a, SO-b, SO-c, **MS-a** (My profile, Settings, About, Coming soon; referee More = 4 tiles; shared cards `settings/presentation/widgets/page_cards.dart`), **MS-b** (Team profile, Season fee; Ask and Edit one blue pill; MoMo Copy; About's PB1 `PoweredBySignature`, pictures in `assets/branding/powered_by_iqolabs_*.png`). ✓ **MS-c** (the FA's Announcements, Season fees, People and roles "N officials", League settings, Juvenile screening; `SummaryCard`, `FilterPills`, `TonePill`, `PageFab` in `page_cards.dart`). ✓ **MS-d** Help & contact (`help_screen.dart`, `settings/domain/help_contact.dart`; 8 chairman-only contact fields on `settings/league`, 466 rules tests; Isaac deploys the rules to dev). ✓ **S9** intro photos (P1: each photo fills the top, `IntroPage.photo` / `focus`, preloaded in `startup_screen.dart`). Next: 3.3c | **Approved** (`startup-offline-more.html`, S1–S4b; new mockups go in the same file) | Isaac, 20 Dec 2026: before 3.3c. After each step also list the touched files in reading order, explained simply |
| 7a2 | **MT** Modern tabs (FA and team) | **FA**: Fixtures, Players, Teams, the "No pending requests" empty picture, Competitions. **Team**: Squad, Fixtures (**Coming up and Played clearly different**), Profiles (+ a **search icon** in the player profiles app bar). **Team crest icon**: Isaac's `assets/images/football-club.png` (black on transparent, 512 px, tint it with `ImageIcon`) replaces the shield (`Icons.shield*` / `Symbols.shield*`, 19 uses in 16 files) **everywhere** for teams. Homes: only MT8 (More-style tiles; chart cards get a background, the charts' code untouched). Referee: leave as is. **Tab pictures**: `calendar.png` = every Fixtures tab, `passing.png` = FA Players, `resume.png` = team Profiles (names stay). Pictures as icons: `AppIcons` / `AppIcon` / `TeamCrestIcon` (`core/widgets/app_icon.dart`); a widget that draws an `IconData` it was given uses `AppIcon` | **Approved** (`modern-tabs.html`, MT1–MT8) | Isaac, 21 Dec 2026, one step at a time, before 3.3c: ✓ **MT-a** icons; ✓ **MT-b** FA Teams (shared: `floating_search.dart` = app-bar search, `empty_art.dart` = caught-up picture, `PillSwitch`, `EdgeCard`, `LineTitle`, `GlassFact` in `page_cards.dart`; `TeamLogo(square: true)`); ✓ **MT-c** FA Players (`DateBlock` shared in `screening/presentation/widgets/date_block.dart`, `PillSwitchOption.color`); ✓ **MT-d** FA Fixtures (`core/widgets/swipe_cards.dart` = `SwipeCards` + `LiveDot`, `fixtures/domain/league_glance.dart`, `widgets/match_card.dart` = `MatchCard` + `MatchdayHeading`; `FaFixturesScreen(now:)` for tests; the team Fixtures tab still uses `FixtureRow` until MT-j); ✓ **MT-e** Competitions (`CompetitionsScreen(now:)`, `DateBlock(colour:, line:)`); ✓ **MT-f** dropdowns (`FixtureList`, `MatchdayChoice` in `fixtures/domain/fixture_lists.dart`, `FixtureListDropdowns` in `widgets/list_dropdowns.dart`; a button's label size goes on the `Text`, never `styleFrom(textStyle:)`, which drops Poppins); ✓ **MT-g** results (`ResultCard(score:)`, `MatchResultScreen`, `Routes.adminMatchResult` / `teamMatchResult`; Phase 4 passes the approved score and builds the timeline, facts and officials on that page); ✓ **MT-h** notes to the rest of the league (`leaguePostponed` / `leagueCancelled`, `FixtureRepository.tellLeague` in its own batches after the save, `LeagueNote`; `targetId` up to 160; 468 rules tests, Isaac deploys); ✓ **MT-i** Squad (`SquadFilter` boxes on the summary card, `GlassFact.green` / `chosen`; new shared photo cards and `PlayerSection.code` squares in `position_rows.dart`, armbands on the Squad; test `team_squad_tab_test.dart` exports `pumpSquad`); ✓ **MT-j** team Fixtures (`widgets/next_match_hero.dart` = `NextMatchHero`, `KitMini`, `SeasonGlanceCard`; `MatchCard(tag:, status:)`; `KitPreview(socks: false)`; 📅 in the app bar replaces List \| Calendar); ✓ **MT-k** Profiles (MT7) + **search like a search engine** (Isaac: the names that match float on a white card under the box, a tap opens one; `FloatingSearchLayout(suggestions:)` with `SearchSuggestion`, `playerSuggestion`, `teamSuggestion`; every 🔍 passes them); ✓ **MT fixes** (Profiles Division \| Juvenile; hero cards bright in dark mode, `SummaryCard` has no `darkColors`; `SuspendedTeamsScreen`; `EmptyView` draws `EmptyArt` with `tick`, so every empty page has the picture; no match shows on the search card, `noMatchHint`); ✓ **MT-l** Homes (MT8: `GlanceTile` in the More look, `DashboardCard(wash:, corner:)`, `GhostBars`, `AccentTone.solid`). **MT finished; next 3.3c**. The bank pictures (`assets/images/banks/`) come **after** 3.3c |
| ✓ | **3.3c / 3.3d** PDF preview on the web (done 22 Dec 2026) | A browser on an iPhone / iPad (Safari, the home-screen bookmark) drew the preview page **white** (reproduced in WebKit with Playwright: pdf.js and the `printing` plugin draw the sheet; the picture never shows in Flutter there). ✓ **3.3d** (22 Dec 2026, Isaac): Safari shows the preview too: the page picture pdf.js draws goes in a normal web `<img>` (`widgets/web_page_image.dart` + `_io` / `_web`, `HtmlElementView.fromTagName` with `hitTestBehavior: transparent`, or taps on the page never reach Flutter), in `_SafariPreview` (scrolls; double-tap zooms, like the plugin). `sheetPreviewFor(isWeb:, platform:, userAgent:)`: iPhone / iPad (Flutter calls an iPad in Safari iOS) and Mac Safari get it; Android, Chrome and the store apps (native PDF tools, no pdf.js) keep the plugin's preview. "Your sheet is ready" only if the picture fails. Test Safari on the laptop: Playwright WebKit in the scratchpad (set `navigator.platform` to `iPhone`; its iPhone emulation says `Win32`). **3.3e open** (22 Dec 2026): a real iPhone 8 still drew a white page with 3.3d (laptop WebKit had shown the sheet: it misleads), so the blank is likely pdf.js's picture itself there. A blank picture (`pageInkShare` < `blankPageInk`) now shows "Your sheet is ready" with a clue line (pdf.js build, size, ink, device); picture 1.5× the screen, at most 1400 px. iPhone 8 clue line: pdf.js 6 legacy drew nothing (ink 0.00%, iOS 16.7), so browsers that fail `pdfJsModernOk` in `web/index.html` now get **pdf.js 4.10.38 legacy** (works with printing 5.15: has `.mjs`). **Fixed** on Isaac's iPhone 8 (22 Dec 2026); 13 Pro Max still to check. Write-up: `docs/PDF_PREVIEW_ON_IPHONE.md`. `web/index.html` sends any browser missing pdf.js 6's newest JavaScript (`getOrInsertComputed`, `Promise.try`, `Math.sumPrecise`, `fromBase64`, `Iterator`…) the legacy build; `dartPdfJsVersion` is ignored when `dartPdfJsBaseUrl` is set, and pdf.js 3.x has no `.mjs` files (printing 5.15 needs them) | — | Next: the bank pictures |
| ✓ | **BK** GEDFA's bank account (done 22 Dec 2026) | `settings/league.payAccount` (chairman, rules `knownBankIds` / `isValidPayAccount`), `league/domain/ghana_banks.dart` + `pay_account.dart`, `widgets/bank_widgets.dart` (`BankLogo`, `PayAccountCard`, `CopyPill`, `PaySteps`, picker, Before / Now), `pay_account_sheet.dart` (pull-up form + check), `where_to_pay.dart` (`payAccountProvider`, `WhereToPay` on Season fee, registration, Add a payment); note `payAccountChanged`; MoMo no longer shown (`PaymentMethod.momo` reads "Bank transfer or deposit") | **Approved** (`bk-bank-account.html`) | 472 rules tests; Isaac deploys to dev. Logos: `assets/images/banks/<id>.png` (originals in `docs/mockups/bank-logo-originals/`). ✓ **BK2** (22 Dec 2026): only long typing slides up (`core/widgets/slide_up_sheet.dart`: `showTextSheet`, `showSlideUpSheet`, `SlideUpSheetHeader`, `SlideUpSheetButtons`): cancel match, league / Gala postpone, cancel screening day, check note, Can't make it, Email / Office / Directions; `LogOutSheet` in `more_screen.dart`; short answers stay pop-ups (Isaac). WhatsApp logo `FontAwesomeIcons.whatsapp.data` (`font_awesome_flutter` 11: icons are `FaIconData`, `.data` is the `IconData`). Next: Phase 4 |
| 8 | **Phase 4** Match reports and protests | **4a** referee report (✓ **4a1** timeline and draft on the device, `features/match_reports/`: everything shown is worked out from `MatchReport.events`, no Firestore yet; ✓ **4a2** live log `liveLogs/{fixtureId}` (`LiveLog`, `LiveLogWriter` = phone copy + unsent entries, one entry per write; `newsFromLog`; both screens share `widgets/match_editor.dart`; tests use `test/fake_live_logs.dart`; Isaac deploys the rules); ✓ **4a3** how it ended, extra time, penalties, notes and check: `domain/report_end.dart` (`ReportEnd`, `Shootout`, `reportChecks`), pages in `widgets/report_steps.dart`; cup parts show only for `Fixture.isCupMatch`; the live log's extra time comes with 3.0c2), **4b** Send (✓ 4b1; **score now, details after the FA's approval**: `fixtures.result` = `MatchResult` (`counted` for the table, `detailsCount` for stats and suspensions, `labels`), `matchReports`, private `matchReportNotes`; `match_report_repository.dart`, `ReportSender`; a club never listens to a report before it is approved; ✓ 4c1 `fa_report_screen.dart`, `match_outcome.dart`; tests use `fake_match_reports.dart`; signing = option B, `report_paper.dart`; ✓ 4b2 `report_duty.dart` + `report_duties.dart`: reminders and late reports are worked out, never saved; `users.phone`; ✓ 4b3 `sheet_photo_draft.dart`, `requireSheetPhoto`, Storage tests `npm run test:storage`; ✓ 4c2 played sheet: `domain/played_match.dart` + `playedMatchProvider` (who may see which marks; P from the moment the sheet is saved, `onPaper` = what the PDF may print), `team_sheets/presentation/widgets/played_marks.dart`; next Home tiles, mockup first, then 4d), **4c** FA review + played sheet, **4d** commissioner's report, **4e** protests and referee complaints | Yes, first, **2 options** for each main screen | Isaac's answers (24 Dec 2026): `DATA_MODEL.md` Section 7; one step at a time, wait for his go. Mockups keep the app's own style (no gradient washes, no emoji, no cards in cards). GEDFA's paper forms: photos from Isaac |
| 8a | **HT** Home redesign | ✓ **HT1** Everyone: `GoldEdgePill` (theme `indicatorShape`, bar and rail), `scrollToTop` (`core/widgets/back_to_top.dart`, called by `AppShell._goToTab`: finds the page's own list, so a new tab screen needs nothing), assists always `MatchIcon(MatchGlyph.assist)`; test `selected_tab_test.dart` (`TABS_OUT=<folder>` saves pictures). ✓ **HT2** Referee Home (26 Dec 2026, 519 rules tests, Isaac deploys the rules): `officials/domain/referee_home.dart` (`MatchStage`, `matchDaySteps`, pure), `widgets/referee_home_cards.dart` (`MatchStateCard`, `BigKits`, `CrewRow`), `match_day_board.dart` (`FlapDigit`), `cant_make_it.dart` (one Can't make it for Home and Match details); **shared for HT4 / HT6**: `NavyCard`, `DashboardHeader(small:, below:, now:)`, `Spotlight` + `MatchSpot` (`?at=sheets` / `officials` on a match route: a tap opens the exact place). Clubs hear of a changed official only from 24 h before (`newsForClubs`, kind `officialsChanged`). Test `referee_home_test.dart` (`REFEREE_HOME_OUT=<folder>` saves pictures). ✓ **HT3** Age groups (26 Dec 2026, 537 rules tests, Isaac deploys the rules, then presses Repair once): `juvenileCategories` on `teamRequests` / `teams` (missing = all three: read **`Team.ageGroups`**, never `AgeGroup.values`, for a club's groups); `teams/domain/juvenile_groups.dart` (`JuvenileGroups`, `whyGroupIsFixed`), `data/age_groups_repository.dart`, `widgets/age_group_chips.dart`, `age_groups_sheet.dart`; change kind `ageGroups`, note `ageGroupsChanged`; each group is fixed by itself once its season is published (`settings/publishedGroups`, written by `publishSeason` before the matches). Test `age_groups_test.dart` (`AGE_GROUPS_OUT=<folder>` saves pictures). ✓ **HT4** Team Home (26 Dec 2026, no rules change): `dashboard/domain/team_home.dart` (`TeamSide`, `nextOfEachSide`, `matchesToday`, `countdownOf`, `lastResults`, `SideSquad`, `PlayerOut`), `team_dashboard_screen.dart` (another day / match day; phone / left / right lists), `widgets/side_pager.dart` (`SidePager`: no `LayoutBuilder` inside its pages, it measures them; `HomePills`), `recent_results_card.dart`, `team_match_day.dart` (`TeamMatchDayCard(remindedAt:)` waits for HT6's Remind; `ElevenShirts`), `match_card_parts.dart` (**shared**: `MatchVersus`, `MatchStateCard`, `StateStrip`, `KitPair`, `NumberedShirt`), `FoldedRows`. Links to an exact place carry a new number each tap: `Routes.teamSquad(side, show:, n:)`, `teamResults(n:)`, `teamSheet(id, fromLast: true)`. Table tiles wait for Phase 5. Test `team_dashboard_smoke_test.dart` (`TEAM_HOME_OUT=<folder>` saves pictures). ✓ **HT5** Report and live log (26 Dec 2026, 538 rules tests, Isaac deploys the rules): `GoalKind.header` / `freeKick`, `MatchEventType.miss` = a missed penalty (its own type, never in the score); ask `GoalKind.canHaveAssist` (open play and header) and `MatchEvent.kindText` for the words, never a list of kinds typed in a screen; one goal sheet in `event_sheets.dart` (`_HowBoxes`, `_AssistRow`) for the report and the live log. ✓ **HT6** FA Home (26 Dec 2026, 545 rules tests, Isaac deploys the rules): `dashboard/domain/fa_home.dart` (`MatchProblem`, `NextDay`, `DayMatch` / `DayStage`, `reminderLine`: pure), `data/fa_home_providers.dart` (`faMatchesProvider`, `reportCountsProvider`, `seasonLeadersProvider`, `clubContactProvider` = whom Call rings), `widgets/fa_match_day.dart` (problem blocks, `CallButton`), `fa_next_matches.dart`, `home_search.dart`; Remind = `notifications/data/reminder_repository.dart` (one note per match and day; its `updatedAt` is the last reminder; the rules rest it 10 minutes); `appointOfficial` in `officials_card.dart` is public; `SidePage.bad` = the red number, `InnerPages` = pills inside a page; `FaTimelineScreen` (`Routes.adminTimeline`), `FaReportsScreen` (`Routes.adminReports`); `match_reports/domain/season_leaders.dart` (the card on Home); exact places from tiles carry `n` (`Routes.adminFeesOwing(n)`…). Test `fa_home_test.dart` (`FA_HOME_OUT=<folder>` saves pictures). ✓ **HT7** Season stats page (26 Dec 2026, no rules change): `match_reports/domain/season_stats.dart` (`SeasonStats.of(side:, comp:)`, `ranking(category, teams:)`, `total`, `StatCategory`, `searchRows`: pure; HT8's pictures take their numbers from it), `data/season_stats_provider.dart` (`seasonStatsProvider((side, comp))`), `presentation/season_stats_screen.dart` (`Routes.adminStats`, a page of the Home tab), `widgets/stats_ground.dart` (`StatsHeader`, `StatsGround` = Gold rings, reuse for the Phase 5 table; `StatIcon`), `stats_overview.dart`, `stats_ranking.dart` (`SplitBar`, `StatCrest`). On the pitch for goals and clean sheets, `MatchResult.counted` for wins; a second yellow is a red; coaches' cards only in the team's numbers; protests with 4e. Test `season_stats_test.dart` (`SEASON_STATS_OUT=<folder>` saves pictures). ✓ **HT8** Share pictures (27 Dec 2026, no rules change): `match_reports/domain/stats_picture.dart` (`StatsPicture.matchday` / `.general`: words and numbers, pure), `SeasonStats.only(test)` / `matchdays` / `goalsInHalf`, `widgets/stats_picture_view.dart` (1080 × 1350, one look, no text scaling; its text uses `GoogleFonts.poppins` for the real SemiBold), `share_picture_sheet.dart` (`showStatsPictures`; the PNG is made **before** the tap, a browser refuses to share later), `core/utils/picture_out.dart` + `_io` (`share_plus`, `file_picker`) / `_web` (the browser's own share and download); tests override `pictureOutProvider`. **HT finished. Next: 4d, mockup first** | **Approved** (`ht-home-screens.html`) | Before 4d. Wait for Isaac's go after each |
| 8b | **SS** Season Stats 2 | ✓ **SS-A** layout (27 Dec 2026, no rules change): `StatsDropdown<T>` (big with `iconOf`, else slim), `StatsSearchButton`, `StatsSearchField` in `stats_ground.dart`; `StatsPeople` + `SeasonStats.everybody` / `searchSums` = the search on Overview. ✓ **SS-B** FA Home search finds screens (`dashboard/domain/home_screens.dart`: **a new FA screen gets a line in `faScreens`**; `home_screens_test.dart` checks each opens a real page). ✓ **SS-C** pictures (27 Dec 2026, no rules change): one template (`stats_picture_view.dart`) for every `PictureContent` (`BoxesContent`, `ListContent`, `FixturesContent`; the Phase 5 table is a new one), `PictureSize` post / story, `StatsPicture.kindsFor`; **a player's photo on a picture only through `photoForPicture`** (never a juvenile); every picture's header has GEDFA's logo on `gedfaBlue` and the `StatSide.publicLabel` badge ("Division 3"); `PictureOut.share(List<PictureFile>)`; in the app `StatPhoto` = photo or initials. ✓ **SS-D** teams and referees (27 Dec 2026, 550 rules tests, Isaac deploys the rules **before** pushing, then presses Repair once): `matchStats/{fixtureId}` = the only source of Season stats for every role (`matchStatsProvider`; written in `approve`'s batch by `matchStatsMap`, field by field: a new report field stays private until added there); `statsPhotosProvider` = the photos a role may see; `SeasonStats.teamSeason` → `TeamSeason` / `TeamPlayer`; `SeasonStatsScreen(viewer:, mine:)`, `widgets/my_team_stats.dart`, `showTeamPictures`; `SeasonStatsEntry` on the Homes; `Routes.teamStats(mine:)`, `Routes.refereeStats`. ✓ **SS-E** (27 Dec 2026): `AppIcons.standings` = the ladder (`ladder.png`): use it on the Standings tile in Phase 5, never bars. **SS finished** ✓ **"This season"** on the player profile: `PlayerSeason.of` (`match_reports/domain/player_season.dart`), `playerSeasonProvider`, `players/presentation/widgets/player_season_card.dart`; test `player_season_test.dart`. Next: 4d | **Approved** (`ss-season-stats-2.html`; brief `ss-season-stats-2-brief.md`) | Stop after each section. Pictures: navy for General stats and Matchday facts (add yellow / red cards), light for the rest; names of juveniles yes, photos never (also a juvenile in the Division); a team downloads only its own numbers, standings with its row yellow. **Scores always home team first** |
| 8c | **MY** My team 2 | ✓ **C** loading photos (27 Dec 2026, no rules change): **every player photo and team logo in the app uses `SoftImage`** (`core/widgets/soft_image.dart`), through `PlayerAvatar`, `PassportPhoto`, the photo cards or `TeamLogo`; never a plain `Image.network`. Only a picture to share (`stats_picture_view.dart`) keeps `Image.network`: the share sheet waits for the real photos (`_HeldImage`) and `StatsPictureView(without:)` leaves out only what the person chose. Tests fake the internet with `test/fake_pictures.dart`. ✓ **A** clean sheets (27 Dec 2026, no rules change): `TeamPlayer.columns` has five (the page and the "Our players" picture both draw from it). ✓ **B** a picture per stat for the team's own players (27 Dec 2026, no rules change): `StatsPicture.list(own: teamId)` is the FA's list for one club (`SeasonStats.rankingInside`, `ListContent.own` / `solo`), `StatsPicture.ownLists` = which stats are offered, `PictureKind.ourList`. **My team 2 finished. Next: 4d**, mockup first | **Approved** (`my-team-2.html`; brief `my-team-2-brief.md`) | Stop after each section |
| 9 | **Phase 5** Standings | Table from approved reports, **tie-breakers as the English Premier League**, top scorers, fair play, automatic suspensions from cards | Yes, first | |
| 10 | **Push notifications** | FCM (Blaze is on), 3-day fee reminders | — | Before the pilot |
| 10b | **PU** Package update | `flutter pub upgrade` (small updates), then the major versions (Firebase 7 / 5 / 14, `printing` 6, `google_fonts` 9) separately; `pubspec.lock` pins versions until then | — | Isaac, 18 Dec 2026: its own step, before Production setup |
| 11 | **Production setup** | Prod Firebase project, rules deploy, store listing | — | Only when Isaac says so |
| 12 | **Pilot**, then refresh 2 | Real clubs use it; a second refresh from their feedback | — | |
| ✓ | **JA** Juvenile age groups (done as HT3) | A club enters 1–3 age groups at registration / by a change request, only before the season is published | Yes, first | GEDFA, 10 Nov 2026 |
| 14 | **JF** Fees by competition | Division and Juvenile affiliation fees (+ referee fee) | Yes, first | GEDFA, 10 Nov 2026 |
| — | Parked until after Phase 5 | 3.0c2 live draw, 3.0c3 bracket, 3.0c4 groups, 3.0c5 two legs / replays; 3.0d next matchday card (D1, J1); 3.0e posters; 3.4 formation; Season records (past seasons, stats screen); 5.5 feed; 6 formation tool; 7 live updates / fan view; 8 release (crash reports, backup, Play Store, user guide, more districts) | | Ask GEDFA first: cup pots before results, juvenile sides in an open cup, final one match, gala match length; U13 play-up limit in a U15 match |

## Where we left off (7 Nov 2026)

- 2.10a (`9aa5b31`) is pushed and its rules are deployed to dev (Isaac, 7 Nov 2026).
- **2.10b change requests** (tested by Isaac) and **2.10c** (changes grouped by team, Reject with a
  reason, Approve all, "Previously …" on renamed teams) are committed (7 Nov 2026, 257 rules tests).
  Isaac deploys the 2.10b rules (`firestore:rules` and `storage`) to dev himself.
- Mockups go in `docs/mockups/` (ignored by git): never commit them.
- Known and accepted in 2.10b: the old `teamRequests` doc keeps the old name (registration
  history), and old payments / notifications keep the name they had.
- **2.11 FA corrections** done (7 Nov 2026, 285 rules tests): 2.11a the FA fixes misspellings itself
  (name, town, ground, directions, year, email; never officials, kits or colours), 2.11b asks the team to
  correct, 2.11c the chairman suspends and lifts. Isaac deploys the rules to dev himself.
- **2.12 FA dashboard** done (7 Nov 2026). FA tabs are Home · Teams · Players · More; the FA lands on
  `/admin/home`; `/admin` is still Teams. Screens opened from Home carry `from=home` (back arrow to Home);
  links on FA screens use `context.goKeepingHome` / `pushKeepingHome` (`core/widgets/back_to_home.dart`)
  so the note travels. Dashboard numbers are live from the existing streams (no count queries yet).
- Layout test: `flutter test` runs `test/dashboard_smoke_test.dart` (phone and laptop, light and dark).
- **3.0a fixtures** done (8 Nov 2026): `fixtures/{id}` carries a copy of both teams and their kits; every
  save re-reads the teams (`FixtureRepository.loadTeam`). Kit clash table in `kit_clash.dart` (draft).
  Tabs: FA Home · Teams · Players · Fixtures · More; team Squad · Fixtures · Profiles · More.
- **3.0b Make the season** done (8 Nov 2026): `round_robin.dart`, `season_plan.dart`, drafts in
  `fixtureDrafts` (FA only); publish 3 matches per batch (rules lookup limit), fixed IDs so a retry resumes.
- **Match details** (F5, F6) done (8 Nov 2026): `match_details_screen.dart`; tapping any match opens it
  (`Routes.adminMatch` / `Routes.teamMatch`); the FA manages a match from its ⋯ (`showFixtureActions`).
- **3.0c1** done (8 Nov 2026): `cups/{id}` (class `Cup`, because `Competition` is already the Division /
  Juvenile enum), `cup_format.dart` (knockout with byes, groups, gala timetable), Competitions (C1, from the
  🏆 on the Fixtures tab), New cup / New gala (C2, C2b). Mockup `3.0c-competitions.html`. Still asked of GEDFA:
  pots before results, which juvenile sides in an open cup, final one match, gala match length. Next: **3.0c2**
  the live draw (C3, C3b). Rules changed (`cups`): Isaac deploys to dev.
- **3.0c1b** done (8 Nov 2026, 310 rules tests): a cup's page `cup_screen.dart` (C7) with ⋯ Change / History /
  Delete; `cups/{id}/history` lines from `cupChanges` (`cup_changes.dart`); the C2 form doubles as Change
  (`CupFormScreen(cupId:)`). Agreed order next: **3.0c1c** postpone (C10, C11), **the back arrow** on every tab
  opened from another tab, **juvenile side names** ("B"), then **3.0c2**. Rules changed: Isaac deploys to dev.
- **3.0c1c** done (9 Nov 2026, 314 rules tests, no rules change): postpone a league (⋯ on its row in Competitions,
  `postpone_plan.dart`, `FixtureRepository.postponeMatches`, 3 per batch, Try again resumes) or a Gala
  (`CupRepository.postponeGala`); dialog `widgets/postpone_dialog.dart`. A cup's Postpone waits for the draw.
- **3.0c1d** done (9 Nov 2026, 318 rules tests): a league's postpone is saved first in `postponeJobs/{competitionId}`
  (FA only, one per league, `done` ticked in the same batch as each match, deleted with the last notes);
  `startPostpone` + `finishPostpone`; Competitions shows a stopped one with Finish (C13). Rules changed: Isaac deploys
  to dev. Next: **the back arrow**, then juvenile side names, then 3.0c2.
- **3.0f1** done (9 Nov 2026, 321 rules tests, 152 Dart tests): a tap opens Notification details
  (`notification_details_screen.dart`, `Routes.adminNote` / `Routes.teamNote`) and marks only that note read
  (`readMarks/{uid}.reads`, `ReadMark.isUnread`); icons, targets and button names in `widgets/note_look.dart`.
  Rules changed: Isaac deploys to dev.
- **3.0f2** done and **3.0f tested by Isaac** (9 Nov 2026, 157 Dart tests, no rules change): open pages with **`context.open(route)`** and leave
  with **`context.goBack(fallback)`** / **`AppBackButton(fallback:)`** (`core/widgets/back_to_home.dart`), not `context.go`.
  `open` pushes full-screen pages and same-tab pages; otherwise it uses go with `back=` (`Routes.withBack`), and
  `GedfaAppBar` adds ← to it. Never `push` a tab's page from a full-screen page: go_router crashes (Duplicate GlobalKey).
  `GoRouter.optionURLReflectsImperativeAPIs = true` in `main.dart`. Test: `test/back_navigation_test.dart`.
  The bell's ← goes where it was opened (`bellOriginProvider` in `notification_bell.dart`). Never call
  `GoRouterState.of` on a page pushed with `Navigator.push` / `MaterialPageRoute`: it loops forever (app freezes).
  Next: juvenile side names, then the team admin dashboard.
- **Juvenile side names: mockup drawn** (9 Nov 2026), `docs/mockups/juvenile-side-names.html` (JS1–JS6). Isaac's answers
  (in `DATA_MODEL.md`): short name "RUF B"; own juvenile names reserved in `teamNames`; the name is asked in the same
  "Add Juvenile" request ("B" by default); after approval **every** juvenile match shows the new name, played ones too,
  with the gold "Previously …" pill (`previous_name_pill.dart`, like 2.10c). **Build it next, in a new conversation.**
- **JSa** done (9 Nov 2026, 324 rules tests, 165 Dart tests): a club in both competitions plays its juvenile matches as
  "Royal Unique FC B" / "RUF B" (`side_name.dart`, `Team.sideName(category)`, rules `sideNamesOf`); a "B" crest has a gold
  ring (`FixtureSide.isBSide`). Match saves are near the rules' **1000-expression limit**: compute things once per side
  (`let`), and test a juvenile match change. Rules changed: Isaac deploys to dev. Next: **JSb** registration, then **JSc** ask the FA.
- **JSb** done (9 Nov 2026, 334 rules tests, 171 Dart tests): `teamRequests.juvenileName / juvenileShortName / juvenileNameKey`
  (clubs in both; empty = "B"), reserved in `teamNames` (rules `isValidJuvenileName`, `isMyRequestName`); approval copies the
  name to the team (left out for "B": a null field would break `team.get('juvenileName', name + ' B')`). Picker
  `widgets/juvenile_name_picker.dart` (reuse it for JS3b), ring `widgets/b_side_ring.dart`. Run `dart format` on single
  files only (the folder reformats ~44 untouched files). Rules changed: Isaac deploys to dev. Next: **JSc** ask the FA.
- **JSc1** done (9 Nov 2026, 348 rules tests, 177 Dart tests): change kind `juvenileName` (`to` '' = back to "B",
  `toShortName`, `fromShortName`; "Why" optional) and "Add Juvenile" with `juvenileName` / `juvenileShortName` / `nameKey`;
  approval sets or deletes the team's name and reserves it (`_reserveJuvenileName`). Chip in `ask_change_screen.dart`
  (`JuvenileNamePicker(compact: true)`), row on Team profile, FA card `_JuvenileNameChange`. Next: **JSc2** rename matches.
- **JSc2** done, **juvenile side names finished** (9 Nov 2026, 355 rules tests, 189 Dart tests): `fixtures.previousNames`
  (team ID → `{ name, until }`); `FixtureRepository.renameTeam` (6 per save, `renameUpdate` on the raw doc) after the FA
  approves a name / short name / juvenile name (`renameTeamMatches` dialog in `widgets/rename_matches.dart`); pill and note
  `widgets/renamed_pill.dart` in `FixtureRow` and match details; FA team page `_StaleMatches` + Finish renaming. Rules
  `isRenamingMatch`; the normal match update checks `previousNames` FIRST (expression limit). Next: **Team admin dashboard**.
- **Next (new conversation, Isaac 9 Nov 2026): dashboards for teams AND referees** (the FA's is 2.12), so everyone on the
  app has a summary of what they need to know and the app feels attractive. Mockups first, one step at a time.
  A spelling correction (2.11a) stays as built: its matches wait for Finish renaming (with the pill).
- **Team dashboard mockup approved** (10 Nov 2026, `docs/mockups/td-team-dashboard.html`, TD1–TD4, TF1–TF2): build **TDa** (Home tab,
  header, Division | Juvenile switch, Next match, Coming up, Needs you), then **TDb** (tiles, fee, Waiting on the FA, From GEDFA, laptop),
  **TDc** (switch and month calendar on Fixtures, calendar on Home), then **JA** juvenile age groups (GEDFA: 1 to 3, only before the season
  is published; mockup first), then **JF** fees by competition. Referee Home (RD1) comes with 3.5. Match-ready = 18, can play from 7.
- **TDa** done (10 Nov 2026, 355 rules tests, 213 Dart tests, no rules change): teams land on `/team/home`
  (`Routes.teamHome`, tab 0; Squad is still `Routes.team`); `team_dashboard_screen.dart`, logic `dashboard/domain/team_home.dart`,
  cards `widgets/team_home_widgets.dart`, switch `matchViewProvider` (shared preferences; TDc reuses it on Fixtures).
  `DashboardHeader` takes `label`, `crest`, `subtitle`, `tags` (`HeaderTag`). `AccentTone.grey` added.
- **TDb** done (10 Nov 2026, 355 rules tests, 218 Dart tests): tiles, fee, Waiting on the FA, From GEDFA, Coming later, laptop
  (`widgets/team_home_cards.dart`; FA's `GlanceTile` takes `onTap` / `valueText`, `ComingLater` takes `items`). `dart format` on
  `theme.dart` reflows the whole file: don't.
- **TDc** done, **team dashboard finished** (10 Nov 2026, 355 rules tests, 229 Dart tests): Fixtures tab has the same switch
  (`matchViewProvider`) and List | Calendar; `MatchCalendarCard` on Fixtures and Home. Tests that build a team screen need
  `sharedPreferencesProvider` overridden. **Next (Isaac): 3.1 team sheet builder, mockup MS1 first**, then JA, JF, the rest in order.
- **3.1 answers** (Isaac, 10 Nov 2026, in `DATA_MODEL.md` Section 7): 18 = 11 + 7 on the bench, 5 may come on; any number of
  goalkeepers, the bench never more than 7; juvenile the same with play-up limits. One extra substitute for a **head injury only**
  (concussion), in every competition, not counted in the 5; the other team then gets one extra too. A goalkeeper in the 11 is required.
- **3.1 mockup approved** (10 Nov 2026, `docs/mockups/3.1-team-sheet.html`, MS1–MS7, MS4b–MS4c; answers in `DATA_MODEL.md`
  Section 7): one Save button, editable until the lock (3.2); bench only when 11 start; injured players with a warning; captain
  starts; any starter in goal (never changes the registered position); **shirt numbers for this match** on the sheet (`numbers`,
  1–99, no two the same), the registered `jerseyNo` stays as the usual number; cup sheets 1 h before (Gala 20 min).
  Build **3.1a** Players step + Save (`teamSheets`, `squads` list at approval), then 3.1b roles and numbers, 3.1c check and
  sheet lines, 3.1d juvenile play-up, 3.1e player suspensions.
- **3.1a1** done (10 Nov 2026, 369 rules tests, 234 Dart tests): `squads/{teamId}_{group}` (`division` / `U13` / `U15` / `U17`,
  `players` map ID → true, `changed` = the one player of each write); `approve` / `passJuvenile` add in the transaction, a team edit
  back to pending removes in the batch (`players/data/squad_list.dart`); FA Repair in League settings (`repairSquadLists`).
  Rules changed: Isaac deploys to dev, then presses Repair once. Repair shows only in debug builds (`kDebugMode`, Isaac).
- **3.1a2** done (10 Nov 2026, 387 rules tests, 252 Dart tests): `teamSheets/{fixtureId}_{teamId}` (`starters`, `bench`,
  `savedBy`, `savedAt`); rules `isValidTeamSheet` (lock `now + 1 h < kickoffAt`, squad lists via `pickableIds`);
  `features/team_sheets/` (`sheet_picks.dart` = taps and checks, `team_sheet_screen.dart` = MS2, `Routes.teamSheet`);
  Match details › Team sheets has Make team sheet / Change. Rules changed: Isaac deploys to dev. Next: **3.1b** roles and numbers.
- **3.1b** done (11 Nov 2026, 395 rules tests, 270 Dart tests): `teamSheets` adds `captainId`, `viceCaptainId`?, `goalkeeperId`,
  `numbers` (every picked player, 1–99, checked against `shirtNumbers()`), `officials` (copies, manager [0], coach [1]); rules
  `hasValidSheetRoles`. `domain/sheet_roles.dart` (`SheetRoles.fitTo` keeps the team's choices and fits them to the picks),
  `SheetCheck.roleProblems`; screen views Players → Roles & numbers → Shirt numbers (`_View`, `PopScope`);
  `widgets/sheet_roles_step.dart`, `widgets/shirt_numbers.dart`. Sheets open any time until the lock (Isaac). Rules changed:
  Isaac deploys to dev. Next: **3.1c** Check step and sheet lines. Rules tests: if the emulators run, `npm test` alone; else
  `firebase emulators:exec --only firestore "cd test/rules && npm test"`.
- **3.1c** done, **team sheet builder finished for Division** (11 Nov 2026, 396 rules tests, 285 Dart tests, no rules change):
  step 3 Check (`widgets/sheet_check_step.dart`: `SheetPaper`, `SheetCheckList`); `myTeamSheetsProvider` (a team lists its
  own sheets); `domain/sheet_status.dart` (`SheetStatus.of`, `needsYou` 2 days before, `lastSheetFor` = Use last sheet);
  `widgets/sheet_line.dart` on the Home card (`HomeNextMatchCard.sheetLine`); Needs you rows; Fixtures `_DueBox` and
  `FixtureRow.extraTags`; `Routes.teamSheet(id, check: true)` opens on Check (`?view=check`). Laptop (>= 840 px): two
  columns, no steps. Tests building team screens override `myTeamSheetsProvider`. Next: **3.1d** juvenile play-up limits.
- **3.1d1** done (11 Nov 2026, 405 rules tests, 293 Dart tests): **juveniles in the Division** (mockup `3.1d-division-juveniles.html`,
  approved): `squads/{teamId}_divisionJuveniles` (player ID → "U15"), the TEAM names / removes one per write (rules
  `isDivisionJuvenilesChange`, limits counted with `removeAll`); `players/domain/division_juveniles.dart`, repository +
  `myDivisionJuvenilesProvider`, Squad › Division `DivisionJuvenilesCard` + picker; FA told with `teamUpdated`. Rules changed:
  Isaac deploys to dev. Next: **3.1d2** the Division sheet takes the 7 (pills) + juvenile play-up limits (MS6). Widget tests
  with `PlayerAvatar` need `sharedPreferencesProvider` overridden.
- **3.1d2** done (11 Nov 2026, 409 rules tests, 297 Dart tests): Division sheets pick from `division` + `divisionJuveniles`
  (rules `divisionPicksOk`), U17 sheets `playUpOk` (1 U13, 5 U15; `playUpLimit` in `sheet_picks.dart`). The Division list is kept
  exact via `isSquadRemoval` → `notInDivisionJuvenilesAfter` (not in the player rule: it is at the 1000-expression limit).
  **Rules lookups: `exists()` + `get()` of one doc count as 2**; sheet saves are at 10 (U17), so they use `isSheetTeamAdmin`
  (one get) and read the U17 list with one get. **`settings/league` may not exist** (defaults; only made on the first change):
  never `get()` it without `exists()` (that broke every sheet save on dev, fixed 11 Nov). FA note kind `divisionJuveniles`. Rules changed: Isaac deploys to dev. Next: **3.1e**.
- **3.2** done (11 Nov 2026, 411 rules tests, 301 Dart tests): `teamSheets.players` copies (`SheetPlayer`), `SheetPaper` draws
  `SheetPlayer`s; `TeamSheetViewScreen` (`Routes.adminMatchSheet` / `teamMatchSheet`), View in Match details (FA any time,
  opponent from the lock, rule `isOpponentAfterLock`). Rules changed: Isaac deploys to dev. Next: **3.1e** (mockup first).
- **Rules fix** (11 Nov 2026, `c568de6`, 412 rules tests): sheets couldn't save on dev because `settings/league` didn't exist.
- **Next conversation: build 3.1e1** (Isaac, 11 Nov 2026). Mockup `docs/mockups/3.1e-player-suspensions.html` approved (SP1–SP5).
  Isaac's answers: a suspension counts **matches**, not days (the app finds the club's next N scheduled matches in that
  competition and shows "returns Sat 5 Dec, against Ojobi Rangers"); **any FA official** suspends or lifts (reasons: red card,
  violent conduct, yellow cards, other); the club sees the reason and matches left; it applies **only in the competition where
  it was given** (a Division ban: Division matches only, also for a juvenile named for the Division). Planned data:
  `suspensions/{id}` (player, team, competition / age group, reason, note, `matches`, `fixtureIds` to miss, by, at,
  `liftedAt`?); the rules check sheets with NO extra lookups through a `banned` map on each fixture (team ID → player IDs),
  written in the same batch. Beware: fixture saves are near the 1000-expression limit, and sheet saves at 10 lookups.
  Before starting, check that Isaac deployed the `c568de6` rules and that sheets save on dev.
- **3.1e1** done (11 Nov 2026, 426 rules tests, 316 Dart tests): `playerSuspensions/{id}` (named so, not `suspensions`, to keep it apart from
  the team suspensions of 2.11c) + `fixtures.banned` (team ID → player IDs, FA only, alone: rule `isBanningMatch`; a normal match update must
  keep `banned` as it is, checked early for the expression limit) + bell kinds `playerSuspended` / `playerSuspensionLifted` with
  `notifications.targetId` (Open the player). `features/suspensions/`: `domain/player_suspension.dart` (`BanPlan` = which matches, `BanStatus` =
  matches left from **played** matches, return match), `data/player_suspension_repository.dart` (`faBansProvider`, `myBansProvider`),
  `suspend_player_screen.dart` (SP1, `Routes.adminSuspendPlayer`), `suspended_players_screen.dart` (SP2, `Routes.adminSuspended`),
  `widgets/ban_widgets.dart` (`BanBanner`, `FaBanBar`, `liftBan`). Squad cards: `CardExtra.banLeft`. A 10-match suspension (12 writes) is
  tested within the rules limits. Rules changed: Isaac deploys to dev. **Next: 3.1e2** (sheet lock SP4 with `Fixture.isBanned`, rules on
  `banned` in `isValidTeamSheet` without new lookups, and moving marks when a match is postponed / matches added later).
- **3.1e2** done (11 Nov 2026, 431 rules tests, 321 Dart tests): sheets refuse `fixture.banned[teamId]` (rules, no lookup); sheet rows
  locked (`_PlayerRow.banNote`, `banMessage`), a saved sheet drops a newly suspended player. `suspensions/data/ban_mover.dart`
  (`BanMover.moveOff`, `BanPlan.movesFor`) runs in **its own batch before** `FixtureRepository.postpone` / `cancel`: **the rules'
  1000-expression limit counts every write of a batch together** (a postpone + the moves went over), so never add writes to a
  postpone or match-change batch. Notes: `noteKindIcon(kind)` in `note_look.dart`, one icon per kind (test in
  `player_suspension_test.dart`); a new kind needs a new, unused icon.
- **3.1e3** done (11 Nov 2026, Isaac's rule): a suspension **blocks every competition** until served; only where it was given counts.
  `BanPlayer.canBePickedFor`, `BanStatus.blocks` / `blockedUntil`, `BanSyncPlan` (pure) + `BanSync.syncTeams` / `trySync` in
  `ban_mover.dart`, called after suspend, lift and every `FixtureRepository` write (add, publish, change, postpone, new date, cancel,
  league postpone). It sets whole `banned.{team}` lists (rule `isBanningMatch`). The sheet also computes the blocking from
  `myBansProvider`, so it is right even if a sync failed. 432 rules tests, 326 Dart tests. **Next: 3.5.**
- **3.5a** done (12 Nov 2026, 441 rules tests, 336 Dart tests): `fixtureOfficials/{fixtureId}` (its own doc so clubs read it only from
  24 h before; rules `isValidMatchOfficials`, `isOfficialPlace`, `isClubOfMatchSoon`); `features/officials/`: `domain/match_officials.dart`
  (`OfficialPlace`, `MatchOfficials.withPlace`, `busyElsewhere`, `refereeColoursFor`), `data/officials_repository.dart` (`save` + notes,
  `seasonOfficialsProvider`, `matchOfficialsProvider`), `widgets/officials_card.dart` (`OfficialsSection` on Match details, picker),
  `appoint_round_screen.dart` (MO3, `Routes.adminAppointRound`, from the matchday heading). Notes `NotificationWriter.forPersonInBatch`
  (audience `person:<uid>`, kinds `appointed` / `appointmentRemoved`; their targets point at `Routes.referee` until 3.5b). Rules changed:
  Isaac deploys to dev. **Next: 3.5b** (referee tabs Home · Matches · More, their bell reads `person:<uid>`, Can't make it).
- **3.5b** done (12 Nov 2026, 445 rules tests, 349 Dart tests): referee area `/referee` (Home `RefereeHomeScreen`), `/referee/matches`
  (`RefereeMatchesScreen`, `match/:id` = `MatchDetailsScreen(isOfficial: true)`), `/referee/more`, `/referee/notifications`;
  `refereeDestinations` in `app_shell.dart`; `MorePaths` knows `/referee`. `BellPlaces` / `bellPlacesProvider` (`notification_bell.dart`)
  give each role its bell, note, announcement, home and match routes: use them, not `isFa ? … : …`. `myAudienceListProvider` + `mergeNotes`:
  the FA's bell reads `fa` and `person:<uid>`. Can't make it: `OfficialsRepository.cantMakeIt` (`fixtureOfficials.cantMake.{uid}` + FA note
  `cantMakeIt` in one batch), `MatchOfficials.cantMake` (`withPlace` drops people no longer in). `appointmentsOf`, `othersLine` in the domain.
  `PlaceholderHome` removed. Rules changed: Isaac deploys to dev. **Next: 3.5c** (both sheets for officials from the lock, MC1).
- **3.5c** done, **3.5 finished** (12 Nov 2026, 446 rules tests, 350 Dart tests): rule `isOfficialAfterLock` (teamSheets read by
  `fixtureOfficials.officialIds` from the lock); `SheetPaper.showIds` (position · player ID); `savedSheetPaper(f, sheet, showIds:)` in
  `team_sheet_view_screen.dart` draws any saved sheet (use it for 3.3 too); `_OfficialSheets` on Match details (`isOfficial`). Rules
  changed: Isaac deploys to dev. **Next: 3.3** the official sheet as a PDF (MC4 approved, `pdf` / `printing`, no QR code).
- **FA sees IDs** (Isaac, 12 Nov 2026): `TeamSheetViewScreen` draws `savedSheetPaper(f, s, showIds: isFa)`; the opponent's view has no IDs.
- **Next conversation (Isaac, 12 Nov 2026): build 3.3**, the official team sheet as a PDF (mockup MC4 in `3.6-match-day-check.html`,
  approved): both teams' sheets with player IDs (`savedSheetPaper` / `SheetPlayer.code`), kits, the officials from `fixtureOfficials`,
  captains' signature lines; packages `pdf` / `printing`; **no QR code**. Before starting, check Isaac deployed the 3.5 rules to dev.
- **3.3** done (12 Nov 2026, 446 rules tests, 358 Dart tests, no rules change): `team_sheets/domain/official_sheet.dart`
  (`OfficialSheet.of` = what the paper says, pure and tested), `presentation/official_sheet_pdf.dart` (`officialSheetPdf`, `kitSvg`,
  `OfficialSheetFonts` = Noto Sans from `assets/fonts/`, so it prints offline), `official_sheet_screen.dart` (`PdfPreview`, Print,
  Share / Download on the web; `Routes.adminMatchPdf` any time, DRAFT before the lock; `Routes.refereeMatchPdf` from the lock).
  `_OfficialSheetCard` on Match details. To look at a PDF: `OFFICIAL_SHEET_OUT=file.pdf flutter test test/official_sheet_test.dart`.
  **3.3b** (Isaac, 360 Dart tests): `SheetViewer.fa / official / team`; a team prints its own sheet (`Routes.teamMatchPdf`,
  `OfficialSheet.of(onlyTeamId:)`, "Print your team sheet" card); photo kits: `loadKitPhotos` then `_kitBox` stacks shirt / shorts /
  socks in the kit box (`KitPictures`). Next: **3.6** player check (MC2, MC5).
- **3.6a** done (12 Nov 2026, 452 rules tests, 363 Dart tests): `playerPhotos/{playerId}` (`players/data/player_photos.dart`:
  `playerPhotoCopy`, `playerPhotoRef`, `PlayerPhoto`, `playerPhotoProvider`), written by the FA in `approve` / `passJuvenile` and
  `repairPlayerPhotos` (the Squad lists Repair runs both); rule `isPlayerPhotoCopy` (only the player's own links); read by FA and
  referees. Isaac: check from the lock to 2 h after kick-off; MC3 later. Rules changed: Isaac deploys to dev, then presses Repair.
  **Next: 3.6b** Check players (MC2) for the commissioner, `playerChecks/{fixtureId}`; then 3.6c the FA's view (MC5) + note.
- **3.6b** done (12 Nov 2026, 458 rules tests, 376 Dart tests): `features/player_checks/` (`domain/player_check.dart`: `CheckResult`,
  `PlayerCheck`, `MatchPlayerChecks.entryWrite` (one player, `changed`; an old note is deleted), `CheckWindow` (lock to kick-off + 2 h),
  `CheckLine.forSheet` (shirt order), `nextUnchecked`; `data/player_check_repository.dart`, `playerChecksProvider`;
  `presentation/check_players_screen.dart` (MC2, `_NoteDialog` owns its controller), `Routes.refereeMatchCheck` / `adminMatchCheck`;
  `_PlayersCheckCard` on Match details (commissioner only). Rules `isCommissionerOf`, `isValidPlayerCheck`. Rules changed: Isaac deploys
  to dev. **Next: 3.6c** the FA's view (MC5) on Match details + a bell note to the FA when a player doesn't match.
- **3.6c** done, **3.6 finished** (12 Nov 2026, 463 rules tests, 381 Dart tests): `CheckSummary` (counts, mismatchLines) in
  `player_check.dart`; `_PlayersCheckResults` on Match details (FA and officials, from the lock); `PlayerCheckRepository.record`
  takes the `Fixture` and writes the check + FA note (`playerMismatch`, `mismatchNoteLine`) in one batch; rules `playerCheckDoc`,
  `isMismatchJustRecorded` (defined above `canNotifyFa`). Icon `face_retouching_off_rounded`. Rules changed: Isaac deploys to dev.
  **Next: M1, M2** (shared sending and loading states, mockup first), then Refresh (light), then 3.3c.
- **3.6 tested by Isaac** (12 Nov 2026). **Next conversation: M1, M2, mockup first** (Isaac's direction): the styled loading
  starts at **app start-up**, when a user opens the app, with a **friendly message**; after start-up, **loading** (fetching) and
  **submitting** (saving / sending) each get their **own messages** in the app. One shared look everywhere (replace the plain
  `LoadingView` / spinners and the "saving…" states screen by screen). Then Refresh (light), then 3.3c.
- **M1, M2** done (12 Nov 2026, 463 rules tests, 389 Dart tests, no rules change): every page's loading says its own words
  (`LoadingView(message: …)`, exported from `state_views.dart`); lists use `SkeletonList` (a `ListView`: only as a body or in
  `Expanded`); save buttons use `BusyButton(label, busyLabel, busy, onPressed)` (`showSlowNote: false` beside another button);
  long saves use `SendingSheet.run(context, title:, unit:, start:, task: (progress) => …)`. An `AnimationController` that a
  widget may never use must be made in `initState`, not `late final … =` (made first in `dispose` it crashes). Isaac's full
  manual test list: `docs/TEST_PLAN.md` (keep it up to date with each step). **Next: Refresh (light)**, then 3.3c.
- **Refresh (light): Isaac's decisions and the audit** (12 Nov 2026), for the mockup in the next conversation:
  - **App icon = GEDFA's logo** (`assets/images/gedfa_logo.png`). It is **wide** (ball and flag emblem on the left, white
    "GEDFA" letters, the full name under them), so a square icon needs a choice in the mockup: the emblem alone (ball + flag) on
    deep blue, or the whole logo small on blue. Android adaptive icon: foreground + `#0F2A4A` / `#1259A8` background.
  - **App name "Gedfa Connect"** (not `gedfa_connect`): change `android:label` in `AndroidManifest.xml`, `name` / `short_name`
    in `web/manifest.json`, `<title>` and `apple-mobile-web-app-title` in `web/index.html`. iOS already says "Gedfa Connect".
    The web manifest's `theme_color` / `background_color` are still Flutter's default `#0175C2`: set them to the app's blue.
  - **Theme audit** (`lib/app/theme.dart`): good base (Poppins, colour tokens, dark mode, `AccentTone`, hero gradient). To make
    it attractive and consistent:
    1. The **app bar** is flat bright `brandBlue` (#1E88E5) while dashboards use the deep hero gradient: make them match
       (gradient or deep-blue app bar, or a light surface app bar with blue titles; show options).
    2. **No `cardTheme`**: cards use Material 3's tinted default. Add radius 20, `cardBorder`, the soft shadow from the mockups.
    3. **No `dialogTheme`, `bottomSheetTheme`, `chipTheme`, `snackBarTheme`**: dialogs and sheets are plain; give them radius
       24, the surface colour and Poppins titles; chips like the mockups' pills.
    4. **Ghana gold and green are underused**: gold as the second accent (selected tab dot / pill edge, highlights), green for
       success; keep red for errors only.
    5. **~330 hard-coded `Color(0x…)` outside the theme** (most in `position_rows.dart` 21, `kit_colors.dart` 16 (fine: kits),
       `fa_player_teams_screen.dart` 15, `note_look.dart` 10): move the UI ones into `AppColors` / `AccentTone` so the
       refresh changes them in one place.
    6. Page transitions are Cupertino slides everywhere; the web could use a fade-through.
  - **Tab icons** (`app_shell.dart`, Material outlined → rounded when selected): team Home `home`, Squad `groups`, Fixtures
    `calendar_month`, Profiles `assignment_ind`, More `more_horiz`; referee Matches `sports` (a whistle: keep); FA Teams
    `shield`, Players `groups`. Modern option: **Material Symbols Rounded** (package `material_symbols_icons`: newer shapes,
    fill that animates on selection, adjustable weight). Ideas to show side by side in the mockup: Squad `groups_3`, Fixtures
    `event` or `stadium`, Profiles `badge` / `id_card`, Players `directions_run` or `person_search`, More `grid_view` / `menu`;
    plus a small gold dot or pill under the selected tab.
- Calendar backdrop (`_CalendarBackdrop` in `match_calendar_card.dart`): GEDFA logo as a one-colour watermark (its letters are white,
  so tint it with `color` + `BlendMode.srcIn`). `assets/images/gedfa_logo.png` is now committed.
- **Plan agreed 9 Nov 2026 (deadline Thu 12 Nov, 12:30 pm; Isaac's prompts in that conversation):** next, in order:
  1. **3.0f Notifications and Back** (mockup `3.0f-notifications-and-back.html`, N1–N3, **approved**): a tap marks only
     that note read (reads kept per note in `readMarks/{uid}`: note ID → the `updatedAt` read; a grouped note with a newer
     `updatedAt` is unread again; Mark all read keeps working; owner-only rules with tests) and opens Notification details
     (icon, title, "From GEDFA" or the team, time, full text with every name, "Status: Read", bottom button named after the
     target: "Open Squad", "Review players"…). Back: pages, details and editors use `context.push`; only bottom-tab switches
     use `context.go`; ← pops, or goes to its tab's main screen; the phone's Back = ←. Audit all ~77 `context.go` in lib/
     and list the ones changed.
  2. Juvenile side names (mockup first). 3. **Team admin dashboard** (Home tab: next match, sheet due, squad ready, fee,
     notes; mockup first).
  3. Match day, one step at a time, mockups MS1–MS4 to make first: **3.1** team sheet builder (18 = 11 + 7 subs from
     `settings/league.matchdaySquad`, at least `minPlayers` 7; up to 7 team officials, manager and head coach required;
     captain, vice; no suspended players; 1 U13 and 5 U15 in a U17 match), with a public squad list
     `squads/{teamId}_{category}` written by the FA in the same batch as every approval / eligibility / player suspension
     (the rules check the sheet's IDs against it: 1 lookup; FA suspends players by hand), **3.2** lock 1 h before kick-off
     in the rules, visibility (team + FA, then opponent and appointed officials), **3.5** appoint match officials (referee,
     2 assistants, 4th, commissioner = FA admin or referee; fixture `officials` map; bell notes) + **referee dashboard**,
     **3.3** official sheet + PDF (`pdf` / `printing`, **no QR code**), **3.6** player check (commissioner only).
  4. Shared sending and loading states (M1, M2; part of the UI/UX refresh), light refresh (icon, splash).
  5. Phase 4 (referee reports, protests: fee GH₵ 500 in League settings, chairman-editable; answer time and public
     holidays: GEDFA), Phase 5 (Premier League tie-breakers), Thursday: push notifications (Blaze is on), prod setup.
     Parked until after Phase 5: cups 3.0c2–c5, next matchday card, posters, formation, Season records.
- **Then:** **3.0c** competitions and cups (mockups C1–C4 in `3.0-fixtures-and-sheet.html`:
  the FA picks draw rules, one or two legs; random draw; knockout with byes or groups then knockout;
  live draw; bracket; a juvenile cup per age group). Then the rest of 3.0d (next matchday card, D1, J1)
  and 3.0e posters (`assets/images/gedfa_logo.png`, transparent, not committed yet). Rules changed in 3.0b
  (`fixtureDrafts`): Isaac deploys to dev. (mockup `3.0-fixtures-and-sheet.html`), then **Phase 3** team sheets (18 = 11 + 7 subs, minimum 7, from settings, GFA play-up limits, kit in the top-left corner),
  then the **UI/UX refresh with motion and animations** and the "before the pilot" list (push
  notifications, 3-day fee reminders, prod setup), then the pilot, a second refresh from feedback, Phase 4.
- **The refresh (after Phase 3, before the pilot):** our own app icon (`flutter_launcher_icons`), splash
  screens before "Get started" (`flutter_native_splash` + an in-app intro), and a modern look with
  motion, done as its own steps, one screen group at a time, mockups first, never mixed with feature work.
- Phase 4 ideas agreed: a Season stats screen (top scorers, assists, clean sheets, best attack and defence;
  fourth officials record assists) and referee appointments per fixture.
- turn off the Co-Authored-By line in your commit settings for this project.
