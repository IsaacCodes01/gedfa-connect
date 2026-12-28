# GEDFA Connect — Data Model

**Status:** v2.132 (4d8: a referee alone, `place: 'referee'` in `liveLogs` and `commissionerReports`; v2.131: 4d7: `groupPhotos`, the group photo when a face doesn't match; v2.130: FA officials save their own `phone`; v2.129: 4d6: the note `commissionerReminder`; v2.128: 4d5: the FA marks a commissioner's report as read, or sends it back; v2.127: 4d4: `commissionerReports`, `homeGrounds.ground`, the commissioner reads `matchReports` once sent; v2.126: 4d3: the commissioner's draft on the phone, no data or rules change; v2.125: 4d2: `homeGrounds`, `teamRequests.homeGroundDetails`; v2.124: 4d1: `commissionerReportSince`, `sheetPhotoDivision`, `sheetPhotoJuvenile`; v2.123: 4d's answers, the referee's report fixes, SS-E, "This season" and My team 2 changed no data or rules), matches the rules after step SS-D (`matchStats`, 27 Dec 2026); before it (HT7 Season stats, HT8 Share pictures, SS-A, SS-B and SS-C changed no data or rules) step HT6 (the FA's Remind and watching the live log, 26 Dec 2026); before it HT5 (header, free kick and missed penalty, 26 Dec 2026); before it HT3 (a club's juvenile age groups, 26 Dec 2026); HT4 Team Home changed no data; HT2 (a club's note when an official changes, 26 Dec 2026) and step BK (GEDFA's bank payment account, 22 Dec 2026); BK2 slide-up sheets changed no data; MT-h notes to the rest of the league (21 Dec 2026); S9 intro photos, MT-a to MT-g, MT-i to MT-l, 3.3c to 3.3e changed no data
**Owner:** Isaac Otabil
**Applies to:** the Flutter app *and* the React website. Both use the same Firebase project, this model and the same security rules.

> This file is the contract. Any change to a collection, field name or allowed value goes through the project owner first and is recorded in the changelog at the bottom.

---

## 1. Conventions

| Topic               | Rule                                                                                                                                                                           |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Root path           | Everything lives under`districts/{districtId}/`. Current district: `gomoa-east`.                                                                                           |
| Field names         | `camelCase` (e.g. `jerseyNo`, `createdAt`).                                                                                                                              |
| Document IDs        | Firestore auto-IDs, except where stated (`users`, `teamRequests` use the Auth `uid`; reservation docs use their key).                                                    |
| Times               | Always`serverTimestamp()` for `createdAt`, `updatedAt`, `approvedAt`. Never the device clock.                                                                          |
| Dates of birth      | Stored as a timestamp at midnight UTC. Entered only through a date picker.                                                                                                     |
| Phone numbers       | Stored in international form, e.g.`+233241234567`.                                                                                                                           |
| Search copies       | Fields ending in`Lower` hold a trimmed, lowercase copy for duplicate checks and search.                                                                                      |
| Denormalised copies | Some fields are copied from another document (e.g.`teamName` on players) so lists need one read, not two. When the source changes, the copies are updated in the same batch. |

### Allowed values

| Field                           | Values                                                                                                                                                                  |
| ------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `role`                        | `faAdmin`, `teamAdmin`, `referee`                                                                                                                                 |
| `status` (requests, players)  | `pending`, `approved`, `rejected`                                                                                                                                 |
| `position`                    | 23 codes: `GK`, `CB`, `RCB`, `LCB`, `RB`, `LB`, `RWB`, `LWB`, `RFB`, `LFB`, `DM`, `RDM`, `LDM`, `CM`, `RM`, `LM`, `AMF`, `LW`, `RW`, `LWF`, `RWF`, `CF`, `ST` |
| `positionGroup`               | `GK`, `DEF`, `MID`, `FWD` (derived from `position`, never typed by a user)                                                                                    |
| Kit`pattern`                  | `plain`, `stripes`, `hoops`, `halves`, `sash`                                                                                                                 |
| `categories` (teams)          | `division` (Third Division, senior), `juvenile` (youth: U13, U15, U17)                                                                                              |
| `ageGroup` (juvenile players) | `U13`, `U15`, `U17` (derived from date of birth, never typed by a user)                                                                                           |
| Official`role`                | `teamManager`, `headCoach`, `assistantCoach`, `chairman`, `secretary`, `kitManager`, `medicalOfficer`                                                     |

### Kit shape

Used for every kit (home, away, third, goalkeeper, goalkeeper 2). Colours come from the app's fixed list of 16 kit colours and are stored as `#RRGGBB`.

```
{
  primary: "#C8102E", secondary: "#FFFFFF" | null, pattern: "stripes",
  shorts: "#FFFFFF", socks: "#C8102E",
  trim: "#FCD116" | null, shoulderStripes: false, collarAndCuffs: true, shortsStripe: false
}
```

- A `pattern` other than `plain` requires `secondary`.
- `shoulderStripes`, `collarAndCuffs` and `shortsStripe` are optional trims. If any of them is `true`, `trim` (the trim colour) is required; if all are `false`, `trim` is `null`.

- **Photo kits (2.13b):** instead of a design, a kit can be photos of the real shirt, shorts and socks: `photos: { shirt, shorts, socks }` (download links). Its colours are saved as white; the team's colours come from `colours`.

### Official shape

```
{ role: "headCoach", name: "Kofi Mensah", phone: "+233241234567", licence: "CAF D" | null }
{ role: "other", title: "Welfare officer", name: "Yaw Darko", phone: "+233201112222", licence: null }
```

- `role`: `teamManager`, `headCoach`, `assistantCoach`, `chairman`, `secretary`, `kitManager`, `medicalOfficer` or `other`.
- `teamManager` and `headCoach` are required on every team request and team. **At most 7 officials** (2 required + up to 5).
- `other` means the role isn't in the list: `title` holds the role the club typed (2–40 characters). Only `other` can appear more than once.
- `licence` is used for the head coach (whether it is required is pending GEDFA).

### Position → group

| Group   | Positions                                      |
| ------- | ---------------------------------------------- |
| `GK`  | GK                                             |
| `DEF` | CB, RCB, LCB, RB, LB, RWB, LWB, RFB, LFB       |
| `MID` | DM, RDM, LDM, CM, RM, LM, AMF                  |
| `FWD` | LW, RW, LWF, RWF, CF, ST                       |

The same table is in `position.dart` and in `positionGroups()` in `firestore.rules`. Change all three together.

---

## 2. Collections (Phase 1)

All paths below are relative to `districts/gomoa-east/`.

### 2.1 `users/{uid}` — roles

One document per person who has been given a role. `{uid}` is the Firebase Auth user ID.

| Field           | Type      | Notes                                     |
| --------------- | --------- | ----------------------------------------- |
| `role`        | string    | `faAdmin` / `teamAdmin` / `referee` |
| `teamId`      | string    | Team admins only; the team they manage    |
| `displayName` | string    |                                           |
| `email`       | string    |                                           |
| `createdAt`   | timestamp | When the role was given                   |
| `createdBy`   | string    | `uid` of the FA admin who gave it (team admins) |
| `name`        | string    | FA officials and referees: full name (for People and roles) |
| `inviteId`    | string    | FA officials and referees: the accepted invitation (= their email) |
| `isChairman`  | boolean   | **Set by hand in the console** on the chairman's document only. Never written by the app |

- **No document = no role.** A new sign-up has no document and is routed to "Register your team".
- Written **only by an FA admin**. A user can `get` their own document (never list or query users) and never write it. FA admins can `get` any user document.
- **Approving a team** creates the club's document with only `role: teamAdmin`, `teamId`, `createdAt`, `createdBy` (the FA's uid). The rules allow **create only** (never update), **only** the `teamAdmin` role, and only for an admin of the team created in the same batch. **Nobody can be made an FA admin through the app**: FA admins are still created by hand in the console.
- A person's **full name** lives on their Firebase Auth account (`displayName`), set at sign-up and editable on My profile; `displayName` and `email` here are optional copies.
- The app listens to this document live: when the FA changes a role, the app moves the user to the matching home screen at once.
- The first FA admin is created by hand in the Firebase console (see step 0.7), with `isChairman: true`, `name` and `email`.
- **Invitations (2.6):** an invited person creates **their own** document when accepting, with only `role`, `name`, `email`, `inviteId`, `createdAt`. The rules check that their confirmed email has an open invitation for exactly that role, accepted in the same batch. One role per account (create only).
- **Removing a role** deletes the document (the account stays, now with no role). Referees: any FA admin. FA officials: the chairman only. Never yourself, never the chairman. FA admins can **list** users (People and roles).

### 2.1a `invites/{email}` — invitations (2.6)

The document ID is the invited email in lower case, so an email has at most one invitation and the invited person finds theirs with one `get`.

| Field           | Type      | Notes |
| --------------- | --------- | ----- |
| `email`         | string    | Same as the ID |
| `name`          | string    | 3–80 characters |
| `role`          | string    | `faAdmin` (FA official) or `referee` |
| `status`        | string    | `pending`, then `accepted` |
| `invitedBy`     | string    | FA admin `uid` |
| `invitedByName` | string    | Shown to the invited person |
| `createdAt`     | timestamp | |
| `expiresAt`     | timestamp | 14 days after `createdAt` (the rules allow 13–15 for clock differences) |
| `acceptedBy`, `acceptedAt` | string, timestamp | Set when accepted |

- Create: FA admins; **FA officials invite referees only, the chairman invites both**. No email is sent: the FA shares a ready-made message on WhatsApp or by text.
- Accept: only the person whose **confirmed** email is the ID, while pending and not expired.
- Cancel (delete): FA, same who-can-invite rule. Decline (delete): the invited person. An accepted invitation is deleted when the role is removed, so the person can be invited again.

### 2.1b `roleLog/{id}` — role history (2.6)

| Field | Notes |
| ----- | ----- |
| `email`, `name`, `role` | Who and which role |
| `action` | `invited`, `cancelled`, `removed` (by the FA) or `accepted`, `declined` (by the invited person) |
| `uid` | The person's uid, once known |
| `by`, `byName`, `at` | Who did it and when (`at` = server time) |

Written in the **same batch** as every change; FA admins can read it; never edited or deleted.

### 2.2 `teamRequests/{uid}` — team registration requests

Keyed by the requester's `uid`, so each person can have at most one request.

| Field                    | Type             | Notes                                                                                                                             |
| ------------------------ | ---------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| **Club details**   |                  |                                                                                                                                   |
| `teamName`             | string           | Required, 2–60 characters, trimmed                                                                                               |
| `teamNameLower`        | string           | Lowercase copy, for search                                                                                                        |
| `nameKey`              | string           | Normalised name, e.g.`gomoa-united`; the ID of its `teamNames` reservation                                                    |
| `shortName`            | string           | Required, 3–4 capital letters, e.g.`GUN`                                                                                       |
| `town`                 | string           | Required                                                                                                                          |
| `homeGround`           | string           | Required                                                                                                                          |
| `homeGroundDirections` | string?          | Optional                                                                                                                          |
| `yearFounded`          | number?          | Optional                                                                                                                          |
| `email`                | string?          | Optional                                                                                                                          |
| `logoUrl`              | string           | **Required** (2.13); Storage download URL                                                                                         |
| **Competitions**   |                  |                                                                                                                                   |
| `categories`           | array of strings | Required. 1 or 2 items from`division`, `juvenile`, no repeats. With `juvenile` the club also picks its age groups (`juvenileCategories`, HT3) |
| `juvenileCategories`   | array?           | **HT3**, only with `juvenile` in `categories` and then required for a new request: 1 to 3 of `U13`, `U15`, `U17`, no repeats. Missing on a request from before HT3 = all three |
| **Club status** (2.13) |              |                                                                                                                                   |
| `clubStatus`           | string           | Required: `existing` (already in Gomoa East) or `new` (joining the district). Older requests are read as `existing`               |
| `lastLeague`           | string?          | `new` only, required: the league played in last season (2–80 characters). Must be empty for `existing`                           |
| `letterUrl`            | string?          | `new` only, required: the letter to the GEDFA chairman (PDF, Storage download URL). Must be empty for `existing`                   |
| `licenceUrl`           | string?          | Optional club licence (photo or PDF)                                                                                              |
| `licenceType`          | string?          | `pdf` or `image`; set exactly when `licenceUrl` is set                                                                            |
| **Officials**      |                  |                                                                                                                                   |
| `officials`            | array of maps    | Officials (see Official shape); must include`teamManager` and `headCoach`; 2 to 7                                              |
| **Kits**           |                  |                                                                                                                                   |
| `kits`                 | map              | `home`, `away`, `goalkeeper` required; `third`, `goalkeeper2` optional. Each value is a Kit (see Kit shape), designed or photos. A club in one competition (Division **or** Juvenile) has only these |
| `juvenileKits`         | map?             | **Clubs in both competitions only, required** (2.13b): the juvenile sides' own kits, same keys as `kits`. Must be empty for a club in one competition |
| `juvenileName`         | string?          | **Clubs in both competitions only, optional** (JSb, mockup JS1b): the juvenile sides' own name, 2–60 characters. Empty = "B" (the club's name + " B"). Must be empty for a club in one competition |
| `juvenileShortName`    | string?          | Required with `juvenileName`, empty without it: 3–4 capitals, not the club's `shortName` |
| `juvenileNameKey`      | string?          | Required with `juvenileName`: its reservation key in `teamNames` (same key format), not the club's `nameKey`. Reserved for this club in the same batch |
| **Colours** (2.13b)  |                  |                                                                                                                                   |
| `colours`              | map              | Required: `{ home: { main, second }, away: { main, second } }`, each `#RRGGBB`. Suggested from the designed home and away kits |
| **Declaration**    |                  |                                                                                                                                   |
| `agreedToRules`        | boolean          | Must be`true`                                                                                                                   |
| **Review**         |                  |                                                                                                                                   |
| `status`               | string           | `pending` / `approved` / `rejected`                                                                                         |
| `rejectionReason`      | string?          | Set only by the FA when rejecting; cleared when the team resubmits                                                                |
| `createdAt`            | timestamp        | Set once on create                                                                                                                |
| `updatedAt`            | timestamp        | Set on every write                                                                                                                |

- Only a person with a **confirmed email** may create a request (Google accounts count as confirmed).
- The requester may create it, and edit it **only while `pending` or `rejected`**. Every edit sets `status` back to `pending` and clears `rejectionReason`.
- Only an FA admin may set `status` to `approved` or `rejected`, and only on a `pending` request. Review fields, written only by the FA:

| Field          | Type      | Notes                                                   |
| -------------- | --------- | ------------------------------------------------------- |
| `reviewedBy` | string    | uid of the FA admin who approved or rejected            |
| `reviewedAt` | timestamp | When                                                    |
| `teamId`     | string?   | Set on approval: the team created from this request     |

- **Reject:** `status: rejected` + `rejectionReason` (10–500 characters). The club sees the reason, edits and resends (back to `pending`, reason cleared; the review fields stay but the club can never change them).
- **Approve:** see Section 4. An approved request is never edited again; later changes to the team go through change requests (planned, ROADMAP 2.10–2.11).
- One club = one request, whatever it plays in. A club in both competitions registers **once** and ticks both; name, logo, kits and officials are shared.
- Requests saved before `categories` existed are read as `["division"]` by the app; the next edit saves the field.
- The registration steps are: Club details › Club status › Officials › Kits › Colours › Payment, then Review (2.13).
- On approval the team also gets `clubStatus`, `licenceUrl`, `licenceType`, `juvenileKits` and `colours`. The letter and last league stay on the request.
- `season` (`2026-27`): the season this registration is for; its fee must be started before approval (Section 2.11).

### 2.2a `teamNames/{nameKey}` — team name reservations

Stops two teams registering the same name, without letting anyone read other teams' requests.

**Key format:** trim, lowercase, collapse repeated spaces, replace spaces with `-`, remove anything that isn't `a–z`, `0–9` or `-`. Example: `Gomoa  United FC` → `gomoa-united-fc`.

| Field         | Type      | Notes                            |
| ------------- | --------- | -------------------------------- |
| `uid`       | string    | The requester who holds the name |
| `teamId`    | string?   | Only on a name the FA approved for an existing team (2.10b) |
| `createdAt` | timestamp |                                  |

- Created **only if it doesn't exist**, in the **same batch** as the team request.
- **New club name (2.10b):** the FA's approval reserves the new name for the club (`uid` = the team's `requestUid`, `teamId` set), in the same batch. The old name stays reserved for the club too (the team ID is still the old key). A reservation with `teamId` is never deleted by the club.
- If the team name changes while pending or rejected, the old reservation is deleted and the new one created in the same batch.
- **Juvenile side's own name (JSb):** reserved the same way, under the request's `juvenileNameKey` (`uid` = the club), in the same batch as the request. It blocks a club name and another juvenile name alike. Changing it, or going back to "B", frees the old one in the same batch. The club cannot delete a reservation its request still uses (club name or juvenile name).
- The holder may delete their own reservation; an FA admin may delete any (e.g. to free a name from an abandoned request).
- Any signed-in user may `get` a single key, so the form can say "This name is taken" before submitting.

### 2.3 `teams/{teamId}` — approved teams

Created by an FA admin when approving a request.

| Field                    | Type             | Notes                                                      |
| ------------------------ | ---------------- | ---------------------------------------------------------- |
| `name`                 | string           |                                                            |
| `nameLower`            | string           |                                                            |
| `nameKey`              | string           | Same key as its`teamNames` reservation                   |
| `shortName`            | string           |                                                            |
| `town`                 | string           |                                                            |
| `homeGround`           | string           |                                                            |
| `homeGroundDirections` | string?          |                                                            |
| `yearFounded`          | number?          |                                                            |
| `email`                | string?          |                                                            |
| `logoUrl`              | string?          |                                                            |
| `categories`           | array of strings | Copied from the request:`division`, `juvenile` or both |
| `kits`                 | map              | Same shape as on the request                               |
| `officials`            | array of maps    | Same shape as on the request                               |
| `adminUids`            | array of strings | Users who manage this team (one or more)                   |
| `requestUid`           | string           | The`teamRequests` document it came from                  |
| `lastCorrectionId`     | string?          | The FA's latest correction (`corrections/{id}`, 2.11a)     |
| `suspension`           | map?             | Set by the chairman (2.11c): `id`, `reason`, `since`, `until` (null = until lifted), `byUid`, `byName` |
| `juvenileName`         | string?          | **Club in both competitions only** (juvenile side names): its juvenile sides' own name (U13, U15 and U17 alike). Absent = they play as `name` + " B" ("Royal Unique FC B"). Set only by the FA (registration JSb, change request JSc); never by a direct team edit |
| `juvenileShortName`    | string?          | Only with `juvenileName`: 3–4 capitals. Absent = `shortName` + " B" ("RUF B") |
| `juvenileCategories`   | array?           | **HT3**, juvenile clubs only: the age groups the club plays in, 1 to 3 of `U13`, `U15`, `U17`. Copied from the request at approval; after that changed only by the FA (itself, or by approving an `ageGroups` / Add Juvenile request). **Missing on a juvenile club = all three** (clubs from before HT3; Repair in League settings writes it) |
| `createdAt`            | timestamp        | Approval time                                              |
| `updatedAt`            | timestamp        |                                                            |

