import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/editing_session.dart';

class DraftService {
  static const _key = 'loop_drafts';

  Future<List<EditingSession>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => EditingSession.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(EditingSession session) async {
    final prefs = await SharedPreferences.getInstance();
    final drafts = await loadAll();
    final idx = drafts.indexWhere((d) => d.id == session.id);
    if (idx >= 0) {
      drafts[idx] = session;
    } else {
      drafts.add(session);
    }
    await prefs.setString(_key, jsonEncode(drafts.map((d) => d.toJson()).toList()));
  }

  Future<void> delete(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final drafts = await loadAll();
    drafts.removeWhere((d) => d.id == id);
    await prefs.setString(_key, jsonEncode(drafts.map((d) => d.toJson()).toList()));
  }
}
