import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'face_sdk.dart';

/// An enrolled person.
class Person {
  const Person(this.id, this.name, this.enrolledAt, this.photoCount, this.thumbnail);

  final String id;
  final String name;
  final DateTime enrolledAt;
  final int photoCount;

  /// Face crop from the first enrollment (JPEG).
  final File thumbnail;

  Person withPhotoCount(int count) => Person(id, name, enrolledAt, count, thumbnail);
}

/// A 1:N search result.
class Match {
  const Match(this.id, this.score);

  final String id;
  final double score;
}

/// Enrolled people on disk: face templates, names and face thumbnails. 1:N search compares a
/// probe with every enrolled template using the SDK's FaceTemplate.verify.
///
/// ```
/// faces/templates.bin  per person: ID and FaceTemplate.bytes for each photo
/// faces/people.json    [{id, name, enrolledAt, photos}]
/// faces/<id>.jpg       thumbnail from the first enrollment
/// ```
class FaceStore {
  FaceStore._(this._dir);

  static const _magic = 0x51535644; // "QSVD"
  static const _version = 1;

  final Directory _dir;
  final _people = <String, Person>{};

  /// Templates per person ID, in enrollment order.
  final _templates = <String, List<FaceTemplate>>{};

  static Future<FaceStore> open(Directory dir) async {
    final store = FaceStore._(dir);
    await store._load();
    return store;
  }

  List<Person> get people => _people.values.toList();
  int get size => _people.length;
  Person? get(String id) => _people[id];

  /// Case-insensitive lookup by name.
  Person? findByName(String name) {
    final clean = name.trim().toLowerCase();
    for (final p in _people.values) {
      if (p.name.toLowerCase() == clean) return p;
    }
    return null;
  }

  /// Enrolls a face. A name that is already enrolled gets this photo as an extra template;
  /// otherwise a new person is created with the face crop as their thumbnail.
  Future<Person> enroll(String name, FaceTemplate template, Uint8List faceJpeg) async {
    final clean = name.trim();
    final existing = findByName(clean);
    final Person person;
    if (existing != null) {
      person = existing.withPhotoCount(existing.photoCount + 1);
    } else {
      final id = _newId();
      await _dir.create(recursive: true);
      final thumbnail = File('${_dir.path}/$id.jpg');
      await thumbnail.writeAsBytes(faceJpeg, flush: true);
      person = Person(id, clean, DateTime.now(), 1, thumbnail);
    }
    (_templates[person.id] ??= []).add(template);
    _people[person.id] = person;
    await _save();
    return person;
  }

  /// 1:N search: scores the probe against every enrolled template with FaceTemplate.verify and
  /// returns up to [maxResults] people, highest score first. A person's score is their
  /// best-matching template.
  List<Match> search(FaceTemplate probe, int maxResults) {
    final matches = [
      for (final entry in _templates.entries)
        Match(entry.key,
            entry.value.map((t) => FaceTemplate.verify(probe, t)).reduce(max)),
    ]..sort((a, b) => b.score.compareTo(a.score));
    return matches.take(maxResults).toList();
  }

  Future<void> delete(String id) async {
    final removed = _people.remove(id);
    if (removed == null) return;
    _templates.remove(id);
    if (await removed.thumbnail.exists()) await removed.thumbnail.delete();
    await _save();
  }

  Future<void> clear() async {
    for (final p in _people.values) {
      if (await p.thumbnail.exists()) await p.thumbnail.delete();
    }
    _people.clear();
    _templates.clear();
    await _save();
  }

  Future<void> _load() async {
    final templatesFile = File('${_dir.path}/templates.bin');
    final peopleFile = File('${_dir.path}/people.json');
    if (!await templatesFile.exists() || !await peopleFile.exists()) return;
    try {
      final loaded = _readTemplates(await templatesFile.readAsBytes());
      final list = jsonDecode(await peopleFile.readAsString()) as List;
      for (final item in list.cast<Map<String, Object?>>()) {
        final id = item['id'] as String;
        final templates = loaded[id];
        if (templates == null || templates.isEmpty) continue;
        _templates[id] = templates;
        _people[id] = Person(id, item['name'] as String,
            DateTime.fromMillisecondsSinceEpoch(item['enrolledAt'] as int), templates.length,
            File('${_dir.path}/$id.jpg'));
      }
    } on Object {
      // Corrupt, or saved by a different recognition model: start over.
      _people.clear();
      _templates.clear();
    }
  }

  Future<void> _save() async {
    await _dir.create(recursive: true);
    final people = [
      for (final p in _people.values)
        {
          'id': p.id,
          'name': p.name,
          'enrolledAt': p.enrolledAt.millisecondsSinceEpoch,
          'photos': p.photoCount,
        },
    ];
    await _write(File('${_dir.path}/templates.bin'), _writeTemplates());
    await _write(File('${_dir.path}/people.json'), utf8.encode(jsonEncode(people)));
  }

  Uint8List _writeTemplates() {
    final out = BytesBuilder();
    void u32(int v) => out.add((ByteData(4)..setUint32(0, v)).buffer.asUint8List());
    u32(_magic);
    u32(_version);
    u32(_templates.length);
    for (final entry in _templates.entries) {
      final id = utf8.encode(entry.key);
      u32(id.length);
      out.add(id);
      u32(entry.value.length);
      for (final t in entry.value) {
        u32(t.bytes.length);
        out.add(t.bytes);
      }
    }
    return out.takeBytes();
  }

  /// Throws for a damaged file or templates from a different recognition model.
  static Map<String, List<FaceTemplate>> _readTemplates(Uint8List data) {
    final view = ByteData.sublistView(data);
    var at = 0;
    int u32() {
      final v = view.getUint32(at);
      at += 4;
      return v;
    }

    if (u32() != _magic || u32() != _version) throw const FormatException('Unknown file.');
    final result = <String, List<FaceTemplate>>{};
    final people = u32();
    for (var i = 0; i < people; i++) {
      final idLength = u32();
      final id = utf8.decode(data.sublist(at, at + idLength));
      at += idLength;
      final count = u32();
      if (count > 10000) throw const FormatException('Corrupt file.');
      final list = <FaceTemplate>[];
      for (var j = 0; j < count; j++) {
        final length = u32();
        list.add(FaceTemplate.fromBytes(data.sublist(at, at + length)));
        at += length;
      }
      result[id] = list;
    }
    return result;
  }

  /// Writes through a temporary file so a crash never leaves a half-written file.
  static Future<void> _write(File file, List<int> bytes) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }

  static String _newId() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }
}
