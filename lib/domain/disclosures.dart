/// The sentences this tool must not soften, kept in one place so the screens,
/// the exports, the README and the Pages explainer all say the same thing.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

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

/// The statutory frame, named without inventing anything about it.
const String kStatutoryNote =
    'In India the muster roll and wage register for building and other '
    'construction workers are statutory records under the Building and Other '
    'Construction Workers (Regulation of Employment and Conditions of Service) '
    'Act, 1996 and its rules, with rates notified under the Minimum Wages Act, '
    '1948. In the Philippines wage and time records are required under the '
    'Labor Code and DOLE regulations, with rates set by the Regional Tripartite '
    'Wages and Productivity Boards. This tool does not reproduce any prescribed '
    'register and does not make anyone compliant with either regime.';
