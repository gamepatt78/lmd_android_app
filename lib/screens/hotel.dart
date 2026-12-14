import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app/config.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../services/format.dart';
import '../state/app_state.dart';
import '../widgets/coming_soon.dart';
import '../widgets/live_map.dart';
import '../widgets/ui.dart' show FavButton, Photo;
import '../widgets/v2.dart';

/// Hotel page – same as the app preview link (website HotelV2):
/// big photo + 4 thumbnails · title card (breadcrumb, name, type, green rating, location + Map, Check-in guaranteed, Climate impact) ·
/// Your last minute impact · Popular facilities · dates and guests · section tabs · Rooms (filters, room cards with rates) ·
/// About · Amenities · Location (map, address, nearby, Directions, Call) · House rules · FAQ · Explore more ·
/// ending · bottom bar "price / night · True last minute price · All inclusive · Select room".

/// Start a booking: remember hotel, room and rate, then open checkout.
void startBooking(BuildContext context, Map h, Map room, Map rate) {
  final s = context.read<AppState>();
  s.update((s) => s.pending = {
        'hotel': {
          'hotelId': h['hotelId'],
          'name': h['name'],
          'area': h['area'],
          'city': h['city'],
          'photo': h['photo'],
          'checkIn': h['checkIn'],
          'lat': h['lat'],
          'lng': h['lng']
        },
        'room': {'roomId': room['roomId'], 'name': room['name']},
        'rate': Map<String, dynamic>.from(rate),
        'roomCount': s.rooms.length,
        'occupancies': s.rooms,
      });
  context.push('/checkout');
}

/// "air-conditioning" → "Air conditioning", "wi fi" → "WiFi".
String nice(dynamic t) {
  final x = cleanText(t).replaceAll(RegExp(r'[-_]+'), ' ').trim().toLowerCase();
  if (x.isEmpty) return '';
  return (x[0].toUpperCase() + x.substring(1))
      .replaceAll(RegExp(r'\bwi ?fi\b', caseSensitive: false), 'WiFi')
      .replaceAll(RegExp(r'\btv\b'), 'TV');
}

/// Removes HTML tags and "null"/"unspecified".
String cleanText(dynamic v) {
  if (v == null || v is Map) return '';
  if (v is List) return v.map(cleanText).where((x) => x.isNotEmpty).join(' ');
  final t = '$v'
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return t == 'null' || t.toLowerCase() == 'unspecified' ? '' : t;
}

String titleCase(String s) => s
    .split(' ')
    .map((w) =>
        w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase())
    .join(' ');

/// Facility → (icon, tone).
(IconData, String) facIcon(String f) {
  final l = f.toLowerCase();
  if (RegExp(r'wi-?fi|internet').hasMatch(l))
    return (Icons.wifi_rounded, 'blue');
  if (RegExp(r'air.?condition|\bac\b').hasMatch(l))
    return (Icons.ac_unit_rounded, 'teal');
  if (l.contains('parking')) return (Icons.directions_car_outlined, 'grey');
  if (RegExp(r'restaurant|breakfast|food|dining').hasMatch(l))
    return (Icons.restaurant_rounded, 'orange');
  if (RegExp(r'lift|elevator').hasMatch(l))
    return (Icons.apartment_rounded, 'grey');
  if (RegExp(r'reception|front desk|24').hasMatch(l))
    return (Icons.schedule_rounded, 'blue');
  if (l.contains('pool')) return (Icons.pool_rounded, 'blue');
  if (RegExp(r'gym|fitness').hasMatch(l))
    return (Icons.fitness_center_rounded, 'purple');
  if (l.contains('smok')) return (Icons.smoke_free_rounded, 'grey');
  if (l.contains('pet')) return (Icons.pets_outlined, 'red');
  if (RegExp(r'security|safe').hasMatch(l))
    return (Icons.verified_user_outlined, 'green');
  if (RegExp(r'power|backup').hasMatch(l))
    return (Icons.bolt_rounded, 'orange');
  if (l.contains('tv')) return (Icons.tv_rounded, 'purple');
  return (Icons.check_rounded, 'green');
}

IconData nearIcon(String? t) => switch (t) {
      'train' => Icons.train_outlined,
      'plane' => Icons.flight_rounded,
      'monument' => Icons.account_balance_outlined,
      'hospital' => Icons.local_hospital_outlined,
      'food' => Icons.restaurant_rounded,
      _ => Icons.location_on_outlined
    };

/// "2026-12-11T12:00" → "11 Dec, 12:00 pm".
String dateTimeText(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}');
  return d == null ? '' : DateFormat('d MMM, h:mm a').format(d.toLocal());
}

class HotelScreen extends StatefulWidget {
  const HotelScreen({super.key, required this.id});
  final String id;
  @override
  State<HotelScreen> createState() => _HotelScreenState();
}

class _HotelScreenState extends State<HotelScreen> {
  static const rateFilters = [
    ('all', 'All', null, null),
    ('bf', 'Breakfast', Icons.restaurant_rounded, 'orange'),
    ('free', 'Free cancellation', Icons.check_rounded, 'green'),
    ('nr', 'Non-refundable', Icons.close_rounded, 'red')
  ];
  Map? h;
  String? err;
  List? rooms;
  String rf = 'all', tab = 'rooms', _key = '';
  bool more = false, about = false;
  final scroll = ScrollController();
  final keys = {
    for (final k in ['rooms', 'about', 'amenities', 'location', 'policies'])
      k: GlobalKey()
  };

