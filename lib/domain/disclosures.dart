/// The sentences this tool must not soften, kept in one place so the screens,
/// the exports, the README and the Pages explainer all say the same thing.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'day.dart';
import 'money.dart';

/// Shown wherever a register or export layout appears.
///
/// Every column order and file layout this tool produces lives in exactly one
/// file, `lib/domain/export.dart`. None of it is a prescribed form.
const String kLayoutDisclosure =
    'This layout is this tool\'s own working layout. It is not a prescribed '
    'form and it is not a published register format. Check it against the '
    'current prescribed register or form, and against your own contract, '
    'before you file it or rely on it.';

/// Shown next to every photo, on the check-in screen, and in the exports.
///
/// "Ghost workers" is the problem this tool is for, and a photo is the usual
/// answer, so it has to be said exactly: a photo is a record, not proof.
const String kPhotoEvidence =
    'A photo is not proof of presence. A photo of a photo, a photo of a '
    'screen, or one person holding up another person\'s phone all defeat it. '
    'What the photo gives you is a record taken at a stated time that cannot '
    'be swapped later without breaking the chain. Treat it as evidence to be '
    'weighed, never as identity and never as proof that the worker was there.';

/// Shown on the export screen and anywhere a count of exports appears.
const String kSyncDisclosure =
    'This tool has no server and does not sync. An export is a file handed to '
    'you; nothing has been sent anywhere. Until you have moved that file off '
    'this device yourself, the register exists only here.';

/// Shown on the rate screens and above any unconfirmed figure.
const String kRateDisclosure =
    'This tool ships no wage rates. Minimum wages for construction work differ '
    'by state, zone, skill category and notification, and are revised. Every '
    'rate here was typed in on this device. Check the current notification for '
    'your state or region before you pay against it.';

/// The day the four labour codes replaced the Building and Other Construction
/// Workers Act, 1996 and the Minimum Wages Act, 1948 in India.
/// https://www.cyrilshroff.com/wp-content/uploads/2026/05/Client-Alert-Labour-Codes-Implementation-of-Rules.pdf
const Day kLabourCodesFrom = Day(2025, 11, 21);

/// Form numbers and the 5 years: Code on Wages (Central) Rules, 2026, in force
/// 8 May 2026. They bind central-sphere work only; a State without new rules
/// keeps its old ones so far as they do not conflict with the Codes.
/// https://www.taxmann.com/post/blog/wages-central-rules-2026-code-on-wages-chapter-wise-guide/
const String _indiaNow =
    'In India, for work from 21 Nov 2025, muster rolls and wage registers are '
    'kept under the Code on Wages, 2019 and the Occupational Safety, Health '
    'and Working Conditions Code, 2020, on your State\'s forms, with minimum '
    'wages notified under the Code on Wages. The central wage rules of 8 May '
    '2026 use Form I (employees), Form IV (wages) and Form IX (attendance and '
    'muster roll), kept for 5 years after the last entry, but they bind only '
    'central-sphere work such as railways, mines and central public sector '
    'units. Most private sites follow their State\'s rules: the forms can '
    'differ, and a State with no new rules yet keeps its old ones so far as '
    'they do not conflict with the Codes.';

const String _indiaBefore =
    'In India, for work up to 20 Nov 2025, the muster roll and wage register '
    'for building and other construction workers fall under the Building and '
    'Other Construction Workers (Regulation of Employment and Conditions of '
    'Service) Act, 1996 and its rules, with rates notified under the Minimum '
    'Wages Act, 1948. Both Acts were repealed on 21 Nov 2025.';

const String _philippines =
    'In the Philippines wage and time records are required under the '
    'Labor Code and DOLE regulations, with rates set by the Regional Tripartite '
    'Wages and Productivity Boards.';

const String _limits =
    'This tool does not reproduce any prescribed register and does not make '
    'anyone compliant with the law.';

/// The statutory frame, for screens that are not about one period.
const String kStatutoryNote =
    '$_indiaNow\n\n$_indiaBefore\n\n$_philippines\n\n$_limits';

/// The statutory frame for a sheet paid in [currency] for work in [range]: the
/// law of that country in force on those days, or both Indian laws when the
/// period crosses [kLabourCodesFrom].
String statutoryNoteFor(DayRange range, Currency currency) => <String>[
  if (currency == Currency.php) _philippines,
  if (currency == Currency.inr && range.end >= kLabourCodesFrom) _indiaNow,
  if (currency == Currency.inr && range.start < kLabourCodesFrom) _indiaBefore,
  _limits,
].join('\n\n');
