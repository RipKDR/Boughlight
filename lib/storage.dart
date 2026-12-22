import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'scene.dart';
import 'storage_native.dart'
    if (dart.library.js_interop) 'storage_web.dart'
    as disk;

const albumLimit = 12, recentLimit = 6;

enum SaveState { saved, saving, failed }

typedef SaveStudio = Future<void> Function(String, {required bool rotate});

class Editor extends ChangeNotifier {
  Editor(
    this._scene, {
    List<Scene> saved = const [],
    this.save = disk.writeStudio,
  }) : _saved = List.of(saved);
  final SaveStudio save;
  Scene _scene;
  Scene get scene => _scene;
  final List<Scene> _saved;
  List<Scene> get saved => List.unmodifiable(_saved);
  // Designs set aside automatically when a new one takes over the easel.
  final List<Scene> _recent = [];
  List<Scene> get recent => List.unmodifiable(_recent);
  // True until this device has a studio file of its own.
  bool fresh = false;
  // Counts wholesale scene changes, so the preview can cross-fade between them.
  int chapter = 0;
  bool _touched = false;
  final status = ValueNotifier(SaveState.saved);
  void _tellStatus(SaveState next) {
    if (!_disposed) status.value = next;
  }

  final List<Scene> _undo = [], _redo = [];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  Scene? _starting;
  String? notice;
  bool _dirty = false, _disposed = false, _rotate = true;
  bool saveFailed = false;
  String saveMessage = 'Not saved. Check free space.';
  Future<void>? _flight;
  static Future<Editor> open({
    Future<String?> Function(bool) read = disk.readStudio,
    SaveStudio save = disk.writeStudio,
  }) async {
    var damaged = false;
    for (final backup in [false, true]) {
      try {
        final raw = await read(backup);
        if (raw == null) continue;
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final copies = map['saved'] as List;
        if (map['schema'] != 1 || copies.length > albumLimit) {
          throw const FormatException('Unknown studio file');
        }
        final editor = Editor(
          Scene.decode(map['working']),
          saved: copies.map((e) => Scene.decode(e as String)).toList(),
          save: save,
        );
        for (final code in (map['recent'] ?? const []) as List) {
          if (editor._recent.length == recentLimit) break;
          try {
            editor._recent.add(Scene.decode(code as String));
          } catch (_) {
            // A damaged recent design never blocks the studio from opening.
          }
        }
        final working = editor._scene.encode();
        editor._touched = [
          ...presets,
          ...editor._saved,
        ].every((s) => s.encode() != working);
        if (backup) {
          editor._rotate = false;
          editor.notice = 'Restored the last good save.';
        }
        return editor;
      } catch (_) {
        damaged = true;
      }
    }
    final editor = Editor(presets.first, save: save)..fresh = !damaged;
    if (damaged) {
      editor._rotate = false;
      editor.notice =
          'Could not open your studio. Invalid files are kept separate.';
    }
    return editor;
  }

  void begin() {
    _starting ??= _scene;
  }

  void preview(Scene next) {
    begin();
    _scene = next;
    notifyListeners();
  }

  void end() {
    final before = _starting;
    _starting = null;
    if (before == null || identical(before, _scene)) return;
    _touched = true;
    _undo.add(before);
    if (_undo.length > 48) _undo.removeAt(0);
    _redo.clear();
    _changed();
  }

  void cancel() {
    if (_starting != null) {
      _scene = _starting!;
      _starting = null;
      notifyListeners();
    }
  }

  void apply(Scene next) {
    begin();
    _scene = next;
    end();
  }

  // A new design takes the easel; whatever was being worked on is set aside.
  void start(Scene next) {
    end();
    if (_touched) _remember(_scene);
    chapter++;
    apply(next);
    _touched = false;
  }

  void _remember(Scene scene) {
    final code = scene.encode();
    if (_saved.any((s) => s.encode() == code)) return;
    _recent
      ..removeWhere((s) => s.encode() == code)
      ..insert(0, scene);
    if (_recent.length > recentLimit) _recent.removeLast();
  }

  void dropRecent(int index) {
    _recent.removeAt(index);
    _changed();
  }

  void undo() {
    end();
    if (canUndo) {
      _redo.add(_scene);
      _scene = _undo.removeLast();
      _changed();
    }
  }

  void redo() {
    end();
    if (canRedo) {
      _undo.add(_scene);
      _scene = _redo.removeLast();
      _changed();
    }
  }

  void keep(String name) {
    if (_saved.length >= albumLimit) {
      throw const FormatException(
        'Remove a saved scene before adding another.',
      );
    }
    final safe = name.trim();
    if (safe.isEmpty ||
        safe.length > 80 ||
        safe.contains(RegExp(r'[\x00-\x1f]'))) {
      throw const FormatException('Give your scene a short name.');
    }
    final copy = _scene.copy(name: safe);
    _saved.insert(0, copy);
    _scene = copy;
    _changed();
  }

  void forget(int index) {
    _saved.removeAt(index);
    _changed();
  }

  void _changed() {
    _dirty = true;
    fresh = false;
    _tellStatus(SaveState.saving);
    notifyListeners();
    unawaited(flush());
  }

  Future<void> flush() {
    if (_flight != null) return _flight!;
    if (!_dirty) return Future.value();
    return _flight = _writeUntilClean().whenComplete(() {
      _flight = null;
    });
  }

  Future<void> _writeUntilClean() async {
    while (_dirty) {
      _dirty = false;
      try {
        // A gesture still in flight must not replace the last completed edit.
        final value = jsonEncode({
          'schema': 1,
          'working': (_starting ?? _scene).encode(),
          'saved': [for (final s in _saved) s.encode()],
          'recent': _recentCodes(),
        });
        await save(value, rotate: _rotate);
        _rotate = true;
        if (saveFailed) {
          saveFailed = false;
          if (!_disposed) notifyListeners();
        }
      } catch (e) {
        _dirty = true;
        saveFailed = true;
        _tellStatus(SaveState.failed);
        saveMessage = e is disk.StudioConflict
            ? 'Newer changes are open in another tab. Copy your scene code, then reload.'
            : 'Not saved. Check free space.';
        if (!_disposed) notifyListeners();
        return;
      }
    }
    _tellStatus(SaveState.saved);
  }

  // Browsers allow about 5 MB in total. Recents give way before real work does.
  List<String> _recentCodes() {
    final codes = <String>[];
    var room = 900000;
    for (final s in _recent) {
      final code = s.encode();
      if (code.length > room) continue;
      room -= code.length;
      codes.add(code);
    }
    return codes;
  }

  @override
  void dispose() {
    _disposed = true;
    status.dispose();
    super.dispose();
  }
}