  @override
  void initState() {
    super.initState();
    _loadHotel();
    scroll.addListener(_onScroll);
  }

  Future<void> _loadHotel() async {
    if (mounted)
      setState(() {
        err = null;
        h = null;
      });
    try {
      final r = await api.hotel(widget.id);
      if (r is! Map) throw ApiError('Invalid hotel response');
      if (mounted)
        setState(() => h = {
              ...r,
              'lat': r['lat'] ?? r['latitude'] ?? _geoCoord(r, 1),
              'lng': r['lng'] ?? r['longitude'] ?? _geoCoord(r, 0)
            });
    } catch (e) {
      if (mounted)
        setState(() =>
            err = e is ApiError && e.code == 'OUT_OF_REGION' ? 'region' : '$e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    final k = '${s.currency}|${s.checkin}|${s.checkout}|${s.rooms}';
    if (k != _key) {
      _key = k;
      _rates();
    }
  }

  int _rateGeneration = 0;
  bool rateError = false;
  void _rates() async {
    final generation = ++_rateGeneration;
    setState(() {
      rooms = null;
      rateError = false;
    });
    try {
      final r = await api.rates(widget.id);
      if (mounted && generation == _rateGeneration)
        setState(() => rooms = r['rooms'] as List);
    } catch (_) {
      if (mounted && generation == _rateGeneration)
        setState(() => rateError = true);
    }
  }

  /// Highlight the tab of the section on screen.
  void _onScroll() {
    var k = 'rooms';
    for (final e in keys.entries) {
      final b = e.value.currentContext?.findRenderObject() as RenderBox?;
      if (b != null && b.attached && b.localToGlobal(Offset.zero).dy < 160)
        k = e.key;
    }
    if (k != tab) setState(() => tab = k);
  }

  void _go(String k) {
    final c = keys[k]?.currentContext;
    if (c != null)
      Scrollable.ensureVisible(c,
          duration: const Duration(milliseconds: 400), alignment: .02);
  }

  bool _match(Map r, String f) =>
      f == 'all' ||
      (f == 'free' && r['refundable'] == true) ||
      (f == 'nr' && r['refundable'] != true) ||
      (f == 'bf' &&
          RegExp('breakfast|board|meal', caseSensitive: false)
              .hasMatch('${r['boardName'] ?? ''} ${r['name'] ?? ''}'));

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (err != null || (h == null && err == null)) {
      return Scaffold(
          backgroundColor: V2.page,
          body: SafeArea(
              child: err != null
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                                err == 'region'
                                    ? 'Not live here yet'
                                    : 'We couldn’t open this stay',
                                style: lato(size: 18, weight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text(
                                err == 'region'
                                    ? 'We are live in Mumbai, Pune and the getaways around them. More cities are coming soon.'
                                    : 'Please check your internet and try again.',
                                textAlign: TextAlign.center,
                                style: v2sub(13.5)),
                            const SizedBox(height: 14),
                            if (err != 'region')
                              TextButton(
                                  onPressed: _loadHotel,
                                  child: const Text('Retry hotel details')),
                            FilledButton(
                                style: FilledButton.styleFrom(
                                    backgroundColor: V2.red),
                                onPressed: () => context.canPop()
                                    ? context.pop()
                                    : context.go('/'),
                                child: const Text('Go back')),
                          ]))
                  : const Padding(
                      padding: EdgeInsets.all(16),
                      child: SlowLoader(what: 'rooms', cards: 2))));
    }
    final hh = h!, p = R.pad(context), wide = R.wide(context);

    final priced = <Map>[
      for (final r in rooms ?? [])
        if (r is Map)
          {
            ...r,
            'rates': [
              for (final x in (r['rates'] as List? ?? []))
                if (x is Map && toNum(x['price']) != null) x
            ]
          }
    ].where((r) => (r['rates'] as List).isNotEmpty).toList();
    final visible = <Map>[
      for (final r in priced)
        {
          ...r,
          'rates':
              ((r['rates'] as List).where((x) => _match(x as Map, rf)).toList()
                ..sort((a, b) =>
                    (toNum(a['price']) ?? 0).compareTo(toNum(b['price']) ?? 0)))
        }
    ].where((r) => (r['rates'] as List).isNotEmpty).toList();
    Map? lowest;
    for (final r in priced) {
      for (final x in r['rates'] as List) {
        if (lowest == null ||
            (toNum(x['price']) ?? 0) < (toNum(lowest['price']) ?? 0))
          lowest = x as Map;
      }
    }

