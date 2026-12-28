# GEDFA Connect: full test plan

Every test we have done since Phase 1, in one place, so the whole app can be tested again from start to end.
Written 12 Nov 2026 (after M1, M2). Tick each box as you go; write what went wrong next to it.

**How to use it**

- Work top to bottom: later sections use the teams, players and matches made in earlier ones.
- Test on a **phone** (Android or the iPhone 8) and on a **laptop** (Chrome). Do at least one pass in **dark mode** (More › Settings).
- ✅ = what should happen. If something else happens, note the screen, what you tapped, and take a screenshot.

---

## 0. Before you start

- [ ] Emulators: `firebase emulators:start --import=./emulator-data --export-on-exit` (Auth 9099, Firestore 8080, Storage 9199, UI 4000)
- [ ] App: `flutter run -d chrome` (or the dev web build on Firebase Hosting for phones)
- [ ] Automatic checks (all must pass): `flutter analyze` → 0 issues · `flutter test` → all pass · `cd test/rules && npm test` → all pass
- [ ] Accounts you need (use different browsers / private windows):

| Who | Role | Used for |
|-----|------|----------|
| A | FA chairman | everything FA, chairman-only settings, suspend a team |
| B | FA official (not chairman) | to see what only the chairman can do |
| C, D | Two clubs (team admins) | registration, squads, sheets; C in **both** Division and Juvenile |
| E | Referee | appointments, sheets, PDF |
| F | Commissioner (referee or FA) | the players check |

---

## 1. Start-up, loading and sending (M1, M2, new)

