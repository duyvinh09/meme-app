import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps resolved RGB collisions stable on this installation.
class AvatarColorStore {
  AvatarColorStore(this._preferences) {
    for (final entry in _preferences.getStringList(_key) ?? const <String>[]) {
      final separator = entry.lastIndexOf(':');
      if (separator < 0) continue;
      final rgb = int.tryParse(entry.substring(separator + 1));
      if (rgb == null || rgb < 0 || rgb > _mask || !_used.add(rgb)) continue;
      _assigned[entry.substring(0, separator)] = rgb;
    }
  }

  static AvatarColorStore? current;
  static const _key = 'accountAvatarColors';
  static const _mask = 0xffffff;
  final SharedPreferences _preferences;
  final _assigned = <String, int>{};
  final _used = <int>{};
  bool _saving = false;

  static int _hash(String id) {
    var value = 0x811c9dc5;
    for (final unit in id.codeUnits) {
      value = ((value ^ unit) * 0x1000193) & 0xffffffff;
    }
    return value;
  }

  static Color background(String id) =>
      Color(0xff000000 | (current?._assign(id) ?? (_hash(id) & _mask)));

  static Color foreground(Color background) =>
      background.computeLuminance() > 0.179 ? Colors.black : Colors.white;

  int _assign(String id) {
    return _assigned.putIfAbsent(id, () {
      final hash = _hash(id);
      var color = hash & _mask;
      final step = (hash >> 16) | 1;
      while (!_used.add(color)) {
        color = (color + step) & _mask;
      }
      if (!_saving) {
        _saving = true;
        scheduleMicrotask(() async {
          _saving = false;
          try {
            await _preferences.setStringList(
              _key,
              _assigned.entries
                  .map((entry) => '${entry.key}:${entry.value}')
                  .toList(),
            );
          } catch (error) {
            debugPrint('Could not persist avatar colors: $error');
          }
        });
      }
      return color;
    });
  }
}