    final area = cleanText(hh['area']),
        city = titleCase(cleanText(hh['city'])),
        address = cleanText(hh['address']);
    final loc = [area, city].where((x) => x.isNotEmpty).join(', ');
    final facilities = ((hh['facilities'] as List?) ?? [])
        .map(nice)
        .where((x) => x.isNotEmpty)
        .toList();
    final notice = cleanText(hh['notices']);
    final desc = cleanText(hh['description']).isEmpty
        ? 'Property details are being updated by the hotel.'
        : cleanText(hh['description']);
    final photos = ((hh['photos'] as List?) ?? [])
        .where((x) => x != null && '$x'.isNotEmpty)
        .map((x) => '$x')
        .toList();
    if (photos.isEmpty && hh['photo'] != null) photos.add('${hh['photo']}');
    final total =
        (toNum(hh['photoCount']) ?? photos.length).toInt().clamp(1, 9999);
    final priceText = lowest == null
        ? null
        : money(toNum(lowest['price']), '${lowest['currency'] ?? s.currency}');
    final tabs = [
      ('rooms', 'Rooms'),
      ('about', 'About'),
      if (facilities.isNotEmpty) ('amenities', 'Amenities'),
      ('location', 'Location'),
      ('policies', 'Policies')
    ];
    final r = toNum(hh['rating']) ?? 0;
    final pol = (hh['policies'] is Map) ? hh['policies'] as Map : const {};

    Widget card(Widget child, {Key? key, EdgeInsets? pad}) => Container(
        key: key,
        margin: const EdgeInsets.only(top: 12),
        padding: pad ?? const EdgeInsets.all(16),
        decoration: v2card(),
        child: child);
    Widget h2(String t, {String? more, VoidCallback? onMore}) => Row(children: [
          Expanded(child: Text(t, style: v2h2(context, wide ? 19 : 17))),
          if (more != null)
            InkWell(
                onTap: onMore,
                child: Row(children: [
                  Text(more, style: lato(size: 12.5, weight: FontWeight.w700)),
                  const Icon(Icons.chevron_right_rounded,
                      size: 17, color: V2.red)
                ])),
        ]);

    final stay = _stayBoxes(context, s, hh);