- [ ] Open the app: ✅ blue start-up screen, Ghana stripe on top, GEDFA logo gently "breathing", gold bar sliding, a greeting ("Good morning / afternoon / evening!") then friendly lines every 2 s ("Warming up…", "Pumping the balls…", … "Almost kick-off…"), "Season 2026/27" at the bottom
- [ ] **SO-b:** tap the app icon: ✅ the logo appears in the middle and **never gets bigger**; it only moves up a little as the greeting appears; one logo all the way (Android 12+: Android's round icon first, then the logo already at its size)
- [ ] Breathing on an older phone: ✅ smooth, no stutter; the gold glow comes and goes
- [ ] Same in dark mode (darker blue)
- [ ] **Offline, signed in (SO-a):** open the app once online (so the phone remembers you), close it, turn on airplane mode (web: DevTools › Network › Offline), open it: ✅ the start-up screen, then your Home with the dark "You're offline" banner; what you saw last time shows (web too)
- [ ] **Offline, never signed in on this phone / browser** (or clear the site data, then log in, then go offline before Home loads): ✅ the lines run, then after 8 s "No internet connection", a wifi-off icon in gold, "Turn on your mobile data or Wi-Fi, then try again." and **Try again**
- [ ] Try again while still offline: ✅ the lines start over ("Warming up…", no greeting), the message comes back after 8 s. Turn the internet on, Try again → ✅ your Home
- [ ] **Connection dropped:** Wi-Fi on but the Firestore emulator stopped (or a Wi-Fi with no internet), on a browser with no saved copy: ✅ after 8 s "Connection dropped", "We can't reach GEDFA's server…" and Try again; start the emulator, Try again → ✅ goes in
- [ ] Offline on any Home (FA, team, referee): ✅ the line at the bottom says "Showing what you saw last time. It updates when you're back online." (clock icon); back online → ✅ "Live · updates by itself"
- [ ] Offline and logged out: ✅ the intro (first time) or Log in, with the offline banner
- [ ] Log out, then log in as someone else on the same phone: ✅ their own Home (the first person's role is never used)
- [ ] Pages loading: open Match details, a player, League settings: ✅ rolling football with the screen's own words ("Loading the match…")
- [ ] Lists loading: Squad, Notifications, FA Requests, Fixtures, Fees, People, Suspended players, referee Matches: ✅ grey cards shimmering with "Getting your squad…" etc.
- [ ] FA team fee card: ✅ small line "Getting the payments…"
- [ ] Check players (commissioner): ✅ a shimmering photo box while a photo loads
- [ ] Any page left loading 8 s: ✅ "Still working, your connection seems slow." under it
- [ ] Save buttons (Team profile Save, Add player "Send for FA approval", Send payment, Ask to change "Send to the FA", Publish announcement, Add / change a match, Suspend player, registration Next / Submit): ✅ the button keeps its colour, shows a spinner and what it is doing ("Saving…", "Sending to GEDFA…", "Publishing…", "Suspending…", "Checking…"); tapping again does nothing; after 8 s "Still sending, your connection seems slow."
- [ ] Long saves: Publish the season, Postpone a league, Finish a stopped postpone, renaming matches after a name change: ✅ a sheet from the bottom with the send icon, the title ("Publishing the season…"), "Match 21 of 36", a moving bar and "Don't close the app…"; it closes by itself; green toast after
- [ ] Phone Back while that sheet is open: ✅ nothing happens (it can't be closed by mistake)
- [ ] A save that fails (stop the emulator mid-save): ✅ red toast, the form unlocks, nothing lost; postpone: "It stopped at N of M" with Try again / Later

---

## 2. Accounts and sign-in (Phase 1)

- [ ] Sign up with email and password → ✅ email check screen ("Verify your email"); the link from the Auth emulator UI confirms it
- [ ] Log in, log out, wrong password → ✅ friendly message, not a Firebase code
- [ ] Forgot password → ✅ reset link sent (shown in the Auth emulator)
- [ ] Google sign-in (web)
- [ ] Google sign-in (Android phone, the release APK): the phone's list of accounts opens → pick one → signed in; go back without picking → "Google sign-in was cancelled."; log out and in again with another account
- [ ] Each role lands in its own place: no role → Welcome / registration; team admin → team **Home**; referee → referee **Home**; FA → FA **Home**
- [ ] Offline banner at the top when the connection drops, "Back online" when it returns
- [ ] More › My profile: change full name; change email (link to the new address); password reset link; "delete account" explains to ask the FA
- [ ] More › Settings: Light / Dark / System; data saver (no photos in lists)

## 3. Team registration (1.3, 2.13, JSb)

- [ ] Welcome → Register your team: club details, logo (required), club status (already in the district / new club with last league + letter PDF), optional licence
- [ ] Competitions: Division and/or Juvenile (U13 / U15 / U17)
- [ ] Ticking both: "Your juvenile side's name": default "<Club> B" (gold ring in the preview) or its own name + short name (green tick; not the club's own name; checked online on Next and again when sending)
- [ ] Kits: photos (shirt › shorts › socks, cropped) or designed kits; Division and Juvenile kits apart for clubs in both; team colours step
- [ ] Officials: 2 required + up to 5, "Other" with a typed role
- [ ] Payment step: GH₵ 1,000; under it **Pay into GEDFA's bank account** (BK): the bank card with Copy and the 3 steps; choices Bank transfer or deposit, cash, paid before; in parts
- [ ] Review shows everything (with "Juvenile side"); Submit → status screen "Pending"
- [ ] Club name already taken → ✅ friendly message
- [ ] Registration closed in League settings → ✅ the button is hidden

## 4. FA approves teams (2.1, 2.2, 2.13c)

- [ ] FA Teams tab: gold badge; New teams | Changes; Pending / Rejected / Approved with counts; search
- [ ] Review screen: club details, kits (photos and colours), officials with a call button, automatic checks, letter and licence, juvenile side name ("Own name" or "B")
- [ ] Payment: confirm with the green tick (receipt GEDFA-2026-0001), "not found" with a reason, or record cash
- [ ] Approve is blocked without a confirmed payment
- [ ] Approve → ✅ team created, club becomes team admin, club's bell "team approved"
- [ ] Reject with a reason (10–500 characters, quick reasons) → club sees it, fixes and resends

## 5. Players (1.4–1.6, 2.3, 2.3b–d, 2.14)

- [ ] Squad › Add player: name, date of birth, 23 positions, jersey 1–99 (live check; a used number is refused), passport photo cropped 3:4; squad limit 30
- [ ] Same person twice (same name + date of birth) → ✅ refused
- [ ] Changing name / DOB / jersey / photo of an approved player → ✅ asks first, goes back to the FA
- [ ] FA Players tab: teams with totals and "N to review"; a team's players by position; select several and approve together; review screen (photo, checks, possible duplicates side by side, "what the team changed")
- [ ] Approve / reject a player → ✅ club's bell; player gets an ID
- [ ] Squad tab: Approved / Pending / Rejected tiles, search, player cards with IDs; Positions tab (GK / DEF / MID / FWD, average age, "Approved players only")
- [ ] Profiles (clipboard): availability (Available / Injured / Unavailable), height, foot, strengths, captain C / vice VC
- [ ] **Juvenile** (club C): Squad › Juvenile › U13 / U15 / U17; add a child (age group from DOB, "Register in" own group or older, parent / guardian); "waiting for screening"
- [ ] FA › More › Juvenile screening: make a screening day (teams told; blue card on their Squad until the day after); cancel one (teams told)
- [ ] From a started screening day: one child after another, Pass (own or older group, GJ26-0001 ID) or "not eligible" with a reason; Needs correcting; Skip
- [ ] **Juveniles in the Division** (club C): Squad › Division card, pick up to 7 (at most 1 U13, 3 U15), Remove; FA's bell told

## 6. Team profile, changes, corrections (2.10, 2.11, JSc)

- [ ] More › Team profile: town, ground, colours, kits, officials save straight away; FA bell "X updated their profile"
- [ ] Ask to change club name / short name / logo / juvenile side name, or Add Juvenile / Division, with a "Why?" → pending (gold)
- [ ] FA Teams › Changes: one card per team, approve each, Reject with a reason, Approve all; "Previously …" after a rename
- [ ] After a rename: ✅ "Renaming matches…" sheet (see section 1); every match of that side shows the new name with the gold "Previously …" pill; if it stops: FA team page "Finish renaming"
- [ ] FA corrects a misspelling itself (Correct name, Club details › Edit, "What was wrong?") → "FA fixed" on the page
- [ ] FA "Ask the team to correct…" → yellow banner on the club's Squad tab → "Send back to the FA"
- [ ] Chairman suspends a team (reason, end date or until lifted) → red banners; Lift with why; history. Not chairman (B) → ✅ no Suspend option

## 7. People, announcements, notifications (2.6, 2.7, 2.8, 3.0f)

- [ ] More › People and roles: chairman invites an FA official and a referee; share on WhatsApp / copy; invited person signs up with that email and accepts; remove role (never the chairman, never yourself); invitation expires after 14 days
- [ ] FA announcements: publish to everyone / teams / Division / Juvenile / referees; Important; Pinned (card on top of Squad, the team can hide it); FA sees who has seen it
- [ ] Bell: red count; grouped notes (20 approvals = 1 note counting up); tap one → **Notification details** (icon, title, from, time, full text, "Status: Read", button named after the target) and only that one is marked read; Mark all read
- [ ] Back arrow everywhere: ← returns to where you came from (the note, the tab); phone Back does the same; a page refreshed on the web keeps its address

## 8. Season fee and league settings (2.13c-2, 2.13d)

- [ ] Club More › Season fee: confirmed of GH₵ 1,000, what's left, each payment, Add a payment
- [ ] FA More › Season fees: collected, to confirm, Owing / Paid; a team's fee with Send reminder; bells for confirmed / not found / reminder
- [ ] FA More › League settings: registration switches (history, bell note), squad / matchday / subs / fewest numbers; season, fee, **Payment account** **chairman only** (B can't change them: a lock, no Edit)
- [ ] BK chairman: Season and fee › Payment account › Add / Edit: the form **pulls up**; tap the bank → Choose the bank (search "gtb", "adb"; logos; tick on the chosen one); letters can't be typed in the number; it shows in groups of 4; the second number says Keep typing… / The two numbers are different / ✓ The two numbers match; Review and save stays grey until all is right; Review → Check before saving (the card clubs see, Was / Now or New); Go back and fix; Save payment account → toast, the row shows the logo and "GCB Bank · 1441 …", Recent changes has the line
- [ ] BK another FA official (and the chairman): the bell "Payment account changed": Before / Now boxes with logos, account name, amber "Didn't expect this? Call the chairman…", Open League settings
- [ ] Debug only: Repair (squad lists and player photos)

## 9. Dashboards (2.12, TDa–TDc, 3.5b)

- [ ] FA Home: greeting, season, registration open/closed, Needs you (only what is waiting), tiles (teams, players, fees, squads ready) that open their screens with ← back to Home, charts by competition and position
- [ ] Team Home: header, Division | Juvenile switch (remembered), Next match, Coming up, Needs you (team sheet due from 2 days before, red on the day), tiles, fee, Waiting on the FA, From GEDFA, calendar
- [ ] Team Fixtures tab: same switch; List | Calendar (crests on match days, gold ring for a B side, tap a day)
- [ ] Laptop: two-column layouts look right; phone: nothing cut off

## 10. Fixtures, competitions, postpone (3.0a–3.0c1d)

- [ ] FA Fixtures: Division | Juvenile, U13 / U15 / U17, matchdays; Add a match (home ground filled in; warnings: team twice on a matchday, ground used, suspended team; kit check)
- [ ] Change a match (swap home/away, why), postpone (new date now or later), cancel → clubs' bells; Match history
- [ ] Make the season: round robin, weekends, kick-off, weeks off; draft with warnings; tap a match to change it; Save draft; **Publish** → sending sheet (section 1) → every team told
- [ ] 🏆 Competitions: leagues, New cup / New gala, a cup's page (Change before the draw, History, Delete)
- [ ] Postpone a league from its ⋯ (days, reason) → sending sheet; stop it midway → "It stopped at N of M", Later → Competitions shows "postponing stopped" with **Finish**
- [ ] Postpone a Gala
- [ ] Match details: header with countdown, info, Directions, what changed, kits, team sheets, officials

## 11. Team sheets (3.1, 3.2, 3.3)

- [ ] Club: Match details › Make team sheet: Players (11 | Bench, 7–11 starting, a goalkeeper, bench only with 11, at most 7; injured warning) → Roles & numbers (captain must start, vice, goalkeeper, shirt numbers 1–99 no clashes, officials with manager and coach locked) → Check → Save
- [ ] Juvenile U17 sheet: at most 1 U13 and 5 U15 ("U13 limit reached")
- [ ] Division sheet of club C: the "Juveniles (Division list)" section with age pills
- [ ] "Use last sheet"; change it until 1 h before kick-off; after the lock → refused
- [ ] FA views any sheet any time (with player IDs); the opponent only from the lock (no IDs)
- [ ] Official sheet PDF: FA from Match details (DRAFT before the lock), referee from the lock, a team prints its own; both teams, kits (photo kits stacked), numbers, C / VC / GK, IDs, officials, signature lines; Print and Download / Share
- [ ] iPhone (Safari or the home-screen bookmark), iPad, Mac Safari: the preview shows the sheet (3.3d); it scrolls; double-tap zooms in, double-tap again goes back; Print and Download work. If it says "Your sheet is ready", screenshot the Details line (3.3e)
- [ ] Laptop Chrome and Android: the preview shows the sheet

## 12. Player suspensions (3.1e)

- [ ] FA: a player's page › Suspend (reason, 1–10 matches, note; shows the matches missed and the return match) → sending button "Suspending…" → club's bell with Open the player
- [ ] "Suspended · 2 left" on Squad cards; red box on the player's page (FA and club)
- [ ] The player can't be picked on any competition's sheet ("Suspended · Division ban"), rules refuse it
- [ ] Postpone / cancel a match → the ban moves to the club's next match
- [ ] FA › Players › Suspended players: Lift (why) → club told

## 13. Match officials and the referee (3.5)

- [ ] FA: Match details › Officials (referee, 2 assistants, 4th, commissioner): Appoint, Change, Take off, referee colours; picker warns "busy elsewhere" (gold within 3 h); appoint a whole matchday from Fixtures
- [ ] Referee E: bell note; Home (next appointment, place, kits, colour, others, when sheets open), Matches (coming up, played)
- [ ] Can't make it (why) → FA told, sees it beside the name
- [ ] Clubs see the officials' names only from 24 h before
- [ ] From the lock, officials see both sheets with player IDs

## 14. Player check on match day (3.6)

- [ ] Commissioner F, from the lock to 2 h after kick-off: Match details › Players check › Check players: one player at a time in shirt order (big photo, number, ID), Matches / Doesn't match (note) / Absent, both teams
- [ ] Doesn't match → FA's bell "#9 … doesn't match" with Open the match
- [ ] FA and officials: Match details › Players check: per team, green all matched, red with the note, who and when
- [ ] Not the commissioner → ✅ no Check players button; outside the window → closed

---

## 15. Refresh (light)

- [ ] R-a Android: install the new build → ✅ the home screen shows the round blue icon with the GEDFA logo, named **Gedfa Connect**
- [ ] R-a Android: open the app → ✅ deep navy splash with the logo (Android 12+: in a circle), then the blue start-up screen "Gedfa Connect"
- [ ] R-a Web (Chrome, laptop and iPhone 8): the tab says **Gedfa Connect** with the new icon; a fresh load shows the navy splash with the logo, then the start-up screen (no white flash, no stuck splash)
- [ ] R-a Web on a phone: Add to Home screen → ✅ the icon is the GEDFA logo on blue, named Gedfa Connect; pinch-zoom still works
- [ ] R-a2 Open the app → ✅ the logo starts small in the middle (as on the splash), grows smoothly (no jump), breathes with a soft gold glow; at least 2.5 s, then moves on with no flash of the wrong font
- [ ] R-a2 Logged out, intro already seen → ✅ the logo glides up into Log in's navy header and the card slides up from the bottom
- [ ] R-a2 Logged in → ✅ your Home fades in, its numbers already there (normal connection)
- [ ] R-a2 Web: refresh on a page inside your area (e.g. Teams) → ✅ after the start-up screen you are back on that page
- [ ] R-a2 Slow connection (Chrome DevTools › Network › Slow 3G) → ✅ the logo keeps breathing, friendly lines change, the slow note after 8 s; then on as usual
- [ ] R-a2 Log in, Sign up, Forgot password, Welcome: navy header, the logo without a box, the 4 px stripe; dark mode too
- [ ] R-c Every page: the top bar is **navy** with the red-gold-green stripe under it (dark mode: a deeper navy); the phone's status bar matches
- [ ] R-c Cards are white with round corners, a thin border and a soft shadow; a dialog (e.g. Remove a player) and a bottom sheet (a match's ⋯) have round corners; filter chips are pills, a picked one has a gold edge
- [ ] R-c Buttons side by side on the smallest phone (320 px wide, or Chrome DevTools › iPhone SE): Match details / Kits on Home, Approve / Reject on the FA's reviews, the screening decision, Suspend / Lift, the correction banner → ✅ every label on **one line**, never words stacked; a long one a little smaller
- [ ] R-c Web: moving between pages fades (no side slide); on the phone app it still slides
- [ ] R-d Team tabs: Home (house), Squad (three people), Fixtures (calendar), Profiles (ID card), More (four squares). FA: Home, Teams (shield), Players (running man), Fixtures, More. Referee: Home, Matches (whistle), More
- [ ] R-d The selected tab's icon is **filled** in a light-blue pill, the others are outlines; the pill's lower edge is **gold** (HT1; light and dark mode)
- [ ] R-e1 Nothing should look different: quick look in light **and** dark mode at a team's Home (fee bar, Needs you), the FA's player review (Approved / Waiting / Rejected pills), a suspension banner, People, Notification details, the intro and start-up
- [ ] R-e2 Slight shade changes, look in **dark mode**: the Welcome screen's status box (approved / waiting / rejected), a violet notification icon (a touch bluer), the Gala dot on the calendar, the squad chart's middle-position green (a little darker); light mode: the suspension banner (background a touch pinker). The intro picture and the crests on Match details still have a soft shadow
- [ ] R-d The gold numbers on Teams / Players (things waiting) still show; on a laptop the left rail has the new icons and the same gold-edged pill (HT1)
- [ ] R-b A new phone / browser (Chrome: a guest or incognito window) → after the start-up screen, intro I1 "Your club" with Skip; → or swipe to I2 "Match day", then I3 "Stay in the game" with **Get started** (no Skip) → ✅ Log in
- [ ] R-b Close and open the app again → ✅ straight to Log in, no intro
- [ ] R-b On a fresh phone, Skip on I1 → ✅ Log in; the intro never comes back
- [ ] R-b A phone where someone was already signed in: Log out → ✅ Log in, no intro
- [ ] R-b Laptop (wide window): the intro is a card in the middle with ← and → · dark mode: the bottom card is dark, words readable · phone set to less motion (Android: Remove animations): the pictures don't animate

---

## 16. The More screen (SO-c)

- [ ] Team admin › More: ✅ blue banner with faint pitch lines and a curved bottom; big avatar (your initials) with white and gold rings and a gold pencil; your name and email; "TEAM ADMIN" gold chip and your club chip with its crest
- [ ] Under it, three facts: ✅ approved players, Division / Juvenile / Both, the next match's date (– when none)
- [ ] "Your team" tiles: ✅ Team profile (crest, home and away colours, officials), Season fee (ring with %, "GH₵ … left", "… of … paid"; "Fully paid" when done), Settings (your look and data saver), Help ("Coming soon"); each opens its page; a tile shrinks a little when pressed
- [ ] Rows: League rules (Coming soon page), About (opens the About page); soft red Log out → ✅ still asks "Log out?"; GEDFA logo, version and season at the bottom
- [ ] FA admin › More: ✅ "FA ADMIN" and "Gomoa East DFA" chips; teams, players, season; tiles Announcements ("Last sent today / yesterday / 3 days ago", or "None sent yet"), Season fees ("N of M teams fully paid" + bar), People & roles (faces, "N officials · N referees"), League settings ("Registration open / closed"); rows Juvenile screening, Settings, Help, League rules, About
- [ ] Referee › More: ✅ "REFEREE", appointments coming up and done, season; "Your app" with four tiles: Settings (look, data saver), Help (Coming soon), League rules (Coming soon), About (version, Powered by IQOLabs); no rows list
- [ ] Opening the tab: ✅ the parts rise in one after another; with less motion (phone setting) they are there at once
- [ ] Dark mode and a laptop: ✅ readable, nothing cut off
- [ ] Change the look or data saver in Settings, come back: ✅ the Settings tile shows the new choice

## 17. My profile, Settings, About, Coming soon (MS-a)

- [ ] More › tap your banner → My profile: ✅ short blue banner, avatar with gold ring (no pencil), your name, role chip and club chip (FA / referee: "Gomoa East DFA")
- [ ] Full name card: ✅ blue icon, "Full name" over your name, pill **Edit** → a field with Cancel / Save; a one-word name says "Enter first name and surname"; Save shows "Saving…", then "Name saved." and the new name in the banner
- [ ] Sign-in card: ✅ email with a green "✓ Confirmed" (or gold "Not confirmed yet"), **Change** opens Change email; password •••••••• with **Change** → the "We sent a link…" box
- [ ] Signed in with Google: ✅ no Change buttons; a small card with Google's G "You sign in with Google…"
- [ ] Account: ✅ soft red box "Delete my account" with the reason (team admin: your club's name in bold; others: contact the GEDFA office); the button is greyed
- [ ] Settings: ✅ three picture cards; tap Dark → the app turns dark at once and Dark gets the gold edge and tick; System follows the phone
- [ ] Data saver: ✅ switch on → the preview says "Lists show initials"; off → "Lists show photos"; Squad lists follow
- [ ] Notifications: ✅ gold band "Phone alerts are coming before the pilot", three greyed switches with their own icons; "Everything always appears under the bell."
- [ ] More › About Gedfa Connect (referee: the About tile) → About: ✅ logo on navy banner, "Gedfa Connect", "Version 1.0.0 (1)", the Ghana stripe, the sentence, Season, District, Licences (opens the list of packages), "Made in Ghana [flag] for GEDFA", then the PB1 signature: small "POWERED BY" between two fading lines, "IQO" dark (white in dark mode) and "Labs" gold
- [ ] Help / League rules → Coming soon: ✅ big coloured icon floating gently with a dashed ring, the name, gold COMING SOON pill, the words, "We'll tell you", **Back to More** returns to More; with less motion the icon stays still
- [ ] Dark mode and a laptop: ✅ every page readable, nothing cut off

## 18. Team profile and Season fee (MS-b)

- [ ] More › Team profile tile: ✅ your crest in the gold ring on the blue banner; chips DIVISION (or DIVISION · JUVENILE), town, home ground
- [ ] Name and logo card (gold "FA approves"): ✅ Club name, Short name, Logo (crest), Competitions; each **Ask** (Competitions: "Add Juvenile") is the same blue pill as Edit and opens the same request page as before
- [ ] Club details card (green "Saves straight away"): ✅ Town, Home ground (with directions), Colours (squares, Home / Away), Kits (pills), Officials (faces + "N officials · chairman"); each **Edit** opens its page; saving still tells the FA
- [ ] Ask for a name change: ✅ the gold "waiting" note shows at the top; a suspended team gets the warning instead of the page
- [ ] More › Season fee tile, part paid: ✅ navy card with the ring and %, "GH₵ … of 1,000", gold "GH₵ … left"; **Pay into GEDFA's bank account** (BK4): logo, bank, branch, account name (Copy), number in groups of 4 (Copy → "Account number copied", green Copied for 2 s, pastes **without spaces**), "Reference: write <your team>", steps 1 and 2; gold reminder; payments; green **I've paid · add the slip** at the bottom (opens Add a payment, which shows the card and its own steps)
- [ ] BK4b: before the chairman sets the account: "GEDFA hasn't set its bank account yet", no pay button
- [ ] Fully paid: ✅ the card turns green with "✓ Fully paid", no bank card, "Fully paid for 2026/27. Thank you!", no pay button
- [ ] No payments yet: ✅ "0%" and the "No payments yet" card
- [ ] Dark mode and a laptop: ✅ readable, nothing cut off

## 19. The FA's More pages (MS-c)

- [ ] More › Announcements: ✅ navy card "N sent · last …" with pinned / important / % seen; each announcement has a coloured square for who it went to (Everyone blue, Referees orange…), "To … · 2 days ago", red Important and blue Pinned pills, "Seen by X of Y" with a green bar; important ones have a soft red edge; the blue **New announcement** button floats at the bottom
- [ ] More › Season fees: ✅ navy card with the gold ring (% collected), "GH₵ … of …", gold "N payments to confirm" (only when some wait), paid / owing / left; pills All · Owing · Paid with counts filter the list; each team has a thin green bar and a green Paid or gold "N to confirm"; tapping opens the team's fee as before
- [ ] More › People and roles: ✅ the card says "**N officials**" (FA admins + referees) with FA admins / referees / invited; pills filter; the hint changes; Chairman gold, FA official blue, Referee teal, Waiting gold, Expired red; Invite someone floats at the bottom
- [ ] More › League settings: ✅ green "Open" / grey "Closed" under each switch; − / + buttons change the numbers and "Save changes" lights up; gold "Only the chairman can change these" band; the chairman sees **Edit** pills, others a lock; Recent changes as a timeline
- [ ] More › Juvenile screening: ✅ violet card "N players from N teams" with U13 / U15 / U17; each day has the calendar block, venue, time and what to bring, age pills, "N waiting", ⋯ › Cancel this day; "Opens … at …" until the start, then **Start screening**; the form is one card with the age pills and **Save and announce** inside it
- [ ] Dark mode and a laptop: ✅ readable, nothing cut off

## 20. Help & contact (MS-d)

- [ ] As the **chairman**: More › League settings › Help & contact: ✅ gold "Only the chairman can change these"; every row says "Not added yet"; Edit the phone (try "call me": refused), WhatsApp, email, office, directions; Office hours: tap days and pick times ("Closing must be after opening"); Save changes; Recent changes lists them
- [ ] As **another FA official**: ✅ the same rows with a lock, no Edit
- [ ] More › Help & contact (team, referee and FA): ✅ navy card with the logo, "Open now" (green dot) in office hours, "Closed now" outside them; nothing added: "Office hours not added yet"
- [ ] Call opens the phone's dialler with the number; WhatsApp opens a chat with the FA; Email opens the mail app; Map opens Google Maps; when not added: "The FA hasn't added … yet"
- [ ] Guides for you: the team, the referee and the FA each see their own; tap one to open it, tap again to close
- [ ] Report: an email to the FA with "Gedfa Connect 1.0.0 (…)" and your role already written
- [ ] Dark mode and a laptop: ✅ readable, nothing cut off

## 21. Intro photos (S9, P1)

- [ ] On a phone that hasn't seen the intro (or clear the site data on the web): the intro opens with **winners** on Your club, **referees** on Match day, **presenting** on Stay in the game; each photo fills the top, edge to edge, under the status bar
- [ ] ✅ Skip is easy to read on the dark top; the photo fades into navy above the white card; the white circle with the page's icon sits at the bottom left; the three little cards float in, none covers the circle
- [ ] ✅ Each page's photo zooms out slowly when you reach it; with Remove animations (Android accessibility) on, it stays still
- [ ] ✅ The photos are there straight away (no blank top that fills in late); small phone (320 wide) and laptop card look right, light and dark

## 22. Modern tabs (MT)

**MT-a icons**
- [ ] FA bar: the **crest** on Teams, the **passing player** on Players, the **calendar** on Fixtures; team bar: the calendar on Fixtures, the **resume sheet** on Profiles; each turns blue on the gold-edged pill when chosen
- [ ] ✅ The crest replaces the shield everywhere a team is meant: FA Home tile and Needs you, team Home switch, More › Team profile tile, Team profile's Club name row, Squad's Division segment, Division chips, Division announcements, team-request notes, the intro's first page, Register your team; light and dark

**MT-b FA Teams (MT2)**
- [ ] Navy card: "N teams in the league", glass boxes **new teams** (light gold when more than 0), **changes** (light gold when more than 0), **suspended ›**; each opens its list (Pending, Changes, Approved)
- [ ] ✅ One pill switch **New teams | Changes** (navy; gold in dark mode), gold numbers when something waits, plain when 0
- [ ] ✅ Pills **Pending / Rejected / Approved** with counts (Pending's number gold); cards with a rounded-square logo, Division (teal, crest) / Juvenile (violet) tags, a pill on the right ("Waiting 3 days", "New today", "Rejected", "In the league", "Suspended", "Previously …") and a coloured edge: **gold** waiting, **red** rejected or suspended, **green** approved
- [ ] ✅ 🔍 in the app bar: a round box floats down, cursor ready; typing filters (team, short name or town), "2 teams match …", the matching letters in light gold; a word with no team: "No match"; ✕ (or 🔍 again) closes and clears
- [ ] ✅ No pending requests: the picture (blue disc, crest card, green tick, Ghana dots) and "You're all caught up"; Changes with nothing waiting: the same picture
- [ ] ✅ Changes: the cards have the same look (square logo, gold edge, "2 changes"); corrections sent back have a gold edge; Done / Ask again still work

**MT-c FA Players (MT3)**
- [ ] ✅ Pill switch **Division | Juvenile** with counts (gold when something waits); Juvenile's side is violet; the choice is kept when you come back
- [ ] ✅ Division: navy card "N players to review", glass boxes **approved**, **teams**, **suspended ›** (opens Suspended players)
- [ ] ✅ "Teams · to review first": square logo, "N players · N approved", a green / gold progress bar, pill **"N to review"** (gold edge) or **"Up to date"**
- [ ] ✅ Juvenile: violet card "N children waiting", boxes **U13 / U15 / U17** (light gold when children wait) and **suspended ›**; the **Next screening** card with a date block (month, day, weekday), time · ground · age pills; no day set: "No screening day set yet" · **Add a day**; a tap opens Juvenile screening
- [ ] ✅ Juvenile teams: the club's juvenile name ("Royal Unique FC B"), a **gold ring** round the logo for clubs in both competitions, age pills ("U13 · 1 waiting"), right "N waiting" or "Screened"
- [ ] ✅ 🔍 in the app bar: search a team, player name, ID ("GE26") or shirt ("#9"); "Players · n" with the matching letters marked, then "Teams · n"; no match: the No match picture

**MT-d FA Fixtures (MT4, MT4e)**
- [ ] ✅ Pill switch **Division | Juvenile** (Juvenile violet); Juvenile shows **All · U13 · U15 · U17** pills
- [ ] ✅ Season card: "Division League · 2026/27", **Matchday N of M**, "Next up · Sat 9 – Sun 10 Jan"; boxes **matches** (without postponed / cancelled), **played**, **postponed ›** (scrolls to Postponed), **no referee ›** (light gold; opens Appoint officials for that matchday)
- [ ] ✅ On a **match day**: a second card **Today** (navy to teal; violet to blue for Juvenile) with a breathing green dot, "N matches today", "First kick-off 3:00 pm", boxes **to play**, **postponed** (soft red), **no referee**; two dots under the cards; they **slide every 3 s**, stop while your finger is on them, and swipe by hand; tapping a dot goes to that card
- [ ] ✅ Headings "Matchday 4" with the days under them and a pill **Officials · 2 to set ›** (light gold) or **Officials set ›** (blue): it opens Appoint officials
- [ ] ✅ Match cards: both crests big, names under them, the time in the middle (PM small) and the day; ground at the bottom with **Officials set** (green), **2 of 5 officials** or **No referee yet** (gold); postponed: red edge, red TBC, the reason; cancelled: faded; Juvenile: age pill and "2 × 40 min · U13 players may play up"; a B side keeps its gold ring; a renamed team keeps its "Previously …" pill
- [ ] ✅ 🔍 in the app bar: "Find a team's matches"; "2 matches with "ojo"", the letters marked; no match: the No match picture
- [ ] ✅ No matches: the picture with a calendar, "No matches yet"
- [ ] ✅ **Make the season** (white, gold sparkle) and **Add a match** (blue): two round buttons side by side; both still open their pages

**MT-e Competitions (MT4)**
- [ ] ✅ Fixtures › 🏆: navy card "N competitions this season", boxes **leagues**, **cups**, **gala** and light-gold **to draw** (only when there are cups)
- [ ] ✅ League cards: Division (teal square), Juvenile (**violet** now, not gold); "10 teams · home and away" / "6 clubs"; a green bar "Matchday 4 of 18" with the %; tags **Next: Sat 9 Jan**, red **1 postponed**, Juvenile's U13 / U15 / U17; tapping a card opens Fixtures on that league; the round ⋯ still offers **Postpone**
- [ ] ✅ No matches yet: the league card says "No matches yet" with a gold **Make the season** tag
- [ ] ✅ Cups and Gala in one card: the cup with a gold square, "Knockout · 10 teams · not drawn yet"; a Gala shows its **day as a green calendar block**; the gold **Draw** tag; none yet: the picture "No cups or Gala yet"
- [ ] ✅ A postpone that stopped: a light-gold card on top ("Division League postpone stopped", 42 of 90 moved, who started it, a gold bar) with a blue **Finish** pill that still finishes it
- [ ] ✅ **New cup or Gala** is a blue floating pill

**MT-f List and matchday dropdowns (MT4b, MT4d), FA and team Fixtures**
- [ ] ✅ Under Division | Juvenile two pills: **Coming up N ▾** (blue edge) and **All matchdays ▾**; the tab opens on Coming up every time
- [ ] ✅ The list pill's card: **Coming up** (blue, "Not played yet, soonest first"), **Results** (green, "Played, newest first"), **Postponed and cancelled** (red, "With the reason"), each with its count; the chosen one is tinted
- [ ] ✅ Coming up: the season card (and Today card) and the matchdays still to play; Results: played matches by matchday, newest first, no season card (the result cards come in MT-g); Postponed and cancelled: "Postponed" and "Cancelled" headings with their cards
- [ ] ✅ The season card's **postponed ›** opens the Postponed and cancelled list
- [ ] ✅ The matchday pill's card: **All matchdays**, then each matchday with its days; **green** number = played, **blue** = next; choosing one turns the pill navy (gold in dark mode), filters **all three lists**, and shows **✕ Show all matchdays**
- [ ] ✅ An empty list for that matchday: the picture and "Nothing coming up on this matchday" / "No results on this matchday yet" / "Nothing postponed or cancelled" (with a tick)
- [ ] ✅ Team Fixtures (List): the same two pills; Coming up keeps the Next match card; the Calendar shows every matchday whatever the pill says

**MT-g Result cards and the Match result page (MT4b)**
- [ ] ✅ FA Fixtures › Results: a **green** card "Division League · results", "N played of M", boxes **results to come** and **Phase 4 · scores from reports**
- [ ] ✅ Result cards (different from Coming up on purpose): a **navy date strip** (SAT / 2 / JAN), the two teams on two rows with small crests and "–" score boxes, a gold **Result to come** tag and the ground; on the right **—** (FA) or a grey **?** (team); Juvenile shows the age pill
- [ ] ✅ Team Fixtures › Results: a navy card "Royal Unique FC · Division", **Last N** "newest on the right" with **?** circles, boxes **played** and "Results come with the referee's report · after Phase 4"; then each played match under "Matchday N"
- [ ] ✅ Tap a result: the **Match result** page (Division · Matchday 3): navy scoreboard (day, ground, both crests, "– –", gold **PLAYED**), the **Result to come** card with the steps **1 · Played** (green, the day), **2 · Report sent**, **3 · Approved**, and **Open match details**, which opens Match details as before (FA and team)
- [ ] ✅ Coming up and Postponed and cancelled cards still open **Match details** directly

**MT-h Notes to the rest of the league (MT4c)** (deploy the rules to dev first)
- [ ] FA: postpone a Division match (Apam Youth v Royal Unique FC, reason "Waterlogged pitch"). Log in as a **third** Division club: the bell has **A league match was postponed**, "Matchday 4: Apam Youth v Royal Unique FC is postponed, new date to come. Reason: Waterlogged pitch.", and **Open the match** opens that match
- [ ] The two playing clubs get only their own note (Match postponed), not this one
- [ ] Postpone with a new date: the text says "is postponed, now Sat 21 Nov, 3:00 pm"
- [ ] Cancel a match: **A league match was cancelled** "… is cancelled. Reason: …"
- [ ] Two in one day: one note "2 league matches postponed", the details list both, the button opens Fixtures
- [ ] A U15 match: Juvenile clubs get it, starting "U15 · Matchday …"; Division-only clubs don't
- [ ] A whole league postponed (Competitions ⋯): each club still gets one note about its own match (no extra note)

**MT-i Team Squad (MT5)**
- [ ] App bar: the club's logo as a rounded square, name, short name · town, 🔍 and the bell (no 🔍 when there are no players)
- [ ] Clubs in both: the Division | Juvenile pill switch (Juvenile violet); Juvenile shows U13 · U15 · U17 pills with counts
- [ ] The navy card (violet for Juvenile): "12 players of 30", a green bar and "10 more to match-ready (18)" ("Match-ready" at 18), four boxes approved · pending (screening) · rejected (not passed) · suspended
- [ ] Tap a box: only those players, a white ring on the box, "Showing pending players · Show everyone"; tap it again (or Show everyone) for everyone
- [ ] A player sent back: the white card with a red edge "1 player needs correcting"; a tap shows them
- [ ] Juvenile: the screening day as a small card with the date block, time, place, what to bring and "2 waiting"
- [ ] Photo cards: GK / DEF / MID / FWD squares with a thin line, the number in a navy bubble, gold C / VC (set on Profiles), the strip APPROVED (green), AWAITING FA (gold), CORRECT IT (red), SUSPENDED · 2 LEFT (solid red)
- [ ] 🔍: type "yaw", "GE26-00" or "#10": "2 players match", the words marked on the cards; nonsense shows "No match"
- [ ] Registration closed (League settings): the grey card and the grey "Registration closed" pill (a tap explains)
- [ ] No players: "Build your squad" and the blue "Add your first player"
- [ ] Juveniles in the Division still at the bottom (clubs in both)
- [ ] The same new cards on Positions, Profiles and the FA's team page (their words as before), light and dark

**MT-j Team Fixtures (MT6)**
- [ ] App bar: "Fixtures" and the club's name (Juvenile: its side name, e.g. "… B"), the 📅 icon and the bell; 📅 shows the month calendar, the icon changes to a list, tap again for the list
- [ ] Clubs in both: Division | Juvenile pill switch (Juvenile violet); Juvenile with more than one age group shows All · U13 · U15 · U17 pills
- [ ] Coming up: the blue card "Next match · Matchday N": both crests, kick-off time and date, HOME or AWAY, three boxes: the kit you wear ("home kit" / "away kit"; clubs with kit photos see the photos), the sheet ("Thu · sheet due ›" gold, "Saved" green, "Locked"), the ground
- [ ] Tap the sheet box: makes or changes the sheet (after the lock: opens it on Check); tap the card: Match details
- [ ] Swipe left (or wait 3 s): "your season": Matchday N of M, the last results, played · to play · postponed ›; postponed › opens Postponed and cancelled
- [ ] Match day: the card turns teal (violet for Juvenile) with a pulsing dot "Match day today", "3 h 20 min to kick-off", "sheet locks ›" with the time, and "N of 5 officials ›"
- [ ] "After that": Matchday headings and match cards with HOME / AWAY and a sheet pill: Sheet saved (green), Sheet due Thu (gold, within a week), Sheet opens soon (grey), Sheet locked
- [ ] Choose a matchday: only its cards (no swipe pair); Postponed and cancelled show the same cards; Results as in MT-g
- [ ] Light and dark, a small phone and a laptop

**MT-k Player profiles (MT7) and the floating search card**
- [ ] Profiles: "Player profiles", the club · Division, 🔍 and the bell (no 🔍 with no players: "No players yet")
- [ ] The green-into-navy card: "6 can play of 12", the gold C and VC with the captain's and vice-captain's names (set on a profile), boxes available · injured (red when any) · unavailable
- [ ] Tap a box: only those players, a white ring on it, "Showing injured players · Show everyone"; available says "the ones you can pick for a team sheet"; tap again for everyone
- [ ] All · GK · DEF · MID · FWD pills with counts; one position shows rows by detailed position (LB, RCB …)
- [ ] Cards: AVAILABLE (green), INJURED (red), UNAVAILABLE (grey) for approved players; AWAITING FA / CORRECT IT for the others; "RCB · 24 yrs", "1.82 m · Right"; a tap opens the profile, Back returns here
- [ ] 🔍 on Profiles: type "yaw": a white card floats under the box with the two names (photo, name with "Yaw" marked, ID · #number · position); tap one: its profile opens
- [ ] "Show all 2 in the list" (or the keyboard's search / Enter key, or a tap on the page) folds the card; typing again or tapping the box brings it back
- [ ] The same card on Squad (opens the player), FA Teams (the team request), FA Players (players first, then teams; Juvenile: children, then teams), FA Fixtures (matches, "Matchday 4 · Sat 9 Jan · 3:00 PM"; on Results it opens the result)
- [ ] More than 6 matches: 6 on the card, "Show all N in the list"; ✕ closes the search and the card
- [ ] Light and dark, a small phone and a laptop

**MT fixes (21 Dec 2026)**
- [ ] Profiles, a club in both: Division | Juvenile at the top; Juvenile shows U13 · U15 · U17 pills with counts, the violet card, and "No players yet" for an empty age group
- [ ] Dark mode: every hero card is the bright blue (violet, green, teal) as in light mode, and the boxes on it are easy to read (Teams, Players, Fixtures, Squad, Profiles, Homes, Match result, More, About, Help)
- [ ] FA Teams: tap "suspended ›": the Suspended teams page (logo, reason, since / until, by whom); a tap opens the team; none suspended: the picture with a tick
- [ ] FA Teams: on opening, neither New teams nor Changes is lit; tap New teams (or Pending): lit; tap Rejected or Approved: not lit
- [ ] Every empty list shows the picture with its own icon and words (a team with no players on FA Players, To review / Approved tabs, People, Notifications, Announcements, Referee Matches …)
- [ ] Search with no match: the "No match" picture on the floating card, nothing under it; change the words and the names come back

**MT-l Homes (MT8)**
- [ ] FA Home, League at a glance: four tiles like the More tiles (a soft colour at the top, a solid square icon, ↗ top right, a faint big icon bottom right): Teams (crest), Players approved (your passing picture, "+N this week" pill), Fees collected (green bar), Squads ready (violet bar); each opens the same page as before
- [ ] FA Home: Players by competition (blue wash) and Players by position (green wash) have faint bars in the corner; the charts and the Division | Juvenile switch work as before
- [ ] Team Home, Squad at a glance: Division players (bar), Match-ready (gold / green / red), Juvenile with U13 · U15 · U17 pills, Matches this season (your calendar picture, bar); each opens the same page
- [ ] Light and dark, a small phone and a laptop (4 tiles in a row)

**S11f Dropdowns alike**
- [ ] FA and team Fixtures, on a 360 phone: open "Coming up ▾" and "All matchdays ▾": both menus are the same width, the lines the same height; the counts (12, 24, 3) sit fully inside; "Postponed and cancelled" wraps onto two lines neatly; Coming up's grey line says "Soonest first"
- [ ] Referee › Matches: "Coming up ▾" and the filter menu have the same look
- [ ] Light and dark

**S11g Typing in a slide-up sheet**
- [ ] Android Chrome (and its home-screen app): Can't make it, cancel a match, a check note, Email / Office / Directions (League settings): tap the box: the sheet sits just on the keyboard, its top in sight, never past the top of the screen; type 8 lines: the box grows and scrolls inside the sheet; the buttons stay reachable by scrolling
- [ ] iPhone 8 Safari (and its home-screen app): the same sheets: the keyboard opens once the sheet has slid up; the sheet is not pushed off the top; after closing the keyboard the page sits where it was
- [ ] The other sheets you type in: FA corrections (Save this correction?, name fix), reject / ask with a reason, suspend / lift a team, lift a player's suspension, postpone / new date, an edited season match, bank account (and Choose the bank's search), appoint an official (search), team officials editor, shirt number: none goes past the top with the keyboard open
- [ ] Android app: the same, unchanged

**S11e Pull to refresh**
- [ ] On each main page, pull down from the top: FA Home, Teams, Players, Fixtures; team Home, Squad, Fixtures, Profiles; referee Home, Matches; Notifications (any role). The ball comes down with your finger ("Pull to refresh", then "Release to refresh"), spins, then "Up to date · just now" at the bottom for 2 s
- [ ] A short page (e.g. Notifications with 1 note) can be pulled too
- [ ] Change something on another device (approve a player, add a match), pull on the first: it shows without leaving the page; the page never goes blank (no skeleton) while it refreshes
- [ ] Wi-Fi and data off, pull: no spinning; a dark pill "You're offline · showing what you saw last" at the top; what you saw stays
- [ ] Wi-Fi on but no internet (router unplugged): the ball spins at most about 8 s, then "Couldn't refresh. Check the internet."
- [ ] Android app, Android Chrome home-screen app, iPhone home-screen app (Safari): the pull works with a finger in all three; it pulls only from the top (scrolled down, it scrolls)
- [ ] Laptop (wide window): a ↻ beside the bell on those pages (white on the Homes' blue header); click: it turns, then a toast "Up to date · just now"; a phone or tablet shows no ↻
- [ ] Light and dark (the disc is dark in dark mode)

**S11d Referee Matches dashboard**
- [ ] Referee › Matches: the deep blue card with your next match (crests, time, date, the ground in the middle), boxes: your place (tap: Match details), this week, done this season (tap: Played)
- [ ] On match day the card is teal with "Match day today" and the time to kick-off
- [ ] Coming up ▾: Coming up / Played / All my matches with counts; Played cards are dimmed with a grey "Played" by the date
- [ ] Filter ▾ ("Any match"): Competition (Both / Division / Juvenile) only for a referee with both; My place only lists the places you were given; choosing one turns the pill navy with its name; "Any place" / "Both" clears it
- [ ] 📅: the month with a violet R / A1 / A2 / 4th / C on your match days (grey when played); tap a day: the match; ☰ goes back
- [ ] 🔍: type a team or a ground: the matches float under the box; tap one: Match details
- [ ] On a match where you are not the referee: "Referee <name>" under the teams
- [ ] FA › Fixtures: each card shows "Referee <name>" under the teams (gold "No referee yet" when none); no "Officials set" / "2 of 5 officials"
- [ ] Team › Fixtures: a match more than 24 h away says "Referee named the day before"; within 24 h the referee's name shows
- [ ] Light and dark, a small phone (360) and a laptop

**S11c Referee colours as kits**
- [ ] FA or an official: Match details › Officials: under the card "Referee colour for this match:", then small kits (shirt in the colour, black shorts) with the name under each and "or" between them
- [ ] Referee Home, Your next match: "Kits:" shows the two teams' kits as small kits (a club with photo kits: a small photo of its shirt); "You wear:" shows two referee kits beside "black or" "yellow" (or the colours that fit)
- [ ] Dark mode: the black kit still shows (thin outline)
- [ ] A small phone (360 wide): the kits wrap neatly, nothing cut

**S11b Try again really tries again**
- [ ] Signed in, Wi-Fi off, log out and in (or a phone that never opened the app since 21 Dec): after 8 s the card "No internet connection"; Wi-Fi on: within a few seconds it goes on to Home by itself (no tap)
- [ ] The same card, Wi-Fi on but no internet (router unplugged / phone hotspot with no data): "Connection dropped"; get internet back, press Try again: Home comes within a few seconds, without closing the app
- [ ] Press Try again with Wi-Fi still off: the lines start again, and after 8 s the card comes back (never stuck)
- [ ] Signed in before, Wi-Fi off, open the app: your Home opens from the phone's copy (FA, club and referee)
- [ ] Signed out, Wi-Fi off: intro or Log in as normal

**S11a One welcome per app open**
- [ ] Web / bookmark, slow network: under the ball the lines roll ("Warming up…", "Pumping the balls…" …); the app then says "Good morning/afternoon/evening!" once and goes on with the NEXT line, not "Warming up…" again
- [ ] First time on the phone: intro → Log in → after pressing Log in only the logo in the middle, the small rolling ball and "Signing you in" (no greeting, no gold bar), then Home
- [ ] Sign up the same: "Signing you in", no greeting
- [ ] After Log in with Wi-Fi off: after 8 s the "No internet connection" card with Try again
- [ ] Phone set to less motion (reduce motion): only "Warming up…" under the web ball, no rolling
- [ ] Wi-Fi off, signed out: the intro or Log in comes after the normal start (no 6 s wait for fonts)
- [ ] Intro page 1: the team crest sits inside its white circle with room all round
- [ ] Android app: the start as before (greeting, lines), and "Signing you in" after Log in

**MD-fix Who may see a match's sheets**
- [ ] Chairman: open a played match: the official sheet (PDF), both sheets and the players check show. Log out
- [ ] Same browser, log in as the referee who was its commissioner: Matches › the played match: Both team sheets (with IDs), Players check (Closed · N checked, View), Official team sheet PDF all show, no "No sheet saved" unless a team really saved none
- [ ] Log out, log in as a club of the match: its own sheet and the opponent's (from the lock); no players check
- [ ] A referee NOT appointed: the match's sheets never show
- [ ] Turn the internet off on Match details (officials): a red line "Couldn't open it" with Try again, never "No sheet saved"; internet back, Try again shows the sheets
- [ ] Open a match as its referee a few minutes before the lock and wait: about a minute after the lock the sheets appear by themselves
- [ ] FA replaces the commissioner after the match: the old commissioner still sees the sheets and the check (can't record); one replaced the day before sees nothing
- [ ] FA postpones a match (no new date) after its sheets locked: its officials still see the locked sheets

**S10 Bookmark start**
- [ ] iPhone bookmark (and Android Chrome bookmark): from the tap the logo is already its full size (182) in the middle; it never starts small and jumps
- [ ] On mobile data: after half a second a white football turns in a gold ring under the logo; it disappears when the greeting screen comes and doesn't come back until you open the app again
- [ ] On fast Wi-Fi: the ball may not show at all (the app is ready first): that is on purpose
- [ ] Pinch-zoom on pages still works where it did before

**BK2 Slide-up sheets**
- [ ] More › Log out: a sheet slides up from the bottom; the red circle with the white logout icon pops in; "Log out?" and the same words; Cancel closes it (still logged in); Log out logs you out
- [ ] FA match ⋯ › Cancel: slides up, the keyboard opens, the box and both buttons stay above it; "Cancel match" is grey until 3 letters; Keep it closes it
- [ ] Competitions › a league's ⋯ › Postpone (and a Gala's): slides up with the date, the gold note and the reason box
- [ ] Juvenile screening › a day's Cancel: slides up; the reason may stay empty
- [ ] Check players (commissioner) › Doesn't match: "What did you see?" slides up; Record is grey until the note is long enough
- [ ] Referee Match details › Can't make it: slides up (gold); Tell the FA is grey until 3 letters
- [ ] League settings (chairman) › Help & contact: Email, Office and Directions slide up; a wrong email stays open with a red line; an empty box clears the value; Phone, WhatsApp, Office hours, fee and season stay pop-ups
- [ ] League settings › Help & contact: the WhatsApp row shows the real WhatsApp logo on green
- [ ] Short ones are still pop-ups: Record cash, approve / delete / publish questions, the officials picker
- [ ] Light and dark, a small phone (the long text never hides behind the keyboard) and a laptop

**4a1 The referee's match report** (a match whose kick-off has passed, both sheets saved)
- [ ] Main referee › Matches › the match: "Your match report" at the top; before kick-off, and for the other officials, it isn't there
- [ ] Write the report › Goal: pick the player, type the minute; 45 or 90 opens the small + box; Add: the score flips (the old number falls, the new one lands)
- [ ] Tap the goal › Add the assist: the scorer and players not on the pitch can't be picked; a penalty or own goal never asks for one; an own goal counts for the other team
- [ ] Card: Add stays grey until a reason is picked or typed; a second yellow for the same player shows yellow and red
- [ ] Sub: who goes off, who comes on; the reason may stay empty; a team's first Head injury isn't counted and gives the other team one more; its second one counts as a normal substitution, and the sheet says so
- [ ] Notes and check › Times: Kick-off, Half-time, Second half, Final whistle; a half-time after the second half gives "The times are not in order"
- [ ] Card for a coach: "Violent or aggressive conduct" shows for Red only
- [ ] Half-time / Full time › Added time?: set it for each half; a faint line to both sides closes each half, also on the live timeline and the approved one
- [ ] Tap any line: Correct it, or Remove; a goal by a player who is no longer on the pitch gets a red line
- [ ] Turn the internet off with the report open, add a goal, Done for now, open it again: everything is there; "Continue the report" shows when it was saved
- [ ] A U15 match: the minutes stop at 80, added time after 40 and 80 (U13: 25 and 50)
- [ ] iPhone 8, dark mode, and a laptop (players on the right: tap one, then say what happened)

**4a2 The live log** (deploy the rules first; a match past kick-off with a referee, a 4th official and both sheets)
- [ ] 4th official › the match: "You are the 4th official" › Open the live log. The referee and the commissioner don't have it. Take the 4th official off: now the commissioner has it
- [ ] Goal: the minute box starts on the minute being played; Add: the score flips and the bar says "Saved and synced"
- [ ] Card with no reason: allowed, "No reason yet"
- [ ] Half-time asks for the added time; Start the second half; Full time; then "Finished. The referee takes over"
- [ ] Internet off: add a goal: "Saved on this phone". Close the app, internet on, open the app: it syncs by itself
- [ ] Referee › the match: "Already filled from the live log…" › Check the report: everything is there, the card says "Reason needed"
- [ ] Referee changes something (it is theirs now); the 4th official adds two goals: they wait in "New from the live log"; Add takes one, Add all the rest
- [ ] The referee writes a goal the 4th official also logs (within 3 minutes): "You have this at 66'", and Add all leaves it out
- [ ] Skip on "You have this at 66'": the row goes and doesn't come back; the report is unchanged
- [ ] A substitution with Injury or Head injury: the two arrows with a red plus on the timeline; in the player list the red arrow with a plus beside the shirt that went off
- [ ] The 4th official corrects a scorer the referee already took: the box says "Corrected in the log", Use replaces it
- [ ] Log in as a club: nothing about the live log anywhere

**4b1, 4c1 Sign and send, score now, details later** (deploy the rules first)
- [ ] Referee › Notes and check: with a red line left the button says what is missing; a tap on a red line goes to the timeline
- [ ] Sign and send: the whole report on one page; Send is grey until you tap the yellow line at the bottom; your name writes itself; Send to GEDFA; then it can't be changed, only read
- [ ] Go back before sending: the signature is gone, sign again
- [ ] FA › Review the report › See the signed report: the same page with the signature
- [ ] Internet off, sign: "Signed. Waiting for signal"; close the app; internet on, open the app: it goes by itself
- [ ] Club, before the approval: the score on Fixtures › Results and the match, with "Report with the FA"; no scorers, cards or timeline
- [ ] FA › the match › Review the report: add an assist (no warning); remove a goal (warning; "Change the score")
- [ ] Club: "Score corrected by the FA" under the new score
- [ ] FA: Send it back with a reason. Referee: sees the reason, corrects, signs again
- [ ] FA: Approve. Both clubs: the timeline with the small grey reasons; the grey label is gone; another club sees only the score
- [ ] FA › Award a result › To a team: 3–0, Art. 33. Club: "3–0, awarded by the FA (Art. 33)", "Score on the pitch: …" under it. Remove the award
- [ ] Abandoned match: no score counts until the FA awards one

**4b3 The signed sheet photo** (deploy the Firestore and Storage rules first)
- [ ] League settings › Match reports › Signed sheet photo: the chairman switches the Division on and saves; another FA official can't
- [ ] 4d1: a Juvenile match doesn't ask for the photo while only the Division is on
- [ ] 4d1: Commissioner's report › Division, Juvenile: the line under the title says "On for the Division only", "On for both" or "Off for both"; Save; Recent changes says "Commissioner's report, Division: off → on"
- [ ] Referee › Sign and send: first "Sheet photo"; take one; Take it again works; Next: sign; send
- [ ] Internet off after the photo: sign and send: "Signed. Waiting for signal"; internet on: both go
- [ ] FA › Review the report › See the signed sheet photo: zoom in, the signatures can be read
- [ ] Switch it off: the photo page is gone

**4c2 The played sheet** (deploy the Firestore rules first)
- [ ] A club picks its 11: no P yet. It saves the sheet: every starter has P at once, the bench has none. It changes the 11 and saves: the P's follow
- [ ] After kick-off a club still sees only P, even after the referee sends the report
- [ ] 4th official logs a substitution: on the referee's, 4th official's and commissioner's sheets the substitute gets S with ↑ and the player off gets ↓, by themselves
- [ ] FA approves the report: both clubs, the FA and all five officials see every mark, the line "Played · Full time …" and unused substitutes in grey
- [ ] The PDF before the approval: P ticked for the 11, empty boxes for the bench to write S by hand, a short key, nobody in grey
- [ ] The PDF after the approval: the green PLAYED band and the marks, on one page, captains' lines still there

**4b2 The 24 hours** (deploy the rules first)
- [ ] Referee, 2 hours after kick-off, no report yet: Home › Needs you "Match report: RUF v OJO", "Send it by …", "23 h left"; the bell has "Write your match report"
- [ ] With 3 hours left, then late: the bell has a new note each time; Home says "2 h late" in red
- [ ] Send the report: the row and the notes are gone
- [ ] FA, once it is late: Home › Needs you "Match reports late" with the referee's name; the bell "A match report is late"
- [ ] FA sends a report back: the referee's Home "Your match report came back" with the reason
- [ ] Referee › More › My profile › Phone: a wrong number is refused; 024 123 4567 is saved. FA › the match: Call the referee opens the dialler; without a number it says where the referee adds it

**The 4th official isn't here** (deploy the rules first)
- [ ] Commissioner, from 1 hour before kick-off, with a 4th official appointed: "Live log: … keeps it" and "The 4th official isn't here"
- [ ] Tap it, "I keep the log": from kick-off "Open the live log" is yours; the 4th official's phone no longer has it; the FA sees it under Officials
- [ ] "The 4th official has arrived": it goes back to them, with everything logged so far

**4a3 How it ended, notes and check** (the referee's report)
- [ ] After the match the button says "Next: how it ended"; before that "Done for now", with "Stopped, or not played?" under the timeline
- [ ] Abandoned: needs a reason (picked or typed) and the minute; the button says what is missing. The timeline then ends with "Abandoned at 64'"
- [ ] A team didn't turn up: pick the team or Both teams; Walkover: the team, why, the minute (0 = refused to start)
- [ ] Change your mind to Full time: the reason and minute go
- [ ] Notes and check: green ticks for what is right, a red ! for what is missing (a card's reason, added time, the final whistle)
- [ ] Set the three times; incidents (one typed) and a note; Save report goes back to the match; open it again: all there
- [ ] ← and the phone's Back go one page back, not out of the report
- [ ] Extra time and penalties: wait for cup matches (3.0c2)

## 23. Home redesign (HT)

**HT1 Everyone** (each role, phone and laptop)
- [ ] The selected tab: a blue pill whose lower edge is gold, one shape; no separate gold line at the bottom
- [ ] Scroll down on Home, tap **Home** again: ✅ it glides back to the top. The same on every other tab
- [ ] More › Settings, then tap **More**: ✅ the first tap closes Settings; scroll down, tap again: ✅ back to the top
- [ ] Scroll down on one tab, go to another and come back: ✅ the first is where you left it
- [ ] FA Home › Season stats: **Most assists** has the gold boot (as in a match's timeline)

**HT2 Referee Home** (deploy the rules first)
- [ ] Another day: Next appointment with big kits, "You: black or …" in the middle; Directions opens Google Maps; the other officials with their places
- [ ] Coming up: the soonest first; "All matches ›" opens Matches; My season › Open opens Matches on **Played**
- [ ] On the match's day: the header counts down to kick-off; the steps, Pack this, With you today
- [ ] Can't make it (also on match day): the card turns gold with the time and your reason; the FA gets a note
- [ ] "I can come after all": the normal card is back; the FA gets a note. From kick-off the button is gone
- [ ] 1 hour before kick-off (+ 1 min): "Both team sheets are open"; the button opens the match **at the sheets**, lit up in gold
- [ ] During the match: referee "Open the timeline", 4th official "Open the live log"; the score follows the log
- [ ] After it: "Match report to write" with the hours; sent = grey; sent back = gold with the FA's reason
- [ ] FA changes an official **less than 24 h** before kick-off: both clubs get a note with the name; it opens the match at the officials
- [ ] FA changes an official **more than 24 h** before: the clubs get nothing

**4d2 Home ground** (deploy the Firestore rules first)
- [ ] Register a club: step 2 of 7 is Home ground, with the name and directions from step 1 already there; Skip for now goes on; the review says "Later, in Team profile"
- [ ] Register another club with some answers: the FA sees them on the request; after the approval they are in the club's Team profile
- [ ] Team Home, nothing filled in: "Add your home ground details…"; Not now hides it; Add them opens the form
- [ ] Team profile › Home ground › Fill it in: a wrong phone number is refused; a tap on a chosen answer takes it back; Save; the FA's bell says the club updated its home ground
- [ ] FA › Teams › the club › What the ground has › Change: saved; the club sees it

**4d3 The commissioner's form** (League settings: Commissioner's report on for the Division **before** the match kicks off; you are its commissioner)
- [ ] Match details: one card "You are the commissioner" with Players check, Live log and Your report; before 2 hours to kick-off the report says when it opens
- [ ] From 2 hours before: Start opens the nine sections; answer some with the internet off; close the app and open it again: the answers are there
- [ ] Medical and safety: "Club says" shows what the home club filled in, or "Club hasn't said"; Ambulance Not there shows the red warning; It arrived later than 30 minutes before kick-off shows the gold note
- [ ] Any No, Poor or Absent: "What happened?" slides up; Cancel leaves "What happened? Needed" in red
- [ ] Kick-off later than planned: "Why it started late" appears
- [ ] Check players, then open Player check in the report: the numbers and whoever doesn't match are there
- [ ] Switch off for the Juvenile: a U15 match has the card with only two jobs
- [ ] No 4th official: the live log has the big button while they play; "Not here?" and "The 4th official has arrived" still work

**4d4 Read, sign and send** (deploy the rules first; League settings on before kick-off; you are the match's commissioner)
- [ ] Answer everything during the match: the button says "Send it after the match" and can't be tapped
- [ ] After the match: Read and sign, read the page, tap the line (your name writes itself), Send to GEDFA: "Sent to GEDFA" with the time; See my report shows the page, nothing can be changed
- [ ] Go back from the page before sending: the signature is gone, the answers are still there
- [ ] Internet off, sign and send: "Signed. Waiting for signal"; close the app; internet on, open the app: it is sent by itself
- [ ] Match details: "Sent ..." with See; the referee's match report: Read it, once the referee has sent theirs. It has the goals, cards and times, and nothing to change
- [ ] After the referee has sent: The match in your form is filled with their times; From the app shows cards and substitutions
- [ ] Live log › See: the closed log, read only
- [ ] As the referee, a 4th official and a club: nowhere is the commissioner's report to be found
- [ ] The club opens Team profile › Home ground and saves; the commissioner of a match at that ground sees "Club says"; of a match at another ground, nothing

**4d5 The FA reads it** (deploy the rules first; a commissioner's report has been sent)
- [ ] FA Home: "Commissioner's reports to read" with "1 has something poor"; a tap opens the Commissioner tab
- [ ] Match reports: "To read" with what is poor; a late row says "referee"
- [ ] The Commissioner tab: Look at these first, then nine sections; the Referee tab is as before
- [ ] Send it back to correct, with a reason: the commissioner's bell and Home say it came back; they correct, sign and send: it is in "To read" again
- [ ] Mark as read: "Read by ..." instead of the buttons; the commissioner sees "The FA has read it"
- [ ] An FA official who was the commissioner: no buttons on their own report, and it isn't in their list; another FA official can mark it
- [ ] Laptop: both reports side by side, no tabs
- [ ] A match without the switch: "Review the report", one page as before

**4d6 The 24 hours** (deploy the rules first; the switch on before kick-off, a commissioner appointed, no commissioner's report sent)
- [ ] The commissioner's Home after the match: "Commissioner's report to write" with "Send it by ..." and the hours left; the bell says so too
- [ ] With an answer already given the button says "Continue the report"
- [ ] The card on Match details: "Send it by ..." after the match, "It was due ..." after 24 hours, and the report can still be sent
- [ ] 24 hours after the final whistle, FA Home: "1 commissioner's report is late" with Call; a tap opens the Commissioner tab, with a red dot
- [ ] Match reports: the late row says "commissioner"
- [ ] Remind: it says Reminded and rests 10 minutes; the commissioner's bell gets the note
- [ ] The commissioner sends it: every late line goes; the FA reads "Sent late."
- [ ] An FA official as commissioner: their own bell reminds them; no Call or Remind on their own
- [ ] A match without the switch at kick-off: nothing about a commissioner's report
- [ ] An FA official adds a phone number in More › My profile; Call rings it when they are the late commissioner

**4d7 The group photo** (deploy `firestore:rules` and `storage` first; a commissioner appointed, both sheets saved, from the lock to 2 hours after kick-off)
- [ ] The commissioner records "Doesn't match" for one player: Match details shows "A face doesn't match" with the time it is due; so do the club's Match details and both bells
- [ ] The other club sees nothing about it
- [ ] Take the photo, tick the player, Send to the FA: the row says "Sent to the FA", the card turns green
- [ ] Choose from the gallery: the row says "From the gallery", never "Taken"
- [ ] Flight mode: "Waiting to send"; close the app, open it again with signal: it goes by itself, once
- [ ] The commissioner changes the player to "Matches": the card goes for both
- [ ] Two players: a photo of one, and the other is still asked for
- [ ] The club sends one too: the FA sees both with the sender and the times; the club and the commissioner see only their own
- [ ] The commissioner's form, section 2: the group photo button; the FA's page says "Group photo sent." or "No group photo yet."
- [ ] 24 hours after the final whistle with no photo: FA Home "1 group photo is late", Match reports, and Call the commissioner / Call the club on Match details; the photo can still be sent

**4d8 A referee alone** (deploy `firestore:rules` first; the switch on before kick-off, both sheets saved, only a referee appointed)
- [ ] Match details, 2 hours before kick-off: "You are the only official" with four numbered jobs; only one has a blue button
- [ ] From the lock: Check players works for the referee; "Doesn't match" asks them for the group photo
- [ ] At half-time: Open the live log, add the first half; Start the second half
- [ ] At full time: add the second half; the last button is "Finished. Check the report", and the match report is filled from the log
- [ ] If you press Start the second half only at full time, the report asks for the time instead of using the wrong one
- [ ] After sending the match report: "This match had no commissioner" with Write the commissioner's report
- [ ] The commissioner's form has no question about the referee; signed as "referee"; sent once
- [ ] The FA reads: "The referee wrote it: there was no commissioner."
- [ ] The FA appoints a commissioner: the card and Check players go from the referee's page, and the commissioner has them
- [ ] A referee with a 4th official but no commissioner: "You are the referee, with no commissioner"; the live log stays the 4th official's, with "Not here?"
- [ ] The switch off: three jobs, no commissioner's report
- [ ] 24 hours after the final whistle with nothing sent: the FA sees both reports late, with Call for the referee

**HT3 Age groups** (deploy the rules first, then League settings › Repair once, in a debug build)
- [ ] Register a team: tick Juvenile, pick nothing: "Choose at least one age group." and Next stays on step 1
- [ ] Pick U13 and U17: the line under the cards says so; Review and the FA's request page show them
- [ ] An old juvenile club still shows all three age groups, before and after Repair
- [ ] Team profile › Competitions › Ask: tap a group with players: it says why and stays; add a new one, Ask GEDFA: the gold note shows
- [ ] FA › Teams › Changes: Now and New with "U15 added"; Approve: the club's Home, Squad and Fixtures show U15
- [ ] FA › the team's page › Competitions › Change › Save: the club gets a note
- [ ] A club without U15: no U15 tab on Squad; Make the season for U15 leaves the club out
- [ ] Publish the U13 season: U13 can't be added or taken out any more, U15 still can

**HT4 Team Home** (no rules to deploy)
- [ ] A club with Division and juvenile groups: a pill for each side with a match, the soonest first; swipe or tap a pill; a gold dot = sheet not started
- [ ] A Division club: one match card, no pills, no Juvenile tile
- [ ] Needs you: a player sent back shows the name and the FA's reason; a tap opens the player to fix
- [ ] Recent results: choose U15, close the app, open it again: still U15; All results opens Fixtures on Results, on that side
- [ ] Squad tiles: Not available opens the Squad with only the suspended, injured and unavailable; Can play with only the others
- [ ] With GEDFA: tap "things wait for the FA": the list opens there
- [ ] Match day, no sheet: the header counts to the lock, red card; Start from last sheet opens the sheet filled in (nothing is saved until Save)
- [ ] Match day, sheet saved: the eleven small shirts show this match's numbers, the goalkeeper first
- [ ] After the lock (+ 1 minute): See their sheet, without reloading; after kick-off "The match is on"; after the referee sends the report, the score
- [ ] Two sides on the same day: a pill each with its time
- [ ] Laptop: matches and Squad on the left, the rest on the right; dark mode too

**HT5 Report and live log: header, free kick, penalty missed** (deploy `firestore:rules` first: until then the live log refuses the new choices)
- [ ] As the referee, open the match report and tap **Goal**, then a player. The sheet says "Goal" with the minute, the player and the team, and asks **How?** with six boxes: Open play, Header, Free kick, Penalty, Own goal, Penalty missed.
- [ ] Choose **Header**, tap **Add the assist**, pick a teammate: the name shows on the sheet. "No assist" takes it away again.
- [ ] Choose Free kick, Penalty, Own goal or Penalty missed: "Add the assist" is gone.
- [ ] Add a **Penalty missed**: the score does not change; the timeline shows the goal frame with a red cross and "Penalty missed".
- [ ] Tap that entry › Correct it › Penalty: it becomes a goal and the score goes up by one. Correct it back: the score goes down again.
- [ ] As the 4th official, do the same in the live log. The other officials' phones show the new kinds too.
- [ ] Check the report before sending: the paper says "Header · Assist …", "Free kick", and has "Penalties missed" only when there was one.
- [ ] Open a report sent before HT5: its goals still count, with no kind written beside open play.

**HT6 FA Home, Remind, watching live** (deploy `firestore:rules` first: until then Remind and Watch are refused)
Another day:
- [ ] As the FA, open Home. Needs you is first, then Next matches, League at a glance, Players, Season stats. The line under your name has the date and the season.
- [ ] Next matches: one pill for each date, the soonest first. Swipe or tap. A red number = matches with a problem. Take a referee off a coming match: the number goes up and the match shows "No referee yet".
- [ ] Tap **Appoint officials**: that matchday's officials open. The back arrow comes back to Home.
- [ ] Needs you: tap "… more can wait": screening, team changes and corrections open under it.
- [ ] Tiles: Teams opens the approved teams, Fees only who still owes, Squads ready only the squads that aren't ready ("Show all teams" brings the rest back), Match reports the late ones and those to review, Suspended players the list. A gold ring shows the place for a moment.
- [ ] Players: Competition and Position change in the same place.
- [ ] Search: tap the magnifier and type part of a player's name, a team, a manager's or a referee's name, or "RUF v OJO". Tap a result. On a laptop press **Ctrl K**; Esc closes it.
Match day (a match today):
- [ ] The header shows three numbers. Today is the first list, and matches with a problem are on top.
- [ ] A club without a sheet: tap **Remind**. The button says "Reminded" and "Again from …" (10 minutes later). In the club's bell there is a note; it opens the team sheet. The club's Home says "GEDFA reminded you at …".
- [ ] Tap **Call**: the phone dials the team manager (another official if the manager has no number).
- [ ] An official says "Can't make it": the match shows it with Call and **Replace**.
- [ ] After the lock, Remind is gone and only Call is left.
- [ ] While the 4th official keeps the live log, the score shows with "Live, not final". Tap **Watch**: the timeline moves by itself and nothing can be changed.
- [ ] The referee sends the report: Watch shows "The referee's report, official" and **Review the report**.
- [ ] The next day, if a report is missing after 24 hours: Yesterday shows "Late" with Call and Remind.

**HT7 Season stats** (no rules to deploy)
- [ ] As the FA, on Home tap **Open** on Season stats. The Home tab stays selected; the back arrow comes back.
- [ ] Overview: Matches (played of planned, postponed, cancelled, awarded), Goals, Results, Players, Discipline.
- [ ] Approve a match report, then open the page again: played, goals and scorers have moved.
- [ ] Tap the dropdown and pick Goals: everybody who scored, from the most down to 1. The same number shares a place (1, 2, 2, 4).
- [ ] Scroll down: the next names come by themselves, until "All … shown".
- [ ] Tap **Teams**. In All cards a team's bar is split yellow and red.
- [ ] Search part of a name: the place stays the same. An unknown name says "No match for …".
- [ ] Tap U15, then Cup: with nothing played there the page says so.
- [ ] On a laptop players and teams are side by side.

**My team 2, B: a picture per stat** (no rules to deploy)
- [ ] As a team: My team, tap the boot, then Share a picture: it opens on **Assists**.
- [ ] Tap Picture: Our season, Our players, then only the stats somebody has, each with its sign and "N players".
- [ ] Goals: "Our top scorers", the club's crest and name once under the title, only your own players, places 1, 2, 2, 4.
- [ ] An adult in first place in the Division has their photo. A juvenile in the Division, and U13, U15, U17: the crest, never a photo.
- [ ] A list with one name has a big card. One name on a cards list keeps a small place.
- [ ] More than 7 names: Top 7, or All on numbered pictures. Story fits 9.
- [ ] Choose League or U15 on the page first: the picture follows.
- [ ] As the FA: the pictures look as before.

**My team 2, A: clean sheets** (no rules to deploy)
- [ ] As a team: Season stats › My team. The list has five signs: ball, boot, hand, yellow card, red card.
- [ ] Tap the **hand**: the goalkeepers with the most clean sheets come first, their numbers in gold. Tap the ball: goals first again.
- [ ] A goalkeeper's small text no longer says "2 clean sheets".
- [ ] The numbers under the hand agree with Season stats › Clean sheets. A goalkeeper who was replaced has none for that match.
- [ ] On a small phone a long name takes two lines and can be read whole.
- [ ] Share a picture › **Our players**: the hand column is there, in the order the page is sorted by.

**My team 2, C: photos and logos while they load** (no rules to deploy)
- [ ] In Chrome press F12 › Network, choose **Slow 3G** and tick Disable cache. Open Squad: each photo box shows the human icon, never white, then the photo comes softly.
- [ ] The small round pictures show the initials first, the teams' logos their letters.
- [ ] Set the network back. Leave the page and come back: the photos are there at once.
- [ ] Choose **Offline** and open another list: the placeholders stay.
- [ ] Turn Data saver on (Settings): the lists look as before, no photo is downloaded.
- [ ] As the FA, Season stats › Goals › Share a picture on Slow 3G: Download stays grey until the photo is here; after 12 seconds it says "still loading".
- [ ] The same with Offline, for a photo that didn't load yet: "1 photo couldn't load" with Try again and Use the crest instead.

**"This season" on the player profile** (no rules to deploy)
- [ ] Team › Profiles, a player who scored: Goals, Assists and cards agree with My team
- [ ] A substitute who came on has 1 app more; one who stayed on the bench has not
- [ ] A player with no match yet: zeros and "Nothing yet…"
- [ ] The FA approves a report: the numbers move by themselves

**SS-E Results card and the ladder** (no rules to deploy)
- [ ] Team › Fixtures › Results: the blue card shows played, won, drawn, lost; they agree with the W / D / L of the matches under it
- [ ] A played match without a report: a gold "to come" box; it goes when the referee sends the report
- [ ] Juvenile, then U15: the card's name says U15 and counts only those matches
- The ladder can be seen when the Standings tile comes (Phase 5)

**SS-D Season stats for teams and referees** (deploy `firestore:rules` first, then press Repair once)
- [ ] FA: Season stats shows the same numbers as before
- [ ] FA: approve a report: its goals show in Season stats straight away
- [ ] Team Home, Season, **My team**: played, won, drawn, lost and the 8 boxes; tap a card or the boot: the players sort by it
- [ ] My team, the share icon: only Our season and Our players; Post and Story
- [ ] **League** at the top right: the whole league, your own players lit up, no share icon; other clubs' players have initials
- [ ] A club with only the Division sees no juvenile choice
- [ ] Referee Home, Season stats: the whole league, no share icon, no My team
- [ ] ← goes back to Home, for the team and the referee
- [ ] Referee: the team sheets, Check players, the live log and the report still work

**SS-C Pictures for everything** (no rules to deploy)
- [ ] Overview › Players shows each player's photo (initials without one, or with Data saver on)
- [ ] Goals, then the share icon: it opens on "Goals, players"; Picture has every other choice, players and teams
- [ ] Filters U15 and Cup: the picture says so. A U13, U15 or U17 player's name shows, never a photo; the same for a juvenile who is first in the Division
- [ ] Names, **All**: numbered pictures; ‹ › goes through them; Share sends them all together
- [ ] **Story**: a tall picture, nothing cut off
- [ ] Coming fixtures, then a matchday: teams, logos, day, time and venue; the home team at the left
- [ ] Matchday facts has yellow and red cards
- [ ] Every picture: GEDFA's logo on its blue, and a gold badge DIVISION 3 or JUVENILE U13 / U15 / U17
- [ ] iPhone 8: Share a list of several pictures on WhatsApp; Download saves each one
- [ ] No internet: logos that can't load give a gold note with Try again

**SS-B FA Home search finds screens** (no rules to deploy)
- [ ] Type "sta": Screens come first, then Players, Teams and Matches; tap Season stats: it opens, ← goes back to Home
- [ ] "SEASON", "scorers", "log out" find a screen; "Fees collected" opens only the teams that owe
- [ ] A player ID, #10, an official's name and "AFR v POT" still find what they did before

**SS-A Season stats, new layout** (no rules to deploy)
- [ ] Goals on an iPhone 8: 6 names without scrolling; the two slim dropdowns are easy to tap
- [ ] 🔍 opens the field; part of a name in small letters finds it, in gold; ✕ clears it and the dropdown is back
- [ ] Overview, 🔍: a team's name shows the team first, then its players, with all their numbers
- [ ] Choose U15 and Cup: nothing there says so; "All competitions" ends in "…" on a narrow phone
- [ ] Laptop: all on one line, Players and Teams side by side
- [ ] Team Home, Recent results: a match won 1–0 away is a green W with 0–1

**HT8 Share pictures** (no rules to deploy; rebuild the Android app, it has a new package)
- [ ] On Season stats tap the **share icon** at the top right. "Share a picture" slides up with a preview.
- [ ] Choose another matchday: the picture changes. A matchday with a match missing shows a yellow note.
- [ ] Tap **General stats**: 16 boxes. The numbers agree with the page's Overview.
- [ ] Close it, tap U15 and League, open it again: the picture says "Juvenile U15 · League".
- [ ] On a phone tap **Share** and send it on WhatsApp: a sharp picture with GEDFA's logo.
- [ ] Tap **Download PNG**: the file is in your downloads.
- [ ] In a browser that can't share, only Download PNG shows.
- [ ] Before the first report is approved the share icon is pale and does nothing.

## Known and accepted

- Season stats: a card for a coach or manager counts for the team and the totals, not in the players' list.
- Remind goes to the bell in the app, not to the phone's notifications: that comes with push notifications.

- The live log has no extra time yet: it comes with cup matches (3.0c2). The referee's report has it.

- If the 4th official removes an entry the referee already took, the report keeps it: the referee removes it (4a2).

- The match report's draft (4a1) is on one device: another phone or browser doesn't have it, and clearing the browser's data deletes it.
- Safari's PDF preview is a picture of the page (3.3d), not Flutter's painting, which drew it white in Safari (3.3c).
- Old team requests and old payments keep the old team name.
- A spelling correction's matches wait for Finish renaming (with the pill).
