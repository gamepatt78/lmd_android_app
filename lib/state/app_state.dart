import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/format.dart';
import '../data/api.dart';

/// Everything the app remembers on the device: location, dates, rooms and guests, currency, language, wishlist, login,
/// and the booking in progress. Same fields as the website store, so the back end sees the same parameters.
class AppState extends ChangeNotifier {
  static const _key = 'lmd.state.v1';
  static const _secureKey = 'lmd.auth.token';
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(migrateWithBackup: true, resetOnError: false),
  );

  Map<String, dynamic>? point; // {lat, lng}
  Map<String, dynamic>? where; // {area, city, country, countryCode}
  late String checkin, checkout;
  List<Map<String, dynamic>> rooms = [
    {'adults': 2, 'children': <int>[]}
  ];
  bool pet = false;
  String currency = 'INR';
  String lang = 'en';
  Set<String> favs = {};
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic>?
      pending; // booking in progress: hotel, room, rate, guest, prebook
  Map<String, dynamic>?
      last; // last search {place, lat, lng} for "Continue your search"
  bool ready = false;
  bool locTried = false; // true once GPS / IP lookup has finished (not saved)

  AppState() {
    _defaults();
  }

  void _defaults() {
    final now = DateTime.now();
    checkin = iso(now);
    checkout = iso(now.add(const Duration(days: 1)));
    final loc = ui.PlatformDispatcher.instance.locale;
    currency =
        'INR'; // prices in rupees, same as the website (_regionCur kept for later)
    lang = loc.languageCode;
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    token = await _secureStorage.read(key: _secureKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        point = (j['point'] as Map?)?.cast<String, dynamic>();
        where = (j['where'] as Map?)?.cast<String, dynamic>();
        if (where != null && where!['lat'] != null && where!['lng'] != null) {
          point = {
            'lat': where!['lat'],
            'lng': where!['lng'],
          };
        } else if (where != null) {
          const hubs = <String, Map<String, dynamic>>{
            'Mumbai': {'lat': 19.076, 'lng': 72.8777},
            'Pune': {'lat': 18.5204, 'lng': 73.8567},
            'Navi Mumbai': {'lat': 19.033, 'lng': 73.0297},
            'Thane': {'lat': 19.2183, 'lng': 72.9781},
          };
          final city = where!['city']?.toString();
          if (city != null && hubs.containsKey(city)) {
            point = hubs[city];
            where = {...where!, 'lat': point!['lat'], 'lng': point!['lng']};
          }
        }
        if ((j['checkin'] ?? '').compareTo(todayIso()) >= 0) {
          checkin = j['checkin'];
          checkout = j['checkout'];
        }
        rooms = ((j['rooms'] as List?) ?? rooms)
            .map<Map<String, dynamic>>((r) => {
                  'adults': r['adults'] ?? 2,
                  'children': List<int>.from(r['children'] ?? [])
                })
            .toList();
        pet = j['pet'] ?? false;
        currency = 'INR';
        lang = j['lang'] ?? lang;
        favs = Set<String>.from(j['favs'] ?? []);
        if (token == null && j['token'] != null) {
          token = j['token']?.toString();
          if (token != null) {
            await _secureStorage.write(key: _secureKey, value: token);
          }
        }
        user = (j['user'] as Map?)?.cast<String, dynamic>()?..remove('token');
        pending = (j['pending'] as Map?)?.cast<String, dynamic>();
        last = (j['last'] as Map?)?.cast<String, dynamic>();
      } catch (_) {}
    }
    if (raw != null) await _save();
    Fx.to = currency;
    ready = true;
    notifyListeners();
    if (token != null) await syncSaved();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    if (token == null) {
      await _secureStorage.delete(key: _secureKey);
    } else {
      await _secureStorage.write(key: _secureKey, value: token);
    }
    await p.setString(
        _key,
        jsonEncode({
          'point': point,
          'where': where,
          'checkin': checkin,
          'checkout': checkout,
          'rooms': rooms,
          'pet': pet,
          'currency': currency,
          'lang': lang,
          'favs': favs.toList(),
          'token': null,
          'user': user,
          'pending': pending,
          'last': last
        }));
  }

  /// Change anything, then save and redraw: state.update((s) => s.currency = 'USD');
  void update(void Function(AppState s) fn) {
    fn(this);
    Fx.to = currency;
    _save();
    notifyListeners();
  }

  int get nights =>
      parseIso(checkout).difference(parseIso(checkin)).inDays.clamp(1, 365);
  int get adults => rooms.fold(0, (n, r) => n + (r['adults'] as int));
  int get children =>
      rooms.fold(0, (n, r) => n + (r['children'] as List).length);
  String get guestsLabel =>
      '${rooms.length} room${rooms.length > 1 ? 's' : ''} · $adults adult${adults > 1 ? 's' : ''}${children > 0 ? ' · $children child${children > 1 ? 'ren' : ''}' : ''}';
  bool toggleFav(String id) {
    final on = !favs.contains(id);
    update((s) => on ? s.favs.add(id) : s.favs.remove(id));
    if (token != null)
      api
          .putSaved(favs.toList())
          .catchError((_) => null); // same wishlist on the website
    return on;
  }

  /// Wishlist on the account (GET/PUT /app/me/saved): merges the hearts on this phone with the account's list.
  Future<void> syncSaved() async {
    if (token == null) return;
    final session = token;
    try {
      final r = await api.saved();
      if (token != session) return;
      final server = (((r is Map ? r['ids'] : null) as List?) ?? [])
          .map((e) => '$e')
          .toList();
      update((s) => s.favs = server.toSet());
    } catch (_) {}
  }

  /// Parameters sent with every API call (same as the website).
  Map<String, String> query() => {
        'currency': currency, 'lang': lang, 'checkin': checkin,
        'checkout': checkout,
        'occupancies': jsonEncode(rooms
            .map((r) => {'adults': r['adults'], 'children': r['children']})
            .toList()),
        // Outside the live area the guest sees the nearest hub (Mumbai or Pune), like the back end.
        if (point != null) 'lat': '${point!['lat']}',
        if (point != null) 'lng': '${point!['lng']}',
      };

  /// Context sent to Triplanner.
  Map<String, dynamic> context() => {
        'point': point,
        'where': where,
        'dates': {'checkin': checkin, 'checkout': checkout},
        'rooms': rooms,
        'currency': currency,
        'lang': lang
      };
}