    // ---------- gallery ----------
    final gallery = Column(children: [
      SizedBox(
          height: wide
              ? 420
              : (MediaQuery.sizeOf(context).width * .78).clamp(280.0, 360.0) +
                  MediaQuery.paddingOf(context).top,
          child: Stack(fit: StackFit.expand, children: [
            GestureDetector(
                onTap: () => context.push('/hotel/${widget.id}/photos'),
                child: Photo(photos.isNotEmpty ? photos[0] : null, radius: 0)),
            Positioned(
                right: 12,
                bottom: 12,
                child: GestureDetector(
                    onTap: () => context.push('/hotel/${widget.id}/photos'),
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0xBF14151A),
                            borderRadius: BorderRadius.circular(99)),
                        child: Text('1 / $total · View all',
                            style: lato(
                                size: 11.5,
                                weight: FontWeight.w700,
                                color: Colors.white))))),
            Positioned(
                left: 12,
                top: MediaQuery.paddingOf(context).top + 12,
                child: _roundBtn(
                    Icons.chevron_left_rounded,
                    () => context.canPop()
                        ? context.pop()
                        : context.go('/search'))),
            Positioned(
                right: 56,
                top: MediaQuery.paddingOf(context).top + 12,
                child: _roundBtn(
                    Icons.ios_share_rounded,
                    () => SharePlus.instance.share(ShareParams(text:
                        '${hh['name']} on ${Config.brand}: ${Config.siteUrl}/hotel/${widget.id}')))),
            Positioned(
                right: 12,
                top: MediaQuery.paddingOf(context).top + 12,
                child: FavButton(widget.id, size: 34)),
          ])),
      Padding(
          padding: EdgeInsets.fromLTRB(p, 8, p, 0),
          child: Row(children: [
            for (var i = 1; i <= 4; i++) ...[
              if (i > 1) const SizedBox(width: 6),
              Expanded(
                  child: AspectRatio(
                      aspectRatio: 1,
                      child: GestureDetector(
                          onTap: () =>
                              context.push('/hotel/${widget.id}/photos'),
                          child: Stack(fit: StackFit.expand, children: [
                            Photo(photos.length > i ? photos[i] : null,
                                radius: 12),
                            if (i == 4 && total > 5)
                              Container(
                                  decoration: BoxDecoration(
                                      color: const Color(0x8C14151A),
                                      borderRadius: BorderRadius.circular(12)),
                                  alignment: Alignment.center,
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('+${total - 4}',
                                            style: lato(
                                                size: 15,
                                                weight: FontWeight.w800,
                                                color: Colors.white,
                                                height: 1.1)),
                                        Text('photos',
                                            style: lato(
                                                size: 10.5,
                                                weight: FontWeight.w600,
                                                color: Colors.white))
                                      ])),
                          ])))),
            ],
          ])),
    ]);

    // ---------- main column ----------
    final main =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(children: [
          InkWell(
              onTap: () => context.go('/'),
              child: Text('Home',
                  style: lato(
                      size: 11.5, weight: FontWeight.w600, color: V2.ink2))),
          if (city.isNotEmpty) ...[
            Text(' › ', style: lato(size: 11.5, color: V2.meta)),
            InkWell(
                onTap: () => context
                    .push('/hotels/${city.toLowerCase().replaceAll(' ', '-')}'),
                child: Text('Hotels in $city',
                    style: lato(
                        size: 11.5, weight: FontWeight.w600, color: V2.ink2)))
          ],
        ]),
        const SizedBox(height: 6),
        Text('${hh['name'] ?? ''}',
            style: lato(
                size: wide ? 26 : 20,
                weight: FontWeight.w800,
                height: 1.25,
                spacing: -.5)),
        const SizedBox(height: 6),
        Text(cleanText(hh['type']).isEmpty ? 'Hotel' : cleanText(hh['type']),
            style: lato(size: 12, color: V2.meta)),
        if (r > 0)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InkWell(
                  onTap: () => context.push('/hotel/${widget.id}/reviews'),
                  child: Row(children: [
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: const Color(0xFF1E8A4C),
                            borderRadius: BorderRadius.circular(8)),
                        child: Text('${hh['rating']}',
                            style: lato(
                                size: 13,
                                weight: FontWeight.w800,
                                color: Colors.white))),
                    const SizedBox(width: 8),
                    Flexible(
                        child: Text(
                            '${hh['ratingLabel'] ?? 'Very good'}${hh['reviewCount'] != null ? ' · ${hh['reviewCount']} reviews' : ''}',
                            style: lato(size: 12.5, color: V2.ink2))),
                  ]))),
        const SizedBox(height: 12),
        Row(children: [
          const Tile(Icons.location_on_outlined, tone: 'red'),
          const SizedBox(width: 10),
          Expanded(
              child: Text(
                  '${loc.isEmpty ? (address.isEmpty ? 'Location on request' : address) : loc}${hh['distanceKm'] != null ? ' · ${kmText(hh['distanceKm'])} from you' : ''}',
                  style:
                      lato(size: 13.5, weight: FontWeight.w600, height: 1.35))),
          if (hh['lat'] != null)
            Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _pillBtn('Map', () => _go('location'))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: _badge(Icons.verified_user_outlined, 'Check-in guaranteed',
                  const Color(0xFF2F6FED), const Color(0xFFE8F1FF))),
          const SizedBox(width: 8),
          Expanded(
              child: _badge(
                  Icons.eco_outlined, 'Climate impact', V2.green, V2.greenBg)),
        ]),
      ])),

      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        h2('Your last minute impact',
            more: 'Discover', onMore: () => context.push('/mission')),
        const SizedBox(height: 10),
        Row(children: [
          for (final (i, (ic, tone, n, l)) in const [
            (Icons.water_drop_outlined, 'blue', '900', 'litres water'),
            (Icons.lightbulb_outline_rounded, 'orange', '101', 'kWh energy'),
            (Icons.eco_outlined, 'green', '42.9', 'kg CO₂e')
          ].indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
                child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                    decoration: BoxDecoration(
                        color: V2.soft,
                        borderRadius: BorderRadius.circular(10)),
                    child: Row(children: [
                      DrawIcon(ic, tone, size: 22),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(n,
                                style: lato(
                                    size: 13.5,
                                    weight: FontWeight.w800,
                                    height: 1.1)),
                            Text(l,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: lato(
                                    size: 9.5, color: V2.meta, height: 1.2))
                          ])),
                    ]))),
          ],
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(
            style: lato(size: 11.5, color: V2.ink2, height: 1.6),
            children: const [
              TextSpan(text: 'Per occupied hotel night. Your stay helps make '),
              TextSpan(
                  text: 'better use of existing hospitality capacity.',
                  style: TextStyle(fontWeight: FontWeight.w700, color: V2.ink))
            ])),
      ])),

      if (facilities.isNotEmpty)
        card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          h2('Popular facilities'),
          const SizedBox(height: 10),
          _twoCols([for (final f in facilities.take(6)) _fac(f)]),
        ])),

      if (!R.desktop(context)) card(stay, pad: const EdgeInsets.all(12)),

      // section tabs
      Container(
          margin: const EdgeInsets.only(top: 12),
          height: 40,
          child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (_, i) {
                final (k, l) = tabs[i];
                final on = tab == k;
                return Material(
                    color: on ? V2.ink : Colors.transparent,
                    shape: const StadiumBorder(),
                    child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => _go(k),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Center(
                                child: Text(l,
                                    style: lato(
                                        size: 12.5,
                                        weight: FontWeight.w700,
                                        color:
                                            on ? Colors.white : V2.ink2))))));
              })),

      // rooms
      card(
          key: keys['rooms'],
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            h2('Rooms at ${hh['name'] ?? ''}'),
            const SizedBox(height: 4),
            Text(
                rateError
                    ? 'Live prices unavailable'
                    : rooms != null
                        ? '${priced.length} room type${priced.length == 1 ? '' : 's'} · prices for your dates, all inclusive'
                        : 'Checking live prices…',
                style: v2sub()),
            const SizedBox(height: 12),
            SizedBox(
                height: 34,
                child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: rateFilters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) {
                      final (k, l, ic, tone) = rateFilters[i];
                      final on = rf == k;
                      return Material(
                          color: on ? V2.ink : Colors.white,
                          shape: StadiumBorder(
                              side: BorderSide(color: on ? V2.ink : V2.line)),
                          child: InkWell(
                              customBorder: const StadiumBorder(),
                              onTap: () => setState(() => rf = k),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                    ic == null ? 12 : 4, 4, 12, 4),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (ic != null) ...[
                                        Tile(ic,
                                            tone: tone!,
                                            small: true,
                                            round: true),
                                        const SizedBox(width: 6)
                                      ],
                                      Text(l,
                                          style: lato(
                                              size: 12,
                                              weight: FontWeight.w600,
                                              color:
                                                  on ? Colors.white : V2.ink))
                                    ]),
                              )));
                    })),
            const SizedBox(height: 2),
            if (rateError)
              TextButton(
                  onPressed: _rates,
                  child: const Text('Unable to check live rooms. Retry')),
            if (rooms == null && !rateError)
              const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: SlowLoader(what: 'rooms', cards: 2)),
            if (rooms != null && priced.isEmpty)
              SoldOut(
                  where: '${hh['name'] ?? ''}',
                  nearTo: Uri(path: '/search', queryParameters: {
                    'place': city,
                    if (hh['lat'] != null) 'lat': '${hh['lat']}',
                    if (hh['lng'] != null) 'lng': '${hh['lng']}'
                  }).toString(),
                  onRetry: _rates),
            if (priced.isNotEmpty && visible.isEmpty)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('No options match. Try another filter.',
                      textAlign: TextAlign.center, style: v2sub())),
            for (final (i, room) in visible.take(more ? 99 : 3).indexed)
              _RoomCard(h: hh, r: room, firstRoom: i == 0),
            if (visible.length > 3 && !more)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton(
                      onPressed: () => setState(() => more = true),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: V2.ink,
                          side: const BorderSide(color: V2.line),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12)),
                      child: Text('Show ${visible.length - 3} more room types',
                          style: lato(size: 13.5, weight: FontWeight.w700)))),
          ])),

      // about
      card(
          key: keys['about'],
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            h2('About ${hh['name'] ?? ''}'),
            const SizedBox(height: 8),
            Text(desc,
                maxLines: about ? null : 3,
                overflow: about ? null : TextOverflow.ellipsis,
                style: lato(size: 13, color: V2.ink2, height: 1.65)),
            if (desc.length > 220)
              InkWell(
                  onTap: () => setState(() => about = !about),
                  child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(about ? 'Show less' : 'Read more',
                            style: lato(size: 12.5, weight: FontWeight.w700)),
                        Icon(
                            about
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18),
                      ]))),
          ])),

      if (facilities.isNotEmpty)
        card(
            key: keys['amenities'],
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              h2('Amenities',
                  more: 'See more',
                  onMore: () => context.push('/hotel/${widget.id}/amenities')),
              const SizedBox(height: 12),
              _twoCols([for (final f in facilities.take(9)) _fac(f)]),
            ])),

      // location
      card(
          key: keys['location'],
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            h2('Location${city.isNotEmpty ? ' in $city' : ''}',
                more: hh['lat'] != null ? 'View full map' : null,
                onMore: () => context.push('/hotel/${widget.id}/map')),
            if (hh['lat'] != null && hh['lng'] != null)
              Container(
                  margin: const EdgeInsets.only(top: 12),
                  height: 180,
                  clipBehavior: Clip.antiAlias,
                  decoration:
                      BoxDecoration(borderRadius: BorderRadius.circular(12)),
                  child: LiveMap(hotels: [
                    {...hh, 'price': null}
                  ], centre: {
                    'lat': hh['lat'],
                    'lng': hh['lng']
                  }, zoom: 15, single: true)),
            if (address.isNotEmpty)
              _addr(Icons.location_on_outlined, 'red', address),
            for (final n in ((hh['nearby'] as List?) ?? []).take(4))
              if (n is Map)
                _addr(nearIcon('${n['type']}'), 'grey', '${n['name']}',
                    trail: kmText(n['distanceKm'])),
            const SizedBox(height: 10),
            Row(children: [
              if (hh['lat'] != null)
                Expanded(
                    child: _outBtn(
                        Icons.navigation_outlined,
                        'Directions',
                        () => openExternal(
                            'https://www.google.com/maps/dir/?api=1&destination=${hh['lat']},${hh['lng']}'))),
              if (hh['lat'] != null && hh['phone'] != null)
                const SizedBox(width: 8),
              if (hh['phone'] != null)
                Expanded(
                    child: _outBtn(
                        Icons.phone_outlined,
                        'Call hotel',
                        () => openExternal(
                            'tel:${'${hh['phone']}'.replaceAll(' ', '')}'))),
            ]),
          ])),

      // policies
      card(
          key: keys['policies'],
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            h2('House rules and policies'),
            const SizedBox(height: 4),
            for (final (i, (ic, tone, t, v)) in [
              (
                Icons.schedule_rounded,
                'blue',
                'Check-in and check-out',
                hh['checkIn'] != null || hh['checkOut'] != null
                    ? 'Check-in from ${hh['checkIn'] ?? '—'} · Check-out by ${hh['checkOut'] ?? '—'}'
                    : ''
              ),
              (
                Icons.badge_outlined,
                'purple',
                'ID at check-in',
                cleanText(pol['id'])
              ),
              (
                Icons.groups_outlined,
                'orange',
                'Couples',
                cleanText(pol['couples'])
              ),
              (
                Icons.family_restroom_rounded,
                'green',
                'Children and extra beds',
                cleanText(pol['children'])
              ),
              (Icons.pets_outlined, 'red', 'Pets', cleanText(pol['pets'])),
              (
                Icons.verified_user_outlined,
                'grey',
                'Other rules',
                cleanText(pol['other'])
              ),
            ].where((x) => x.$4.isNotEmpty).indexed)
              _pol(ic, tone, t, v, i > 0),
            if (notice.isNotEmpty)
              _pol(Icons.warning_amber_rounded, 'orange', null, notice, true),
          ])),

      if ((hh['faqs'] as List?)?.isNotEmpty == true)
        card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          h2('Questions guests ask'),
          for (final (i, f) in (hh['faqs'] as List).indexed)
            if (f is Map) _Faq(q: '${f['q']}', a: '${f['a']}', open: i == 0),
        ])),

      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        h2('Explore more'),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (city.isNotEmpty) ...[
            _ex(Icons.apartment_rounded, 'blue', 'Hotels in $city',
                '/hotels/${city.toLowerCase().replaceAll(' ', '-')}'),
            _ex(Icons.local_offer_outlined, 'red', 'Deals in $city',
                '/hotels/${city.toLowerCase().replaceAll(' ', '-')}'),
            _ex(Icons.favorite_border_rounded, 'pink',
                'Couple friendly in $city', '/near/couple-friendly'),
          ] else
            _ex(Icons.search_rounded, 'blue', 'More stays nearby', '/search'),
          _ex(Icons.train_outlined, 'purple', 'Near railway station',
              '/near/station'),
          _ex(Icons.favorite_border_rounded, 'pink', 'Couple friendly',
              '/near/couple-friendly'),
        ]),
      ])),
    ]);

    // price card on large screens
    final side = Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('From', style: v2sub()),
          priceText != null
              ? Text.rich(TextSpan(children: [
                  TextSpan(
                      text: priceText,
                      style: lato(size: 24, weight: FontWeight.w800)),
                  TextSpan(
                      text: ' / night', style: lato(size: 12.5, color: V2.meta))
                ]))
              : Text('Check price for your dates',
                  style: lato(size: 17, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          _ok(),
          const SizedBox(height: 12),
          stay,
          const SizedBox(height: 12),
          _goBtn(() => _go('rooms')),
        ]));

    return Scaffold(
      backgroundColor: V2.page,
      body: ListView(controller: scroll, padding: EdgeInsets.zero, children: [
        MaxWidth(
            max: 1160,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  gallery,
                  Padding(
                      padding: EdgeInsets.symmetric(horizontal: p),
                      child: R.desktop(context)
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Expanded(child: main),
                                  const SizedBox(width: 24),
                                  SizedBox(width: 340, child: side)
                                ])
                          : main),
                ])),
        const MaxWidth(child: EndingV2()),
      ]),
      bottomNavigationBar: R.desktop(context)
          ? null
          : SafeArea(
              top: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(p, 10, p, 10),
                decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: V2.line))),
                child: Row(children: [
                  Expanded(
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        priceText != null
                            ? Text.rich(TextSpan(children: [
                                TextSpan(
                                    text: priceText,
                                    style: lato(
                                        size: 17, weight: FontWeight.w800)),
                                TextSpan(
                                    text: ' / night',
                                    style: lato(size: 12, color: V2.meta))
                              ]))
                            : Text('Check price',
                                style: lato(size: 17, weight: FontWeight.w800)),
                        _ok(small: true),
                      ])),
                  _goBtn(() => _go('rooms')),
                ]),
              )),
    );
  }

  Widget _ok({bool small = false}) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.check_rounded, size: small ? 12 : 13, color: V2.green),
        const SizedBox(width: 4),
        Flexible(
            child: Text('True last minute price · All inclusive',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: lato(
                    size: small ? 11 : 12,
                    weight: FontWeight.w700,
                    color: V2.green))),
      ]);

  Widget _goBtn(VoidCallback onTap) => Material(
      color: V2.red,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Text('Select room',
                  textAlign: TextAlign.center,
                  style: lato(
                      size: 14,
                      weight: FontWeight.w700,
                      color: Colors.white)))));

  Widget _roundBtn(IconData i, VoidCallback onTap) => Material(
      color: Colors.white.withOpacity(.95),
      shape: const CircleBorder(),
      elevation: 2,
      shadowColor: Colors.black26,
      child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
              width: 34, height: 34, child: Icon(i, size: 18, color: V2.ink))));

  Widget _pillBtn(String l, VoidCallback onTap) => Material(
      color: Colors.white,
      shape: const StadiumBorder(side: BorderSide(color: V2.line)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Text(l, style: lato(size: 12, weight: FontWeight.w700)))));

  Widget _badge(IconData i, String l, Color fg, Color bg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(i, size: 14, color: fg),
        const SizedBox(width: 7),
        Expanded(
            child: Text(l,
                style: lato(size: 12, weight: FontWeight.w700, color: fg))),
      ]));

  Widget _fac(String f) {
    final (ic, tone) = facIcon(f);
    return Row(children: [
      Tile(ic, tone: tone, small: true),
      const SizedBox(width: 8),
      Expanded(
          child: Text(f,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: lato(size: 12.5, weight: FontWeight.w600)))
    ]);
  }

  Widget _twoCols(List<Widget> items) => Column(children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: Row(children: [
                Expanded(child: items[i]),
                const SizedBox(width: 8),
                Expanded(
                    child:
                        i + 1 < items.length ? items[i + 1] : const SizedBox())
              ])),
      ]);

  Widget _addr(IconData i, String tone, String t, {String? trail}) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        Tile(i, tone: tone, small: true),
        const SizedBox(width: 8),
        Expanded(
            child: Text(t,
                style: lato(
                    size: 12.5,
                    weight:
                        trail == null ? FontWeight.w600 : FontWeight.w500))),
        if (trail != null && trail.isNotEmpty)
          Text(trail, style: lato(size: 12.5, color: V2.meta)),
      ]));

  Widget _outBtn(IconData i, String l, VoidCallback onTap) => Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: V2.line)),
      child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.all(9),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i, size: 15),
                const SizedBox(width: 6),
                Text(l, style: lato(size: 12.5, weight: FontWeight.w700))
              ]))));

  Widget _pol(IconData i, String tone, String? t, String v, bool line) =>
      Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              border:
                  line ? const Border(top: BorderSide(color: V2.line)) : null),
          child: Row(children: [
            Tile(i, tone: tone),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  if (t != null)
                    Text(t, style: lato(size: 13.5, weight: FontWeight.w700)),
                  Text(v, style: lato(size: 12, color: V2.meta, height: 1.5)),
                ])),
          ]));

  Widget _ex(IconData i, String tone, String l, String to) => Material(
      color: Colors.white,
      shape: const StadiumBorder(side: BorderSide(color: V2.line)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => context.push(to),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 3, 9, 3),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Tile(i, tone: tone, small: true, round: true, size: 20),
                const SizedBox(width: 5),
                Text(l, style: lato(size: 11.5, weight: FontWeight.w600))
              ]))));
}