- Created **only by the FA's Approve button** (since 2.2), in the same batch as the approval. The **team ID is the reserved name key** (e.g. `gomoa-united-fc`), so it is unique. The rules check: `nameKey == teamId`, `adminUids == [requestUid]`, the reservation belongs to that club, and the request becomes approved in the same batch.
- **Team profile edits (2.10a):** the team's admin may change `town`, `homeGround`, `homeGroundDirections`, `colours`, `kits`, `juvenileKits` (club in both competitions only) and `officials` (2–7) straight away; each part is validated when it changes. Each save writes a `teamUpdated` note to the FA's bell in the same batch.
- **Change requests (2.10b):** name, short name, logo and competitions change only when the FA approves a `teamChanges` request (Section 2.3a). The FA's batch may change only that kind's fields, to exactly what the team asked: `name` + `nameLower`; `shortName`; `logoUrl`; or `categories` (+ `juvenileKits`). Until then the old details are used everywhere. The team ID never changes.
- **Juvenile age groups (HT3):** each group is fixed **by itself** when its season is published (`settings/publishedGroups`, 2.6a): from then on nobody puts a club in it or takes one out, the FA included. The rules also refuse to take out a group whose squad list (`squads/{teamId}_{group}`) still has an approved player; players still waiting and matches in the group are checked by the app (`whyGroupIsFixed`; not-eligible children and cancelled matches don't count). A child can only be registered, moved to or passed in a group the club has entered. When the FA changes the groups itself, the club gets an `ageGroupsChanged` note in the same batch.
- **Adding a competition:** a Division club adding Juvenile gets `categories: [division, juvenile]` and no juvenile kits yet (it adds them in Kits › Edit). A Juvenile club adding Division keeps its `kits` as its `juvenileKits` (copied in the approval) and as its Division kits until it edits them.
- **Open question for GEDFA (6 Nov 2026):** does adding a second competition mid-season change the season fee? For now: no, GH₵ 1,000 per club.
- **FA corrections (2.11a):** the FA may correct **misspellings and obvious mistakes** itself: `name` + `nameLower`, `town`, `homeGround`, `homeGroundDirections`, `yearFounded`, `email`. Each correction sets `lastCorrectionId` and writes its log line (Section 2.3b) in the same batch; the rules check the log lists exactly the changed fields. A new spelling of the name is reserved in `teamNames` for the club (refused if another club holds it) and copied to every player's `teamName`. **Officials (sensitive data), kits and colours are never corrected by the FA**: it asks the team (2.11b). Short name, logo and competitions stay change requests (2.10b).
- `logoUrl` reuses the request's logo download link (it keeps working). Copying the file to `teams/{teamId}/logo.jpg` needs a server function and is deferred.
- FA admins can `get` and `list` teams; a team admin can `get` only their own.
- Teams created by hand during Phase 1 testing may lack some fields.

### 2.3a `teamChanges/{teamId}_{kind}` — change requests (2.10b)

A team asks the FA to change its name, short name or logo, or to add the competition it is not in yet. The ID is the team and the kind (e.g. `royal_name`), so a team has **at most one request of each kind**. Asking again after the FA decided replaces the old request, so only the latest decision of each kind is kept.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `teamId` | string | |
| `teamName` | string | The team's name when it asked (must match the team) |
| `kind` | string | `name`, `shortName`, `logo`, `competition`, `juvenileName` (JSc, clubs in both only) or `ageGroups` (HT3, juvenile clubs) |
| `from` | string? / array | The value now: name, short name, logo link (may be null), the `categories` list, or (`ageGroups`) the age groups now |
| `to` | string / array | For `ageGroups` the list of age groups it should be (1 to 3, different from now). Otherwise the new name (2–60), short name (3–4 capitals), logo link, or the competition to add (`division` / `juvenile`, not one the club is in) |
| `nameKey` | string? | `name`, and a juvenile side's own name (`juvenileName`, or `competition` with `juvenileName`): the name's key, not the team ID. Refused if another club holds that reservation |
| `fromShortName`, `toShortName` | string | `juvenileName` only: the juvenile side's short name now ("RUF B") and asked for ("RUC"). `from` must be how the side plays now (`sideNamesOf`). `to` = `''` and `toShortName` = `''` = back to "B" (only for a side with its own name) |
| `juvenileName`, `juvenileShortName` | string? | `competition` adding Juvenile only (JSc): the juvenile side's own name, asked in the same request. Absent = it plays as "B" |
| `juvenileCategories` | array? | `competition` adding Juvenile only (HT3), required there: the age groups the club will enter. Absent on a request from before HT3 = all three |
| `reason` | string | "Why? (for the FA)", 5–300 characters; for `juvenileName` it may be empty (mockup JS3b, "Why (optional)"); for `ageGroups` it is empty (HT3) |
| `status` | string | `pending` → `approved` or `rejected` |
| `askedBy`, `askedByName` | string | The team admin's uid and name |
| `rejectionReason` | string? | FA, 10–500 characters ("Not approve") |
| `reviewedBy`, `reviewedAt` | | FA |
| `createdAt`, `updatedAt` | timestamp | |

- **Ask:** the team's admin only, for its own team, while no request of that kind is pending. Same batch: a `changeRequested` note in the FA's bell. A new logo is uploaded first to `teams/{teamId}/logo-<millis>.jpg`.
- **Approve (FA):** one batch: the request `approved` + the team's field(s) + the bell note `changeApproved` for the team. A **name** also updates `teamName` on every player of the team (player IDs never change) and reserves the new name in `teamNames`. The rules check that the team really has the new value after the batch.
- **Juvenile side name (JSc):** approving writes `juvenileName` / `juvenileShortName` on the team (or deletes them for "B") and reserves the own name in `teamNames` (`uid` = the club, `teamId`), in the same batch; "Add Juvenile" with a name does the same with `categories`. The rules check the team has exactly the asked name after the batch.
- **Reject (FA):** `rejected` with a reason + `changeRefused` for the team. The team page shows the reason (red) for a week; the team may ask again.
- **Approve all (2.10c):** the app approves a team's waiting changes one after another (oldest first), each in its own batch as above, because the rules allow only one kind of change per team update. A name another club holds is skipped.
- The FA sees the requests grouped by team (Teams › Changes, one card per team).
- Read: the team's admins (query by `teamId`) and FA admins.

### 2.3b `teams/{teamId}/corrections/{id}` — the FA's corrections log (2.11a)

One line per correction the FA makes itself. Written in the same batch as the correction (the team's `lastCorrectionId` points at it); **never edited or deleted**.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `section` | string | `name` or `details` |
| `fields` | array of strings | The team fields that changed (1–12), e.g. `homeGround`; `nameLower` is not listed |
| `lines` | array of strings | What the team reads (1–20), e.g. `Home ground: Apam Prk → Apam Park` |
| `reason` | string | "What was wrong?", 5–300 characters; the team sees it |
| `nameKey` | string? | `name` only: the key of the new spelling |
| `byUid`, `byName` | string | The FA official |
| `createdAt` | timestamp | |

- Same batch: the team's bell `teamCorrected` ("The FA corrected your team profile", one per team and day).
- Read: FA admins and the team's admins.

### 2.3d `teams/{teamId}/suspensions/{id}` — suspensions (2.11c)

**Chairman only.** A suspension is the team's `suspension` map plus its line here (same `id`), written in one batch. The team stays approved.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `reason` | string | 10–500 characters; the team sees it (same as on the team) |
| `since` | timestamp | |
| `until` | timestamp? | When it ends: the start of the day after the last day the chairman picked (Ghana = UTC). Null: until the chairman lifts it (after the FA board meets the club) |
| `byUid`, `byName` | string | The chairman |
| `liftedAt`, `liftedBy`, `liftedByName` | | Set once, when lifted |
| `liftReason` | string? | `finePaid`, `bondSigned`, `boardDecision` or `other` |
| `liftNote` | string? | Up to 300 characters; required (5+) for `other` |

- **In force** while `suspension` is on the team and `until` is null or still to come. A dated suspension ends by itself: the rules compare `until` with the time of each write.
- **While in force** the rules refuse the team's own writes to `players` (add or edit), `teams` (profile edits) and `teamChanges` (asks). The team still reads everything, pays its fee and sends back corrections. Later: no team sheets (Phase 3).
- **Suspend:** only when not in force (an ended dated one may be replaced). Same batch: `teamSuspended` in the team's bell.
- **Lift:** removes `suspension` from the team and writes `liftedAt` … on its line, in one batch (also for an ended dated one). Same batch: `suspensionLifted` in the team's bell.
- Lines are never deleted. Read: FA admins and the team's admins.

### 2.3c `correctionRequests/{teamId}` — the FA asks a team to correct (2.11b)

What the FA can't (or shouldn't) correct itself: officials (sensitive), kits and colours, players, or club details it isn't sure about. **One per team**; asking again replaces it.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `teamId`, `teamName` | string | `teamName` must match the team |
| `items` | array of strings | 1–4 of `clubDetails`, `officials`, `kits`, `players` |
| `message` | string | "Message to the team", 10–500 characters |
| `status` | string | `asked` → `sentBack` (the team) → `done` (the FA) |
| `round` | number | 1, then + 1 each time the FA asks again |
| `askedBy`, `askedByName`, `askedAt` | | FA |
| `sentBackBy`, `sentBackAt` | | The team admin ("Send back to the FA") |
| `doneBy`, `doneAt` | | FA |
| `updatedAt` | timestamp | |

- **Ask (FA):** creates it (`round` 1), or replaces it after `sentBack` or `done` (`round` + 1); never while the team is still on it (`asked`). Same batch: `correctionAsked` in the team's bell.
- **Send back (team):** only `status`, `sentBackBy`, `sentBackAt`, `updatedAt`, from `asked`. Same batch: `correctionSentBack` in the FA's bell.
- **Done (FA):** only from `sentBack`. Same batch: `correctionDone` in the team's bell.
- The team fixes things with its usual screens (Team profile, players re-checked by the FA as before); this document only carries the request.
- Read: the FA (get and list) and the team's admins (get their own).
- The team sees a yellow banner on its Squad tab while `asked`; the FA sees it in Teams › Changes (sent back ones count in the gold number).

#### Subcollection `teams/{teamId}/jerseys/{category}-{number}` — jersey reservations

One document per jersey number in use **within this team and competition**. The document ID is the competition and the number, e.g. `division-9`, so a club's Division and Juvenile sides can both use #9. Other teams have their own jersey subcollection.

| Field          | Type      | Notes                      |
| -------------- | --------- | -------------------------- |
| `playerId`   | string    | Player holding this number |
| `createdAt`  | timestamp |                            |

- Only these two fields are allowed (the rules refuse anything else).
- Can only be **created if it doesn't exist**; that is what blocks a duplicate number.
- The rules check that the player in the same batch really has this team, competition and number.
- Created, moved or deleted **in the same batch** as the player change.
- Readable by the team's own admins (for the live "#10 is free" check).

### 2.4 `players/{playerId}` — all players in the league

- **Juvenile players (2.14)** are added "waiting for screening" (`status: pending`); the FA checks them in person on a screening day (2.14b–c), not in the Players tab. Jersey reservations are per age group (`juvenile-U13-10`), and their player key ends in `_juvenile`, so the same child may also be in the club's Division squad.
- **Screening decisions (2.14c)**: only the FA, only for a pending juvenile player. *Passed*: `status: approved`, a `GJ26-0001` ID from `settings/juvenileCounter` (Division IDs `GE…` are refused for children), in the registered group or an older one (moved up, never down; the jersey reservation moves in the same transaction). *Needs correcting* (2.14d): `status: rejected` with a reason and no `notEligible`; the team fixes it and the child is pending (waiting) again. *Not eligible*: `status: rejected`, `notEligible: true`, a reason (5–500); the team can no longer edit the player, and the player key stays taken, so the child can't be added again in any juvenile group.

One collection for the whole district. Team admins see only their own team's players (enforced by rules on `teamId`); the FA sees all.

| Field               | Type             | Notes                                                                                                                                                                                                                              |
| ------------------- | ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `teamId`          | string           |                                                                                                                                                                                                                                    |
| `teamName`        | string           | Copied from the team                                                                                                                                                                                                               |
| `category`        | string           | `division` or `juvenile`; must be one of the team's `categories`                                                                                                                                                             |
| `ageGroup`        | string?          | **Juvenile only** (2.14): `U13`, `U15` or `U17`. Age = the season's **start** year − birth year (2026 for 2026/27). Own group or older; never younger; over 17 refused. The app registers a child in the group of the tab they were added from, or moves them **up** to their own group if too old for it (2.14b). Playing up for a match is a team-sheet choice (Phase 3) |
| `guardian`        | map?             | **Juvenile only, required**: `{ relation: mother / father / guardian / other, name, phone }`. Team and FA only |
| `fullName`        | string           | Entered once, reused everywhere                                                                                                                                                                                                    |
| `fullNameLower`   | string           |                                                                                                                                                                                                                                    |
| `searchKeys`      | array of strings | Set by the app from`fullName`: every word and its beginnings (2+ letters), lowercase. `Kwame Asante` → `kw, kwa, kwam, kwame, as, asa, asan, asant, asante`. Lets the FA and referees find a player by any part of the name. At most 80 items |
| `playerKey`       | string           | The ID of this player's `playerKeys` reservation, e.g. `kwame-asante_2004-03-15` (see 2.5). Set by the app from `fullName` and `dob` |
| `playerCode`      | string?          | The**player ID**, e.g. `GE26-0042`. Set **only by the FA at approval**, never changed afterwards (see 2.4a). `null` until approved                                                                                 |
| `dob`             | timestamp        | From the date picker                                                                                                                                                                                                               |
| `position`        | string           | Detailed position, e.g.`RCB`, `AMF` (see allowed values)                                                                                                                                                                       |
| `positionGroup`   | string           | `GK` / `DEF` / `MID` / `FWD`, set by the app from `position`                                                                                                                                                             |
| `jerseyNo`        | number           | 1–99 (agreed 18 Oct 2026)                                                                                                                                                                                                         |
| `photoUrl`        | string           | **Required.** Download link of the 300×400 passport photo (3:4, JPEG). 10–2000 characters                                                                                                                                         |
| `thumbUrl`        | string           | **Required.** Download link of the 96×128 thumbnail for lists                                                                                                                                                                      |
| `status`          | string           | `pending` / `approved` / `rejected`                                                                                                                                                                                          |
| `screeningDayId`  | string?          | **Juvenile only** (2.14d): the screening day of the FA's last decision. The rules refuse a decision unless that day has started, is under a day old and covers the child's age group. Written only by the FA |
| `notEligible`     | bool?            | **Juvenile only** (2.14c): `true` when the FA found the child not eligible at screening. Written only by the FA |
| `rejectionReason` | string?          |                                                                                                                                                                                                                                    |
| `createdAt`       | timestamp        |                                                                                                                                                                                                                                    |
| `updatedAt`       | timestamp        |                                                                                                                                                                                                                                    |
| `approvedAt`      | timestamp?       |                                                                                                                                                                                                                                    |
| `approvedBy`      | string?          | FA admin`uid`                                                                                                                                                                                                                    |
| `reviewedAt`      | timestamp?       | When the FA last **rejected** the player (approval uses `approvedAt`)                                                                                                                                                              |
| `reviewedBy`      | string?          | FA admin `uid` who rejected                                                                                                                                                                                                        |
| `changes`         | map?             | What the team changed since the FA last reviewed (re-check or resubmission), e.g. `{jerseyNo: {from: '#10', to: '#14'}, photo: {from: <old link>, to: <new link>}}`. Keys: `fullName`, `dob`, `jerseyNo`, `position`, `photo`; at most 8. The first `from` is kept over several saves; a field changed back is dropped. The FA's approval or rejection **must** delete it. While a photo change waits, the old photo file is kept so the FA can compare |

- After approval, changing `fullName`, `dob`, `jerseyNo` or the photo sets `status` back to `pending` (FA re-approval). Changing only `position` keeps it approved. `playerCode` never changes.
- Created by the team admin with `status: pending` and no `playerCode`, `approvedAt` or `approvedBy`. A team may hold at most `settings/league.maxSquadSize` players per competition (checked in the app; 30 for now).
- **No passport photo, no player:** the rules refuse a player without `photoUrl` and `thumbUrl`.
- An approved player stays approved only if the edit changes nothing but `position` (and `positionGroup`). Any other change must set `status` back to `pending`.
- A team admin can't change `teamId`, `category`, `playerCode`, `approvedAt`, `approvedBy`, `reviewedAt`, `reviewedBy` or `createdAt`, and can't delete a player (removing players comes later).
- **FA review (2.3):** the FA may change a **pending** player only. *Approve* touches only `status`, `playerCode`, `approvedAt`, `approvedBy`, `rejectionReason` (null) and `updatedAt`. *Reject* touches only `status`, `rejectionReason` (10–500 characters), `reviewedAt`, `reviewedBy` and `updatedAt`. The FA never edits the player's details.
- **Re-check:** a player approved before and then changed by the team comes back as pending **with** their `playerCode`; approving again keeps that ID and leaves the counter alone.
- Only Division players can be added for now; Juvenile waits for GEDFA's answers.
- **Juvenile players:** the age group (U13 / U15 / U17) is **calculated** from `dob` and the season's cut-off date, never stored as typed input. Extra fields planned, pending GEDFA: birth certificate photo, parent or guardian name and phone, consent. Juvenile player photos are **never shown publicly**.
- Only an FA admin may set `status` to `approved` or `rejected`.
- **Team renamed (2.10b):** the FA's approval of a new club name updates `teamName` (and nothing else) on every player of the team, in the same batch; the rules allow it only when it equals the team's new name.

### 2.4c `playerProfiles/{playerId}` — football details (2.3d)

Kept by the team, **no FA approval**, never part of the registration. Private: the team and FA admins only. No document = nothing filled in, Available.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `teamId` | string | Must be the player's team |
| `heightCm`, `weightKg` | number? | 120–220 cm, 35–130 kg |
| `foot` | string? | `left` / `right` / `both` |
| `otherPositions` | array | Up to 2 position codes ("can also play") |
| `strengths` | array | Up to 3 of `pace, strength, stamina, dribbling, passing, finishing, heading, tackling, setPieces, leadership` |
| `hometown`, `previousClub` | string? | ≤ 60 / ≤ 80 characters |
| `clubSince` | number? | Year, 1980 to this year |
| `availability` | string | `available` / `injured` / `unavailable`. **No medical details** are stored anywhere |
| `unavailableReason` | string? | Only when `unavailable`: `away`, `family`, `workOrSchool`, `clubDiscipline`, `other`. A reason, never details |
| `expectedBack` | timestamp? | Only while not available |
| `availabilityAt` | timestamp | When the availability last changed |
| `emergencyName`, `emergencyPhone` | string? | Private. **Required for Juvenile players** (later) |
| `updatedAt` | timestamp | |

#### Subcollection `teams/{teamId}/armbands/{category}` — captain and vice-captain

`captainId`, `viceCaptainId` (player IDs or null), `updatedAt`. One document per competition, so there is only ever one captain and one vice-captain; both must be players of that team and competition, never the same player. The team sheet (Phase 3) fills them in and can change them for one match.

### 2.4d `squads/{teamId}_{group}` — squad lists for team sheets (3.1a1)

The IDs of a team's **approved** players, one list per competition: `group` is `division`, or a juvenile age group (`U13`, `U15`, `U17`), e.g. `squads/royal_division`, `squads/royal_U15`. Team sheets (3.1) are checked against it: a sheet has up to 18 players and the rules may look at only 10 to 20 documents per save, so one list = **one lookup** instead of 18.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `teamId` | string | Never changes |
| `group` | string | `division` / `U13` / `U15` / `U17`; never changes. The document ID is `{teamId}_{group}` |
| `players` | map | Player ID → `true`, every approved player of that team and group |
| `changed` | string | The one player added or taken off by the last write |
| `updatedAt` | timestamp | Server time |

- **One player per write**, named in `changed`. The rules keep the list exact:
  - **FA approval** (`approve`) and **screening pass** (`passJuvenile`): the player must be on the list of the group they end in after the same transaction (a child moved up goes on the older group's list). The app reads the list first and adds the player only if missing.
  - **Team edit** that sends an approved player back to pending: the player must leave their list in the same batch (the app reads the list first; a player approved before the lists existed may not be on one).
  - The FA may add an approved player (repair) or take off a player who is not approved. Nobody else writes it.
- Read: the team (its own lists; a missing list may be looked for) and the FA.
- **Repair** (FA › More › League settings › Team sheets › Squad lists › Repair, `PlayerRepository.repairSquadLists`): adds every approved player missing from their list and takes off anyone no longer approved. Needed once for players approved before 10 Nov 2026; safe to run again.

### 2.4d3 `playerPhotos/{playerId}` — registered photos for the face check (3.6a)

An **approved** player's registered photo links, copied by the FA so the commissioner can check faces on match day (3.6). Only the team and the FA can read player files, and the club must not be able to swap a photo, so the FA keeps this copy (Isaac, 12 Nov 2026, option B).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `teamId` | string | The player's team |
| `photoUrl` | string | Exactly the player's `photoUrl` |
| `thumbUrl` | string | Exactly the player's `thumbUrl` |
| `updatedAt` | timestamp | Server time |

- **Written by the FA only**, in the same transaction as the approval (`approve`) or screening pass (`passJuvenile`), and by **Repair**. The rules allow only the player's own links and team, and only for an approved player. The club can't write it.
- **Read by the FA and every referee** (Isaac: all referees, not only the match's officials; juveniles too). Never by a club.
- The photo links are Storage download links (they open the image for whoever has the link), so no Storage rule changes are needed.
- A player sent back to pending keeps the old copy (the photo the FA approved) until approved again.
- **Repair** (League settings › Squad lists › Repair, debug builds) also runs `PlayerRepository.repairPlayerPhotos`: copies every approved player whose copy is missing or old. Needed once for players approved before 12 Nov 2026.

### 2.4d2 `squads/{teamId}_divisionJuveniles` — juveniles in the Division (3.1d1)

A club in **both** competitions names up to **7** of its approved juvenile players who may also play Division matches (Isaac, 11 Nov 2026; like last season's photo album). They still play their juvenile matches. Kept beside the squad lists so a Division team sheet can check them with one more lookup (3.1d2).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `teamId` | string | Never changes |
| `group` | string | Always `divisionJuveniles`. The document ID is `{teamId}_divisionJuveniles` |
| `players` | map | Player ID → age group (`U13` / `U15` / `U17`) when named. At most 7; **at most 1 U13 and 3 U15**, U17 without a limit |
| `changed` | string | The one player named or removed by the last write |
| `updatedAt` | timestamp | Server time |

- **Write: the team admin only** (not the FA), its own team, not while suspended, and only a club whose `categories` hold both `division` and `juvenile`. **One player per write**: named (the player must be on its juvenile squad list for that age group, i.e. approved: 1 lookup) or removed; a player's age group never changes in place. The 7 and the 1 / 3 limits are counted from the map's values (`removeAll`, the rules have no loops).
- **No FA approval** (Isaac): the same batch writes a `divisionJuveniles` note to the FA's bell ("Royal Unique FC: juveniles in the Division", `names` one line per change: "+ Kojo Brew (U15)" / "− Yaw Sam (U17)"); it opens the team's players page, which lists the 7 (read only). The kind is in both notification lists in the rules.
- **Kept exact (3.1d2):** the list only holds approved juveniles. When a juvenile leaves their age group's squad list (the team corrects them: back to pending), the same batch must take them off this list too (rule `isSquadRemoval` → `notInDivisionJuvenilesAfter`); the app does it in `PlayerRepository.update` and tells the FA ("− Esi Mensah (U15, corrected: waits for screening)").
- Read: the team and the FA (the FA sees the 7 at the bottom of the team's players page).
- The app: Squad tab › Division, card "Juveniles in the Division" (DJ1) and the picker (DJ2), `players/data/division_juveniles_repository.dart`.

### 2.4e `teamSheets/{fixtureId}_{teamId}` — team sheets (3.1a2)

A team's sheet for one match. Saved again and again (each save replaces it) until it **locks 1 hour before kick-off**. It can be made **any time before the lock**: no opening time (Isaac, 11 Nov 2026, like the GPL, whose regulations only set a latest time on match day).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `fixtureId`, `teamId` | string | The document ID is `{fixtureId}_{teamId}` |
| `category` | string | `division` / `juvenile`, the match's |
| `ageGroup` | string? | Juvenile only: the match's age group |
| `starters` | array | Player IDs, `minPlayers` (7) to 11 |
| `bench` | array | Player IDs, at most 7 and at most `matchdaySquad` − 11; **only when 11 start** (Isaac, 10 Nov 2026) |
| `captainId` | string | **Must start** (3.1b). Filled from the armbands in Profiles; changing it here changes this match only |
| `viceCaptainId` | string? | Any player on the sheet, not the captain; may be left out |
| `goalkeeperId` | string | **Any starter** (Isaac, 10 Nov 2026); filled when exactly one registered goalkeeper starts; never changes the registered position |
| `numbers` | map | Player ID → shirt number **for this match**, one for every picked player, 1 to 99, no two the same. The usual (registered) `jerseyNo` by default; the registration never changes (3.1b, MS4b) |
| `officials` | array of maps | 2 to 7 copies of the club's officials (`role`, `name`, `title`?, `licence`?; **no phone**): the **team manager first, the head coach second** (3.1b) |
| `players` | map | **A copy of each picked player** (3.2): player ID → `name`, `position` ("CB"), `usual` (registered number), `code`?, `ageGroup`? (juveniles). No photo, no date of birth. Exactly the picked players (rules). The FA and the opponent read the sheet from it, without the club's player files |
| `savedBy`, `savedAt` | | The team admin and server time |

- **Write: the team admin only**, its own team, not while suspended. The match must be `scheduled`, the team in `teamIds`, and `now + 1 h < kickoffAt` (the lock). The same player can't be picked twice, and starting + bench ≤ `matchdaySquad` (18).
- **Players:** every ID must be on the team's squad list (2.4d): the Division list, **or the club's juveniles in the Division** (2.4d2, 3.1d2: one more lookup, only when a juvenile is picked); in a juvenile match the match's age group **and the younger ones** (playing up), with the **GFA limits in a U17 match: at most 1 U13 and 5 U15** (3.1d2, MS6; a U13 in a U15 match has no limit until GEDFA gives one).
- **Lookups:** a sheet save is near the rules' limit of 10 (`exists()` and `get()` of one document count as 2; a U17 match reads 3 age lists), so the user is read with one `get` (`isSheetTeamAdmin`) and, in a U17 match, the U17 list too (a U17 sheet always has U17 players: 1 U13 + 5 U15 is fewer than 7). `settings/league` keeps `exists()` + `get()`: it may be missing (= the defaults; it is only made when an official first changes a setting).
- **Roles (rules, 3.1b):** the captain and the goalkeeper are in `starters`; the vice-captain (if any) is in `starters` + `bench` and isn't the captain; `numbers` has exactly the picked players, every value in 1–99 (checked against a list, the rules have no loops), all different; `officials` has 2 to 7, `[0]` the team manager, `[1]` the head coach.
- **App only:** injured or unavailable players (Profiles) are picked with a warning.
- **Read (MD-fix, Isaac, 22 Dec 2026; rule `mayReadTeamSheet`, the user read once):** the chairman and every FA official **always**; the club its own sheet always, **the opponent's from the lock** (`now + 1 h >= kickoffAt`, rule `isOpponentAfterLock`); **the match's officials** (`fixtureOfficials.officialIds`, and `formerOfficialIds`: taken off after the lock) **from the lock, with no end** (protests and reports come later; MC1: both sheets with player IDs). "The lock" is `isSheetsLocked`: 1 h before kick-off, or `fixtures.sheetsLockedAt` when the match was postponed with no new date after it. A sheet not saved yet may be looked at by a club or a referee (they find nothing). Nobody else. A team may look for its sheet before making it, and **list its own sheets** (`where teamId ==` its team, 3.1c: the sheet lines on Home and Fixtures, Needs you, "Use last sheet"); never another team's.

### 2.4a Player ID (`playerCode`)

**Format:** `GE` + two-digit year of first approval + `-` + four-digit running number. Example: `GE26-0042`.

- One running number for the whole district (Division and Juvenile together), so no two players ever share an ID.
- Stays with the person for life: a transfer to another team, or a youth player moving up to the Division side, keeps the same ID.
- Made inside the FA's **approval transaction**: read `settings/playerCounter.next` (1 if the counter doesn't exist yet), write the player with that number, add 1 to the counter. Firestore retries if two approvals happen at once, so numbers are never repeated.
- The rules rebuild the ID themselves (`playerCodeFor` in `firestore.rules`, same as `lib/core/utils/player_code.dart`) and refuse any other ID, a skipped number or a counter that doesn't move on by exactly 1.
- Approving several players at once = one transaction per player, in order.

### 2.4b Search

| Who        | Searches              | How                                                              |
| ---------- | --------------------- | ---------------------------------------------------------------- |
| Team admin | Own squad             | In the app, over the squad already loaded (name or ID, any part) |
| FA admin   | All players           | `searchKeys array-contains <word>` or `playerCode == <ID>`   |
| Referee    | Approved players only | As FA, plus`status == approved`. Date of birth never shown     |

### 2.5 `playerKeys/{key}` — duplicate-player reservations (league-wide)

Stops the same person being registered twice, with any team.

**Key format:** normalised full name + `_` + date of birth

- Name: trim, lowercase, collapse repeated spaces, replace spaces with `-`, remove anything that isn't `a–z`, `0–9` or `-`
- Date: `YYYY-MM-DD`
- Example: `Kofi  Mensah`, born 15 Mar 2004 → `kofi-mensah_2004-03-15`

| Field         | Type      | Notes |
| ------------- | --------- | ----- |
| `playerId`  | string    |       |
| `teamId`    | string    |       |
| `createdAt` | timestamp |       |

- Created only if it doesn't exist, in the same batch as the player.
- If a player's name or date of birth is corrected, the old key is deleted and the new one created in the same batch.
- Any team admin may `get` a single key, so the app can say "already registered with your team" or "already registered with another team" before saving. Listing keys is never allowed.
- Same name with a **different** date of birth is allowed (two different people). Same name **and** same date of birth is blocked; an FA override for real namesakes is an open question (Section 7).

### 2.6 `settings/league` — league settings (2.13d)

A single document, edited in FA › More › League settings. Missing fields use the defaults (the app works before the FA saves anything).

| Field                    | Type    | Default        | Who may change it | Notes |
| ------------------------ | ------- | -------------- | ----------------- | ----- |
| `teamRegistrationOpen`   | boolean | `true`         | any FA admin      | Closed: no new team requests (rules). Existing requests can still be edited |
| `playerRegistrationOpen` | boolean | `true`         | any FA admin      | Closed: no new players (rules). Rejected players can still be corrected |
| `maxSquadSize`           | number  | 30 (11–40)     | any FA admin      | Per competition |
| `matchdaySquad`          | number  | 18 (11–23)     | any FA admin      | Phase 3: 11 starters + 7 on the bench (Isaac, 9 Nov 2026) |
| `matchdaySubs`           | number  | 5 (0–12)       | any FA admin      | Substitutions allowed in a match (match report) |
| `minPlayers`             | number  | 7 (7–11)       | any FA admin      | Team sheet red until reached (Phase 3) |
| `season`                 | string  | `2026-27`      | **chairman**      | A new season starts a new fee for every team |
| `fee`                    | number  | 1000           | **chairman**      | GH₵ per team per season; the rules cap payments at it |
| `momoNumber`             | string  | none           | **chairman**      | **No longer shown (BK, 22 Dec 2026: GEDFA takes bank payments only).** Kept in the data for old records; the rules still allow it (4–20) |
| `payAccount`             | map     | none (not set) | **chairman**      | BK: GEDFA's bank account, where clubs pay the season fee: `{ bankId, accountName, accountNumber, branch }`, all four required, nothing else. `bankId` one of `knownBankIds()` in the rules (= `ghana_banks.dart`: absa, access, adb, calbank, cbg, ecobank, fidelity, fab, gcb, gnbank, gtbank, stanbic; Isaac: only the banks whose logo is in `assets/images/banks/`, no Bank of Ghana); `accountNumber` **digits only, no spaces, 8–20** (shown in groups of 4); `accountName` 3–100; `branch` 2–60. Saved **on its own** (BK3 Save payment account), never by the page's Save bar, in **one batch** with its `settingsLog` line (`from` = the old map or `''`) and a `payAccountChanged` note in the FA's bell. Not set: clubs see "GEDFA hasn't set its bank account yet" and no pay button |
| `contactPhone`           | string  | `''`           | **chairman**      | MS-d Help & contact: the FA office's phone; `''` = "Not added yet". Rules: empty or `+`, digits and spaces, 9–16 |
| `contactWhatsApp`        | string  | `''`           | **chairman**      | Same check; Help opens `wa.me/233…` |
| `contactEmail`           | string  | `''`           | **chairman**      | Empty or an email (≤ 100); Email and Report a problem (with the app version) |
| `officePlace`            | string  | `''`           | **chairman**      | ≤ 80, "FA office, Apam"; Help's Map pill searches it on Google Maps |
| `officeDirections`       | string  | `''`           | **chairman**      | ≤ 120, "Near the district assembly" |
| `officeDays`             | list    | `[]`           | **chairman**      | 1 = Monday … 7 = Sunday; empty = hours not added yet |
| `officeOpens`, `officeCloses` | number | 480, 1020 (0–1439) | **chairman** | Minutes after midnight (8 am, 5 pm); Help shows "Open now" / "Closed now" by the phone's time |
| `commissionerReportSince` | map    | `{}` (off)     | **chairman**      | 4d1: `{ division: { from, until? }, juvenile: { from, until? } }`. `from` = when the switch was turned on, `until` = when it was turned off (missing = on now); both are always the server's time. A match owes the commissioner's report when the switch was on **at its kick-off**, also when it is switched off later (`LeagueSettings.asksCommissionerReport`). Turned on again: `from` starts anew |
| `sheetPhotoDivision`, `sheetPhotoJuvenile` | boolean | `false` | **chairman** | 4d1: the referee adds a photo of the signed team sheet in that competition (rule `needsSheetPhoto`) |
| `requireSheetPhoto`      | boolean | `false`        | **chairman**      | 4b3, one switch for both. No longer written; it counts for a competition until that one's own switch is set |
| `updatedBy`, `updatedAt` |         |                |                   | |

- Readable by any signed-in user. Registration is switched **by hand** (no closing date). Tie-breakers: as the Premier League (Phase 4).
- **BK note `payAccountChanged`** (audience `fa`, `teamId` `league`, `teamName` GEDFA, grouped per day): each change is one line in `names`, `byName|oldBankId|oldNumber|oldBranch|oldName|bankId|number|branch|name` (old parts empty the first time; a `|` typed in a name becomes `/`), read back by `PayAccountChange.decode`; the details page draws Before / Now and "Didn't expect this? Call the chairman before any club pays."
- Payment method `momo` (2.13c) keeps its saved name; since BK it reads **"Bank transfer or deposit"** ("Bank" in lists).
- Every save also writes **`settingsLog/{id}`** `{ by, byName, at, changes: { field: { from, to } } }` (FA only, never edited) and, when registration opens or closes, a `registrationChanged` note in the FA's bell, so every official sees who did it.

### 2.5a `homeGrounds/{teamId}` — what a club's ground has (4d2)

Filled in by the club, **optional**: at registration (step 2 of 7, "Skip for now") or any time later in Team profile; the FA may change it on the team's page. It never blocks a registration or an approval. Every field may be missing (= the club hasn't said); the match commissioner sees "Club says: …" or "Club hasn't said" (4d3).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `pitch` | string? | `grass` / `artificial` / `bare` |
| `dressingRooms` | string? | `each` / `shared` / `none` |
| `officialsRoom`, `toilets` | boolean? | |
| `medicalRoom` | string? | `couch` / `noCouch` / `none` |
| `vehicle` | string? | The usual one for the whole match: `ambulance` / `standby` / `none` |
| `medicName`, `medicRole`, `medicPhone` | string? | 2–60, 2–40, `+233…` |
| `securityName`, `securityPhone` | string? | 2–60, `+233…` |
| `ground` | string? | 4d4: a copy of the team's `homeGround`, so the commissioner knows whether the match is there. The rules check it is the same |
| `updatedBy`, `updatedAt` | | The writer, the server's time |

- **The ground's name and directions are typed on the team, not here:** they stay there (`homeGround`, `homeGroundDirections`, from which matches take the venue). The club's form shows and saves them too, in the same batch; the FA corrects them with a reason (2.11a).
- **Read:** the club itself, the FA and referees (a commissioner can't read `teams`). Never another club: it holds phone numbers. **Write:** the club (not while suspended, with a `teamUpdated` note to the FA, "home ground") and the FA. Never deleted.
- **On a registration** the same map waits in `teamRequests.homeGroundDetails` (null = skipped); the FA's approval copies it here in the same batch, with the ground's name (from 4d4 also when it was skipped). A new name (the club's own change, or the FA's correction) changes `ground` in the same batch.
- The reminder on the team's Home shows until something is said; "Not now" hides it for 7 days on that phone (`homeGroundHiddenAt`).

### 2.6a `settings/publishedGroups` — juvenile seasons already published (HT3)

`{ '2026-27': ['U15'] }`: season → the age groups whose season is published. The FA's Make the season writes it **just before** the first matches of that group, so no club joins or leaves the group while they are written. FA only; only the live season's line changes, and groups are only ever added. Read by the FA and team admins. Missing = nothing is published. Seasons published before HT3 are filled in by Repair (League settings, debug builds).

### 2.7a `settings/juvenileCounter` — juvenile player IDs (2.14c)

`{ next: 5 }`. FA only; moves on by exactly 1 per child passed at screening, like `settings/playerCounter`. IDs read `GJ26-0001`.

### 2.7 `settings/playerCounter` — player ID numbering

| Field    | Type   | Notes                                                         |
| -------- | ------ | ------------------------------------------------------------- |
| `next` | number | The running number the next approved player gets. Starts at 1 |

Readable and writable only by FA admins. Created with `next: 2` by the very first approval; afterwards it can only go up by exactly 1 at a time.

---

### 2.8 `announcements/{id}` — FA announcements (2.7)

| Field | Notes |
| ----- | ----- |
| `title` (3–80), `body` (10–2000) | Never changed after publishing |
| `to` | `everyone` / `teams` / `division` / `juvenile` / `referees` |
| `important`, `pinned` | booleans; only `pinned` can change later |
| `createdBy`, `createdByName`, `createdAt` | Any FA admin |

- Read by anyone with a role (the app shows each person the ones for them); written, pinned and deleted by FA admins.
- **`seen/{teamId or uid}`** `{at, by}`: written when a team admin (key = team ID) or referee (key = uid) opens it. Only FA admins read it ("Seen by 7 of 12").

### 2.9 `notifications/{id}` — the bell (2.8)

**One document per audience, kind, team and day**, e.g. `team-royal_playersApproved_royal_2026-10-24`. Each event updates it with `count + 1` and one more name, so 20 approvals = 1 notification. **Team requests** for the FA are grouped across clubs: `fa_teamRequest_all_<day>` ("3 new team requests"). The app counts **different names**, so saving the same player twice still reads "1 player".

| Field | Notes |
| ----- | ----- |
| `audience` | `fa`, `team:<teamId>`, or `person:<uid>` (3.5a: a referee or FA official; FA writes only `appointed` / `appointmentRemoved` / `reportReminder` (HT6) / `commissionerReminder` (4d6); read by that person). A referee's bell reads `person:<uid>`; an FA official's bell reads `fa` **and** `person:<uid>` (3.5b) |
| `kind` | `playersApproved`, `playersRejected`, `teamApproved`, `paymentConfirmed`, `paymentNotFound`, `feeReminder`, `changeApproved`, `changeRefused`, `teamCorrected`, `correctionAsked`, `correctionDone`, `teamSuspended`, `suspensionLifted`, `fixtureAdded`, `fixtureChanged`, `fixturePostponed`, `fixtureCancelled`, `leaguePostponed`, `leagueCancelled` (MT-h: another match of the team's league), `playerSuspended`, `playerSuspensionLifted`, `ageGroupsChanged` (HT3) (for teams, written by the FA); `teamRequest`, `playersSubmitted`, `playersResubmitted`, `juvenileSubmitted`, `inviteAccepted`, `paymentSent`, `teamUpdated`, `changeRequested`, `correctionSentBack` (for the FA) |
| `teamId`, `teamName` | The team concerned (`teamRequest`: the club's uid) |
| `names` | e.g. `Kojo Arthur (GE26-0011)`, `Yaw Boateng: Jersey number #10 → #14` |
| `count`, `day`, `updatedAt` | |
| `targetId` | Optional (3.1e1): what the note's button opens, e.g. the suspended player ("Open the player") or the match (MT-h, "Open the match"); up to 160 characters (a match ID is ~80); a grouped note keeps the latest |

- Written in the **same batch or transaction** as the action. Exception (MT-h): after the FA postpones or cancels a **league** match, `leaguePostponed` / `leagueCancelled` go to every **other** team with a match in that league (found from the league's `fixtures`; the two playing teams keep their own `fixturePostponed` / `fixtureCancelled`), in batches of 9 of their own **after** the match is saved (the postpone batch is near the rules' 1000-expression limit). Text: "Matchday 4: Apam Youth v Royal Unique FC is postponed, new date to come. Reason: …" (juvenile: "U15 · " first); one note per team, kind and day. A whole league postponed (3.0c1d) already tells every club about its own match. A failure there is only logged: the match is already saved. Teams write only `playersSubmitted` / `playersResubmitted` / `juvenileSubmitted` / `paymentSent` / `teamUpdated` / `changeRequested` / `correctionSentBack` for their own team; only the FA writes team notifications.
- Read: the FA reads `fa`; a team admin reads `team:<their team>`. The FA may also read the two reminder kinds below, to see when the last one went out.
- **Remind (HT6):** `sheetReminder` (audience `team:<teamId>`: no team sheet yet) and `reportReminder` (audience `person:<uid>`: the match report is late). **One document for each match, club or referee and day**: the ID is `team-<teamId>_sheetReminder_<fixtureId>_<day>` (`person-<uid>_reportReminder_…`), so its `updatedAt` **is** the last reminder. The rules check that ID and let the next one through only **10 minutes** after it. `sheetReminder`: only the FA, only a club of that scheduled match, before its sheets lock, with no sheet saved. `reportReminder`: only that match's referee, from 26 hours after kick-off, while there is no result.
- **Remind the commissioner (4d6):** `commissionerReminder` works like `reportReminder` (ID `person-<uid>_commissionerReminder_<fixtureId>_<day>`, 10 minutes apart). Rule `isCommissionerReminder`: only that match's commissioner (or the referee when there is none, 4d8), once the 24 hours after the final whistle are over (the rule counts the match as 2 hours, so 26 hours after kick-off), only where the chairman's switch was on at kick-off, and while `commissionerReports/{fixtureId}` doesn't exist. The commissioner's own reminders (after the match, 3 hours left, late) and the FA's "is late" note are **worked out in the app, never saved** (`commissionerToWrite`, `commissionerDueSoon`, `commissionerLate`, `commissionerLateFa`), like the referee's (4b2).
- Indexes: `audience` + `updatedAt` (desc); announcements `to` + `createdAt` (desc). See `firestore.indexes.json`.

### 2.10 `readMarks/{uid}` — my bell

`notificationsSeenAt` (Mark all read), `reads` (3.0f: the notes and announcements I opened one by one, note ID → its `updatedAt` / `createdAt` when I read it; at most 100, only the IDs still in my bell are kept, emptied by Mark all read) and `hiddenAnnouncements` (pinned cards I closed, up to 30). Mine only.

A note is **unread** when it is newer than `notificationsSeenAt` and newer than its own `reads` time (compared in milliseconds: the web keeps no microseconds). A grouped note that gets one more name has a newer `updatedAt`, so it is unread again.

### 2.11 `payments/{id}` — season fee payments (2.13c)

The affiliation fee is **GH₵ 1,000 every season**, paid to GEDFA's MoMo (number to come: `0244-***-***`), **in parts if needed**. The club sends each payment; the FA confirms it against its own records. Payments are never rejected: "not found" is only for an ID that isn't on the FA's statement, or details that are false.

| Field        | Type       | Notes |
| ------------ | ---------- | ----- |
| `requestUid` | string     | The club's account (its `teamRequests` ID) |
| `teamId`     | string?    | Set on payments made after approval |
| `teamName`   | string     | |
| `season`     | string     | `2026-27` |
| `method`     | string     | `momo` (MoMo or bank), `cash`, `before` (already paid before the app) |
| `amount`     | number?    | Whole cedis, 1–1,000. Required for `momo` and `cash`; for `before` the FA fills it in when confirming |
| `reference`  | string?    | `momo` only, required: the transaction ID (4–30 characters) |
| `paidOn`     | timestamp? | `momo` only, required: the day it was paid |
| `paidWhen`   | string?    | `cash`: "about when", optional |
| `paidTo`     | string?    | `cash`: who received it, optional |
| `proofUrl`   | string?    | Screenshot of the payment message, optional |
| `status`     | string     | `waiting` → `confirmed` or `notFound` |
| `receiptNo`  | string?    | Set when confirmed: `GEDFA-2026-0014` (season start year + 4 digits from `settings/receiptCounter`) |
| `reason`     | string?    | `notFound` only (5–300 characters); the club sees it and can send again |
| `recordedBy` | string     | `club`, or `fa` for cash the FA recorded itself (confirmed straight away) |
| `createdBy`, `createdAt`, `reviewedBy`, `reviewedAt` | | |
| `editedBy`, `editedAt` | | FA-recorded cash only: the FA corrected the amount (receipt unchanged, total changed by the difference) |

- The first payment is sent in the **same batch** as the team request.
- **Confirm** is one transaction: the payment (`confirmed`, `receiptNo`, `amount`), `settings/receiptCounter` + 1, and `fees/{season}_{uid}.confirmed` + amount. The rules check the receipt number and the new total.
- **Not found** on a pending registration with nothing confirmed yet also **rejects the request** in the same batch (`rejectionReason`: "Payment not found: …"); the club must send a new payment when it resends.
- **After approval** the team adds payments from More › Season fee (`teamId` set; the FA's bell gets `paymentSent`). Confirming, "not found" and recorded cash for an approved team go to the team's bell in the same transaction or batch (`paymentConfirmed`, `paymentNotFound`). The FA's **Send reminder** writes `feeReminder` ("GH₵ 400 left"): one a day at most. Automatic reminders every 3 days come with phone push, before the pilot.
- The FA can **approve a team only after a payment is confirmed** (`fees/{season}_{uid}.confirmed > 0`; checked by the rules). The approval adds `teamId` to that fees document.

### 2.12 `fees/{season}_{uid}` — confirmed total per club and season

`{ season, requestUid, teamName, teamId?, confirmed, updatedAt }`. Written only by the FA, in the same transaction as each confirmation. The club can read its own (even before it exists). Balance = 1,000 − `confirmed`.

### 2.13 `settings/receiptCounter` — receipt numbering

`{ next: 15 }`. FA only; moves on by exactly 1 per receipt, like `settings/playerCounter`.

### 2.14 `screeningDays/{id}` — juvenile screening days (2.14b)

| Field | Notes |
| ----- | ----- |
| `startsAt` | timestamp, date and start time; must be in the future when saved |
| `venue` | 2–80 characters |
| `groups` | 1–3 of `U13`, `U15`, `U17`, no repeats |
| `note` | optional, ≤ 200: "what to bring" |
| `announcementId` | the announcement saved with it (`to: juvenile`) |
| `season` | e.g. `2026-27` |
| `createdBy`, `createdAt` | the FA admin, server time |

- Read by anyone with a role; created and deleted (cancelled) by FA admins; never edited (cancel and add again).
- The team's blue "Juvenile screening" card shows each day until midnight after it.

### 2.15 `fixtures/{fixtureId}` — matches (3.0a)

One match. Made by the FA (one at a time in 3.0a; "Make the season" and cups follow in 3.0b and 3.0c). Read by everyone with a role. **Never deleted**: a called-off match is cancelled.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `season` | string | `2026-27`; never changes |
| `competitionId` | string | League matches: `<season>_division-league` or `<season>_juvenile-league`; cup matches: the cup's ID in `cups` (from the draw, 3.0c2); never changes |
| `category` | string | `division` / `juvenile`; never changes |
| `ageGroup` | string? | **Juvenile only**: `U13`, `U15`, `U17`; never changes. Absent for Division |
| `round` | number | The matchday, 1 to 99 |
| `teamIds` | array | `[home.id, away.id]`, exactly (teams query their matches with `array-contains`) |
| `home`, `away` | map | `{ id, name, shortName, logoUrl, colour }`: a **copy** of the team (teams can't read other teams). The rules check it matches the team document as it is now, and that the team plays this competition. In a **juvenile** match a club in both competitions is copied with its juvenile side's name: `juvenileName` / `juvenileShortName`, or `name` + " B" / `shortName` + " B" (rules `sideNamesOf`, app `side_name.dart`). A short name ending in " B" marks a "B" side (gold ring on its crest) |
| `kits` | map | `{ home, away, homeGk, awayGk }`, each `{ slot, kit }`: which of the team's kits it wears and that kit **exactly as on the team** (juvenile kits for a club in both competitions). Outfield slots `home`/`away`/`third`, goalkeeper slots `goalkeeper`/`goalkeeper2` |
| `banned` | map? | **3.1e1:** team ID → the IDs of its players **suspended for this match** (`playerSuspensions`). Only the FA writes it, alone (nothing else in the match changes), in its own write (with the suspension, its lift, or the move off a postponed match); a new match has none; a normal change, a postpone or a cancel keeps it as it is. At most 4 keys, 30 players each. **Team sheets** may not pick anyone in it (3.1e2) |
| `sheetsLockedAt` | timestamp? | **MD-fix (E):** a match **postponed with no new date after its sheets locked** keeps when they locked (`kickoffAt − 1 h`), so its officials keep reading the locked sheets and the players check. The FA's postpone sets it (rule `isSheetsLockedKept`: only to the lock that has really passed), keeps it, or takes it off; a new match has none |
| `previousNames` | map? | **JSc2:** team ID → `{ name, until }`: the team's name in this match before the FA approved a new club name or juvenile side name, and when (the gold "Previously …" pill and its note, for everyone). Only the FA's rename sets it; a new match has none; a normal change keeps it as it is |
| `kickoffAt` | timestamp? | Empty only while **postponed** with no new date |
| `venue` | string | 2–80; the home team's ground unless the FA changes it |
| `status` | string | `scheduled` → `postponed` → `scheduled` again, or `cancelled` (final) |
| `note` | string? | Up to 200. The reason; **required** (3–200) when postponed or cancelled |
| `createdBy`, `createdAt`, `updatedBy`, `updatedAt` | | Who and when (server time) |

- **Create (FA):** always `scheduled`, kick-off in the future. Same batch: a history line and `fixtureAdded` in both teams' bells.
- **Update (FA):** season, competition, category, age group and creator never change; a new kick-off is in the future; cancelling keeps the date; a cancelled match is never changed again. Every save re-copies both teams (they may have changed their name, logo or kits since). Same batch: a history line and a note in the bells of every team involved (`fixtureChanged`, `fixturePostponed`, `fixtureCancelled`).
- **Kits (GEDFA, 8 Nov 2026):** the home team keeps its home kit; the away team wears the first of home, away, third whose shirt doesn't clash (then shorts and socks). Two colours clash when their CIEDE2000 colour difference is below **20.5** (`kitClashThreshold` in `kit_clash.dart`): on the 16 kit colours that is yellow–gold, black–navy, maroon–brown, navy–purple, red–orange and red–maroon. Goalkeepers (Law 4) must look different from both teams' outfield shirts; the two goalkeepers may match; the referee's colour is checked when referees are appointed (Phase 4). A goalkeeper clash is a warning, an outfield clash a problem for the FA. Photo kits read the team's home and away colours; third and goalkeeper photo kits have no colours yet (planned). The FA can change any choice.
- **Team sheets** are due `kickoffAt` − 1 hour (GEDFA); nothing is stored for that yet (3.1).
- `fixtures/{id}/history/{entryId}`: `{ what, reason?, by, byName, at }`, written by the FA with each change (the match must exist after the batch). Read by everyone with a role.

### 2.15c `playerSuspensions/{id}` — player suspensions (3.1e1)

**Any FA official** suspends an approved player for a **number of matches** (Isaac, 11 Nov 2026; mockup `3.1e-player-suspensions.html`, SP1–SP5). Not the team suspensions of 2.11c (`teams/{teamId}/suspensions`). Read by the FA and the club's team admin. **Never deleted**; lifted early with why.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `playerId`, `playerName`, `playerCode` | | The player, copied (the rules check name and ID against the player, who must be **approved**) |
| `teamId`, `teamName` | | The player's team |
| `season` | string | `2026-27` |
| `category`, `group` | string | Where it was given, and **where it counts** (3.1e3: it **blocks every competition** until served, see below): `division` / `division`, or `juvenile` / the child's age group (`U13`, `U15`, `U17`). A juvenile named for the Division (3.1d) may get a Division ban (the rules check the `divisionJuveniles` list) |
| `reason` | string | `redCard`, `violentConduct`, `yellowCards`, `other` |
| `reasonText` | string? | Only with `other`, required then (3–60) |
| `note` | string? | Up to 200; the club sees it |
| `matches` | number | 1 to 10 |
| `fixtureIds` | array | The club's next **scheduled** matches in that competition when the FA saved (at most `matches`; fewer when the calendar has fewer) |
| `byUid`, `byName`, `at` | | Who and when (server time) |
| `liftedAt`, `liftReason`, `liftNote`, `liftedByUid`, `liftedByName` | | Only when lifted: `appealWon`, `givenByMistake` or `other` (needs a note, 3–200). Once |

- **Suspend (FA), one batch:** create the suspension + `fixtures/{id}.banned.{teamId}` gets the player (arrayUnion) on each of `fixtureIds` + `playerSuspended` in the club's bell ("Kofi Boateng suspended for 2 matches — Red card. Misses …; Returns Sat 5 Dec, against Ojobi Rangers.", `targetId` = the player).
- **Lift (FA), one batch:** the lift fields + the player off `banned` on each of `fixtureIds` (arrayRemove) + `playerSuspensionLifted` in the club's bell.
- **Matches left** (app, `BanStatus`): `matches` minus the listed matches that are **played** (kick-off + 2 h, scheduled). A postponed or cancelled one is not served; matches not in the calendar yet keep it going. It ends by itself after the last one. The return match is the club's next scheduled match in that competition after the missed ones.
- **Every competition (3.1e3, Isaac 11 Nov 2026):** until the last counted match is played, the player can't play **any** match they could be picked for: the Division (a juvenile named for it), their age group and the older ones (playing up). Only the counted matches (`fixtureIds`) count. Those other matches carry the player in `banned` too, kept right by the app's sync (`BanSync`, after every suspension, lift, postpone, cancel, new date, change and new match; 10 matches per batch; only what differs); a ban still short of matches takes new matches of its competition into `fixtureIds`. The app also works the blocking out from the suspensions, so a sheet is locked even before the marks follow.
- **Team sheets (3.1e2):** a sheet may not pick a player in its match's `banned` for the team (rules, no extra lookup). On the sheet the row is locked ("Suspended · 2 matches left", a tap says why); a saved sheet with a player suspended since drops them (red note, Save again).
- **Postponed or cancelled (3.1e2), one batch of its own just BEFORE the postpone or cancel** (a batch counts all its writes against the rules' 1000-expression limit; a postpone is already near it): the match's `banned` goes, each suspension that listed it gets the club's next scheduled match in that competition it doesn't list yet (`fixtureIds` changes alone, never longer than `matches`), and that match gets the mark. No next match: the list just gets shorter (still owed, "not in the calendar yet"). If the postpone then fails, a retry finds nothing left to move. A whole league postponed together keeps the order, so nothing moves.

### 2.15d `fixtureOfficials/{fixtureId}` — match officials (3.5a)

Who officiates a match (mockup `3.5-match-officials.html`, MO1–MO3). **Its own document, not part of the match**: everyone with a role reads matches, but the clubs may know the officials only **from 24 hours before kick-off** (Isaac, 11 Nov 2026).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `fixtureId`, `season` | string | The match (the document ID) and its season |
| `officials` | map | Place → `{ uid, name }`. Places: `referee`, `assistant1`, `assistant2`, `fourth`, `commissioner`. Only the referee is required (Isaac); an empty place is absent |
| `officialIds` | array | The uids of the people in `officials`, exactly, all different (one place each); a referee lists their matches with `array-contains` |
| `formerOfficialIds` | array? | **MD-fix (Isaac, 22 Dec 2026):** people the FA took off this match **after its sheets locked**. They keep **read-only** access to the sheets and the players check for good (protests, reports), and may read this doc. Before the lock it stays as it was (someone taken off before never worked the match); after it, it is exactly the old list plus the people just taken off (rule `isFormerOfficialsKept`): it only grows. At most 20 |
| `cantMake` | map? | **3.5b:** uid → `{ reason, at? }` (3–200; **HT2:** `at` = the server's time they said so, missing on older ones): an appointed official can't come. **HT2:** the official may delete their own line again until kick-off ("I can come after all"), in a batch with a `canComeAfterAll` note to the FA (its rule checks the line was there before and is gone after). Written by **that official only**, their own line, nothing else (rule on `fixtureOfficials` update), in a batch with a `cantMakeIt` note to the FA (the note's rule checks the line is there after the batch). The FA's saves keep or clear lines, only for people still appointed (`keys` ⊆ `officialIds`); appointing someone else clears it |
| `updatedBy`, `updatedAt` | | The FA official and server time |

- **Write: FA only**, the whole document each time (rule `isValidMatchOfficials`, 8 lookups): the first four places only `referee` accounts; the commissioner a referee or an FA official (Isaac, 9 Nov 2026).
- **Same batch:** a note to each person newly in a place or moved (`appointed`, "You are the referee — Royal Unique FC v Asebu Stars, Sat 14 Nov, 3:00 pm, Apam Park."), and to each person taken off (`appointmentRemoved`). Notes go to `person:<uid>`, one per person, kind and day.
- **Read:** the FA; the appointed officials (`officialIds`) and the former ones (`formerOfficialIds`, MD-fix); a team admin of either club from 24 h before kick-off (`get` only, rule `isClubOfMatchSoon`).
- **The app:** Match details › Officials (MO1, the FA appoints: Appoint, ⋯ Change / Take off; referee colours that don't clash with the four kits), the picker (MO2: referees, plus FA officials for commissioner; "Also Assistant 2 · Nyanyano Park, 3:00 pm", gold when less than 3 hours apart, Isaac: allowed with a warning; someone already in this match can't be picked twice), and a whole matchday at once (MO3, from the matchday heading on FA › Fixtures).

### 2.15a `fixtureDrafts/{draftId}` — "Make the season" drafts (3.0b)

A draft the FA saved for later. **FA only** (read, write, delete). ID: `<season>_<category>-league`, plus `_U13` / `_U15` / `_U17` for a juvenile age group.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `season`, `competitionId`, `category`, `ageGroup?` | | As on a match |
| `settings` | map | `{ firstDay, homeAndAway, sundayToo, kickoffHour, kickoffMinute, weeksOff: [{ start, end }] }` |
| `teamIds` | array | Up to 40, in the order of the draw |
| `matches` | array | Up to 1,600 `{ round, homeId, awayId, kickoffAt, venue }`. Not checked one by one: each match is checked when it is published |
| `updatedBy`, `updatedAt` | | |

- **The draw** (`round_robin.dart`): the circle method. Everyone meets everyone once (or once at each ground); nobody plays twice on a matchday; with an odd number one team rests. Measured for 3 to 20 teams: home games differ by at most 2 between teams, nobody is home or away more than 3 matchdays in a row, and two teams never meet again within 2 matchdays (the second half starts one round later).
- **The calendar** (`season_plan.dart`): one matchday a weekend from the first date, skipping weeks off; with Sunday too, half on Saturday and half on Sunday; a team sharing a ground with another that day moves to the other day (a warning says so). Matchdays continue after any already in the league.
- **Publishing** writes the matches 3 at a time (the rules may look up about 20 documents per save), with fixed IDs `<draftId>_md<round>_<home>_v_<away>`, so publishing again after a lost connection skips the ones already saved. Then ONE `fixtureAdded` note per team ("Division League: 34 matches, the first v … on Sat 14 Nov") and the saved draft is removed. Kits are picked for each match by the kit rule.

### 2.15a2 `postponeJobs/{competitionId}` — a league's postpone while it runs (3.0c1d)

Saved **before any match moves**, so a postpone that stopped (no network, the phone died, the FA tapped Later) can be finished later on any phone or laptop, and no match moves twice. **FA only** (read, write, delete). ID: the league, `<season>_<category>-league`, so a league has **one at a time**: a second postpone of it is refused until this one is finished.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `season`, `competitionId`, `category` | | As on a match; the ID must be the competition |
| `name` | string | 3–40, "Division League" |
| `days` | int | 1–365, how many days later |
| `reason` | string | 3–200, the clubs read it |
| `moves` | array | 1–1,600 `{ id, from, to }`: each match and its old and new kick-off, first match first. Never changed |
| `done` | array | The match IDs moved (or skipped: changed by hand since). Starts `[]`, only grows, never longer than `moves` |
| `byName`, `startedBy`, `startedAt`, `updatedBy`, `updatedAt` | | Who started it and when |

- **Moving:** 3 matches per batch (the rules look up both teams of each), each with its history line, and their IDs added to `done` in the **same batch**. Each move has its new kick-off written down, so running it again only sets the same date again.
- **Finished:** one `fixturePostponed` note per club (its next match and the reason), and the job is **deleted** with the last notes. The clubs are told only then (Isaac, 9 Nov 2026). A stopped postpone can only be finished, not undone (Isaac, 9 Nov 2026).

### 2.15b `cups/{cupId}` — cups and galas (3.0c1, 3.0c1b)

A cup or a gala of one season. Made by the FA (C2, C2b); read by everyone with a role. Its matches will be ordinary `fixtures` with the cup's ID as `competitionId` (the draw, 3.0c2). Random ID. The FA **changes** it only before the draw (the same form, filled in; same season, `createdBy` / `createdAt` kept) and **deletes** it at any time: everything goes, the cup, its history and (after the draw) its matches; nothing is kept (GEDFA, 8 Nov 2026).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `season` | string | `2026-27` |
| `kind` | string | `cup`, or `gala`: a one-off straight knockout, one match per tie, at one ground (GEDFA plays one before the season) |
| `name` | string | 3–60, e.g. `GEDFA Cup 2026/27` |
| `category` | string | Who plays: `division`, `juvenile` or `open` (Division and juvenile sides together, like the Ghana FA Cup) |
| `ageGroup` | string? | `U13` / `U15` / `U17`: **required** for `juvenile` (the age group) and `open` (`U17`: only U17 sides play in an open cup, GEDFA); absent for `division` |
| `entries` | array | 2–64 `{ teamId, category }`: every approved team by default, the FA can leave some out. A club in both competitions can have both sides in an open cup. Not checked one by one: each match is checked when the draw saves it |
| `format` | string | `knockout` (with a first round and byes when the number isn't 4, 8, 16, 32, 64) or `groups` (3–5 clubs a group, 6 only when needed; the top 2 go through). A gala: `knockout` |
| `legs` | number | `1` (one match) or `2` (home and away; aggregate, **no away goals**). A gala: `1`. The **final is always one match**, at a ground the FA picks (GEDFA) |
| `level` | string | Level at the end: `penalties`, `extraTime` (then penalties) or `replay` (**only with one-match rounds**; never in a gala) |
| `bracketFrom` | number | The bracket is fixed from the round with this many clubs left: `16`, `8` (quarter-finals), `4` (semi-finals), or `0` = the whole draw at once. Until then each round is drawn after the one before it is played |
| `seeded` | bool | Seeding with pots: the FA ticks the Pot 1 clubs by hand at the draw (the league standings only for a cup made mid-season, once results exist); Pot 1 clubs never meet in that round. Off = fully random; the FA can mix the teams again before the draw. A gala: `false` |
| `stage` | string | `notDrawn` (3.0c1); the draw moves it on (3.0c2) |
| `gala` | map? | **Galas only, required**: `{ ground (2–80), firstDay, lastDay (not before firstDay), kickoffHour, kickoffMinute, gapMinutes (30–240, typed by the FA) }`. One pitch. Absent for a cup |
| `createdBy`, `createdAt`, `updatedBy`, `updatedAt` | | Who and when (server time) |

- **The format** (`cup_format.dart`): straight knockout, for 18 clubs: 2 first-round ties (4 clubs), 14 byes, then a round of 16. Groups: as few groups (2, 4, 8, 16) as possible; 18 clubs → 5, 5, 4, 4, the top 2 to the quarter-finals. The app suggests knockout; groups are offered from 6 clubs.
- **Postpone (3.0c1c):** a Gala's `gala.firstDay` and `gala.lastDay` move by the same number of days, with a history line ("Postponed 4 weeks: … → …. Why.") and a `fixturePostponed` note for every club in it, in one batch. A league: every match not played yet (`scheduled`, kick-off in the future) gets `kickoffAt` the same number of days later at the same time and `note` = the reason, with a line in `fixtures/{id}/history`; then one `fixturePostponed` note per club. Since 3.0c1d this runs through a saved job (`postponeJobs`, 2.15a2). A cup (not a Gala) is postponed after the draw (3.0c2).
- **`cups/{cupId}/history/{lineId}`** (3.0c1b): one line per change, `{ text (3–200), by, byName (1–80), at }`, written in the same batch as the cup ("Cup made", "Each round: one match → home and away", "Teams: Ojobi Stars left out"). Read by everyone with a role; created only by the FA, with the cup there after the batch; never changed; deleted with the cup. The lines come from `cupChanges` (`cup_changes.dart`).
- **A gala's timetable** (`GalaPlan`): kick-offs every `gapMinutes` from the first kick-off, no later than 4:30 pm (before dark). A round starts 2 slots after the last kick-off of the round before, so every club has a free slot to rest. The form warns when the matches don't fit in the days.

### 2.15e `playerChecks/{fixtureId}` — the commissioner's players check (3.6b)

**Who does the commissioner's jobs (4d8):** the commissioner, or **the referee when none is appointed**: this check, the group photos, the commissioner's report, and saying the 4th official isn't here. One function decides it: `commissionerDuty` in the rules, `MatchOfficials.commissionerDuty` in the app. Appointing a commissioner takes the jobs off the referee at once.

The face check of one match (mockup MC2): each player on a saved sheet gets **Matches**, **Doesn't match** (with a note) or **Absent**. A mismatch is **recorded** for the FA and the match report, not struck off the sheet (Isaac, 11 Nov 2026).

| Field | Type | Notes |
| ----- | ---- | ----- |
| `fixtureId` | string | Same as the document ID |
| `results` | map | Player ID → `{ result, teamId, at, note? }`; `result` is `match` / `mismatch` / `absent`; `note` 3–300 characters, **required** for `mismatch`, optional otherwise |
| `changed` | string | The one player of the last write |
| `by` | string | The commissioner's uid |
| `byName` | string | Their name (1–80) |
| `updatedAt` | timestamp | Server time |

- **Written only by the match's commissioner** (`fixtureOfficials.officials.commissioner.uid`), or the referee when there is none (4d8), **one player per write** (`changed`; the other players' entries stay as they are), and the player must be on that team's saved sheet (`teamSheets/{fixtureId}_{teamId}`, starters or bench).
- **When:** from the lock (1 h before kick-off) until **2 h after kick-off** (Isaac, 12 Nov 2026). A result may be changed in that time.
- **Read (MD-fix, rule `mayReadPlayerCheck`):** the chairman and every FA official always; the match's officials (now, or `formerOfficialIds`) **from the lock, with no end**. Not the clubs, not other referees. Only the current commissioner records, and only until 2 h after kick-off.
- Photos come from `playerPhotos` (3.6a).
- **3.6c:** the FA and the match's officials see a summary per team on Match details from the lock ("16 of 16 matched · by …", or who didn't match with the note). A **Doesn't match** sends the FA a bell note (kind `playerMismatch`, audience `fa`, grouped per day, `targetId` = the match) **in the same batch**; the rules allow that note only when the same batch saves a mismatch by this commissioner (`isMismatchJustRecorded`).

### 2.15e2 `groupPhotos/{fixtureId}_{teamId}` — the group photo when a face doesn't match (4d7)

"Face doesn't match the registered player" is the only case that asks for a group photo: the referee, the opposing captain and the player, sent to the FA within **1 day of the final whistle** (24 h after 2 h from kick-off, like the reports) by the commissioner **or** that player's club. Recorded, not struck off; the match goes on; the FA decides (Isaac, 28 Dec 2026). One document per club and match.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `fixtureId`, `teamId`, `season` | string | The match, the club of the players |
| `commissionerId`, `commissionerName` | string | Who recorded the mismatch |
| `players` | map | Player ID → `{ name, number?, code?, at }`: those whose face doesn't match **now**. The commissioner's own note stays in `playerChecks`: the club doesn't see it |
| `sent` | list | Player IDs the FA has a photo of. One photo is enough for each player |
| `sentAt`, `lastPhoto` | timestamp, string | The last photo sent |
| `updatedAt` | timestamp | Server time |

**`photos/{photoId}`** under it (`photoId` = the time in milliseconds), never changed or deleted:

| Field | Type | Notes |
| ----- | ---- | ----- |
| `url` | string | The picture (Section 5) |
| `playerIds` | list | Who it shows (1–30, all in `players`) |
| `by`, `byName`, `side` | string | The sender; `side` is `commissioner` or `team` |
| `takenAt`, `gallery` | timestamp, bool | The phone's time. `gallery: true` = chosen from the gallery, so `takenAt` is when it was chosen; the app then never says "Taken" |
| `sentAt` | timestamp | Server time |

- **Asked for in the same batch as the check** (rule `isGroupPhotoAsk`): only the player of that check, only by the commissioner who just saved it. A mismatch puts the player in; Matches or Absent takes them out again.
- **Sent** (rules `isGroupPhoto`, `isGroupPhotoSent`): the photo and `sent` go together. Late photos can still be sent.
- **Read:** the document: the FA, that commissioner and that player's club, **never the other club**. A photo: the FA, and each sender their own.
- **On the phone** first (`groupPhoto_<uid>_<fixtureId>_<teamId>_<millis>`): a photo leaves the phone only when GEDFA has it. If the commissioner corrects the check before it goes, it isn't sent.
- **Worked out in the app, never saved:** `groupPhotoNeeded`, `groupPhotoDueSoon` (3 hours left) and `groupPhotoLate` for the commissioner and the club, `groupPhotoLateFa` for the FA.
- It doesn't depend on the chairman's report switches. Mismatches recorded before 4d7 have no request.

### 2.15f `liveLogs/{fixtureId}` — the live log from the bench (4a2)

What the 4th official writes while the match is played. The referee's report is filled from it; **the report is the official one**.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `fixtureId` | string | Same as the document ID |
| `events` | map | Entry ID (the time it was made, in milliseconds) → `{ id, type, teamId, playerId, minute, added?, goal?, assistId?, card?, onId?, reason?, serious? }`; `type` is `goal` / `card` / `sub` / `miss` (a missed penalty, HT5: its own type, so it can never count in the score; it carries only the player and the minute); `goal` is `open` / `header` / `freeKick` / `penalty` / `own` (missing or unknown = open play); `assistId` only with `open` and `header`; `card` is `yellow` / `red`. `teamId` is the player's own team, also for an own goal. A carded coach or manager is `official-0` … `official-9` (their place on the sheet) |
| `addedTime` | map | Half (`0` first, `1` second, `2` and `3` extra time) → minutes added, 0–20 |
| `stage` | string | `first` / `halfTime` / `second` / `finished`; missing = `first` |
| `secondHalfAt` | timestamp | When "Start the second half" was pressed (the phone's clock): the minute counts from it |
| `changed` | string | The one entry of the last write: an entry ID, or `period` (`addedTime`, `stage`, `secondHalfAt`) |
| `by`, `byName`, `place` | string | Who wrote last; `place` is `fourth`, `commissioner` or `referee` (4d8) |
| `updatedAt` | timestamp | Server time |

- **Written only by the match's 4th official, or by the commissioner when no 4th official is appointed** (Isaac, 24 Dec 2026), **or by the referee when neither is** (4d8; filled in at half-time and at full time, so `secondHalfAt` is left out when the second half is started too late to be true), **one entry per write**; the other entries stay as they are, and an entry may be removed. Every player must be on that team's saved sheet, and who comes on must be on its bench. At most 100 entries.
- **The 4th official isn't here** (Isaac, 25 Dec 2026): `fixtureOfficials.fourthAbsent` = `{ by, at }`, written only by the match's commissioner (or a referee without one, 4d8) from the lock, taken off when the person arrives or the FA appoints someone else. While it is there, the commissioner writes the live log and the 4th official can't.
- **When:** from kick-off (the rules allow 5 minutes before, for a phone whose clock runs ahead) while the match stands. It will close at the referee's Send (4b). There is no end before that: entries made with no signal arrive later.
- **Offline:** the phone keeps its own copy (shared preferences, key `liveLog_{uid}_{fixtureId}`) with the entries GEDFA hasn't confirmed; they are sent again whenever the app opens.
- **Read:** the match's referee, 4th official and commissioner (`isLiveLogReader`; Isaac, 25 Dec 2026), and since HT6 the FA (Isaac, 26 Dec 2026), who only watches, always marked "Live, not final". **Never the clubs.** Closed for writing once `fixtures.result` exists (the referee has sent the report).
- **The referee's draft** (still only on the device) remembers in `fromLog` which entries it took (ID → its content then), so nothing comes twice and a later correction in the log is noticed.

### 2.15g The match report: `fixtures.result`, `matchReports/{fixtureId}`, `matchReportNotes/{fixtureId}` (4b, 4c)

**The rule (Isaac, 25 Dec 2026, as the GFA does it): score now, details after the FA's approval.** Everyone saw the score at the ground, and the referee's decisions on facts are final. The FA checks the **details** (scorers, own goals, minutes, assists, cards and reasons, substitutions, incidents). A rule can't hide half a document, so there are three, written in one batch by the referee's Send:

| Where | What | Who reads |
| ----- | ---- | --------- |
| `fixtures/{id}.result` | the score and its labels | everyone who sees the match, from Send |
| `matchReports/{id}` | events, added time, squads, how it ended, the signature | the FA and the referee; **the two clubs and all five match officials once `status` is `approved`** (4c2) |
| `matchReportNotes/{id}` | incidents, notes, serious injuries | the FA and the referee, **never a club** |

`fixtures.result`: `home`, `away` (what was played, with the FA's correction), `status` (`submitted` / `approved`), `ending` (`fullTime` / `abandoned` / `noShow` / `walkover`), `minute`?, `penalties`? `{ home, away }`, `sent`? `{ home, away }` (the referee's score, kept when the FA's correction changed it), `awarded`? `{ home, away, reason, by, at }`.

`matchReports`: `fixtureId`, `season`, `teamIds`, `refereeId`, `refereeName`, `status` (`submitted` / `returned` / `approved`), `events` (as in the live log, without `serious`), `addedTime`, `squads`, `end` (without incidents and notes), `score`, `ending`, `minute`?, `penalties`?, `signedAt` (the referee's phone, after kick-off, at most 5 minutes ahead), `sentAt` (server), then `correctedBy` / `correctedAt`, `approvedBy` / `approvedByName` / `approvedAt`, `returnReason` / `returnedBy` / `returnedAt`.

- **Send:** only the match's main referee, once. Locked after that. **In time** = signed within 24 h of the final whistle, even when it arrives later with the signal; the FA sees both times.
- **The FA** corrects a detail before approving. A correction that changes the score warns first, keeps the referee's score in `sent`, and everyone sees "Score corrected by the FA". Or sends it back with a reason: the referee corrects, signs and sends again. After the approval nothing in the report changes.
- **Awarded result** (upheld protest, or a match that didn't finish): any FA official, any time after Send, with a reason (starts at 3–0, GFA Art. 33; a bigger win on the pitch stands). The played score is never overwritten.
- **The signed sheet photo (4b3):** only while the chairman's switch for the match's competition is on (`sheetPhotoDivision` / `sheetPhotoJuvenile`, 4d1); then the rules refuse a report whose notes have no `sheetPhotoUrl`. The link is in `matchReportNotes`, so no club ever gets it. Until it is uploaded the photo stays on the phone (shared preferences, `matchSheetPhoto_{uid}_{fixtureId}`), and the report waits for it.
- **The 24 hours (4b2):** until the report comes, it is due 24 h after kick-off + 2 h; after that, 24 h after the final whistle the referee wrote. Reminders (after the match, 3 h left, late) and the FA's late list are worked out from the matches and the appointments, never saved; only for matches from 25 Dec 2026. When push notifications are built, they need a scheduled function.
- **For Phase 5** (`MatchResult`): the **league table** uses `counted` from Send: the awarded score, or the played one; a match that didn't finish counts only when the FA has awarded it. **Top scorers, player stats and suspensions from cards** use a report only when `detailsCount` (approved).

### 2.15g2 `commissionerReports/{fixtureId}` — the commissioner's report (4d3 to 4d5)

One per match, written once by Send.

| Field | Type | Notes |
| ----- | ---- | ----- |
| `fixtureId`, `season` | string | The match |
| `writerId`, `writerName`, `place` | string | Who signed; `place` is `commissioner`, or `referee` when the match had none (4d8) |
| `status` | string | `submitted`, `returned` (sent back by the FA) or `read` (closed); the last two are written by the FA (4d5) |
| `answers` | map | question → answer, by name; the 21 that are always asked must be there |
| `times` | map | question → timestamp; also those that came from the referee's report |
| `notes` | map | question → what happened, at most 500 characters each |
| `rated`, `names` | map | `referee` / `assistant1` / `assistant2` / `fourth` → the uid, and the name, of the person rated then |
| `crowd` | int | About how many people watched |
| `plate`, `left`, `notBack` | string?, boolean? | The vehicle; only when it was there |
| `signedAt`, `sentAt` | timestamp | The phone's clock (at most 5 minutes ahead); the server's time |
| `readBy`, `readByName`, `readAt` | string, string, timestamp | 4d5, once `read`: the FA official and when |
| `returnReason`, `returnedBy`, `returnedAt` | string (3–300), string, timestamp | 4d5, while `returned`; gone when it is sent again |

- **The FA (4d5):** only while it is `submitted`, an FA official **other than the writer** marks it as read or sends it back with a reason (rule `isCommissionerReportByFa`); not a word of the report changes. Once read, nobody can change it. The writer is told by the bell (worked out from `returned`, never saved, like the referee's).
- **What went wrong on top** (`CommissionerForm.lookFirst`), "nothing poor" and the players check on the FA's page are worked out, never saved. The lists for the FA leave out the official's own report.
- **Read:** the FA and the writer. **Never** the clubs, nor the officials it rates.
- **Written** by the match's commissioner only (the referee when there is none, 4d8, who then rates only the others), once, and again only when `returned`; where the chairman's switch was on **at kick-off** (rule `asksCommissionerReport`); after the match. The app opens Send after both halves and the break; the rules never before 65 minutes from kick-off (the shortest match, U13), except when it was abandoned or the referee has already sent the match report. Only officials of this match are rated, never oneself.
- **No signal:** the signed report waits on the phone and goes by itself; signed in time is in time. The phone's copy is deleted when the server has confirmed it.
- **The referee's report:** the match's commissioner may read `matchReports/{fixtureId}` from Send, before the FA's approval, read-only. Never `matchReportNotes` (incidents, notes, serious injuries): the referee signs those as "for the FA only".

**The draft** is in shared preferences, `commissionerDraft_{uid}_{fixtureId}`: `answers` (question → answer, by name), `times`, `notes` (what happened), `rated` (question → uid of the official who was rated), `crowd`?, `plate`?, `left`?, `notBack`?, `savedAt`. The names are the enums `Ask` and `Answer` in `commissioner_report.dart`: never rename one, old drafts (and later the saved reports) use them.

- **Who and when:** the match's commissioner, from 2 hours before kick-off, where `asksCommissionerReport` says the switch was on at kick-off. With no commissioner, the referee (4d8).
- **A bad answer** (No, Not there, Absent, Poor, a protest, anything unusual) needs a note; Late and Fair don't. A stopped or abandoned match may leave out half-time and the second half.
- **Ratings** belong to a person (`rated`): when the FA appoints someone else, they start unrated. Nobody rates themselves; a 4th official marked "not here" isn't rated.
- **Worked out, never saved:** the match, officials, sheets, result and players check (`CommissionerFacts`). The referee's times, cards and substitutions come in as soon as the referee has sent the report (4d4).
- **"Club says"** (`homeGrounds`) only at the club's own ground: `homeGrounds.ground` is the match's venue (`isOwnGround`, 4d4; capitals and spaces don't matter). A club with nothing saved since 4d4 has no `ground` yet: then it goes by the ground where the club plays most of its home matches this season (`isUsualGround`).

### 2.15h `matchStats/{fixtureId}` — the short copy for Season stats (SS-D)

A copy of an **approved** report with only what Season stats counts, so teams and referees can see the numbers without reading the reports.

| Field | What it is |
|---|---|
| `fixtureId`, `season`, `teamIds` | the match; `teamIds` = [home, away] |
| `events` | goals (kind, assist), missed penalties, cards, substitutions (who and when) |
| `addedTime` | minutes added to each half |
| `squads` | team ID → `players` (as on the sheet), `officials` (IDs only) |
| `end` | `ending`, `minute`? |
| `updatedAt` | server time |

- **Read:** everyone with a role. **Write:** the FA only, in the same batch as the approval, or by Repair for older reports; the report must be approved. Never deleted.
- **Never in it:** why a player went off, the referee, incidents, notes, the sheet's photo, a coach's name. A card's reason typed by hand is saved as "Other". `matchStatsMap` writes field by field, so something new in a report stays private until it is added there.
- Photos in Season stats: the FA from `players`, a referee from `playerPhotos`, a team only its own players (initials for the others). No rule of those collections changed.

## 3. Who can do what (summary)

The security rules enforce this table. Screens hiding a button is **not** security.

**Rules (live on dev)** cover the *No role* and *Team admin* columns, and the FA admin's team-request and player review work, and invitations, proven by **119 automated tests** in `test/rules/`. The rest of the *FA admin* column (corrections, settings) comes later; the *Referee* column with Phase 4. Anything not listed is refused.

| Collection          | No role                                                             | Team admin                                                                 | Referee                                       | FA admin *(Phase 2)* |
| ------------------- | ------------------------------------------------------------------- | -------------------------------------------------------------------------- | --------------------------------------------- | -------------------- |
| `users`           | Get own (none exists)                                               | Get own                                                                    | Get own                                       | Get / list ✓; create a `teamAdmin` role on approval ✓; remove FA official (chairman) / referee roles ✓ |
| `invites`         | Get own (by confirmed email); accept or decline ✓                  | —                                                                          | —                                            | Create / list / cancel ✓ (officials: referees only) |
| `roleLog`         | Create own accepted / declined line ✓                               | —                                                                          | —                                            | Read; create ✓; never edit |
| `teamRequests`    | Create (confirmed email) / get / edit own while pending or rejected | Get own                                                                    | —                                            | Get / list all ✓; approve or reject pending ✓ |
| `teamNames`       | Get any key; create / delete own                                    | Get any key                                                                | Get any key                                   | Read / delete all    |
| `teams`           | —                                                                  | Get own team *(editing later)*                                             | Read                                          | Get / list ✓; create on approval ✓; edit later |
| `teams/*/jerseys` | —                                                                  | Get / create / delete for own team                                         | —                                            | Get any ✓            |
| `players`         | —                                                                  | Create / read / edit own team's (never status, player ID or team); no delete yet | Read players in assigned matches*(Phase 4)* | Read / list all ✓; approve or reject pending ✓ |
| `playerKeys`      | —                                                                  | Get any key; create / delete for own team's players                        | —                                            | Get any key ✓        |
| `settings/playerCounter` | —                                                           | —                                                                          | —                                            | Get ✓; create / +1 in the approval ✓ |
| `settings/league` | Read *(rule to add)*                                                | Read *(rule to add)*                                                       | Read                                          | Read / write         |
| Storage: request logo | Write / read own (image < 1 MB)                                  | —                                                                          | —                                            | Read all             |
| Storage: player photos | —                                                                | Create / read / delete for own team (JPEG < 1 MB, `photo-` / `thumb-` names) | —                                          | Read all             |

---

## 4. Batched writes

These changes always happen together in **one batch** (all succeed or none do):

| Action                                | Writes in the batch                                                                           |
| ------------------------------------- | --------------------------------------------------------------------------------------------- |
| Add player                            | create`players/{id}` + create `teams/{teamId}/jerseys/{category}-{no}` + create `playerKeys/{key}` |
| Change jersey number                  | update player + delete old jersey doc + create new jersey doc                                 |
| Correct name or DOB                   | update player (back to`pending`) + delete old player key + create new player key + take an approved player off their squad list (3.1a1) |
| Remove player *(later)*               | delete player + delete jersey doc + delete player key                                         |
| Submit team request                   | create`teamRequests/{uid}` + create `teamNames/{nameKey}`                                 |
| Rename team while pending or rejected | update request + delete old`teamNames` doc + create new one                                 |
| Edit the team profile (team admin)    | update `teams/{teamId}` (only the fields of one section + `updatedAt`) + FA notification `teamUpdated` |
| Ask the FA to change (team admin)     | set `teamChanges/{teamId}_{kind}` (pending) + FA notification `changeRequested`               |
| Approve a change (FA)                 | update the request (`approved`) + update `teams/{teamId}` (that kind's fields only) + team notification `changeApproved`. A new name also: update `teamName` on every player of the team + create `teamNames/{newKey}` (`uid`, `teamId`) |
| Not approve a change (FA)             | update the request (`rejected`, `rejectionReason`) + team notification `changeRefused`         |
| Approve team request (FA)             | update request (`status: approved`, `teamId`, `reviewedBy`, `reviewedAt`) + create `teams/{teamId}` + create `users/{uid}` (`role: teamAdmin`) |
| Reject team request (FA)              | update request only (`status: rejected`, `rejectionReason`, review fields)                    |
| Approve player (FA) — **transaction** | read player (must be pending) + read the squad list + read counter → update player (`approved`, `playerCode`, `approvedBy`, `approvedAt`) + set / update counter (`next + 1`) + add the player to `squads/{teamId}_division` (3.1a1). A player who already has an ID keeps it and the counter is not touched |
| Reject player (FA)                    | update player only (`status: rejected`, `rejectionReason`, `reviewedBy`, `reviewedAt`)        |
| Pass a child at screening (FA) — **transaction** | read the child (must be pending) + the new jersey doc if moving up + the squad list of the group they end in + the juvenile counter → update player (`approved`, `GJ…` ID, `ageGroup`) + move the jersey reservation if moving up + counter `next + 1` + add the child to `squads/{teamId}_{ageGroup}` (3.1a1) + team notification |
| Child not eligible (FA)               | update player (`rejected`, `notEligible: true`, reason) + team notification                    |
| Save a screening day (FA)             | create `announcements/{id}` (`to: juvenile`) + create `screeningDays/{id}` pointing to it      |
| Cancel a screening day (FA)           | delete the day + delete its announcement + create a "Screening cancelled" announcement        |
| Suspend a player (FA, 3.1e1)          | create `playerSuspensions/{id}` + add the player to `banned.{teamId}` on each match to miss + team notification `playerSuspended` |
| Move suspensions off a match (FA, 3.1e2, before a postpone / cancel) | delete `banned` on that match + update each suspension's `fixtureIds` + add the players to `banned` on their new matches (one write per match) |
| Lift a player's suspension (FA)       | update the suspension (lift fields) + take the player off `banned.{teamId}` on those matches + team notification `playerSuspensionLifted` |

**Photos and batches.** Storage files can't be part of a Firestore batch, so a player's photo is handled around it:

1. The app picks the player's ID first (`players.doc()`), then uploads `photo-<time>.jpg` and `thumb-<time>.jpg`.
2. It runs the batch above with the two download links.
3. If the batch fails, the files just uploaded are deleted. If it succeeds after a photo change, the **old** files are deleted.

A leftover file is harmless; a player without a photo can't exist.

---

## 5. Cloud Storage paths

| Path                                                                        | Contents                                  |
| --------------------------------------------------------------------------- | ----------------------------------------- |
| `districts/gomoa-east/teamRequests/{uid}/logo.jpg`                        | Logo sent with a request                  |
| `districts/gomoa-east/teamRequests/{uid}/letter.pdf`                      | New club's letter to the chairman (PDF, under 5 MB) |
| `districts/gomoa-east/teamRequests/{uid}/licence.pdf` or `licence.jpg`    | Optional club licence (PDF or photo, under 5 MB)    |
| `districts/gomoa-east/payments/{uid}/proof-<millis>.jpg`                 | Payment screenshot (optional), under 1 MB |
| `districts/gomoa-east/teamRequests/{uid}/kits/<set>-<slot>-<part>-<millis>.jpg` | Kit photo, e.g. `division-home-shirt-…`; shirt 600×600, shorts 600×360, socks 360×600, JPEG, under 1 MB |
| `districts/gomoa-east/teams/{teamId}/logo-<millis>.jpg`                   | A new logo the team asks for (2.10b), image under 1 MB. Used only once the FA approves; a refused one stays unused |
| `districts/gomoa-east/teams/{teamId}/players/{playerId}/photo-<millis>.jpg` | Passport photo, 300×400, JPEG quality 85  |
| `districts/gomoa-east/teams/{teamId}/players/{playerId}/thumb-<millis>.jpg` | Thumbnail, 96×128, JPEG quality 80        |
| `districts/gomoa-east/groupPhotos/{fixtureId}_{teamId}/{uid}-<millis>.jpg` | A group photo (4d7), JPEG under 1 MB; created by the commissioner who asked or that club's admin, never replaced; found by its path only by the sender (the FA opens the link) |

- Images are processed in the app before upload: logos at most 512 px wide; passport photos turned upright, centre-cropped to 3:4 and resized. All JPEG, under 1 MB.
- Player photos sit under the **team** folder, so the storage rules can check "is this the team's admin?" by reading `users/{uid}` (`role == teamAdmin` and `teamId` matches). Only file names `photo-<digits>.jpg` and `thumb-<digits>.jpg` are allowed, and files are never overwritten: a new photo gets a new name (`<millis>` = upload time), which also stops phones showing an old cached picture.
- Storage rules: a requester may write and read only their own request logo; a team admin may create, read and delete only their own team's player photos; FA admins read all *(Phase 2)*.
- **Web build:** the bucket needs a CORS setting that allows the Hosting addresses, or photos and logos won't load in browsers (set on dev, 18 Oct 2026; to do on prod).

---

## 6. Later phases (shape only, detailed when reached)

| Collection                  | Phase     | Key fields                                                                                                                                                                     |
| --------------------------- | --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `fixtures/{fixtureId}`    | 4         | homeTeamId, awayTeamId, date, venue, refereeId, status                                                                                                                         |
| `teamSheets/{sheetId}`    | 3         | fixtureId, teamId, starters[], subs[], formation, captainId, createdAt                                                                                                         |
| `matchReports/{reportId}` | 4         | fixtureId, homeScore, awayScore, scorers[], cards[], notes, signedSheetPhoto, status                                                                                           |
| `matchEvents/{eventId}`   | 7         | fixtureId, minute, type, teamId, playerId                                                                                                                                      |
| `standings/{teamId}`      | 5         | Calculated from approved reports only, updated when a report is approved                                                                                                       |
| `feedPosts/{postId}`      | 2.7 / 5.5 | type, title, body, teamIds[], fixtureId?, playerIds[]?, imageUrl?, source (`auto` / `fa` / `team`), createdBy, createdAt, hidden (bool), hiddenBy?                       |

### Feed post types (Phase 5.5)

| `type`         | Source | Created when                              |
| ---------------- | ------ | ----------------------------------------- |
| `announcement` | FA     | An FA admin posts it                      |
| `teamNews`     | Team   | A team admin posts about their own team   |
| `fixtures`     | Auto   | The FA publishes a matchday's fixtures    |
| `lineup`       | Auto   | A team sheet is locked at kick-off        |
| `result`       | Auto   | The FA approves a match report            |
| `tableUpdate`  | Auto   | Standings change after approved results   |
| `transfer`     | Auto   | The FA approves a player's move           |
| `suspension`   | Auto   | A player reaches the card limit           |
| `newTeam`      | Auto   | A team is approved                        |
| `milestone`    | Auto   | Top scorer, hat-trick, clean-sheet streak |

Feed rules: never include dates of birth; player photos only if agreed with GEDFA; FA admins can hide any post; team admins post only for their own team.

---

## 7. Open questions for GEDFA

**Answered by GEDFA (27 Oct 2026):** squad up to 30 (fewer is fine); matchday squad up to 16 (fewer is fine); 5 substitutes; normal jersey rules; registration window not open yet; tie-breakers as the English Premier League; officials up to 7 (team manager and head coach required); logo required; licence and owners optional; third kit and second goalkeeper kit optional; new clubs send a letter and their last league; season fee GH₵ 1,000 every season, paid in parts, the FA confirms each payment (no payment is rejected unless it can't be found or is false), reminders every 3 days until paid; juvenile kits are separate; juvenile age group = season **start** year − birth year; younger players may play up (as the GFA); overage players are not allowed.

**Decided by Isaac (7 Nov 2026), for 2.11:** the FA corrects only misspellings and obvious mistakes itself (club name, town, ground, directions, year founded, email); officials (sensitive data), kits, colours and players it asks the team to correct. Only the **chairman** suspends a team and lifts a suspension. A suspension stops adding or editing players, profile edits and change requests (later: team sheets); the team still sees everything and pays its fee. It ends on a date (set by the offence) or lasts until the FA board has met the club; the chairman may lift it early, e.g. a fine was paid or a bond was signed.

**Decided by Isaac (7 Nov 2026), for 2.12 and Phase 4:** a squad is "ready" on the dashboard with at least the matchday squad (`settings/league.matchdaySquad`, 16) of approved players. Fourth officials (and other match officials) will take notes during matches, so match reports can record **assists** as well as goals and cards. The FA appoints referees and other officials to each fixture (Phase 4).

**Answered by Isaac (7 Nov 2026), for Phase 3:** simple fixtures come first (3.0), because a team sheet belongs to a match. The FA sees every team sheet and gets a copy. A team sheet must be sent **1 hour before kick-off**. Juvenile play-up follows the GFA limits. The paper sheet follows a standard match sheet until GEDFA's own copy arrives.

**Answered by GEDFA via Isaac (8 Nov 2026):** kit clashes: the home team keeps its home kit and the away team changes (away kit, then third), in the Division and the Juvenile league; goalkeepers must differ from both teams and the referee. On juvenile team sheets, children's photos show only to people signed in for that match (the FA, the referee and the two teams), never on the public QR page.

**Decided by Isaac (8 Nov 2026), fixtures:** competitions (leagues and cups) are made by the app: a league by round robin, a cup by an automatic draw (straight knockout with byes, or groups then knockout, by the number of teams). "Add one match" stays for special cases (friendlies, replays). The FA can change any match the app made (teams, home and away, date, time, venue, round). Postponing asks for the new date and time at once, or later.

**Answered by GEDFA via Isaac (8 Nov 2026), cups:** when the FA creates a cup it chooses the rules: a draw after 90 minutes goes to penalties, extra time then penalties, or a replay; one leg or two legs per round. Who goes through follows normal qualification for the format (group places, then knockout winners). The draw is fully random (no seeding). There is a juvenile cup for each age group (U13, U15, U17).

**Answered by GEDFA via Isaac (8 Nov 2026), cups (2):** each round is drawn after the one before it is played, until the round the FA picks; from that draw on the bracket is fixed (every club knows who it meets if it wins). Byes are drawn at random. Seeding only if the FA wants it: the top clubs in the standings go in Pot 1, the rest in Pot 2. **No away goals**: level on aggregate goes to penalties, or extra time then penalties, as set when the competition is made. Groups: 3 points a win, 1 a draw; level on points by goal difference, goals scored, then head-to-head. Every approved team plays by default; a cup may mix Division and juvenile sides (like the Ghana FA Cup). The FA may also make a **gala**: a one-off straight knockout, one match per tie, no home and away (GEDFA plays one before the season starts). Mockup `3.0c-competitions.html`.

**Answered by GEDFA via Isaac (8 Nov 2026), cups (3):** seeding: the FA ticks the pots by hand; the league standings are used only for a cup made mid-season; otherwise everything is random, and in every cup (not only the pre-season Gala) the FA can mix the teams and mix again before making the draw. An open cup has **only U17** juvenile sides, with Division teams. The **final is always one match**, at a ground the FA picks. A Gala has **one pitch**; the FA sets the times when making it. Team sheets for a cup or Gala are sent before kick-off, but not 1 hour before (less time); a club sends **one sheet for the whole Gala**, reused as it goes through. **Juvenile side names:** a club in both competitions keeps one account and gives its juvenile side its own name, or the same name with "II" or "B" added automatically; a club may still choose separate accounts (a later step).

**GFA colts guidelines 2023/24 (found online, 7 Nov 2026):** U13 players may play for U15 and U15 players for U17; in a U17 match at most 1 U13 player and 5 U15 players. Match length U17 2 × 45, U15 2 × 40, U13 2 × 25 minutes. Not stated: how many U13 players in a U15 match (asked GEDFA).

**Answered by GEDFA via Isaac (8 Nov 2026), cups (4):** the FA can **delete** a cup at any time (even after the draw) and everything goes, nothing is kept. The FA can **postpone** a cup or Gala to a new date, and even the **start of a league** (every matchday not played yet moves by the same number of days); the clubs are told, with the reason. In a seeded cup the **Pot 1 clubs get the byes first** in a first round. **Juvenile side names:** "**B**" is added when a club keeps the same name; the juvenile side gets its own short name only when it gets a new name; a club already in both competitions asks the FA (like a name change), and the name shows everywhere after approval. **Gala team sheets: 20 minutes before kick-off.** Only "Cup" takes a plural ("Cups and Gala").

**Answered by Isaac (9 Nov 2026), juvenile side names** (mockup `juvenile-side-names.html`, JS1–JS6): (1) a "B" side's short name is the club's short name with " B" ("RUF B") where space is tight; (2) an own juvenile name is **reserved** like a club name (`teamNames`); (3) a Division club asking to add Juvenile picks the juvenile name in the same request ("B" by default); (4) after the FA approves a new juvenile name, **every** juvenile match shows it, **played ones too**, with the gold **"Previously Royal Unique FC B"** pill in the top corner, like a renamed team (2.10c, `previous_name_pill.dart`).

**Answered by Isaac (9 Nov 2026), juvenile side names (2):** a club that registered for **Juvenile first** and adds Division later (same name) is treated like any club in both: its juvenile sides get the **"B"** ("Apam Youth B") and the Division side plays under the club's name. This is what JSa already does.

**Answered by Isaac (9 Nov 2026), renamed teams in matches (JSc2):** when the FA approves a new **club name** or a new **juvenile side name** (including a "B" side whose club is renamed), **every match** of that side changes to the new name: played ones **and** upcoming ones, Division and juvenile alike. Each of those matches shows a gold **"Previously <old name>"** pill in its **top-right corner**, and **everyone** who sees the match (both clubs, opponents, referees, the FA) sees it, like a renamed team (2.10c). A team renamed twice (A → B → C) shows **"Previously B"**: the name just before (Isaac, 9 Nov 2026). An FA **spelling correction** (2.11a) is not renamed separately without a pill: as built, its matches keep the old spelling until the FA uses Finish renaming, which adds the pill (Isaac, 9 Nov 2026).

**Answered by Isaac (9 Nov 2026), match day:** a team sheet has **18** players, 11 starters and **7** substitutes (`matchdaySquad` 18; `matchdaySubs` stays the substitutions allowed in a match, 5). Team officials on the sheet: up to 7 of the club's registered officials, team manager and head coach required. **No QR code** on the official sheet. The commissioner can be an FA official (an FA admin account) or a referee. **Player suspensions:** the FA suspends a player by hand for a number of matches, with a reason; automatic suspensions from cards come in Phase 5. **Protest fee: GH₵ 500**, editable in League settings like the season fee and MoMo number (the protest answer time and the public holidays are still to be confirmed by GEDFA).

**Answered by Isaac (9 Nov 2026), Phases 4 and 5:** tie-breakers stay as GEDFA said (27 Oct): the English Premier League order, 3 points a win and 1 a draw, then goal difference, goals scored, then head-to-head. The FA appoints the referees for each matchday, and referees use the app (their own dashboard). The Firebase project is on the pay-as-you-go plan, so Cloud Functions can send phone notifications and fee reminders.

**Answered by GEDFA via Isaac (10 Nov 2026), juvenile age groups:** a club enters one, two or all three juvenile age groups (U13, U15, U17), according to the sides it really has. It can add or drop an age group only **before the season is published**, never after. The juvenile fee is the same whether the club enters one, two or three age groups, and the FA can change it in League settings. A club **cannot** register children in an age group it has not entered (play up only inside the groups it entered). Built in HT3: `teamRequests` / `teams` have `juvenileCategories` (1 to 3 of `U13`, `U15`, `U17`), Make the season puts a club only in the age groups it entered, and the rules refuse a juvenile player in another age group.

**Answered by Isaac (10 Nov 2026), team sheets (3.1):** a sheet is 18 = 11 starters + **7 on the bench**, of whom **5 may come on** (`settings/league.matchdaySquad` 18, `matchdaySubs` 5); at least `minPlayers` (7) to start. **A goalkeeper in the starting 11 is required**; otherwise **any number of goalkeepers** (Isaac, 10 Nov 2026, replacing "a second one on the bench"); what matters is that the bench is **never more than 7**. The same 18 / 7, with the play-up limit (1 U13 and 5 U15 in a U17 match), applies to juvenile sheets. **Extra substitute (Isaac, 10 Nov 2026): for head injuries only** (a suspected concussion, as the Laws of the Game since 1 July 2024), in **every competition** (Division, Juvenile, cups and galas); it doesn't count in the 5, and **the other team then gets one extra too** (Isaac, 10 Nov 2026, as the Laws).

**Answered by Isaac (10 Nov 2026), team sheet builder (mockup `3.1-team-sheet.html`, MS1–MS7):** (1) one button, **Save team sheet**: the FA sees the latest save, and the team can change it until it locks 1 hour before kick-off (3.2); no separate Send. (2) A team with only 7 to 10 players may start with them; the **bench opens only when 11 start**. (3) Injured or unavailable players (the team's own Profiles) can be picked, with a warning. (4) The **captain must start**; the vice-captain is any of the 18. (5) **Any starter** may be marked the goalkeeper for the match; this never changes the player's registered position or how players are picked. (6) **Shirt numbers:** most clubs don't own 30 jerseys, so the registered `jerseyNo` stays as the player's **usual number** (still unique in the squad, still FA-checked), and the sheet gives each picked player a **number for this match** (the usual one by default, any other 1–99, no two the same on one sheet), without touching the registration (no FA re-approval); the sheet and the PDF show "usual 17" beside a changed number (MS4b–MS4c, approved by Isaac 10 Nov 2026). (7) The FA suspends players by hand as step **3.1e**. (8) **Cup** team sheets are due 1 hour before kick-off, like the league (this replaces "less than 1 hour"); only a **Gala** is shorter (20 minutes, one sheet for the whole Gala). Build order 3.1a–3.1e agreed; the juvenile play-up screen (MS6) agreed.

**Answered by Isaac (11 Nov 2026), juveniles in the Division (3.1d, mockup `3.1d-division-juveniles.html`):** as with last season's photo album, a club in **both** competitions names **up to 7 of its approved juvenile players** who may also play Division matches; only they can be picked on a Division team sheet, with a pill showing their age group. It is a **season list** the club can change during the season, **chosen by the club alone** (the FA is told; no approval). GEDFA limits on the 7: **at most 1 U13 and 3 U15**, U17 unlimited. Juvenile matches keep their own play-up limits (1 U13 and 5 U15 in a U17 match). The 7 **still play juvenile matches**. Clubs in one competition have no such list. Team sheets have **no opening time**: they can be made any time until the lock (Isaac, 11 Nov 2026).

**Answered by Isaac (11 Nov 2026), player suspensions (3.1e, mockup `3.1e-player-suspensions.html`):** a suspension counts **matches**, not days: the app finds the club's next matches in the calendar and tells the club when the player is back ("Kofi Boateng returns on Sat 30 Nov, against Royal Unique FC"); no date is typed. **Any FA official** can suspend (the chairman may be busy); reasons: red card, violent conduct, yellow cards. The club sees the reason and the matches left.

**Decided by Isaac (11 Nov 2026), suspensions in every competition (3.1e3, mockup `3.1e3-all-competitions.html`; replaces "only in the competition where it was given"):** while suspended, a player **can't play in any competition** until the ban is served or lifted. Only the matches of the competition where it was given **count** towards the number (a Division red card for 2: the 2 Division matches count; a U17 match in between is blocked but doesn't count). A juvenile is blocked in the Division (if named for it), their age group and when playing up.

**Decided by Isaac (12 Nov 2026):** the **FA's** read-only team sheet shows each player's **ID** too, like the officials' view (3.5c); the opponent's view stays without IDs.

**Answered by Isaac (24 Dec 2026), Phase 4: match reports and protests** (GFA Division One Regulations 2025 where noted). The words of GEDFA's paper referee report, commissioner form and card form are copied when Isaac attaches their photos.

1. **Two reports.** The main referee writes the **match report**. The commissioner writes a separate **commissioner's report** (organisation, crowd and security, pitch, team arrival, the referee's and assistants' performance), seen **only by the FA**.
2. **Deadline:** 24 h after the final whistle. The referee is reminded before it; the FA's bell is told when a report is late.
3. *(Replaced on 25 Dec 2026: the score at once, the details after the approval; Section 2.15g.)* **Clubs see only the approved result:** score, goals, cards and substitutions, each with its minute. The referee's notes and the commissioner's report stay with the FA.
4. **Paperless.** The referee's Send is their signature (who and when are recorded); the FA's approval completes it. A signed-sheet photo is built too, behind a League setting **"Require a signed sheet photo"** (chairman, off by default): on, Send needs the photo; off, the step doesn't show.
5. **Minutes:** every goal, card and substitution has one, stoppage time too (45+2).
6. **Cards:** yellow, second yellow (= red), straight red. Team officials can be carded too. **A reason is required** (one tap; "Other" needs a short note). The list is from Law 12 until GEDFA's card form is attached:
   - Yellow: Unsporting behaviour (incl. a tactical / "professional" foul stopping a promising attack) · Dissent by word or action · Persistent offences · Delaying the restart · Not respecting the distance (free kick, corner, throw-in) · Entering or leaving the pitch without permission
   - Red: Serious foul play · Violent conduct · Spitting or biting · Denying an obvious goal-scoring opportunity (DOGSO, "last man" foul) · Denying a goal or goal-scoring chance by deliberate handball · Offensive, insulting or abusive language or gestures · Second yellow card
   - Team officials: a short list of their own (e.g. leaving the technical area, dissent, irresponsible behaviour)
7. **One match timeline everywhere** (report, FA review, the clubs' approved result), home on one side, away on the other. Card: drawn card, minute, shirt number, name, the reason small and grey. Goal: ball, minute, scorer, the assist small and grey (when the 4th official noted one), own goal and penalty marked. Substitution: a drawn circle of two curved arrows, red to the player going off (↓), green to the player coming on (↑); a tap shows both players and the minute.
8. **The played sheet** (after approval; before it the sheet looks as today): starters ticked (P), a starter taken off gets a red ↓ and the minute, a substitute who came on is ticked (S) with a green ↑ and the minute, unused substitutes are grey, a sent-off player shows the red card and minute. On both team sheets, the clubs' and officials' views and the PDF. **Derived from the report's events, never stored a second time**; tested (starter off, sub on, sub on then off, unused, red card).
9. **Abandoned, walkover, a team didn't turn up:** the referee reports what happened, the minute and the reason; **the FA decides the result**. Default 3–0 to the innocent team (GFA Art. 33: 3 points and 3 goals, unless it was already winning by more: then the score stands).
10. **Cups:** extra time and the penalty shoot-out score are recorded.
11. **Two routes, one FA committee:** a **protest** (breach of the rules: ineligible or suspended player, a player who doesn't match the photo, linked to the 3.6 check, forfeits) and a **referee complaint** (decisions, red cards: incident, minute, players, optional video link). Sent by the team admin or a club official named on the sheet; the FA can record one made at the office or by phone ("Recorded by the FA"). The FA asks the other club for its answer, sets a hearing (date, time, place) with notes to both clubs, and decides with a written reason; then an appeal route.
12. **Time limits (GFA):** protest within 1 working day after the match (Saturdays, Sundays and public holidays don't count); the other club answers within 3 days; appeal within 1 day of the decision; referee complaint within 48 h. **Public holidays** = Ghana's official ones: a list in League settings, pre-filled with the current official list (check it when building 4e; Eid dates move each year), chairman-editable.
13. **Protest fee and appeal fee:** in League settings, chairman only (GH₵ 500 to start), shown on the protest screen and in the league rules, paid like the season fee (bank account, BK). **Refunded when the protest is upheld** (the FA records the refund). Decisions: dismiss (frivolous: optional fine); uphold: award 3–0 or change the result, deduct points, fine; or order a replay.

**Changes by Isaac (24 Dec 2026, second round), match report.** The main screen is **option A, the timeline**. GEDFA's paper forms come later as a PDF. Where these differ from the list above, these count.

- **Live log.** During the match the **4th official** (or, if none is appointed, the **commissioner**) logs goals, cards, substitutions and added time from the bench. Offline first: saved on the phone, synced when online. The referee needs no phone on the pitch. After the match the **referee opens the report already filled from the live log**, checks it against their notes, corrects it and sends it; the referee's report is the official one. If nobody logged, the referee fills it from their notes, and may start the draft from kick-off (at half-time, when there are no other officials). Rules: only that match's appointed 4th official / commissioner writes the live log, only for that match, from kick-off to the referee's Send.
- **Who sees what:** the live log and an unapproved report: the match officials and the FA only. After the FA approves, both clubs see the timeline on Match details and their Home: goals, cards with grey reasons, substitutions, added time, final score. No fan view now (parked).
- **Assist:** tap a goal, then add the assist if there was one. Drawn boot icon.
- **New from the live log:** when the referee started the report before the log was finished, later events wait in a box at the top of the report, each with **Add**, and **Add all**. Nothing the referee wrote is ever overwritten; an event the referee already has is marked, and Add all leaves it out.
- **Scoreboard:** when the score changes, that number flips like a card on a stadium board (the old one falls, the new one lands); with reduced motion it just changes.
- **Goal icons:** goal = the ball; penalty = a goal frame with the ball in front; own goal = a red ball; penalty missed (HT5) = the goal frame with a red cross. Assist = a slim, tilted, grey boot. An assist is asked for open play and a header only; not for a free kick, a penalty or an own goal (HT5).
- **Added time** is recorded for each half (+2, +5), each extra-time half too; minutes like 90+4 use it.
- **Substitution reason is optional:** Injury, Head injury (concussion) or typed. **Concussion substitutes (Isaac, 28 Dec 2026, IFAB protocol; replaces "no limit"):** each team has **one** per match, its first head injury: it isn't one of the 5, and the other team then gets **one** extra substitution, for any reason. A team's next head injury is a normal substitution; with none left it plays on with one player fewer. A serious injury can be noted for the FA.
- **Reasons:** every reason list (cards, substitutions, abandoned, walkover / no-show, incidents, protests, FA decisions) also takes a **typed** reason, shown the same way. A card's reason is **optional in the live log, required in the referee's report**.
- **The minute:** − / + and a field to type into, numbers keyboard, a small + box for added time (45+2 typed in one go works too). It must be a sensible minute (1–90, to 120 in a cup's extra time).
- **Lodging a protest (4e):** the club official and the team admin lodge it together on the admin's account, or the official gets their own login and submits, or they go to the office and the FA records it.

**Answered by Isaac (27 and 28 Dec 2026), the commissioner's report (4d):**
1. **The form:** nine sections, opened from a list (option A), from **2 hours before kick-off**; Send after the match; the same **24 hours** and reminders as the referee's report. Signed and sent like it (4b). Only the FA and the writer read it, never the clubs or the rated officials. The commissioner may read the referee's report once it is sent.
2. **Ratings** Very good / Good / Fair / Poor for every appointed official, and for the control and organisation of the match. Never for the writer.
3. **The FA** marks it as read, or sends it back to be corrected until it is marked as read. An FA official can't mark their own.
4. **Nobody else there:** no commissioner = the referee sends this report too; no 4th official and no commissioner = the referee keeps the live log too, after each half or at full time. No commissioner = the referee also does Check players. When the others are appointed, everyone does their own job.
5. **The player ID is the licence.** Section 2 is "Player check": the results of Check players by themselves. Only "Face doesn't match the registered player" asks for a **group photo** (referee, opposing captain, the player), sent to the FA within 1 day of the final whistle by the commissioner or by that player's club. Recorded, not struck off; the match goes on and the FA decides (a club may also protest, 4e).
6. **Home ground** (pitch, rooms, medical person, security contact): optional; never blocks a registration or an approval ("Skip for now"). The club and the FA change it any time. Until it is filled in, the team's Home shows a reminder that can be hidden for 7 days. The form shows "Club says: ..." or "Club hasn't said"; nothing for a match at another ground.
7. **League settings** (chairman): the commissioner's report and the signed sheet photo each have a Division and a Juvenile switch, off to start with. The referee's report is always on. The report is owed when the switch was on at kick-off.

**Answered by Isaac (12 Nov 2026), match officials (3.5, mockup `3.5-match-officials.html`, approved):** (1) the clubs see who the officials are **24 hours before** kick-off (not before); (2) only the **referee** is required, the other places may stay "Not appointed"; (3) officials don't confirm: they are told, and press **Can't make it** (with a reason) if they can't come (3.5b); (4) one person may have **two matches the same day**, with a warning when kick-offs are less than 3 hours apart.

**Answered by Isaac (26 Dec 2026), age groups (HT3):** "before the season is published" goes for **each age group by itself**: once the U13 season is published nobody joins or leaves U13, but a club can still add or drop U15 until U15's season is published. The Division's season doesn't matter. The same for a club's request and for a change the FA makes itself.

**Answered by Isaac (26 Dec 2026), Referee Home (HT2):** (1) the two clubs are told, with the name, each time a match official changes **from 24 hours before kick-off**; earlier changes are silent, as the clubs don't see the names yet (note kind `officialsChanged`, written by the FA in the same batch, `targetId` = the match; the rules refuse it earlier and for any other club); (2) Can't make it has **no last moment** before kick-off.

**Answered by Isaac (12 Nov 2026), the face check (3.6):** the commissioner's photos come from **`playerPhotos`, written by the FA** (the club can't change them; every referee and FA official may read any registered player's photo). The check may be recorded **from the lock (1 h before kick-off) until 2 h after kick-off**. MC3 (the other team sees the Division photos) is **later**.

**Answered by Isaac (11 Nov 2026), match day (mockup `3.6-match-day-check.html`, MC1–MC5, approved):** from the lock the appointed officials see both sheets **with player IDs** (3.5) and the PDF shows them (3.3). The **face check** (3.6, "Check players": big photo, shirt number for the match, name, ID; Matches / Doesn't match with a note / Absent) is done by the **commissioner only**. The **other team sees the photos at the lock for Division players; juveniles without photos** (children's photos stay with the team, the FA and the officials). A player who **doesn't match** is **recorded** for the FA and the match report, not struck off the sheet by the commissioner. Photos can't go on the sheet itself (the other team reads it): a separate copy for the match, opened at the lock to the appointed officials and the FA (and the Division photos to the other team); Storage rules must allow the images too.

**Answered by GEDFA via Isaac (10 Nov 2026), fees:** the **Juvenile affiliation fee is separate from the Division one**. A club pays one Juvenile fee whatever the number of age groups it enters; a club in both competitions pays the Division fee too. There is also a **referee fee**, for the Division and for the Juvenile league. Every fee (affiliation and referee) can be paid in instalments, like the affiliation fee today, and its amount is set in League settings. Planned as its own payments step (after JA): today `settings/league.fee` and `fees/{season}_{uid}` hold one affiliation fee per club.

**Decided by Isaac (10 Nov 2026), team dashboard (mockup `td-team-dashboard.html`):** a team is match-ready with the matchday squad (`settings/league.matchdaySquad`, 18) of approved players, per competition and per juvenile age group; with fewer than that but at least `minPlayers` (7) it can still play. Teams land on a new Home tab (Home · Squad · Fixtures · Profiles · More). A club in both competitions gets a Division | Juvenile switch on Home and Fixtures (matches only), and a month calendar (opponent crests on match days; League, Cup, Gala) on Home and in Fixtures. The team sheet line comes in 3.1.

**Answered by Isaac (9 Nov 2026):** when a Gala is postponed **before its draw**, the clubs in it still get the note (they plan around its dates).

Still open:


- Juvenile: coach per age group? Welfare or child-safety officer required?
- Juvenile: age cut-off date per age group, per season
- Registration window; adding players mid-season
- One team admin or several per team
- Player transfers between teams during a season
- Retention rules for player data
- Two real players with the same name **and** the same date of birth: should the FA be able to override the duplicate check?

---

## 8. Changelog

| Date        | Change                                                                                                                                                                                                                                                                                                                           |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 13 Oct 2026 | v1 agreed: Phase 1 collections, reservation docs for jerseys and duplicate players,`adminUids` as a list, single `players` collection.                                                                                                                                                                                       |
| 13 Oct 2026 | Positions: 16 detailed GEDFA positions in`position`, plus derived `positionGroup` (GK/DEF/MID/FWD).                                                                                                                                                                                                                          |
| 13 Oct 2026 | Planned shapes added:`invites` and `roleLog` (Phase 2.6), `feedPosts` with post types (Phases 2.7 and 5.5).                                                                                                                                                                                                                |
| 15 Oct 2026 | `users`: access narrowed to `get` own document only (first live security rule); role changes are followed live.                                                                                                                                                                                                              |
| 15 Oct 2026 | Team registration expanded: short name, town, home ground (+ directions), year founded, email, logo; full kits (home, away, third, goalkeeper, goalkeeper 2) with shirt pattern, shorts and socks; officials list replaces`coachName`/`phone`; `agreedToRules`. `colors` replaced by `kits`. Same fields on `teams`. |
| 15 Oct 2026 | New`teamNames/{nameKey}` reservations to block duplicate team names. Only confirmed-email users may submit a request. Fee, documents and previous league pending GEDFA.                                                                                                                                                        |
| 17 Oct 2026 | v1.2: Kit shape gains optional trims (`trim`, `shoulderStripes`, `collarAndCuffs`, `shortsStripe`).                                                                                                                                                                                                                      |
| 17 Oct 2026 | v1.2: competitions.`categories` (`division`, `juvenile`; one or both) on `teamRequests` and `teams`; one registration per club. Players gain `category`; juvenile age group derived from date of birth. Juvenile questions added for GEDFA.                                                                          |
| 18 Oct 2026 | v1.3: players gain`playerCode` (player ID `GE26-0042`, set at FA approval, never changes) and `searchKeys` (name search). New `settings/playerCounter`. Photo change also needs re-approval. Squad size 30 per competition; jersey 1–99 confirmed.                                                                      |
| 18 Oct 2026 | Positions: 23 (added CB, LFB, RFB, LM, RM, LWF, RWF); position → group table updated to match `position.dart` and the rules. |
| 21 Dec 2026 | v2.63 (MT-b FA Teams look, Profiles tab icon `resume.png`): no data or rules change. |
| 21 Dec 2026 | v2.64 (MT-c FA Players look, shared `DateBlock`): no data or rules change. |
| 21 Dec 2026 | v2.65 (MT-d FA Fixtures look: season + Today cards, match cards): no data or rules change. |
| 21 Dec 2026 | v2.66 (MT-e Competitions look): no data or rules change. |
| 21 Dec 2026 | v2.67 (MT-f Fixtures list and matchday dropdowns, FA and team): no data or rules change. |
| 21 Dec 2026 | v2.68 (MT-g result cards and the Match result page; scores wait for Phase 4's approved reports): no data or rules change. |
| 21 Dec 2026 | v2.69 (MT-h): note kinds `leaguePostponed` / `leagueCancelled` for the rest of a league when the FA postpones or cancels one of its matches (own batches after the save, `targetId` = the match); `targetId` limit 60 → 160. Rules changed (`isValidNotification`), 468 rules tests. |
| 21 Dec 2026 | v2.74 (MT-l Homes: More-style tiles, chart cards with a wash): no data or rules change. |
| 22 Dec 2026 | v2.75 (3.3c: no PDF preview in iPhone browsers, "Your sheet is ready" with Print and Download): no data or rules change. |
| 22 Dec 2026 | v2.76 (3.3d: Safari shows the PDF preview as a web picture): no data or rules change. |
| 22 Dec 2026 | v2.77 (3.3e: a blank page picture shows "Your sheet is ready" with a clue line; a lighter picture): no data or rules change. |
| 22 Dec 2026 | v2.78 (3.3e: pdf.js 4.10.38 legacy for browsers that can't run pdf.js 6): no data or rules change. |
| 28 Dec 2026 | v2.132 (4d8): with no commissioner the referee does the commissioner's jobs (`playerChecks`, `groupPhotos`, `commissionerReports`, `fourthAbsent`), and with no 4th official either also keeps `liveLogs`; new value `place: 'referee'` in `commissionerReports` and `liveLogs`, no new field. **Firestore rules changed**, 597 rules tests |
| 28 Dec 2026 | v2.131 (4d7): new `groupPhotos/{fixtureId}_{teamId}` with `photos/{photoId}`, written with the commissioner's check and by the commissioner or the player's club; Storage path `groupPhotos/`; four note kinds worked out in the app (`groupPhotoNeeded`, `groupPhotoDueSoon`, `groupPhotoLate`, `groupPhotoLateFa`). **Firestore and Storage rules changed**, 592 rules tests and 6 Storage tests |
| 28 Dec 2026 | v2.130: an FA official writes their own `users/{uid}.phone` too (Isaac): they can be a match's commissioner, and the FA calls when that report is late. **Rules changed**, 586 rules tests |
| 28 Dec 2026 | v2.129 (4d6): notification kind `commissionerReminder` (the FA reminds a commissioner whose report is late). No new collection or field. **Rules changed**, 585 rules tests |
| 28 Dec 2026 | v2.128 (4d5): `commissionerReports` gets `readBy`, `readByName`, `readAt`, or `returnReason`, `returnedBy`, `returnedAt`, written by an FA official other than the writer. **Rules changed**, 580 rules tests |
| 28 Dec 2026 | v2.127 (4d4): new `commissionerReports/{fixtureId}` (the match's commissioner, after the match, where the switch was on at kick-off; read by the FA and the writer); the commissioner reads `matchReports` from Send, never the notes; `homeGrounds.ground`. **Rules changed**, 575 rules tests |
| 28 Dec 2026 | v2.126 (4d3): the commissioner's report as a draft on the phone (2.15g2); no data or rules change |
| 28 Dec 2026 | v2.125 (4d2): `homeGrounds/{teamId}` (the club, the FA; read by referees) and `teamRequests.homeGroundDetails`, both optional; rules `isHomeGround`, `homeGroundKeys` |
| 28 Dec 2026 | v2.124 (4d1): `settings/league.commissionerReportSince` (when each switch was turned on and off), `sheetPhotoDivision` and `sheetPhotoJuvenile` instead of `requireSheetPhoto`, chairman only; rules `isValidReportSince`, `needsSheetPhoto`. With no commissioner the referee also does Check players (4d8) |
| 28 Dec 2026 | v2.123: Isaac's answers for 4d in Section 7 (the commissioner's report, the group photo, Home ground, a referee alone); no data or rules change yet |
| 28 Dec 2026 | v2.122 (referee's report fixes): `end.times` in `matchReports` may hold `halfTime` (the first half ended); a team official's red card has the reason "Violent or aggressive conduct"; one concussion substitute per team, worked out from the events. No rules change |
| 27 Dec 2026 | v2.121 (My team 2, B): no data or rules change. A club's own lists come from `matchStats`; the photo of the first place from its own `players`, through `photoForPicture` |
| 27 Dec 2026 | v2.120 (My team 2, A): no data or rules change. The clean sheets column comes from `matchStats`, like the ranking |
| 27 Dec 2026 | v2.119 (My team 2, C): no data or rules change. Photos and logos show their placeholder while they load |
| 27 Dec 2026 | v2.118: no data or rules change. "This season" on the player profile is worked out from `matchStats` (`PlayerSeason`), never saved |
| 27 Dec 2026 | v2.117 (SS-E): no data or rules change. The Results card on the team's Fixtures counts won, drawn and lost from `fixtures.result` (`counted`) |
| 27 Dec 2026 | v2.116 (SS-D): new `matchStats/{fixtureId}` (Section 2.15h), read by everyone with a role, written by the FA with the approval. `firestore.rules` changed (550 rules tests); then press Repair once in League settings. No other rule changed |
| 27 Dec 2026 | v2.115 (SS-C2): no data or rules change. The logo and the category badge on share pictures (`StatSide.publicLabel`: "Division 3") |
| 27 Dec 2026 | v2.114 (SS-C): no data or rules change. Pictures are made on the device and never stored. They carry names, teams, numbers and venues only: no player ID, date of birth or phone, and no photo of a juvenile (`photoForPicture`) |
| 27 Dec 2026 | v2.113 (SS-B): no data or rules change. The screens the FA Home search finds are a list in the app (`home_screens.dart`) |
| 27 Dec 2026 | v2.112 (SS-A): no data or rules change. Season stats' new layout; the search on Overview adds up the same rankings. Recent results shows the score as saved, home team first |
| 27 Dec 2026 | v2.111 (HT8): no data or rules change. The pictures to share are worked out from the same numbers as Season stats and are never stored. Matches = played, or decided by the FA. A half's goals follow the match's own halves (U13 25 minutes, U15 40, others 45); extra time is in neither half. Penalties awarded = scored + missed; red cards include second yellows. |
| 26 Dec 2026 | v2.110 (HT7): no data or rules change. Season stats is worked out from the approved `matchReports` and the `fixtures`: goals, cards and clean sheets as played; wins and draws from `MatchResult.counted`; a goalkeeper's clean sheet only when they started and were still on at the end. Postponements are already recorded in `fixtures/{id}/history`. |
| 26 Dec 2026 | v2.109 (HT6): notification kinds `sheetReminder` and `reportReminder` (one per match and day, 10 minutes apart, checked in the rules; read by the FA too); `liveLogs` can be read by every FA admin (watch only; clubs still never). No new collections: Season stats on Home is worked out from the approved `matchReports`. 545 rules tests. |
| 26 Dec 2026 | v2.108 (HT5): goal kinds `header` and `freeKick` (old goals stay open play), an assist also for a header, and the entry type `miss` (penalty missed) in `liveLogs.events` and the report's `events`. 538 rules tests. |
| 26 Dec 2026 | v2.107 (HT4): Team Home; no data or rules change. The result pill chosen on Home is kept on the phone only (`home.resultsPill`). |
| 26 Dec 2026 | v2.106 (HT3): `juvenileCategories` on `teamRequests`, `teams` and Add Juvenile requests (missing = all three); change kind `ageGroups`; new `settings/publishedGroups`; note kind `ageGroupsChanged`; juvenile players only in a group the club has entered. 537 rules tests. |
| 26 Dec 2026 | v2.105 (HT2): `fixtureOfficials.cantMake.{uid}.at`; the official may take their line back until kick-off; note kinds `officialsChanged` (the match's two clubs, from 24 h before) and `canComeAfterAll` (FA). 519 rules tests. |
| 26 Dec 2026 | v2.104 (HT1): no data or rules change. The selected tab's gold edge, back to the top, the boot for assists. |
| 26 Dec 2026 | v2.103 (4c2b): no data or rules change. The starters' P shows from the moment the team sheet is saved (`PlayedMatch()` before kick-off); the PDF before the approval prints P and empty boxes for the bench (`PlayedMatch.onPaper`), never the live log. |
| 26 Dec 2026 | v2.102 (4c2): the played sheet. No new data: `PlayedMatch` works the marks out from `matchReports.events` (approved) or, for the referee, the 4th official and the commissioner, from `liveLogs` while the match is on. **Rules changed**: everyone in `fixtureOfficials.officialIds` may read an approved `matchReports` document (never the notes). 514 rules tests. |
| 25 Dec 2026 | v2.101 (4b3): `settings/league.requireSheetPhoto` (chairman, off), `matchReportNotes.sheetPhotoUrl`, Storage `matchReports/{fixtureId}/sheet-<time>.jpg` (the match's referee writes, a JPEG under 1 MB, never replaced). **Firestore and Storage rules changed**, 513 rules tests and 3 Storage tests (`npm run test:storage`, both emulators). |
| 25 Dec 2026 | v2.100 (4b2): `users/{uid}.phone` (`+233…`, a referee's own, written only by them, alone; read by the FA). The report reminders are worked out on the phone (`ReportDuty`), nothing is saved. **Rules changed**, 510 rules tests. |
| 25 Dec 2026 | v2.99 (signing is option B, the paper): no data or rules change. |
| 25 Dec 2026 | v2.98 (4b, 4c): **score now, details after the FA's approval** (Isaac). New `matchReports/{fixtureId}`, `matchReportNotes/{fixtureId}` and `fixtures.result`; the live log is read only by the referee, the 4th official and the commissioner (no longer the FA), and closes at Send. **Rules changed**, 508 rules tests. |
| 25 Dec 2026 | v2.97: `fixtureOfficials.fourthAbsent` (`{ by, at }`): the match's commissioner, from the lock, says the 4th official isn't here (or takes it back) and then writes the live log. The FA's saves keep or clear it. **Rules changed**, 497 rules tests. |
| 25 Dec 2026 | v2.96 (4a3): no data or rules change. The draft on the device gains `end` (`ending`, `teamId` or `both`, `reason`, `minute`, `afterNinety`, `awayKicksFirst`, `kicks`, `times`, `incidents`, `ownIncident`, `notes`); it reaches Firestore with 4b. A **cup match** is one whose `competitionId` doesn't end in `-league` (`Fixture.isCupMatch`): keep that when 3.0c2 makes them. |
| 25 Dec 2026 | v2.95 (4a2 touch-ups: Skip, the injury icon): no data or rules change. |
| 24 Dec 2026 | v2.94 (4a2): new `liveLogs/{fixtureId}` (the 4th official, or the commissioner when there is none; one entry per write; from kick-off; read by the FA and the match officials). **Rules changed**, 494 rules tests. |
| 24 Dec 2026 | v2.93 (4a1 fix, bundled fonts): no data or rules change. |
| 24 Dec 2026 | v2.92 (4a1 the referee's report): **no data or rules change**. The draft is kept on the referee's device only (shared preferences, key `matchReportDraft_{uid}_{fixtureId}`: `events`, `addedTime`, a copy of both sheets' players and team officials, `savedAt`); the Firestore collection and its rules come with 4a2 (live log) and 4b (Send). |
| 24 Dec 2026 | v2.91: Phase 4 answers, third round (no limit on head-injury substitutions, "New from the live log", goal icons); no data or rules change yet. |
| 24 Dec 2026 | v2.90: Isaac's second round for Phase 4 in Section 7 (live log by the 4th official / commissioner, assist by tapping the goal, added time, optional substitution reason, typed reasons, typed minute, ways to lodge a protest); no data or rules change yet. |
| 24 Dec 2026 | v2.89: Isaac's Phase 4 answers recorded in Section 7 (match report, commissioner's report, card reasons, timeline, played sheet, protests and referee complaints, time limits, fees); no data or rules change yet. |
| 23 Dec 2026 | v2.88 (S11f, S11g): the Fixtures and referee dropdown menus alike (260 wide, lines that wrap); sheets you type in lifted once over the keyboard and never taller than the screen shows; no data or rules change. |
| 23 Dec 2026 | v2.87 (S11e): pull to refresh on every role's main lists (it reconnects, asks the server for `settings/league` once, which any signed-in user may read, and fetches the page's live lists again); no data or rules change. |
| 23 Dec 2026 | v2.86 (S11d): referee Matches dashboard; the main referee's name on match cards (clubs from 24 h before, as `fixtureOfficials` already allows); no data or rules change. |
| 23 Dec 2026 | v2.85 (S11c): referee colours drawn as referee kits; no data or rules change. |
| 23 Dec 2026 | v2.84 (S11b): Try again really reconnects; no data or rules change. |
| 23 Dec 2026 | v2.83 (S11a): one welcome per app open; no data or rules change. |
| 22 Dec 2026 | v2.82 (MD-fix): who may see a match's sheets and players check (Isaac): FA always; the officials from the lock with no end; `fixtureOfficials.formerOfficialIds` (taken off after the lock keep read-only access); `fixtures.sheetsLockedAt` (postponed with no new date after the lock). Sheet, check and photo reads read the user once. 486 rules tests. |
| 22 Dec 2026 | v2.81 (S10): bookmark start screen (logo 182 from the tap, rolling ball); no data or rules change. |
| 22 Dec 2026 | v2.80 (BK2): slide-up sheets for long typing and Log out; no data or rules change. |
| 22 Dec 2026 | v2.79 (BK): `settings/league.payAccount` (chairman only, rules `knownBankIds`, `isValidPayAccount`); notification kind `payAccountChanged`; `momoNumber` no longer shown. 472 rules tests. |
| 21 Dec 2026 | v2.73 (MT fixes: Profiles Division \| Juvenile, bright hero cards in dark mode, Suspended teams page, New teams selection, picture placeholders everywhere and no-match on the search card): no data or rules change. |
| 21 Dec 2026 | v2.72 (MT-k Player profiles in the MT7 look; the search shows the names that match on a floating card as you type, on every 🔍): no data or rules change. |
| 21 Dec 2026 | v2.71 (MT-j team Fixtures in the MT6 look: next match and season swipe pair, match cards with Home / Away and the team sheet, 📅 in the app bar): no data or rules change. |
| 21 Dec 2026 | v2.70 (MT-i team Squad in the MT5 look; the photo cards' new look shows on Positions, Profiles and the FA's team page too): no data or rules change. |
| 21 Dec 2026 | v2.62 (MT-a icons): no data or rules change; Isaac's pictures `assets/images/football-club.png`, `calendar.png`, `passing.png` are app icons. |
| 21 Dec 2026 | v2.61 (S9 intro photos, P1): no data or rules change; the photos are app pictures (`assets/images/winners.jpg`, `referees.jpg`, `presenting.jpg`). |
| 21 Dec 2026 | v2.60 (MS-d Help & contact): `settings/league` gains `contactPhone`, `contactWhatsApp`, `contactEmail`, `officePlace`, `officeDirections`, `officeDays`, `officeOpens`, `officeCloses`, all **chairman only** (rules `isValidContacts`, `touchesChairmanFields`), shown on everyone's Help & contact page; GEDFA gives the real details later. 466 rules tests. |
| 21 Dec 2026 | v2.59 (MS-c the FA's More pages): no data or rules change. Isaac's decision for MS-d: the FA's contact details (phone, WhatsApp, email, office, hours) will be fields on `settings/league`, changed by the chairman; GEDFA gives the real ones later. |
| 21 Dec 2026 | v2.58 (MS-b Team profile, Season fee; PB1 on About): no data or rules change. Copy puts the MoMo number from League settings on the phone's clipboard. |
| 21 Dec 2026 | v2.57 (MS-a My profile, Settings, About, Coming soon; referee More tiles): no data or rules change. The version shown is now "1.0.0 (build)" from pubspec. |
| 21 Dec 2026 | v2.56 (SO-c More screen): no data or rules change; it reads what the app already streams (team, players, fixtures, fee summary, dashboard counts, announcements, members, league settings, appointments). |
| 21 Dec 2026 | v2.55 (SO-a2, SO-b): no data or rules change; the Homes' offline line, the start-up logo kept at 182 px and the lighter breathing. |
| 21 Dec 2026 | v2.54 (SO-a offline start-up): no Firestore or rules change. On the device only (shared preferences): `rememberedUser` = the signed-in person's `uid`, `role`, `teamId`, `displayName`, `email`, `isChairman` (a copy of `users/{uid}`), saved each time the real record arrives, used first at start-up so the app can open Home with no internet, removed at Log out; the rules still check every read and write. The web keeps Firestore's offline copy (`persistenceEnabled`), as phones already did. |
| 18 Dec 2026 | v2.53 (Refresh R-e2): no data or rules change; the last typed colours named or merged in the theme. |
| 18 Dec 2026 | v2.52 (Refresh R-e1): no data or rules change; colours named in the theme only. |
| 18 Dec 2026 | v2.51 (Refresh R-d): no data or rules change; tab icons (Material Symbols Rounded) and the gold mark only. 463 rules tests (not run: no rules change). |
| 12 Nov 2026 | v2.50 (Refresh R-c): no data or rules change; theme and button labels only. 463 rules tests. |
| 12 Nov 2026 | v2.49 (Refresh R-a2): no data or rules change; the start-up animation and the navy Log in header only. 463 rules tests. |
| 12 Nov 2026 | v2.48 (Refresh R-b): no Firestore or rules change. On the device only (shared preferences): `introSeen` (true after Skip / Get started, or once anyone signs in on that phone or browser). 463 rules tests. |
| 12 Nov 2026 | v2.47 (Refresh R-a): no data or rules change; app icon, the name Gedfa Connect and the splash only. 463 rules tests. |
| 12 Nov 2026 | v2.46 (M1, M2): no data or rules change; shared loading and sending looks only. 463 rules tests. |
| 12 Nov 2026 | v2.45 (3.6c): notification kind `playerMismatch` (written by the match's commissioner, only with a Doesn't match saved in the same batch). 463 rules tests. |
| 12 Nov 2026 | v2.44 (3.6b): new `playerChecks/{fixtureId}` (the commissioner only, one player per write, a player on the saved sheet, a note for Doesn't match, from the lock to 2 h after kick-off; read by the FA and the match officials). 458 rules tests. |
| 12 Nov 2026 | v2.43 (3.6a): new `playerPhotos/{playerId}` (FA writes with the approval / pass / Repair, only the player's own links; read by the FA and referees). Section 7: Isaac's answers on the face check. 452 rules tests. |
| 12 Nov 2026 | v2.42 (3.3b): no new data. A team prints its own sheet from what it already reads (its `teamSheets` doc; `fixtureOfficials` from 24 h before); kit photos are downloaded from their saved URLs. 446 rules tests. |
| 12 Nov 2026 | v2.41 (3.3): no new data. The official sheet PDF is made in the app from what the FA and the officials can already read (`fixtures`, both `teamSheets` with their `players` copies and IDs, `fixtureOfficials`); nothing is stored. 446 rules tests. |
| 12 Nov 2026 | v2.40 (3.5c): `teamSheets` read by the match's appointed officials from the lock (1 h before kick-off). 446 rules tests. |
| 12 Nov 2026 | v2.39 (3.5b): `fixtureOfficials.cantMake` (the official's own line; the FA keeps or clears it), FA note kind `cantMakeIt` (written by the official, with `targetId` = the match). 445 rules tests. |
| 12 Nov 2026 | v2.38 (3.5a): `fixtureOfficials/{fixtureId}` (FA only; read by the FA, the officials, the clubs from 24 h before), notification audience `person:<uid>` with kinds `appointed` / `appointmentRemoved`. Section 7: Isaac's answers on match officials. 441 rules tests. |
| 11 Nov 2026 | v2.37 (3.1e3): Isaac: a suspended player can't play in any competition until it is served or lifted; only the matches of the competition where it was given count. Other matches in that period carry the player in `fixtures.banned` (FA's sync, no new fields or rules). 432 rules tests. |
| 11 Nov 2026 | v2.36 (3.1e2): team sheets refuse players in the match's `banned`; a suspension's `fixtureIds` may change alone (FA, never longer than `matches`, not once lifted) when its match is postponed or cancelled, in a batch of its own before the postpone. Every notification kind has its own icon (app only). 431 rules tests. |
| 11 Nov 2026 | v2.35 (3.1e1): `playerSuspensions/{id}` (any FA official suspends an approved player for 1–10 matches with a reason; lifted early with why), `fixtures.banned` (team ID → suspended player IDs, FA only, alone, same batch), notification kinds `playerSuspended` / `playerSuspensionLifted` and the optional `targetId`. 426 rules tests. |
| 11 Nov 2026 | v2.34.3: Section 7, Isaac's answers on match day (3.5, 3.3, 3.6): IDs from the lock, face check by the commissioner only, Division photos for the other team, a mismatch recorded. |
| 11 Nov 2026 | v2.34.2: fix: team sheets could not be saved when `settings/league` was never saved (3.1d2 read it without `exists()`); a U17 match reads its U17 list with one get instead. 412 rules tests. |
| 11 Nov 2026 | v2.34.1: Section 7, Isaac's answers on player suspensions (3.1e). |
| 11 Nov 2026 | v2.34 (3.2): `teamSheets.players` (copies: name, position, usual number, player ID, age group); the opponent reads a sheet from the lock. 411 rules tests. |
| 11 Nov 2026 | v2.33 (3.1d2): a Division sheet may pick the club's juveniles in the Division; in a U17 match at most 1 U13 and 5 U15; the Division list kept exact (a juvenile leaving their age list leaves it too); sheet saves read the user and League settings with one get each (lookup limit). 409 rules tests. |
| 11 Nov 2026 | v2.32.1: notification kind `divisionJuveniles` (team → FA) with one line per change. 406 rules tests. |
| 11 Nov 2026 | v2.32: new `squads/{teamId}_divisionJuveniles` (3.1d1): the club names up to 7 approved juveniles for the Division (at most 1 U13 and 3 U15), one per write, the team only, clubs in both competitions; the FA is told in the bell. 405 rules tests. |
| 11 Nov 2026 | v2.31.1: Section 7, Isaac's answers on juveniles in the Division (3.1d): up to 7 named by the club, at most 1 U13 and 3 U15, they still play juvenile matches. |
| 11 Nov 2026 | v2.31 (3.1c): no new fields or rules; a team lists its own `teamSheets` (new rules test). Needs you shows a sheet not started from 2 days before it is due, red on the day. 396 rules tests. |
| 11 Nov 2026 | v2.30: `teamSheets` (3.1b) adds `captainId` (starts), `viceCaptainId` (optional, on the sheet), `goalkeeperId` (any starter), `numbers` (shirt numbers for this match, 1–99, no two the same, every picked player) and `officials` (2–7 copies without phones, manager first, head coach second). Isaac: sheets open any time until the lock. 395 rules tests. |
| 10 Nov 2026 | v2.29: new `teamSheets/{fixtureId}_{teamId}` (3.1a2): `starters` (7 to 11), `bench` (at most 7, only with 11 starting, 18 in all), approved players only via the squad lists (juvenile: the match's age group and younger), locked 1 hour before kick-off; the team writes, the team and the FA read. The squad list Repair shows only in debug builds. 387 rules tests. |
| 10 Nov 2026 | v2.28: new `squads/{teamId}_{group}` (3.1a1): the IDs of a team's approved players per competition / age group, one player per write (`changed`). The FA's approval and screening pass must add the player in the same transaction; a team edit that sends an approved player back to pending must take them off; FA Repair in League settings. 369 rules tests. |
| 10 Nov 2026 | v2.27.8: no data change yet. Isaac's team sheet builder answers in Section 7 (one Save button, bench only with 11 starting, captain starts, any starter in goal, cup sheets 1 hour before; shirt numbers for one match approved, the registered number kept as the usual number). |
| 10 Nov 2026 | v2.27.7: no data change. Isaac: when a team uses the head-injury substitute the other team gets one extra too; a goalkeeper in the starting 11 is required. |
| 10 Nov 2026 | v2.27.6: no data change. Isaac: the extra substitute is for head injuries only, in every competition; any number of goalkeepers, the bench never more than 7. |
| 10 Nov 2026 | v2.27.5: no data change. Team sheet answers in Section 7 (7 on the bench, 5 may come on, a second goalkeeper on the bench, the same for juvenile); the extra injury / concussion substitute is asked of GEDFA. |
| 10 Nov 2026 | v2.27.4 (TDc): no data or rules change. The calendar tells League, Cup and Gala apart from `fixtures.competitionId` (league IDs end in `-league`; a cup match carries its cup's ID) and `cups.kind`, which teams can already read. 355 rules tests. |
| 10 Nov 2026 | v2.27.3 (TDb, team Home): no data or rules change. Squad tiles, fee, Waiting on the FA and From GEDFA read the team's players, fixtures, `fees`, `payments`, `teamChanges`, `correctionRequests`, announcements and notes, all already readable by the team. 355 rules tests. |
| 10 Nov 2026 | v2.27.2 (TDa, team Home): no data or rules change. The team's Home reads what the team app already streams (team, players, fixtures, fee, correction request, screening days); the Division / Juvenile choice is kept on the phone only (shared preferences), not in Firestore. 355 rules tests. |
| 10 Nov 2026 | v2.27.1: no data change yet. GEDFA's answers on juvenile age groups (a club picks 1 to 3, only before the season is published; same fee; no children outside its groups) and the team dashboard decisions in Section 7; `juvenileAgeGroups` planned for step JA. Fees: a separate Juvenile affiliation fee (one, whatever the age groups) and a referee fee for each competition, all in instalments (payments step after JA). |
| 9 Nov 2026 | v2.27 (JSc2, renamed teams in matches): `fixtures` gain `previousNames` (team ID → `{ name, until }`). New FA rule `isRenamingMatch`: only a side's `name` / `shortName` change, to the team's names now (`sideNamesOf`), with the old name in `previousNames` (a short name alone: none); played, postponed and cancelled matches too. The normal change rule checks `previousNames` first (1000-expression limit). The app renames 6 matches per save right after the FA approves a new name, short name or juvenile side name; Finish renaming on the team's page carries on. 355 rules tests. |
| 9 Nov 2026 | v2.26 (JSc1, juvenile side names: ask the FA): new change kind `juvenileName` (`from`/`fromShortName` = how the side plays now, `to`/`toShortName` = its own name, or empty = back to "B"; `nameKey`; "Why" optional); "Add Juvenile" (`competition`) may carry `juvenileName` / `juvenileShortName` / `nameKey`. Approval sets or removes the team's juvenile name and reserves the own name in `teamNames`. Rules: `sideNamesOf` moved up (used by teamChanges), `isOwnJuvenileName`, `isApprovedNameKey`. 348 rules tests. |
| 9 Nov 2026 | v2.25 (JSb, juvenile side names at registration): `teamRequests` gain `juvenileName`, `juvenileShortName`, `juvenileNameKey` (clubs in both only; empty = "B"); the own name is reserved in `teamNames` in the same batch; the FA's approval copies `juvenileName` / `juvenileShortName` to the team (left out for "B") and the rules check they match the request. 334 rules tests. |
| 9 Nov 2026 | v2.24 (JSa, juvenile side names): `teams` gain optional `juvenileName` and `juvenileShortName` (set in JSb / JSc). A club in both competitions is copied into its juvenile matches as "Royal Unique FC B" / "RUF B", or its own juvenile name; the rules check it (`sideNamesOf`). Rules: the kits of a side are looked up once (`isKitChoice` takes the kits), to stay under the 1000-expression limit. 324 rules tests. |
| 9 Nov 2026 | v2.23 (3.0f2): no data change. Pages opened from another tab, or from a full-screen page, carry `back=` in their address (where ← goes). 321 rules tests. |
| 9 Nov 2026 | v2.23 (3.0f1): `readMarks/{uid}` gains `reads` (map, at most 100): a tap marks only that note read; Notification details page. Owner-only, as before. 321 rules tests. |
| 9 Nov 2026 | v2.22 (3.0c1d): new `postponeJobs/{competitionId}` (FA only): a league's postpone is saved before any match moves and ticked off in the same batch as each match, so a stopped one is finished later and nothing moves twice; deleted with the last notes. 318 rules tests. |
| 9 Nov 2026 | v2.21.1 (3.0c1c): no new field or rule. Postpone a league (every match not played yet moves by the same days) or a Gala (its days move); the clubs get a `fixturePostponed` note with the reason. 314 rules tests. |
| 8 Nov 2026 | v2.21 (3.0c1b): the FA changes a cup before the draw and deletes one at any time; new `cups/{id}/history`. GEDFA's cup answers (4) in Section 7 (delete, postpone, Pot 1 byes, juvenile "B", Gala sheets 20 minutes before). 310 rules tests. |
| 8 Nov 2026 | v2.20.1: `cups.finalOneMatch` removed (the final is always one match, GEDFA). GEDFA's cup answers (3) in Section 7. 305 rules tests. |
| 8 Nov 2026 | v2.20 (3.0c1): new `cups/{id}` (cups and galas: who plays, format, one or two legs, level rule, bracket fixed from, seeding, the gala's ground and days). Read by everyone with a role, made by the FA, not changed yet. GEDFA's cup answers (2) in Section 7. 305 rules tests. |
| 8 Nov 2026 | v2.19.1: no data change. Match details reads `fixtures/{id}/history` newest first (teams can read it). |
| 8 Nov 2026 | v2.19 (3.0b): new `fixtureDrafts/{id}` (FA only); "Make the season" publishes matches with fixed IDs, 3 per save. 301 rules tests. |
| 8 Nov 2026 | v2.18.1 (3.0a fix): kit clashes measured (CIEDE2000 < 20.5) instead of a hand-made table; goalkeepers by Law 4 (not against each other or the referee). The FA team page reads the team ID saved at approval. |
| 8 Nov 2026 | v2.18 (3.0a): new `fixtures/{id}` with a copy of both teams and their kits for the match, and `fixtures/{id}/history`; four match notification kinds. Kit rule (home keeps its home kit) and clash table. 298 rules tests. |
| 7 Nov 2026 | v2.17 (2.12b): no new collections or rules. The dashboard's totals are worked out in the app from `teams`, `players` and `fees` (already streamed for the FA), not count queries. Squads ready = Division teams with at least `settings/league.matchdaySquad` approved Division players. |
| 7 Nov 2026 | v2.16 (2.12a): no new collections or rules. The FA dashboard reads what is already there (team requests, team changes, players, waiting payments, correction requests, screening days). Section 7: squads ready = matchday squad (16); fourth officials record assists (Phase 4). |
| 7 Nov 2026 | v2.15 (2.11c): suspensions by the chairman: `teams.suspension` and `teams/{teamId}/suspensions` (ends on a date or when lifted with why: fine paid, bond signed, board decision, other); while in force the team's player, profile and change-request writes are refused; notification kinds `teamSuspended`, `suspensionLifted`. 285 tests. |
| 7 Nov 2026 | v2.14 (2.11b): new `correctionRequests/{teamId}` (the FA asks a team to correct officials, kits, colours, players or club details; asked → sent back → done, or asked again); notification kinds `correctionAsked`, `correctionSentBack`, `correctionDone`. 276 tests. |
| 7 Nov 2026 | v2.13 (2.11a): FA corrections: new `teams/{teamId}/corrections` log and `teams.lastCorrectionId`; the FA corrects the name, town, ground, directions, year founded and email (never officials, kits or colours), a new spelling reserved in `teamNames` for the club; notification kind `teamCorrected`. Isaac's 2.11 decisions recorded in Section 7. 268 tests. |
| 7 Nov 2026 | v2.12.1 (2.10c): no field or rule changes. "Approve all" = one batch per change, oldest first; requests grouped by team for the FA. 257 tests. |
| 7 Nov 2026 | v2.12 (2.10b): new `teamChanges` (name, short name, logo, add a competition; one pending per kind; approve or not approve with a reason); the FA applies an approved change to the team, renames `teamName` on its players and reserves the new name (`teamNames.teamId`); notification kinds `changeRequested`, `changeApproved`, `changeRefused`. Storage: `teams/{teamId}/logo-<millis>.jpg`. 257 tests. |
| 6 Nov 2026 | v2.11 (2.10a): team admins edit town, ground, colours, kits and officials of their approved team; kind `teamUpdated`. 241 tests. |
| 3 Nov 2026 | v2.10 (2.14d): every screening decision carries `screeningDayId` and is refused before the day starts, a day after it, or for an age group the day doesn't cover; "needs correcting" (back to the team); kind `juvenileToCorrect`. 236 tests. |
| 3 Nov 2026 | v2.9 (2.14c): juvenile IDs `GJ26-…` from `settings/juvenileCounter`; pass (move up only, jersey moves along) or `notEligible`; the FA may move a child's jersey reservation; notification kinds `juvenilePassed`, `juvenileNotEligible`. 231 tests. |
| 2 Nov 2026 | v2.8 (2.14b-2): `screeningDays` saved and cancelled with announcements to Juvenile teams. 220 tests. |
| 2 Nov 2026 | v2.7 (2.14b-1): notification kind `juvenileSubmitted` ("9 juvenile players from X", one per team and day); "Register in" follows the tab, moving up only. 215 tests. |
| 30 Oct 2026 | v2.6 (2.14a): juvenile players: `ageGroup`, `guardian`, jersey IDs `juvenile-U13-10`, player keys `…_juvenile`; the rules check the age group from the season's start year. 214 tests. |
| 30 Oct 2026 | v2.5 (2.13d): `settings/league` rules and fields (registration switches, squad numbers, season / fee / MoMo by the chairman), `settingsLog`, `registrationChanged` notification; the payment cap follows the fee. 205 tests. |
| 28 Oct 2026 | v2.4 (2.13c-2): payments after approval; notification kinds `paymentConfirmed`, `paymentNotFound`, `feeReminder`, `paymentSent`; `teams.requestUid` used for the fee. 195 tests. |
| 28 Oct 2026 | v2.3.1: "not found" sends a pending registration back; FA can correct recorded cash (`editedBy`, `editedAt`); FA team-request notifications grouped into one a day. 190 tests. |
| 27 Oct 2026 | v2.3 (2.13c-1): `payments`, `fees`, `settings/receiptCounter`; `teamRequests.season`; approval needs a confirmed payment. Storage: payment proof. 187 tests. |
| 27 Oct 2026 | v2.2 (2.13b): kits can be photos (`photos`); `juvenileKits` for clubs in both competitions; `colours` (home / away, main / second) required. Storage: `kits/` photos. 166 tests. |
| 27 Oct 2026 | v2.1 (2.13a): `teamRequests` gain `clubStatus`, `lastLeague`, `letterUrl`, `licenceUrl`, `licenceType`; logo required; officials at most 7, new role `other` with `title`. Storage: `letter.pdf`, `licence.pdf` / `licence.jpg`. GEDFA's answers recorded in Section 7. |
| 24 Oct 2026 | v2.0: `announcements` (+ `seen`), grouped `notifications`, `readMarks` (2.7 – 2.8); composite indexes. 149 tests. |
| 24 Oct 2026 | v1.9.1: `playerProfiles.unavailableReason`; the availability tiles filter the Player profiles tab. 137 tests. |
| 24 Oct 2026 | v1.9: new `playerProfiles` and `teams/*/armbands` (2.3d). 136 tests. |
| 24 Oct 2026 | v1.8: players gain `changes` (what the team changed, for the FA); approval and rejection clear it. 124 tests. |
| 24 Oct 2026 | v1.7: invitations (2.6). New `invites/{email}` and `roleLog`; `users` gain `name`, `inviteId` and the hand-set `isChairman`; invited people create their own user document when accepting; roles removed by deleting the document (chairman protected). FA can list users. 119 tests. |
| 22 Oct 2026 | v1.6: FA review of players (2.3). Players gain `reviewedAt`, `reviewedBy` (rejection). FA may read every player, jersey and player key, and approve or reject pending players; approval is a transaction with `settings/playerCounter`, re-checked players keep their ID, the ID year is the year of first approval. Access table updated (90 tests). |
| 22 Oct 2026 | v1.5: FA review of team requests. `teamRequests` gain `reviewedBy`, `reviewedAt`, `teamId`; reject needs a 10–500 character reason. Teams are created only by the FA's Approve batch, ID = reserved name key, logo link reused. `users`: the FA can get any and create a `teamAdmin` role on approval (never `faAdmin`). Full name lives on the Auth account. Access table updated (71 tests). |
| 18 Oct 2026 | v1.4: matches security rules v1. Jersey reservation ID is now `{category}-{number}` (e.g. `division-9`) with only `playerId` and `createdAt` (`playerName` dropped). Players gain `playerKey`; `photoUrl` and `thumbUrl` are now **required** (300×400 and 96×128). Player photos moved to `teams/{teamId}/players/{playerId}/photo-<millis>.jpg` / `thumb-<millis>.jpg`. Team admins may `get` any `playerKeys` key. Section 3 marks what rules v1 cover; Storage rows added. Photo-and-batch order added to Section 4. Storage CORS for the web build. |
