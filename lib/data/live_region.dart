// Live area of Last Minutes Deal: Mumbai, Pune and 62 places around them (same list as the back end data/liveRegion.js).
// Used by the app as a second blocker: nothing outside this area is shown or opened, even if an older back end sends it.
import 'dart:math' as math;

class LivePlace {
  const LivePlace(this.name, this.lat, this.lng, this.radiusKm, this.tier);
  final String name;
  final double lat, lng, radiusKm;
  final int tier;
}

const livePlaces = <LivePlace>[
  LivePlace('Mumbai', 19.076, 72.8777, 45.0, 1),
  LivePlace('Pune', 18.5204, 73.8567, 35.0, 1),
  LivePlace('Navi Mumbai', 19.033, 73.0297, 20.0, 1),
  LivePlace('Thane', 19.2183, 72.9781, 20.0, 1),
  LivePlace('Panvel', 18.9894, 73.1175, 15.0, 1),
  LivePlace('Kalyan', 19.2437, 73.1355, 15.0, 1),
  LivePlace('Mira-Bhayandar', 19.2952, 72.8544, 10.0, 1),
  LivePlace('Vasai-Virar', 19.4559, 72.8114, 18.0, 1),
  LivePlace('Pimpri-Chinchwad', 18.6298, 73.7997, 18.0, 1),
  LivePlace('Chakan', 18.7606, 73.8636, 12.0, 1),
  LivePlace('Ranjangaon', 18.7556, 74.2448, 10.0, 1),
  LivePlace('Kurkumbh', 18.4035, 74.5181, 8.0, 1),
  LivePlace('Aurangabad', 19.8762, 75.3433, 22.0, 2),
  LivePlace('Lonavala', 18.7546, 73.4062, 15.0, 2),
  LivePlace('Khandala', 18.759, 73.374, 8.0, 2),
  LivePlace('Mahabaleshwar', 17.9237, 73.6586, 18.0, 2),
  LivePlace('Panchgani', 17.925, 73.799, 10.0, 2),
  LivePlace('Karjat', 18.9107, 73.3236, 18.0, 2),
  LivePlace('Matheran', 18.9866, 73.2707, 8.0, 2),
  LivePlace('Alibaug', 18.6414, 72.8722, 18.0, 2),
  LivePlace('Khopoli', 18.7865, 73.345, 10.0, 2),
  LivePlace('Igatpuri', 19.6956, 73.5626, 15.0, 2),
  LivePlace('Nashik', 19.9975, 73.7898, 25.0, 2),
  LivePlace('Kolhapur', 16.705, 74.2433, 22.0, 2),
  LivePlace('Panhala', 16.812, 74.11, 8.0, 2),
  LivePlace('Trimbakeshwar', 19.9322, 73.5307, 10.0, 2),
  LivePlace('Shirdi', 19.7645, 74.4762, 15.0, 2),
  LivePlace('Ahmednagar', 19.0952, 74.7496, 18.0, 2),
  LivePlace('Solapur', 17.6599, 75.9064, 20.0, 2),
  LivePlace('Pandharpur', 17.6746, 75.3237, 10.0, 2),
  LivePlace('Sangli', 16.8524, 74.5815, 15.0, 2),
  LivePlace('Baramati', 18.1515, 74.5777, 15.0, 2),
  LivePlace('Lonar', 19.9809, 76.5096, 8.0, 2),
  LivePlace('Junnar', 19.2, 73.875, 12.0, 3),
  LivePlace('Shivneri Fort', 19.199, 73.858, 5.0, 3),
  LivePlace('Ellora', 20.0268, 75.178, 10.0, 3),
  LivePlace('Ajanta', 20.5519, 75.7033, 10.0, 3),
  LivePlace('Pawna Lake', 18.669, 73.492, 12.0, 3),
  LivePlace('Kamshet', 18.76, 73.552, 10.0, 3),
  LivePlace('Mulshi', 18.513, 73.515, 12.0, 3),
  LivePlace('Lavasa', 18.4093, 73.5068, 10.0, 3),
  LivePlace('Tamhini Ghat', 18.47, 73.43, 10.0, 3),
  LivePlace('Rajmachi', 18.827, 73.404, 6.0, 3),
  LivePlace('Malshej Ghat', 19.3456, 73.77, 10.0, 3),
  LivePlace('Bhandardara', 19.5486, 73.769, 12.0, 3),
  LivePlace('Bhimashankar', 19.0719, 73.5356, 10.0, 3),
  LivePlace('Wai', 17.9524, 73.8907, 10.0, 3),
  LivePlace('Satara', 17.6805, 74.0183, 18.0, 3),
  LivePlace('Kolad', 18.43, 73.24, 12.0, 3),
  LivePlace('Kihim', 18.721, 72.873, 5.0, 4),
  LivePlace('Mandwa', 18.803, 72.881, 5.0, 4),
  LivePlace('Kashid', 18.437, 72.905, 8.0, 4),
  LivePlace('Murud-Janjira', 18.328, 72.965, 10.0, 4),
  LivePlace('Diveagar', 18.173, 72.993, 8.0, 4),
  LivePlace('Shrivardhan', 18.045, 73.015, 10.0, 4),
  LivePlace('Harihareshwar', 17.996, 73.028, 8.0, 4),
  LivePlace('Dapoli', 17.7586, 73.1858, 18.0, 4),
  LivePlace('Harnai', 17.81, 73.095, 6.0, 4),
  LivePlace('Guhagar', 17.484, 73.194, 10.0, 4),
  LivePlace('Ganpatipule', 17.142, 73.265, 10.0, 4),
  LivePlace('Ratnagiri', 16.9902, 73.312, 18.0, 4),
  LivePlace('Dahanu', 19.971, 72.733, 12.0, 4),
  LivePlace('Tarkarli', 16.0316, 73.4725, 8.0, 4),
  LivePlace('Malvan', 16.0596, 73.4687, 10.0, 4),
];