/// Check-in · Check-out · Rooms and guests (light boxes).
Widget _stayBoxes(BuildContext context, AppState s, Map h) {
  final today = s.checkin == todayIso();
  Widget box(
          IconData i, String tone, String l, String v, String? sub, String to,
          {Widget? trail}) =>
      Material(
          color: const Color(0xFFF4F5F7),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: V2.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.push(to),
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: Row(children: [
                  Tile(i, tone: tone),
                  const SizedBox(width: 9),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(l, style: lato(size: 11, color: V2.meta)),
                        Text(v,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: lato(size: 13.5, weight: FontWeight.w800)),
                        if (sub != null)
                          Text(sub, style: lato(size: 11, color: V2.meta)),
                      ])),
                  if (trail != null) trail,
                ])),
          ));
  return Column(children: [
    Row(children: [
      Expanded(
          child: box(
              Icons.calendar_today_outlined,
              'green',
              'Check-in',
              today ? 'Today' : fmtDate(s.checkin),
              h['checkIn'] != null ? 'from ${h['checkIn']}' : null,
              '/calendar')),
      const SizedBox(width: 8),
      Expanded(
          child: box(
              Icons.calendar_today_outlined,
              'red',
              'Check-out',
              fmtDate(s.checkout),
              h['checkOut'] != null ? 'by ${h['checkOut']}' : null,
              '/calendar')),
    ]),
    const SizedBox(height: 8),
    box(Icons.groups_outlined, 'purple', 'Rooms and guests', s.guestsLabel,
        null, '/guests',
        trail: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: const ShapeDecoration(
                color: Colors.white,
                shape: StadiumBorder(side: BorderSide(color: V2.line))),
            child: Text('Change',
                style: lato(size: 12, weight: FontWeight.w700)))),
  ]);
}

