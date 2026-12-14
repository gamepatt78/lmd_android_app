import 'package:flutter/material.dart';

/// Endless lists: loads page after page from the API ({items, next, total}) as you scroll.
class Paged extends ChangeNotifier {
  Paged(this.loader);
  final Future<dynamic> Function(int offset) loader;
  final List<Map<String, dynamic>> items = [];
  int? next = 0;
  int total = 0;
  bool busy = false;
  String? error;
  Map<String, dynamic> extra = {};

  int _generation = 0;
  bool get done => next == null;
  Future<void> reset() async {
    _generation++;
    busy = false;
    extra = {};
    items.clear();
    next = 0;
    total = 0;
    error = null;
    notifyListeners();
    await more();
  }

  Future<void> more() async {
    if (busy || next == null) return;
    final generation = _generation;
    busy = true;
    notifyListeners();
    try {
      final r = await loader(next!) as Map;
      if (generation != _generation) return;
      extra = Map<String, dynamic>.from(r)..remove('items');
      items.addAll(((r['items'] as List?) ?? [])
          .cast<Map>()
          .map((e) => Map<String, dynamic>.from(e)));
      next = r['next'] as int?;
      total = (r['total'] as int?) ?? items.length;
    } catch (e) {
      if (generation != _generation) return;
      error = '$e';
      next = null;
    }
    busy = false;
    notifyListeners();
  }

  /// Call from a scroll listener: loads more near the end.
  void onScroll(ScrollController c) {
    if (c.hasClients && c.position.pixels > c.position.maxScrollExtent - 600)
      more();
  }
}
