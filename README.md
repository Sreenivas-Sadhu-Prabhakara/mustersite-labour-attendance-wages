# MusterSite — labour attendance and wages for a construction site

Offline Flutter app for a site supervisor's phone: gang attendance with an optional
check-in photo, half/full day marking, and wages replayed from the rate that was in
force on each work date. The muster roll is append-only and hash-chained. Nothing
leaves the device.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) — small,
free, open-source tools for micro and small businesses in India and the Philippines.

Explainer and worked example:
<https://sreenivas-sadhu-prabhakara.github.io/mustersite-labour-attendance-wages/>

## What it does

- **Mark a gang on a work date.** Each worker gets one of four marks: full day, half
  day, absent, or *on site, no work given*. An optional worker photo or gang photo is
  attached and hashed into the entry.
- **Write, never edit.** There is no edit path and no delete path, in the UI or in the
  domain. A mistake is fixed with a new entry that supersedes the old one and carries a
  reason; both stay in the register and both appear in the muster roll, the superseded
  one marked.
- **Two dates, never one.** The *work date* is asserted by the supervisor; the
  *recording time* comes from the device clock and no field can set it. An entry written
  after the day it is about is flagged as a late entry. A future work date is refused.
- **One worker, one gang, one day.** A second entry for a day already marked is refused,
  naming the gang, the device and the entry that holds the first one.
- **Replay wages, never store them.** The payout sheet is rebuilt from the standing
  entries every time it is opened. Each entry carries the rate snapshot it was written
  with, so a later revision cannot rewrite a wage already recorded.
- **Check the chain.** Each entry hashes the previous hash plus its own contents,
  including the photo's sha256. Verification re-walks every book and names the entry
  where it breaks and what broke.
- **Hand files over.** Muster roll CSV, wage register CSV, payout sheet text, and the
  register transfer file. Each is headed with the chain result and with the fact that the
  layout is this tool's own.

## Who it's for

Small contractors and site supervisors in India and the Philippines who are responsible
for a muster roll and a wage register — often for migrant workers with little recourse
if a record is wrong — and who work where there is no signal.

## The named rules it implements