/// Room: two photos, name (+ Recommended), bed line, amenity chips (+N more), one row per rate, "See more options".
class _RoomCard extends StatefulWidget {
  const _RoomCard({required this.h, required this.r, required this.firstRoom});
  final Map h, r;
  final bool firstRoom;
  @override
  State<_RoomCard> createState() => _RoomCardState();
}

class _RoomCardState extends State<_RoomCard> {
  bool open = false;
  @override
  Widget build(BuildContext context) {
    final h = widget.h, r = widget.r;
    final chips = ((r['amenities'] as List?) ?? [])
        .map(nice)
        .where((x) => x.isNotEmpty)
        .toList();
    final ph = ((r['photos'] as List?) ?? []).isNotEmpty
        ? (r['photos'] as List)
        : [
            h['photo'],
            ((h['photos'] as List?) ?? []).length > 1
                ? (h['photos'] as List)[1]
                : null
          ];
    final bedLine = [
      nice(r['bed']),
      cleanText(r['size']),
      if (r['maxOccupancy'] != null) 'Sleeps ${r['maxOccupancy']}'
    ].where((x) => x.isNotEmpty).join(' · ');
    final to = '/hotel/${h['hotelId']}/room/${r['roomId']}';
    return Container(
        margin: const EdgeInsets.only(top: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: V2.line)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(
              onTap: () => context.push(to),
              child: SizedBox(
                  height: 150,
                  child: Row(children: [
                    Expanded(
                        flex: 2,
                        child: Photo(ph.isNotEmpty ? ph[0]?.toString() : null,
                            radius: 0)),
                    const SizedBox(width: 4),
                    Expanded(
                        child: Photo(ph.length > 1 ? ph[1]?.toString() : null,
                            radius: 0)),
                  ]))),
          Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                              onTap: () => context.push(to),
                              child: Text('${r['name'] ?? 'Room'}',
                                  style:
                                      lato(size: 15, weight: FontWeight.w800))),
                          if (r['recommended'] == true)
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                    color: V2.greenBg,
                                    borderRadius: BorderRadius.circular(99)),
                                child: Text('Recommended',
                                    style: lato(
                                        size: 10.5,
                                        weight: FontWeight.w700,
                                        color: V2.green))),
                        ]),
                    if (bedLine.isNotEmpty)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(children: [
                            const Tile(Icons.bed_outlined,
                                tone: 'pink', small: true),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(bedLine,
                                    style: lato(
                                        size: 12.5, weight: FontWeight.w600)))
                          ])),
                    if (chips.isNotEmpty)
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final c in open ? chips : chips.take(6))
                          Builder(builder: (_) {
                            final (ic, tone) = facIcon(c);
                            return Container(
                                padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
                                decoration: BoxDecoration(
                                    color: V2.soft,
                                    borderRadius: BorderRadius.circular(9)),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tile(ic,
                                          tone: tone, small: true, size: 20),
                                      const SizedBox(width: 5),
                                      Text(c,
                                          style: lato(
                                              size: 11.5,
                                              weight: FontWeight.w600,
                                              color: V2.ink2))
                                    ]));
                          }),
                      ]),
                    if (chips.length > 6)
                      InkWell(
                          onTap: () => setState(() => open = !open),
                          child: Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                  open
                                      ? 'Show less'
                                      : '+${chips.length - 6} more',
                                  style: lato(
                                      size: 12,
                                      weight: FontWeight.w700,
                                      color: V2.red)))),
                  ])),
          for (final (j, x) in (r['rates'] as List).indexed)
            _rate(context, h, r, x as Map, widget.firstRoom && j == 0),
          InkWell(
              onTap: () => context.push(to),
              child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: V2.line))),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('See more options and room details',
                            style: lato(size: 12.5, weight: FontWeight.w700)),
                        const Icon(Icons.chevron_right_rounded, size: 17),
                      ]))),
        ]));
  }

  Widget _rate(BuildContext context, Map h, Map room, Map rate, bool best) {
    final s = context.watch<AppState>();
    final board = cleanText(rate['boardName']);
    final noMeal = board.isEmpty ||
        RegExp('room only|no meal', caseSensitive: false).hasMatch(board);
    final until = dateTimeText(rate['freeCancelUntil']);
    Widget li(IconData i, String tone, String t, {bool ok = false}) => Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(children: [
          Tile(i, tone: tone, small: true),
          const SizedBox(width: 6),
          Expanded(
              child: Text(t,
                  style: lato(
                      size: 12,
                      weight: ok ? FontWeight.w600 : FontWeight.w400,
                      color: ok ? V2.green : V2.ink2))),
        ]));
    return Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: V2.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                          '${rate['name'] ?? (board.isEmpty ? 'Room' : board)}',
                          style: lato(size: 14, weight: FontWeight.w800)),
                      if (best)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                                color: V2.red,
                                borderRadius: BorderRadius.circular(6)),
                            child: Text('Best price',
                                style: lato(
                                    size: 10.5,
                                    weight: FontWeight.w700,
                                    color: Colors.white))),
                    ]),
                const SizedBox(height: 2),
                rate['refundable'] == true
                    ? li(Icons.check_rounded, 'green',
                        'Free cancellation till ${until.isEmpty ? 'check-in' : until}',
                        ok: true)
                    : li(Icons.close_rounded, 'red', 'Non-refundable'),
                li(Icons.restaurant_rounded, noMeal ? 'grey' : 'orange',
                    noMeal ? 'No meals included' : board),
                li(Icons.payments_outlined, 'purple', 'Pay now'),
              ])),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(
                money(
                    toNum(rate['price']), '${rate['currency'] ?? s.currency}'),
                style: lato(size: 16, weight: FontWeight.w800)),
            Text('per night', style: lato(size: 11, color: V2.meta)),
            const SizedBox(height: 7),
            Material(
                color: best ? V2.red : Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: best
                        ? BorderSide.none
                        : const BorderSide(color: Color(0xFFD9DBE0))),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => startBooking(context, h, room, rate),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      child: Text('Select',
                          style: lato(
                              size: 12.5,
                              weight: FontWeight.w700,
                              color: best ? Colors.white : V2.ink))),
                )),
          ]),
        ]));
  }
}

/// Question with + that opens the answer.
class _Faq extends StatefulWidget {
  const _Faq({required this.q, required this.a, this.open = false});
  final String q, a;
  final bool open;
  @override
  State<_Faq> createState() => _FaqState();
}

class _FaqState extends State<_Faq> {
  late bool open = widget.open;
  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(top: 10),
      decoration:
          const BoxDecoration(border: Border(top: BorderSide(color: V2.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
            onTap: () => setState(() => open = !open),
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Expanded(
                      child: Text(widget.q,
                          style: lato(size: 13.5, weight: FontWeight.w600))),
                  AnimatedRotation(
                      turns: open ? .125 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Text('+', style: lato(size: 18, color: V2.meta))),
                ]))),
        if (open)
          Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(widget.a,
                  style: lato(size: 13, color: V2.ink2, height: 1.6))),
      ]));
}

dynamic _geoCoord(Map h, int i) {
  final loc = h['location'];
  final c = loc is Map ? loc['coordinates'] : null;
  return c is List && c.length > i ? c[i] : null;
}