double _km(double aLat, double aLng, double bLat, double bLng) {
  const r = 6371.0, d = math.pi / 180;
  final x = math.sin((bLat - aLat) * d / 2),
      y = math.sin((bLng - aLng) * d / 2);
  final h = x * x + math.cos(aLat * d) * math.cos(bLat * d) * y * y;
  return 2 * r * math.asin(math.min(1.0, math.sqrt(h)));
}

double? _num(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

/// True when the point is inside Mumbai, Pune or one of the live places. Unknown points count as outside.
bool inLiveRegion(dynamic lat, dynamic lng) {
  final a = _num(lat), b = _num(lng);
  if (a == null ||
      b == null ||
      !a.isFinite ||
      !b.isFinite ||
      a.abs() > 90 ||
      b.abs() > 180) return false;
  return livePlaces.take(2).any((p) => _km(a, b, p.lat, p.lng) <= 200);
}

/// A stay, city or point (map with lat/lng) inside the live area. Items without coordinates are kept only when their
/// name or city is a live place.
final _liveNames = {
  for (final p in livePlaces)
    if (inLiveRegion(p.lat, p.lng)) p.name.toLowerCase()
};
bool isLive(dynamic x) {
  if (x is! Map) return false;
  final lat = x['lat'] ?? x['latitude'], lng = x['lng'] ?? x['longitude'];
  if (_num(lat) != null && _num(lng) != null) return inLiveRegion(lat, lng);
  return _liveNames.contains('${x['name'] ?? ''}'.trim().toLowerCase()) ||
      _liveNames.contains('${x['city'] ?? ''}'.trim().toLowerCase());
}

/// Nearest hub (Mumbai or Pune) for a guest outside the live area: the app then shows that hub's stays.
LivePlace nearestHub(dynamic lat, dynamic lng) {
  final hubs =
      livePlaces.where((p) => p.name == 'Mumbai' || p.name == 'Pune').toList();
  final a = _num(lat), b = _num(lng);
  if (a == null || b == null) return hubs.last;
  hubs.sort(
      (x, y) => _km(a, b, x.lat, x.lng).compareTo(_km(a, b, y.lat, y.lng)));
  return hubs.first;
}

/// Keeps only live items in an API answer: a list, or a map with "items".
dynamic onlyLive(dynamic r) {
  if (r is List) return r.where(isLive).toList();
  if (r is Map && r['items'] is List) {
    final items = (r['items'] as List).where(isLive).toList();
    return {...r, 'items': items};
  }
  return r;
}

const liveNote =
    'We are live in Mumbai, Pune and the getaways around them. More cities are coming soon.';