| What | Named rule | What this tool does |
|---|---|---|
| Muster roll and wage register are statutory records (IN), work from 21 November 2025 | Code on Wages, 2019 and Occupational Safety, Health and Working Conditions (OSH) Code, 2020 ([in force 21 November 2025](https://www.cyrilshroff.com/wp-content/uploads/2026/05/Client-Alert-Labour-Codes-Implementation-of-Rules.pdf)), on your State's forms. The [central wage rules of 8 May 2026](https://www.taxmann.com/post/blog/wages-central-rules-2026-code-on-wages-chapter-wise-guide/) use Form I (employees), Form IV (wages) and Form IX (attendance and muster roll), kept 5 years after the last entry; they bind only central-sphere work, so most private sites follow their State's rules, and [a State with no new rules yet](https://www.aaptaxlaw.com/code-on-social-security-2020/labour-code-rules-state-wise-tracker.html) (tracker of 23 November 2026) keeps its old ones so far as they do not conflict with the Codes | Treats both as append-only records: no edit, no delete, no back-dating, corrections by superseding entry only. **No prescribed register format is reproduced.** |
| The same records (IN), work up to 20 November 2025 | Building and Other Construction Workers (Regulation of Employment and Conditions of Service) Act, 1996, and the rules made under it; repealed on 21 November 2025 by [section 143 of the OSH Code](https://dgfasli.gov.in/public/Admin/Cms/AllPdf/OSH_Gazette.pdf) | Same treatment. A payout sheet in rupees names the Indian law in force on the days it covers; one in pesos names the Philippine law. |
| Minimum wages for construction work (IN) | Code on Wages, 2019, and each State's notifications, for work from 21 November 2025 ([PRS, central rules of 8 May 2026](https://prsindia.org/billtrack/code-on-wages-central-rules-2026)); Minimum Wages Act, 1948, for work up to 20 November 2025 | Ships **no rates**. Every rate is entered on the device with the notification reference and the date it takes effect, and is marked UNVERIFIED until the operator confirms it. |
| Wage and time records (PH) | Labor Code of the Philippines and the DOLE regulations under it | Same treatment: append-only records, rates entered by the operator. |
| Wage rates (PH) | Wage orders of the Regional Tripartite Wages and Productivity Boards | Ships **no rates**; the board/wage-order reference is a free-text field the operator fills. |
| Overtime premium | Set by statute and by contract, and different in each country | Not derived. The operator enters an overtime rate per hour; with none entered, a day with overtime minutes reports NO OVERTIME RATE SET and will not total. |

No wage rate or penalty figure is stated anywhere in this tool or this README. Where a
rate would be needed, it is a field the operator fills in, labelled with where to check it.
The form numbers and the 5 years above are the central ones; your State's can differ.

## Install and run

Flutter 3.44 or newer.

```sh
git clone https://github.com/Sreenivas-Sadhu-Prabhakara/mustersite-labour-attendance-wages.git
cd mustersite-labour-attendance-wages

flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # the register, wage, export and string rules
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

This is a phone app, so only `android/` and `ios/` are committed. To reproduce the
browser check that proves the app makes **no outbound request at all** — including no
font fetch — scaffold a throwaway web target and serve the build:

```sh
flutter create --platforms=web .            # throwaway, git-ignored
flutter build web --release --no-web-resources-cdn
cd build/web && python3 -m http.server 8000 # then watch the network tab: it must stay empty
```

The font is bundled under `fonts/` and **must stay registered as the family `Roboto`**:
the web engine downloads its own copy of Roboto from `fonts.gstatic.com` whenever no
asset font by that name is registered, whatever font the theme asks for. Every UI string
is ASCII for the same reason — the engine fetches a Noto fallback per character for
glyphs it thinks are not covered, and one em dash is enough to trigger it.
`test/ascii_strings_test.dart` guards both.

### Layout

- `lib/domain/` — pure Dart, no Flutter import, every rule in the tool:
  `muster.dart` (append-only register and hash chain), `wages.dart` (the replay),
  `rates.dart` (effective-dated rate cards), `money.dart` (integer paise/centavos and
  the rounding rules), `day.dart`, `export.dart` (**every file layout, in one file**),
  `disclosures.dart` (the sentences the UI must not soften), `hash_chain.dart`,
  `roster.dart`, `outbox.dart`.
- `lib/data/` — the one JSON file on the device, the camera, the share sheet.
- `lib/ui/` — the screens.
- `test/` — 123 tests, including the chain broken by mutating a stored entry, a payout
  week spanning a rate change, and the guard that keeps every UI string ASCII.

### Dependencies, and why each one is here

`crypto` (sha256 for the chain), `image_picker` (the camera), `path_provider` (the app's
own folder), `share_plus` (handing a file or a message to the user). Nothing else. The
font is bundled under `fonts/` with its Apache 2.0 licence.

## Scope and accuracy — what it does NOT do

- **It ships no wage rates and no skill classification.** Minimum wages for construction
  work differ by state, zone, skill category and notification, and are revised. Every
  figure is entered on the device against a notification reference the operator types in.
  Until the operator confirms a rate, it shows as UNVERIFIED and every sheet built on it
  is stamped **DRAFT and cannot be paid against**.
- **The export layouts are this tool's own working layouts**, kept in one file
  (`lib/domain/export.dart`). They are not prescribed forms and not published register
  formats. Check them against the current prescribed register or form, and against your
  own contract, before filing anything.
- **A photo is not proof of presence.** A photo of a photo, a photo of a screen, or one
  person holding up another's phone all defeat it. There is no face matching and no
  liveness check. What the photo gives you is a record taken at a stated time that cannot
  be swapped later without breaking the chain. Weigh it as evidence; never treat it as
  identity or as proof the worker was there.
- **The hash chain proves the file has not been altered since it was written on this
  device.** It does not prove an entry was true when written, and it does not stop
  whoever holds the phone from writing a false entry. There is no signature and no
  second party.
- **There is no sync and no server.** An export is a file handed to you; nothing has been
  sent anywhere. Until you move that file off the device, the register exists only on
  that phone — if it is lost, wiped or reset, the register goes with it. Two devices never
  merge into one chain: each keeps its own, and a worker claimed by two gangs on one day
  is reported for a human to reconcile, never resolved silently.
- **It never sends a message.** It prepares the text for you to send from your own
  WhatsApp or SMS. A message is tracked as *prepared*; it is marked sent only when you
  say you sent it.
- **A missing rate is never a zero wage.** A day with no rate card reports NO RATE SET and
  the sheet refuses to total. A silent zero there is an unpaid worker.
- It is not a payroll package, not a provident fund / ESI / SSS / PhilHealth calculator,
  not a statutory filing tool, and not legal advice. **It does not make anyone compliant
  with anything.**

### Rounding, stated

Amounts are whole paise (INR) or centavos (PHP) in an `int`, never a floating-point
number. A **half day is half the daily rate rounded half up**, and **overtime is
minutes × hourly rate ÷ 60, rounded half up** — both in the worker's favour. These are
this tool's rules, not rules taken from any notification; a site whose contract rounds
differently must pay from its own figure. Both are tested in `test/money_test.dart`.

### Who can read the data

One JSON file and a `photos/` folder in the app's own private storage on that phone,
holding worker names, badge numbers, photographs, attendance and wage figures. It is
readable by:

- anyone who can unlock that phone and open the app;
- anyone who takes or restores a device backup of that phone;
- anyone with physical access on a rooted or jailbroken device;
- anyone you hand an exported file to.

Nothing is sent anywhere by this app: it makes no network call of any kind, bundles its
own font so not even a glyph is fetched, and has no analytics. Export file names carry a
date range and never a worker's name or number; a stored photo is named after its own
hash. Do not enter an Aadhaar, UAN, PhilSys or any other national number — the app has no
use for one, and the number field is for your own badge or token.

## Related

For attendance on a **skilling or TVET batch**, with QR and geofence check-in, see the
sibling Open MSME tool
[audit-grade-attendance-qr-selfie](https://sreenivas-sadhu-prabhakara.github.io/audit-grade-attendance-qr-selfie/).
This tool is for site labour attendance and wages.

## Licence

MIT — see [LICENSE](LICENSE). The bundled Roboto font is Apache 2.0; its licence is in
`fonts/LICENSE-Roboto.txt`.
