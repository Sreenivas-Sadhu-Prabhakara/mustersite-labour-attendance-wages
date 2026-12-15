/// The site roster: gangs and the workers in them.
///
/// The roster is **reference data, not the register**. Names get spelled wrong
/// and gangs get reorganised, so the roster can be corrected. The register is
/// protected a different way: every muster entry carries the worker's name, the
/// gang and the skill label as they stood when the entry was written, so
/// correcting the roster today cannot rewrite last week's muster roll.
///
/// Worker names are personal data. They stay in the one local file and are
/// never sent anywhere; see the README for who can read that file.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// A gang (a ganger's crew), the unit a supervisor actually marks.
class Gang {
  const Gang({required this.id, required this.name, this.gangerName = ''});

  final String id;
  final String name;

  /// The ganger or mestri responsible for the crew, as the site names them.
  final String gangerName;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'gangerName': gangerName,
  };

  static Gang? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) return null;
    return Gang(
      id: id,
      name: name,
      gangerName: json['gangerName'] is String
          ? json['gangerName']! as String
          : '',
    );
  }
}

/// One worker on the roster.
class Worker {
  const Worker({
    required this.id,
    required this.name,
    required this.gangId,
    required this.skillLabel,
    this.code = '',
    this.active = true,
  });

  /// Internal id, generated on this device. Never a government number.
  final String id;

  final String name;
  final String gangId;

  /// The site's own skill category label, matched against the rate book.
  final String skillLabel;

  /// The site's own badge or token number, if it uses one. Free text.
  ///
  /// Deliberately not an Aadhaar, UAN, PhilSys or any other national number:
  /// this tool has no use for one and will not become a place they are kept.
  final String code;

  final bool active;

  Worker copyWith({
    String? name,
    String? gangId,
    String? skillLabel,
    String? code,
    bool? active,
  }) => Worker(
    id: id,
    name: name ?? this.name,
    gangId: gangId ?? this.gangId,
    skillLabel: skillLabel ?? this.skillLabel,
    code: code ?? this.code,
    active: active ?? this.active,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'gangId': gangId,
    'skillLabel': skillLabel,
    'code': code,
    'active': active,
  };

  static Worker? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) return null;
    return Worker(
      id: id,
      name: name,
      gangId: json['gangId'] is String ? json['gangId']! as String : '',
      skillLabel: json['skillLabel'] is String
          ? json['skillLabel']! as String
          : '',
      code: json['code'] is String ? json['code']! as String : '',
      active: json['active'] != false,
    );
  }
}

/// Gangs and workers together, with the lookups the screens need.
class Roster {
  const Roster({required this.gangs, required this.workers});

  const Roster.empty() : gangs = const <Gang>[], workers = const <Worker>[];

  final List<Gang> gangs;
  final List<Worker> workers;

  Gang? gang(String id) {
    for (final g in gangs) {
      if (g.id == id) return g;
    }
    return null;
  }

  Worker? worker(String id) {
    for (final w in workers) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Active workers in a gang, in roster order.
  List<Worker> workersInGang(String gangId) => workers
      .where((w) => w.gangId == gangId && w.active)
      .toList(growable: false);

  /// Next id of the form `g3` / `w12`, highest existing number plus one.
  String nextId(String prefix) {
    var max = 0;
    final ids = prefix == 'g'
        ? gangs.map((g) => g.id)
        : workers.map((w) => w.id);
    for (final id in ids) {
      if (!id.startsWith(prefix)) continue;
      final n = int.tryParse(id.substring(prefix.length));
      if (n != null && n > max) max = n;
    }
    return '$prefix${max + 1}';
  }

  Roster withGang(Gang gang) {
    final out = gangs.where((g) => g.id != gang.id).toList()..add(gang);
    return Roster(gangs: out, workers: workers);
  }

  Roster withWorker(Worker worker) {
    final out = workers.where((w) => w.id != worker.id).toList()..add(worker);
    return Roster(gangs: gangs, workers: out);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'gangs': gangs.map((g) => g.toJson()).toList(growable: false),
    'workers': workers.map((w) => w.toJson()).toList(growable: false),
  };

  static Roster fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const Roster.empty();
    final gangs = <Gang>[];
    final workers = <Worker>[];
    final rawGangs = json['gangs'];
    if (rawGangs is List) {
      for (final item in rawGangs) {
        if (item is Map<String, Object?>) {
          final g = Gang.fromJson(item);
          if (g != null) gangs.add(g);
        }
      }
    }
    final rawWorkers = json['workers'];
    if (rawWorkers is List) {
      for (final item in rawWorkers) {
        if (item is Map<String, Object?>) {
          final w = Worker.fromJson(item);
          if (w != null) workers.add(w);
        }
      }
    }
    return Roster(gangs: gangs, workers: workers);
  }
}
