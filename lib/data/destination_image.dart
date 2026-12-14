import 'dart:collection';
import 'dart:async';

class DestinationImageData {
  static String idFor(String name, String? placeId) {
    final explicit = placeId?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final slug = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return 'city:IN:$slug';
  }

  static String cacheKey(
    String name,
    String? placeId,
    double? lat,
    double? lng,
  ) {
    final latKey = lat == null ? '-' : lat.toStringAsFixed(3);
    final lngKey = lng == null ? '-' : lng.toStringAsFixed(3);
    return '${idFor(name, placeId)}|$latKey|$lngKey';
  }

  static String? validImageUrl(dynamic value) {
    if (value is String) {
      final u = value.trim();
      if (u.isEmpty) return null;
      final uri = Uri.tryParse(u);
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty) {
        return u;
      }
      return null;
    }
    if (value is List) {
      for (final item in value) {
        final u = validImageUrl(item);
        if (u != null) return u;
      }
      return null;
    }
    if (value is Map) {
      for (final key in const [
        'url',
        'image',
        'imageUrl',
        'thumbnail',
        'src',
        'path',
      ]) {
        if (value.containsKey(key)) {
          final u = validImageUrl(value[key]);
          if (u != null) return u;
        }
      }
    }
    return null;
  }

  static String? firstHotelFirstValidImage(dynamic response) {
    if (response is! Map || response['items'] is! List) return null;
    final items = response['items'] as List;
    if (items.isEmpty || items.first is! Map) return null;
    final hotel = items.first as Map;
    for (final key in const [
      'photo',
      'image',
      'imageUrl',
      'thumbnail',
      'images',
    ]) {
      if (hotel.containsKey(key)) {
        final u = validImageUrl(hotel[key]);
        if (u != null) return u;
      }
    }
    return null;
  }
}

class DestinationImageCache {
  DestinationImageCache({
    this.successTtl = const Duration(minutes: 30),
    this.failureTtl = const Duration(minutes: 2),
    this.maxConcurrentRequests = 4,
  });

  final Duration successTtl;
  final Duration failureTtl;
  final int maxConcurrentRequests;

  final Map<String, String?> _values = <String, String?>{};
  final Map<String, DateTime> _expires = <String, DateTime>{};
  final Map<String, Future<String?>> _inFlight = <String, Future<String?>>{};
  final Queue<Future<void> Function()> _queue =
      Queue<Future<void> Function()>();
  int _active = 0;

  String? get(String key) {
    final expires = _expires[key];
    if (expires == null || DateTime.now().isAfter(expires)) {
      _values.remove(key);
      _expires.remove(key);
      return null;
    }
    return _values[key];
  }

  bool contains(String key) =>
      _expires[key] != null && get(key) != null || _expires.containsKey(key);

  Future<String?> load(String key, Future<dynamic> Function() search) {
    if (contains(key)) return Future<String?>.value(get(key));
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _runQueued(() async {
      try {
        final response = await search();
        final url = DestinationImageData.firstHotelFirstValidImage(response);
        _values[key] = url;
        _expires[key] = DateTime.now().add(
          url == null ? failureTtl : successTtl,
        );
        return url;
      } catch (_) {
        _values[key] = null;
        _expires[key] = DateTime.now().add(failureTtl);
        return null;
      } finally {
        _inFlight.remove(key);
      }
    });
    _inFlight[key] = future;
    return future;
  }

  void clear() {
    _values.clear();
    _expires.clear();
  }

  Future<T> _runQueued<T>(Future<T> Function() action) {
    if (_active < maxConcurrentRequests) {
      _active++;
      return action().whenComplete(_release);
    }
    final completer = Completer<T>();
    _queue.add(() async {
      _active++;
      try {
        final value = await action();
        completer.complete(value);
      } catch (error) {
        completer.completeError(error);
      } finally {
        _release();
      }
    });
    return completer.future;
  }

  void _release() {
    _active--;
    if (_queue.isNotEmpty) {
      final next = _queue.removeFirst();
      next();
    }
  }
}
