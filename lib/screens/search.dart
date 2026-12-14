import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../services/format.dart';
import '../services/location.dart';
import '../state/app_state.dart';
import '../widgets/coming_soon.dart';
import '../widgets/live_map.dart';
import '../widgets/paged.dart';
import '../widgets/ui.dart' show FavButton, Photo;
import '../widgets/v2.dart';
import 'home.dart' show SearchBox;

/// Search results (website Search.jsx, app mode):
/// back + place card (Edit) · Filters · sort (black) · Nearby · Map · "Properties in …" · green dot "N stays · nearest first · live prices" ·
/// result cards (ListCard) · Coming soon (outside the live region) · Sold out · loading.
/// Filter sheet: property name, price, popular filters, property type, stay type, stars, guest rating, distance, meals, room types,
/// room amenities, brand, areas, facilities, more.

const _types = [
  ('all', 'All'),
  ('hotel', 'Hotel'),
  ('villa', 'Villa'),
  ('luxury-villa', 'Luxury villa'),
  ('resort', 'Resort'),
  ('camping', 'Camping'),
  ('homestay-bnb', 'Homestays & B&B')
];
const _typePlural = {
  'hotel': 'hotels',
  'villa': 'villas',
  'luxury-villa': 'luxury villas',
  'resort': 'resorts',
  'camping': 'campsites',
  'homestay-bnb': 'homestays & B&Bs'
};
const _forLabels = {
  'business': 'Business trip',
  'family': 'Family stay',
  'group': 'Group stay',
  'roadtrip': 'Road trip',
  'pet-friendly': 'With my pet',
  'special': 'Couple getaway'
};
const _sorts = [
  ('distance', 'Nearest'),
  ('price', 'Lowest price'),
  ('price_desc', 'Highest price'),
  ('rating', 'Top rated'),
  ('stars', 'Stars')
];
const _amenLabel = {
  'free': 'Free cancellation',
  'bf': 'Breakfast included',
  'pool': 'Swimming pool',
  'parking': 'Parking',
  'wifi': 'Free Wi-Fi',
  'pet': 'Pet friendly',
  'family': 'Family rooms',
  'late': '24-hour front desk',
  'spa': 'Spa',
  'ac': 'Air conditioning',
  'gym': 'Fitness centre',
  'restaurant': 'Restaurant',
  'kitchen': 'Kitchen / kitchenette',
  'balcony': 'Balcony / terrace',
  'tv': 'TV',
  'bathtub': 'Bathtub / jacuzzi',
  'minibar': 'Minibar / fridge',
  'view': 'View',
  'heating': 'Heating',
  'accessible': 'Wheelchair accessible',
  'nosmoke': 'Non-smoking rooms',
  'laundry': 'Laundry',
  'ev': 'EV charging',
  'airport': 'Airport shuttle',
  'beach': 'Near the beach'
};
const _roomAmen = [
  'ac',
  'wifi',
  'tv',
  'kitchen',
  'balcony',
  'bathtub',
  'minibar',
  'view',
  'heating',
  'nosmoke'
];
const _shownAbove = ['pah', 'bf', 'pool', 'parking', 'couple'];
const _more = [
  ('r4', '8+ rating'),
  ('pet', 'Pet friendly'),
  ('late', 'Late check-in'),
  ('family', 'Family rooms')
];

String _urlType(String? v) => v == null || v.isEmpty
    ? 'all'
    : (v == 'homestay' || v == 'bnb')
        ? 'homestay-bnb'
        : v;
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String _cleanType(dynamic t) {
  final x = '${t ?? ''}'.trim();
  return x.isEmpty || x == 'null' ? '' : _cap(x.replaceAll('-', ' '));
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.q = const {}});
  final Map<String, String> q;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late String sort = widget.q['sort'] ?? 'distance',
      type = _urlType(widget.q['type']),
      purpose = _forLabels.containsKey(widget.q['for']) ? widget.q['for']! : '';
  late Set<String> filters =
      (widget.q['filters'] ?? '').split(',').where((x) => x.isNotEmpty).toSet();
  String minPrice = '', maxPrice = '', minRating = '', maxKm = '', pname = '';
  Set<String> ptypes = {},
      meals = {},
      roomTypes = {},
      starList = {},
      brands = {},
      areas = {};
  Map? facets;
  Map? resolved;
  String? placeErr;
  bool placeSet = false, map = false;
  String _key = '';
  late final list = Paged(_load);
  final scroll = ScrollController();

  String? get urlLat => widget.q['lat'];
  String? get urlLng => widget.q['lng'];
  String? get urlPlace => widget.q['place'];
  String? get urlPlaceId => widget.q['placeId'];
  String get text => widget.q['text'] ?? '';
  bool get nearMe => urlPlace == null && urlLat == null && text.isEmpty;

  @override
  void initState() {
    super.initState();
    maxPrice = widget.q['maxPrice'] ?? '';
    starList = (widget.q['starList'] ?? '')
        .split(',')
        .where((x) => x.isNotEmpty)
        .toSet();
    list.addListener(() {
      if (mounted) {
        if (list.extra['facets'] is Map) facets = list.extra['facets'] as Map;
        setState(() {});
      }
    });
    scroll.addListener(() => list.onScroll(scroll));
    _resolve();
  }

  /// A searched place gets its own point (never saved as the guest's location).
  Future<void> _resolve() async {
    if (urlLat != null && urlLng != null) {
      placeSet = true;
      return;
    }
    final term = urlPlace ?? text;
    if (term.isEmpty) {
      placeSet = true;
      return;
    }
    try {
      final r = await api.places(term);
      final places = (r is List ? r : [])
          .whereType<Map>()
          .where((x) => x['kind'] != 'hotel' && x['lat'] != null)
          .toList();
      final same = places.where((x) =>
          '${x['name']}'.trim().toLowerCase() == term.trim().toLowerCase());
      if (places.isEmpty) throw 'Destination not found';
      resolved = same.isNotEmpty ? same.first : places.first;
    } catch (_) {
      // not found: search by text, the back end answers outOfRegion for places we are not live in
    }
    placeSet = true;
    if (mounted) _maybe(context.read<AppState>());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybe(Provider.of<AppState>(context));
  }

  void _maybe(AppState s) {
    final k =
        '${s.point}|${s.currency}|${s.checkin}|${s.checkout}|${s.rooms}|$placeSet';
    if (placeSet && (s.point != null || !nearMe || s.locTried) && k != _key) {
      _key = k;
      list.reset();
    }
  }

  /// Used by the filter sheet to update this screen.
  void refresh(VoidCallback f) => setState(f);

  Future<dynamic> _load(int off) {
    String j(Set<String> x) => (x.toList()..sort()).join(',');
    final p = <String, dynamic>{
      'offset': off,
      'size': 20,
      'filters': j(filters),
      'sort': sort,
      'type': type,
      'category': type,
      'maxPrice': maxPrice,
      'minPrice': minPrice,
      'starList': j(starList),
      'brands': j(brands),
      'areas': j(areas),
      'minRating': minRating,
      'maxKm': maxKm,
      'name': pname.trim(),
      'ptypes': j(ptypes),
      'meals': j(meals),
      'rooms': j(roomTypes),
      'text': text,
      'for': purpose,
      if (urlLat != null && urlLng != null) ...{
        'lat': urlLat,
        'lng': urlLng
      } else if (resolved != null) ...{
        'lat': resolved!['lat'],
        'lng': resolved!['lng']
      },
      'place': urlPlace ?? '',
      if (urlPlaceId != null) 'placeId': urlPlaceId,
      if (!nearMe &&
          resolved == null &&
          urlLat == null &&
          (urlPlace != null || text.isNotEmpty)) ...{'lat': '', 'lng': ''},
    };
    final fn = nearMe ? api.nearby : api.search;
    if (type != 'homestay-bnb') return fn(p);
    // Homestays & B&B: one combined category (asks for both kinds and merges them)
    return Future.wait([
      fn(p),
      fn({...p, 'type': 'homestay', 'category': 'homestay'}),
      fn({...p, 'type': 'bnb', 'category': 'bnb'})
    ].map((f) => f.then<dynamic>((v) => v).catchError((_) => null))).then((rs) {
      final ok = rs.whereType<Map>().toList();
      if (ok.isEmpty) throw 'Couldn’t load stays';
      final nexts = ok.map((r) => r['next']).whereType<int>().toList();
      return {
        ...ok.first,
        'items': [for (final r in ok) ...((r['items'] as List?) ?? [])],
        'next': nexts.isEmpty ? null : nexts.reduce((a, b) => a > b ? a : b)
      };
    });
  }

  void apply() => list.reset();
  int get count =>
      (purpose.isNotEmpty ? 1 : 0) +
      filters.length +
      (type != 'all' ? 1 : 0) +
      (maxPrice.isNotEmpty || minPrice.isNotEmpty ? 1 : 0) +
      starList.length +
      brands.length +
      areas.length +
      ptypes.length +
      meals.length +
      roomTypes.length +
      (minRating.isNotEmpty ? 1 : 0) +
      (maxKm.isNotEmpty ? 1 : 0) +
      (pname.trim().isNotEmpty ? 1 : 0);
  void clearAll() => setState(() {
        purpose = '';
        filters = {};
        type = 'all';
        maxPrice = '';
        minPrice = '';
        starList = {};
        brands = {};
        areas = {};
        minRating = '';
        maxKm = '';
        pname = '';
        ptypes = {};
        meals = {};
        roomTypes = {};
      });

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>(), p = R.pad(context);
    // unique, strict category
    final seen = <String>{};
    final unique =
        list.items.where((h) => seen.add('${h['hotelId']}')).toList();
    String typeKey(Map h) => '${h['type'] ?? h['kind'] ?? ''}'
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '-');
    final items = type == 'all'
        ? unique
        : unique
            .where((h) => (type == 'homestay-bnb'
                    ? ['homestay-bnb', 'homestay', 'bnb']
                    : [type])
                .contains(typeKey(h)))
            .toList();
    final strictEmpty =
        type != 'all' && items.isEmpty && unique.isNotEmpty && !list.busy;
    final total = type != 'all' && items.length < unique.length
        ? items.length
        : ((list.extra['total'] as num?)?.toInt() ?? items.length);
    final place = urlPlace ?? s.where?['city'] ?? 'near you';
    final nearLabel = [
      if (s.where?['area'] != null && s.where?['area'] != s.where?['city'])
        s.where?['area'],
      s.where?['city']
    ].where((x) => x != null).join(', ');
    final outOfRegion = list.extra['outOfRegion'] == true;
    final loading = items.isEmpty &&
        (list.busy || !placeSet || (nearMe && s.point == null && !s.locTried));
    final title =
        '${type == 'all' ? (_forLabels[purpose] ?? 'Properties') : _cap(_typePlural[type] ?? 'stays')} ${text.isNotEmpty ? 'for “$text”' : nearMe ? 'near you${nearLabel.isNotEmpty ? ' in $nearLabel' : ''}' : 'in $place'}';
    final sortLabel =
        _sorts.firstWhere((x) => x.$1 == sort, orElse: () => ('', 'Sort')).$2;
    final cols = R.cols(context, phone: 1, tablet: 2, desktop: 3);
    final centre = items.where((h) => toNum(h['lat']) != null).isNotEmpty
        ? {
            'lat': items
                    .where((h) => toNum(h['lat']) != null)
                    .map((h) => toNum(h['lat'])!)
                    .reduce((a, b) => a + b) /
                items.where((h) => toNum(h['lat']) != null).length,
            'lng': items
                    .where((h) => toNum(h['lng']) != null)
                    .map((h) => toNum(h['lng'])!)
                    .reduce((a, b) => a + b) /
                items.where((h) => toNum(h['lng']) != null).length
          }
        : (s.point ?? {'lat': 18.5204, 'lng': 73.8567});

    final head = Container(
        color: Colors.white,
        padding:
            EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top + 8),
        child: MaxWidth(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Padding(
                  padding: EdgeInsets.fromLTRB(p, 0, p, 10),
                  child: Row(children: [
                    Material(
                        color: Colors.white,
                        shape: const CircleBorder(
                            side: BorderSide(color: V2.line)),
                        child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => context.canPop()
                                ? context.pop()
                                : context.go('/'),
                            child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(Icons.chevron_left_rounded,
                                    size: 24)))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Material(
                            color: V2.soft,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: _edit,
                                child: Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(12, 8, 8, 8),
                                    child: Row(children: [
                                      const Icon(Icons.location_on_outlined,
                                          size: 18, color: V2.red),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(
                                                text.isNotEmpty
                                                    ? text
                                                    : (urlPlace ?? 'Near me'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: lato(
                                                    size: 15,
                                                    weight: FontWeight.w700)),
                                            Text(
                                                '${fmtShort(s.checkin)} – ${fmtShort(s.checkout)} · ${s.guestsLabel}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: lato(
                                                    size: 12, color: V2.meta)),
                                          ])),
                                      Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 7),
                                          decoration: const ShapeDecoration(
                                              color: Colors.white,
                                              shape: StadiumBorder()),
                                          child: Text('Edit',
                                              style: lato(
                                                  size: 13,
                                                  weight: FontWeight.w700))),
                                    ]))))),
                  ])),
              Padding(
                  padding: EdgeInsets.fromLTRB(p, 0, p, 10),
                  child: Row(children: [
                    Expanded(
                        child: _TopBtn(
                            count > 0 ? 'Filters · $count' : 'Filters',
                            Icons.tune_rounded,
                            onTap: _openFilters)),
                    const SizedBox(width: 6),
                    Expanded(
                        child: _TopBtn(sortLabel, Icons.swap_vert_rounded,
                            dark: true, onTap: _openSort)),
                    if (nearMe) ...[
                      const SizedBox(width: 6),
                      Expanded(
                          child: _TopBtn('Nearby', Icons.my_location_rounded,
                              onTap: () async {
                        await Location.locate(s);
                        setState(() {
                          sort = 'distance';
                          map = false;
                        });
                        apply();
                      }))
                    ],
                    const SizedBox(width: 6),
                    Expanded(
                        child: _TopBtn(
                            map ? 'List' : 'Map',
                            map
                                ? Icons.view_agenda_outlined
                                : Icons.map_outlined,
                            onTap: () => setState(() => map = !map))),
                  ])),
              const Divider(height: 1, color: V2.line),
            ])));

    return Scaffold(
        backgroundColor: V2.page,
        body: Column(children: [
          head,
          Expanded(
              child: RefreshIndicator(
                  color: V2.red,
                  onRefresh: () => list.reset(),
                  child: ListView(
                      controller: scroll,
                      padding: const EdgeInsets.only(bottom: 120),
                      children: [
                        MaxWidth(
                            child: Padding(
                                padding: EdgeInsets.fromLTRB(p, 14, p, 0),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(title,
                                          style: lato(
                                              size: 20,
                                              weight: FontWeight.w800,
                                              height: 1.25,
                                              spacing: -.6)),
                                      const SizedBox(height: 4),
                                      Row(children: [
                                        if (!loading &&
                                            list.error == null &&
                                            !(outOfRegion &&
                                                items.isEmpty)) ...[
                                          Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                  color: Color(0xFF1E8A4C),
                                                  shape: BoxShape.circle)),
                                          const SizedBox(width: 6)
                                        ],
                                        Flexible(
                                            child: Text(
                                                outOfRegion && items.isEmpty
                                                    ? 'Not live here yet · coming soon'
                                                    : list.error != null
                                                        ? 'Unable to load stays. Please retry.'
                                                        : loading
                                                            ? 'Finding stays closest to you…'
                                                            : '$total ${total == 1 ? 'stay' : 'stays'} · nearest first · live prices',
                                                style: lato(
                                                    size: 12.5,
                                                    color: V2.meta))),
                                      ]),
                                      if (map)
                                        Container(
                                            margin:
                                                const EdgeInsets.only(top: 12),
                                            height: MediaQuery.sizeOf(context)
                                                    .height *
                                                .6,
                                            clipBehavior: Clip.antiAlias,
                                            decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(16),
                                                border:
                                                    Border.all(color: V2.line)),
                                            child: LiveMap(
                                                hotels: items, centre: centre)),
                                      const SizedBox(height: 12),
                                      if (!map)
                                        LayoutBuilder(builder: (_, c) {
                                          final w =
                                              (c.maxWidth - 14 * (cols - 1)) /
                                                  cols;
                                          return Wrap(
                                              spacing: 14,
                                              runSpacing: 14,
                                              children: [
                                                for (final h in items)
                                                  SizedBox(
                                                      width: w,
                                                      child: ListCard(h))
                                              ]);
                                        }),
                                      if (placeSet &&
                                          list.error == null &&
                                          !list.busy &&
                                          list.done &&
                                          items.isEmpty &&
                                          outOfRegion)
                                        ComingSoon(
                                            city: (urlPlace ?? text)
                                                .replaceAll('-', ' ')
                                                .split(' ')
                                                .map(_cap)
                                                .join(' '),
                                            point: resolved ??
                                                (urlLat != null
                                                    ? {
                                                        'lat': num.tryParse(
                                                            urlLat!),
                                                        'lng': num.tryParse(
                                                            urlLng ?? '')
                                                      }
                                                    : null)),
                                      if (placeSet &&
                                          list.error == null &&
                                          !list.busy &&
                                          (list.done || strictEmpty) &&
                                          items.isEmpty &&
                                          !outOfRegion)
                                        type == 'all' &&
                                                filters.isEmpty &&
                                                minPrice.isEmpty &&
                                                maxPrice.isEmpty &&
                                                minRating.isEmpty
                                            ? SoldOut(
                                                where: (urlPlace ?? text)
                                                    .replaceAll('-', ' '),
                                                what: 'stays',
                                                onRetry: apply)
                                            : V2Empty(
                                                type == 'all'
                                                    ? 'No stays match these filters'
                                                    : 'No ${_typePlural[type] ?? 'stays'} here yet',
                                                body: type == 'all'
                                                    ? 'Try removing a filter or widening the area.'
                                                    : 'New stays are added every week. See every stay nearby in the meantime.',
                                                action: Wrap(
                                                    spacing: 8,
                                                    runSpacing: 8,
                                                    alignment:
                                                        WrapAlignment.center,
                                                    children: [
                                                      if (type != 'all')
                                                        SizedBox(
                                                            width: 150,
                                                            child: V2Btn(
                                                                'See all stays',
                                                                onTap: () {
                                                              setState(() =>
                                                                  type = 'all');
                                                              apply();
                                                            })),
                                                      SizedBox(
                                                          width: 150,
                                                          child: V2Btn(
                                                              'Clear filters',
                                                              ghost: true,
                                                              onTap: () {
                                                            clearAll();
                                                            apply();
                                                          })),
                                                    ])),
                                      if (loading)
                                        SlowLoader(
                                            what: 'stays',
                                            cards: map ? 3 : 4,
                                            onRetry: apply),
                                      if (items.isNotEmpty && list.busy)
                                        Padding(
                                            padding: const EdgeInsets.all(18),
                                            child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  const SizedBox(
                                                      width: 16,
                                                      height: 16,
                                                      child:
                                                          CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color: V2.red)),
                                                  const SizedBox(width: 8),
                                                  Text('Loading more stays…',
                                                      style: v2sub(13))
                                                ])),
                                      if (nearMe &&
                                          s.point == null &&
                                          s.locTried &&
                                          !list.busy &&
                                          items.isEmpty)
                                        V2Empty('Location needed',
                                            body:
                                                'Select an area or allow location access.',
                                            icon: Icons.location_off_outlined,
                                            action: SizedBox(
                                                width: 200,
                                                child: V2Btn('Use my location',
                                                    onTap: () =>
                                                        Location.locate(s)))),
                                      if (list.error != null)
                                        V2Empty('Couldn’t load stays',
                                            body:
                                                'Please check your internet and try again.',
                                            icon: Icons.wifi_off_rounded,
                                            action: SizedBox(
                                                width: 140,
                                                child: V2Btn('Retry',
                                                    onTap: apply))),
                                      if (!list.done &&
                                          !list.busy &&
                                          items.isNotEmpty)
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(top: 14),
                                            child: Center(
                                                child: SizedBox(
                                                    width: 220,
                                                    child: V2Btn(
                                                        'See more stays',
                                                        ghost: true,
                                                        onTap: () =>
                                                            list.more())))),
                                    ]))),
                      ]))),
        ]));
  }

  void _edit() => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: V2.page,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Edit your search',
                    style: lato(size: 17, weight: FontWeight.w800)),
                const SizedBox(height: 12),
                const SearchBox(red: true),
              ])));

  void _openSort() => showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
          child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Sort by',
                        style: lato(size: 18, weight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (final (k, l) in _sorts)
                      InkWell(
                          onTap: () {
                            Navigator.pop(c);
                            setState(() => sort = k);
                            apply();
                          },
                          child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: const BoxDecoration(
                                  border:
                                      Border(top: BorderSide(color: V2.line))),
                              child: Row(children: [
                                Icon(
                                    sort == k
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    color: sort == k ? V2.red : V2.meta,
                                    size: 20),
                                const SizedBox(width: 10),
                                Text(l,
                                    style: lato(
                                        size: 15,
                                        weight: sort == k
                                            ? FontWeight.w700
                                            : FontWeight.w500)),
                              ]))),
                  ]))));

  void _openFilters() async {
    await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (_) =>
            FractionallySizedBox(heightFactor: .92, child: _FilterSheet(this)));
    apply();
  }
}

/// Filters / sort / Nearby / Map buttons under the place card (sort is the black one).
class _TopBtn extends StatelessWidget {
  const _TopBtn(this.label, this.icon,
      {required this.onTap, this.dark = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool dark;
  @override
  Widget build(BuildContext context) => Material(
      color: dark ? V2.ink : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: dark ? V2.ink : V2.line)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
              height: 40,
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 16, color: dark ? Colors.white : V2.ink),
                const SizedBox(width: 5),
                Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: lato(
                            size: 13,
                            weight: FontWeight.w700,
                            color: dark ? Colors.white : V2.ink))),
              ]))));
}

/// The full filter panel (same groups as the website).
class _FilterSheet extends StatefulWidget {
  const _FilterSheet(this.st);
  final _SearchScreenState st;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  final open = <String>{};
  late final nameC = TextEditingController(text: widget.st.pname),
      minC = TextEditingController(text: widget.st.minPrice),
      maxC = TextEditingController(text: widget.st.maxPrice);
  void up(VoidCallback f) {
    widget.st.refresh(f);
    setState(() {});
  }

  void flip(Set<String> s, String v) =>
      up(() => s.contains(v) ? s.remove(v) : s.add(v));

  Widget group(String t, List<Widget> children, {String? k, int cap = 6}) {
    final many = k != null && children.length > cap;
    return Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: V2.line))),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t, style: lato(size: 15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          ...(many && !open.contains(k) ? children.take(cap) : children),
          if (many)
            Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    onPressed: () => setState(
                        () => open.contains(k) ? open.remove(k) : open.add(k)),
                    child: Text(
                        open.contains(k)
                            ? 'Show less'
                            : 'Show all ${children.length}',
                        style: lato(
                            size: 13,
                            weight: FontWeight.w700,
                            color: V2.red)))),
        ]));
  }

  Widget box(String l, bool on, VoidCallback onTap,
          {Object? n, bool radio = false}) =>
      InkWell(
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Icon(
                    radio
                        ? (on
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded)
                        : (on
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded),
                    color: on ? V2.red : V2.meta,
                    size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(l, style: lato(size: 14.5))),
                if (n != null)
                  Text('$n', style: lato(size: 13, color: V2.meta)),
              ])));
  List facet(String k) => (widget.st.facets?[k] as List?) ?? const [];
  Object? amenN(String v) {
    for (final a in facet('amen')) {
      if (a is Map && a['value'] == v) return a['n'];
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st, s = context.watch<AppState>();
    final pr =
        st.facets?['price'] is Map ? st.facets!['price'] as Map : const {};
    final amen = facet('amen').whereType<Map>().toList();
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 6),
          child: Row(children: [
            Expanded(
                child: Text('Filters',
                    style: lato(size: 18, weight: FontWeight.w800))),
            TextButton(
                onPressed: () {
                  st.clearAll();
                  nameC.clear();
                  minC.clear();
                  maxC.clear();
                  setState(() {});
                },
                child: Text('Clear all',
                    style: lato(
                        size: 13, weight: FontWeight.w700, color: V2.ink))),
          ])),
      Expanded(
          child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
            group('Property name', [
              TextField(
                  controller: nameC,
                  onChanged: (v) => st.pname = v,
                  decoration:
                      const InputDecoration(hintText: 'For example: Hyatt'))
            ]),
            group('Price per night (${s.currency})', [
              Row(children: [
                Expanded(
                    child: TextField(
                        controller: minC,
                        keyboardType: TextInputType.number,
                        onChanged: (v) => st.minPrice = v.trim(),
                        decoration: InputDecoration(
                            hintText: toNum(pr['min']) != null
                                ? 'Min ${toNum(pr['min'])!.floor()}'
                                : 'Min'))),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text('to', style: v2sub(13))),
                Expanded(
                    child: TextField(
                        controller: maxC,
                        keyboardType: TextInputType.number,
                        onChanged: (v) => st.maxPrice = v.trim(),
                        decoration: InputDecoration(
                            hintText: toNum(pr['max']) != null
                                ? 'Max ${toNum(pr['max'])!.ceil()}'
                                : 'Max'))),
              ])
            ]),
            group('Popular filters', [
              for (final k in ['bf', 'pool', 'parking', 'couple'])
                box(k == 'couple' ? 'Couple friendly' : _amenLabel[k]!,
                    st.filters.contains(k), () => flip(st.filters, k),
                    n: amenN(k))
            ]),
            if (facet('ptypes').isNotEmpty)
              group('Property type', k: 'ptypes', [
                for (final b in facet('ptypes').whereType<Map>())
                  box('${b['value']}', st.ptypes.contains('${b['value']}'),
                      () => flip(st.ptypes, '${b['value']}'),
                      n: b['n'])
              ]),
            group('Stay type', [
              for (final (k, l) in _types.skip(1))
                box(l, st.type == k,
                    () => up(() => st.type = st.type == k ? 'all' : k),
                    n: (k == 'homestay-bnb'
                            ? ['homestay-bnb', 'homestay', 'bnb']
                            : [k])
                        .fold<num>(
                            0,
                            (sum, kk) =>
                                sum +
                                (toNum(facet('kinds')
                                        .whereType<Map>()
                                        .firstWhere((x) => x['value'] == kk,
                                            orElse: () => const {})['n']) ??
                                    0)))
            ]),
            group('Star rating', [
              for (final v in [5, 4, 3, 2, 1])
                box('${'★' * v} $v star', st.starList.contains('$v'),
                    () => flip(st.starList, '$v'),
                    n: toNum(facet('stars').whereType<Map>().firstWhere(
                            (x) => '${x['value']}' == '$v',
                            orElse: () => const {})['n']) ??
                        0)
            ]),
            group('Guest rating', [
              for (final (v, l) in const [
                ('9', 'Wonderful: 9+'),
                ('8', 'Very good: 8+'),
                ('7', 'Good: 7+'),
                ('6', 'Pleasant: 6+')
              ])
                box(l, st.minRating == v,
                    () => up(() => st.minRating = st.minRating == v ? '' : v),
                    radio: true)
            ]),
            group('Distance', [
              for (final v in const ['1', '3', '5', '10', '25', '50', '100'])
                box('Less than $v km', st.maxKm == v,
                    () => up(() => st.maxKm = st.maxKm == v ? '' : v),
                    radio: true)
            ]),
            if (facet('meals').isNotEmpty)
              group('Meal type', [
                for (final b in facet('meals').whereType<Map>())
                  box('${b['value']}', st.meals.contains('${b['value']}'),
                      () => flip(st.meals, '${b['value']}'),
                      n: b['n'])
              ]),
            if (facet('rooms').isNotEmpty)
              group('Room type', k: 'rooms', [
                for (final b in facet('rooms').whereType<Map>())
                  box('${b['value']}', st.roomTypes.contains('${b['value']}'),
                      () => flip(st.roomTypes, '${b['value']}'),
                      n: b['n'])
              ]),
            if (amen.any((a) => _roomAmen.contains(a['value'])))
              group('Room amenities', [
                for (final a
                    in amen.where((a) => _roomAmen.contains(a['value'])))
                  box(
                      _amenLabel['${a['value']}'] ?? '${a['value']}',
                      st.filters.contains('${a['value']}'),
                      () => flip(st.filters, '${a['value']}'),
                      n: a['n'])
              ]),
            if (facet('brands').isNotEmpty)
              group('Brand', k: 'brands', [
                for (final b in facet('brands').whereType<Map>())
                  box('${b['value']}', st.brands.contains('${b['value']}'),
                      () => flip(st.brands, '${b['value']}'),
                      n: b['n'])
              ]),
            if (facet('areas').isNotEmpty)
              group('Popular areas', k: 'areas', [
                for (final b in facet('areas').whereType<Map>())
                  box('${b['value']}', st.areas.contains('${b['value']}'),
                      () => flip(st.areas, '${b['value']}'),
                      n: b['n'])
              ]),
            if (amen.any((a) =>
                !_roomAmen.contains(a['value']) &&
                !_shownAbove.contains(a['value'])))
              group('Facilities', k: 'amen', [
                for (final a in amen.where((a) =>
                    !_roomAmen.contains(a['value']) &&
                    !_shownAbove.contains(a['value'])))
                  box(
                      _amenLabel['${a['value']}'] ?? '${a['value']}',
                      st.filters.contains('${a['value']}'),
                      () => flip(st.filters, '${a['value']}'),
                      n: a['n'])
              ]),
            group('More', [
              for (final (k, l) in _more)
                box(l, st.filters.contains(k), () => flip(st.filters, k))
            ]),
            const SizedBox(height: 20),
          ])),
      SafeArea(
          top: false,
          child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: V2Btn('Show stays', onTap: () => Navigator.pop(context)))),
    ]);
  }
}

/// Search result card (website ListCard): photo 16:9 with Live deal, heart, "300 m away"; name + gold ★ rating; type · area · reviews;
/// tags + Climate impact; price / night + All inclusive.
class ListCard extends StatelessWidget {
  const ListCard(this.h, {super.key});
  final Map h;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final tags = ((h['tags'] as List?) ?? [])
        .map((e) => '$e')
        .where((t) => t.isNotEmpty && !t.toLowerCase().contains('pay at hotel'))
        .toList();
    final r = toNum(h['rating']) ?? 0,
        n = toNum(h['reviewCount'])?.toInt() ?? 0,
        price = toNum(h['price']);
    final where = [_cleanType(h['type']), '${h['area'] ?? ''}']
        .where((x) => x.isNotEmpty && x != 'null')
        .join(' · ');
    return Container(
        decoration: v2card(radius: 18),
        clipBehavior: Clip.antiAlias,
        child: Material(
            color: Colors.transparent,
            child: InkWell(
                onTap: () => context.push('/hotel/${h['hotelId']}'),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(
                          aspectRatio: 16 / 10,
                          child: Stack(fit: StackFit.expand, children: [
                            Photo(h['photo']?.toString(), radius: 0),
                            const Positioned(left: 0, top: 0, child: LiveTag()),
                            Positioned(
                                right: 10,
                                top: 10,
                                child: FavButton('${h['hotelId']}', size: 34)),
                            if (h['distanceKm'] != null)
                              Positioned(
                                  left: 10,
                                  bottom: 10,
                                  child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 9, vertical: 5),
                                      decoration: const ShapeDecoration(
                                          color: Colors.white,
                                          shape: StadiumBorder()),
                                      child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                                Icons.location_on_outlined,
                                                size: 13,
                                                color: V2.red),
                                            const SizedBox(width: 4),
                                            Text(
                                                '${kmText(h['distanceKm'])} away',
                                                style: lato(
                                                    size: 12,
                                                    weight: FontWeight.w700))
                                          ]))),
                          ])),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                          child: Text('${h['name'] ?? ''}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: lato(
                                                  size: 17,
                                                  weight: FontWeight.w800,
                                                  height: 1.25,
                                                  spacing: -.3))),
                                      if (r > 0)
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(left: 8),
                                            child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                    color: V2.goldBg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8)),
                                                child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                          Icons.star_rounded,
                                                          size: 13,
                                                          color: Color(
                                                              0xFFE8A400)),
                                                      const SizedBox(width: 2),
                                                      Text('${h['rating']}',
                                                          style: lato(
                                                              size: 12.5,
                                                              weight: FontWeight
                                                                  .w800,
                                                              color: V2.gold))
                                                    ]))),
                                    ]),
                                const SizedBox(height: 4),
                                Text.rich(TextSpan(children: [
                                  TextSpan(
                                      text: where,
                                      style: lato(size: 13, color: V2.meta)),
                                  if (r > 0 && n > 0)
                                    TextSpan(
                                        text: ' · $n reviews',
                                        style: lato(size: 13, color: V2.meta))
                                ])),
                                const SizedBox(height: 10),
                                Wrap(spacing: 6, runSpacing: 6, children: [
                                  if (r == 0) _tag('New on Last Minutes Deal'),
                                  for (final t in tags) _tag(t),
                                  const EcoChip2(),
                                ]),
                                Container(
                                    margin: const EdgeInsets.only(top: 12),
                                    padding: const EdgeInsets.only(top: 12),
                                    width: double.infinity,
                                    decoration: const BoxDecoration(
                                        border: Border(
                                            top: BorderSide(color: V2.line))),
                                    child: price == null
                                        ? Text(
                                            '${h['priceLabel'] ?? 'Ask for price'}',
                                            style: lato(
                                                size: 18,
                                                weight: FontWeight.w800))
                                        : Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                                Text.rich(TextSpan(children: [
                                                  TextSpan(
                                                      text: money(price,
                                                          '${h['currency'] ?? s.currency}'),
                                                      style: lato(
                                                          size: 20,
                                                          weight:
                                                              FontWeight.w800)),
                                                  TextSpan(
                                                      text: ' / night',
                                                      style: lato(
                                                          size: 12.5,
                                                          color: V2.meta))
                                                ])),
                                                Text('All inclusive',
                                                    style: lato(
                                                        size: 12,
                                                        color: V2.meta)),
                                              ])),
                              ])),
                    ]))));
  }

  Widget _tag(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration:
          BoxDecoration(color: V2.soft, borderRadius: BorderRadius.circular(8)),
      child: Text(t,
          style: lato(size: 12, weight: FontWeight.w700, color: V2.ink2)));
}

/// Near me row card (website RowCard): photo left with Live deal, name, km · type, Climate impact, price / night, gold rating.
class RowCard extends StatelessWidget {
  const RowCard(this.h, {super.key});
  final Map h;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final r = toNum(h['rating']) ?? 0, price = toNum(h['price']);
    return Container(
        decoration: v2card(radius: 18),
        clipBehavior: Clip.antiAlias,
        child: Material(
            color: Colors.transparent,
            child: InkWell(
                onTap: () => context.push('/hotel/${h['hotelId']}'),
                child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: IntrinsicHeight(
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                          SizedBox(
                              width: 112,
                              height: 112,
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Stack(fit: StackFit.expand, children: [
                                    Photo(h['photo']?.toString(), radius: 0),
                                    const Positioned(
                                        left: 0, top: 0, child: LiveTag())
                                  ]))),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                const SizedBox(height: 2),
                                Text('${h['name'] ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: lato(
                                        size: 16,
                                        weight: FontWeight.w800,
                                        spacing: -.3)),
                                const SizedBox(height: 3),
                                Row(children: [
                                  if (h['distanceKm'] != null) ...[
                                    const Icon(Icons.location_on_outlined,
                                        size: 14, color: V2.red),
                                    const SizedBox(width: 3),
                                    Text(kmText(h['distanceKm']),
                                        style: lato(
                                            size: 13, weight: FontWeight.w700)),
                                    if (_cleanType(h['type']).isNotEmpty)
                                      Text('  ·  ',
                                          style: lato(size: 13, color: V2.meta))
                                  ],
                                  Flexible(
                                      child: Text(_cleanType(h['type']),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              lato(size: 13, color: V2.meta))),
                                ]),
                                const SizedBox(height: 6),
                                const EcoChip2(small: true),
                                const Spacer(),
                                Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                          child: price == null
                                              ? Text(
                                                  '${h['priceLabel'] ?? 'Ask for price'}',
                                                  style: lato(
                                                      size: 16,
                                                      weight: FontWeight.w800))
                                              : Text.rich(TextSpan(children: [
                                                  TextSpan(
                                                      text: money(price,
                                                          '${h['currency'] ?? s.currency}'),
                                                      style: lato(
                                                          size: 18,
                                                          weight:
                                                              FontWeight.w800)),
                                                  TextSpan(
                                                      text: ' / night',
                                                      style: lato(
                                                          size: 12,
                                                          color: V2.meta))
                                                ]))),
                                      if (r > 0)
                                        Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                                color: V2.goldBg,
                                                borderRadius:
                                                    BorderRadius.circular(7)),
                                            child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.star_rounded,
                                                      size: 11,
                                                      color: Color(0xFFE8A400)),
                                                  const SizedBox(width: 2),
                                                  Text('${h['rating']}',
                                                      style: lato(
                                                          size: 11.5,
                                                          weight:
                                                              FontWeight.w800,
                                                          color: V2.gold))
                                                ])),
                                    ]),
                              ])),
                        ]))))));
  }
}

/// Near me (website Near.jsx): title + live count · search box · location card · distance 100/20/5/1 km + Map · list ·
/// "Near me, for every need" · "Near places around you".
const nearNeeds = [
  ('best-price', 'Best price near me', Icons.local_offer_outlined),
  ('couple-friendly', 'Couple friendly near me', Icons.favorite_border_rounded),
  ('hourly', 'Hourly hotels near me', Icons.schedule_rounded),
  ('pool', 'Hotels with pool near me', Icons.pool_rounded),
  ('pet-friendly', 'Pet friendly near me', Icons.pets_outlined),
  ('5-star', '5-star near me', Icons.workspace_premium_outlined),
  ('family', 'Family hotels near me', Icons.family_restroom_rounded),
  ('villas', 'Villas near me', Icons.villa_outlined)
];
const nearPlaces = [
  ('station', 'railway station', Icons.train_outlined),
  ('airport', 'airport', Icons.flight_rounded),
  ('metro', 'metro', Icons.subway_outlined),
  ('hospital', 'hospital', Icons.local_hospital_outlined),
  ('landmark', 'landmarks', Icons.account_balance_outlined)
];

class NearScreen extends StatefulWidget {
  const NearScreen({super.key, this.need});
  final String? need;
  @override
  State<NearScreen> createState() => _NearScreenState();
}

class _NearScreenState extends State<NearScreen> {
  int radius = 100;
  bool map = false;
  String _key = '';
  late final list = Paged((o) => widget.need != null
      ? api.near(widget.need!, {'offset': o, 'radiusKm': radius})
      : api.nearby({'offset': o, 'radiusKm': radius}));
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    list.addListener(() {
      if (mounted) setState(() {});
    });
    scroll.addListener(() => list.onScroll(scroll));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    final k =
        '${s.point}|${s.currency}|${s.checkin}|${s.checkout}|${s.rooms}|$radius';
    if (s.point != null && k != _key) {
      _key = k;
      list.reset();
    }
  }

  void _setRadius(int km) {
    setState(() => radius = km);
    final s = context.read<AppState>();
    if (s.point != null) {
      _key =
          '${s.point}|${s.currency}|${s.checkin}|${s.checkout}|${s.rooms}|$radius';
      list.reset();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>(), p = R.pad(context);
    final need = widget.need;
    final title =
        '${list.extra['title'] ?? (need == 'best-price' ? 'Best hotel deals near me tonight' : need != null ? 'Hotels near me' : 'Last minute hotels tonight near me')}';
    final total = (list.extra['total'] as num?)?.toInt();
    final where = [s.where?['area'], s.where?['city']]
        .where((x) => x != null && '$x'.isNotEmpty)
        .join(', ');
    final cols = R.cols(context, phone: 1, tablet: 2, desktop: 3);
    return Scaffold(
        backgroundColor: V2.page,
        appBar: v2Bar(context, title,
            sub: total != null
                ? '$total live stays'
                : (s.point == null
                    ? 'Finding your location…'
                    : 'Loading live stays…')),
        body: RefreshIndicator(
            color: V2.red,
            onRefresh: () => list.reset(),
            child: ListView(
                controller: scroll,
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  MaxWidth(
                      child: Padding(
                          padding: EdgeInsets.fromLTRB(p, 12, p, 0),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SearchBox(red: true),
                                const SizedBox(height: 12),
                                Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: v2card(radius: 16),
                                    child: Row(children: [
                                      Container(
                                          width: 34,
                                          height: 34,
                                          decoration: const BoxDecoration(
                                              color: Color(0xFFFDECEE),
                                              shape: BoxShape.circle),
                                          child: const Icon(
                                              Icons.location_on_outlined,
                                              size: 17,
                                              color: V2.red)),
                                      const SizedBox(width: 10),
                                      Expanded(
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                            Text(
                                                s.where != null
                                                    ? 'Showing stays near ${where.isEmpty ? 'you' : where}'
                                                    : 'Finding your location…',
                                                style: lato(
                                                    size: 13.5,
                                                    weight: FontWeight.w700)),
                                            Text(
                                                'Using your location${s.where?['country'] != null ? ' · ${s.where!['country']}' : ''}',
                                                style: lato(
                                                    size: 12, color: V2.meta)),
                                          ])),
                                      Material(
                                          color: Colors.white,
                                          shape: const CircleBorder(
                                              side: BorderSide(color: V2.line)),
                                          child: InkWell(
                                              customBorder:
                                                  const CircleBorder(),
                                              onTap: () => Location.locate(s),
                                              child: const SizedBox(
                                                  width: 34,
                                                  height: 34,
                                                  child: Icon(
                                                      Icons.refresh_rounded,
                                                      size: 17)))),
                                    ])),
                                const SizedBox(height: 12),
                                Text('Distance',
                                    style: lato(
                                        size: 12.5,
                                        weight: FontWeight.w700,
                                        color: V2.ink2)),
                                const SizedBox(height: 6),
                                Row(children: [
                                  Material(
                                      color: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          side:
                                              const BorderSide(color: V2.line)),
                                      child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          onTap: () =>
                                              setState(() => map = !map),
                                          child: SizedBox(
                                              width: 56,
                                              height: 52,
                                              child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Icon(
                                                        map
                                                            ? Icons
                                                                .view_agenda_outlined
                                                            : Icons
                                                                .map_outlined,
                                                        size: 17),
                                                    Text(map ? 'List' : 'Map',
                                                        style: lato(
                                                            size: 12,
                                                            weight: FontWeight
                                                                .w700)),
                                                  ])))),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                              color: const Color(0xFFF1F2F4),
                                              borderRadius:
                                                  BorderRadius.circular(14)),
                                          child: Row(children: [
                                            for (final (km, ic) in const [
                                              (100, Icons.apartment_rounded),
                                              (
                                                20,
                                                Icons.directions_car_outlined
                                              ),
                                              (5, Icons.pedal_bike_rounded),
                                              (1, Icons.directions_walk_rounded)
                                            ])
                                              Expanded(
                                                  child: GestureDetector(
                                                      onTap: () =>
                                                          _setRadius(km),
                                                      child: AnimatedContainer(
                                                        duration:
                                                            const Duration(
                                                                milliseconds:
                                                                    180),
                                                        height: 44,
                                                        decoration: BoxDecoration(
                                                            color: radius == km
                                                                ? Colors.white
                                                                : Colors
                                                                    .transparent,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        11),
                                                            boxShadow:
                                                                radius == km
                                                                    ? const [
                                                                        BoxShadow(
                                                                            color: Color(
                                                                                0x14000000),
                                                                            blurRadius:
                                                                                4,
                                                                            offset:
                                                                                Offset(0, 1))
                                                                      ]
                                                                    : null),
                                                        child: Column(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            children: [
                                                              Icon(ic,
                                                                  size: 16,
                                                                  color: radius ==
                                                                          km
                                                                      ? V2.red
                                                                      : V2.ink2),
                                                              Text('$km km',
                                                                  style: lato(
                                                                      size: 12,
                                                                      weight: radius ==
                                                                              km
                                                                          ? FontWeight
                                                                              .w800
                                                                          : FontWeight
                                                                              .w600))
                                                            ]),
                                                      ))),
                                          ]))),
                                ]),
                                if (map && s.point != null)
                                  Container(
                                      margin: const EdgeInsets.only(top: 12),
                                      height: 320,
                                      clipBehavior: Clip.antiAlias,
                                      decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(color: V2.line)),
                                      child: LiveMap(
                                          hotels: list.items,
                                          centre: (list.extra['place'] is Map &&
                                                  (list.extra['place']
                                                          as Map)['lat'] !=
                                                      null)
                                              ? list.extra['place'] as Map
                                              : s.point)),
                                const SizedBox(height: 18),
                                Text(
                                    need == 'best-price'
                                        ? 'Cheap rooms near me tonight'
                                        : need != null
                                            ? title
                                            : 'Available hotels near me for tonight',
                                    style: lato(
                                        size: 21,
                                        weight: FontWeight.w800,
                                        height: 1.2,
                                        spacing: -.6)),
                                const SizedBox(height: 12),
                                LayoutBuilder(builder: (_, c) {
                                  final w =
                                      (c.maxWidth - 12 * (cols - 1)) / cols;
                                  return Wrap(
                                      spacing: 12,
                                      runSpacing: 12,
                                      children: [
                                        for (final h in list.items)
                                          SizedBox(width: w, child: RowCard(h))
                                      ]);
                                }),
                                if (list.busy)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: list.items.isEmpty
                                          ? const SlowLoader(cards: 3)
                                          : Container(
                                              height: 128,
                                              decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFFF1F2F4),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          18)))),
                                if (s.point == null && s.locTried)
                                  V2Empty('Location needed',
                                      body:
                                          'Allow location access to see stays around you.',
                                      icon: Icons.location_off_outlined,
                                      action: SizedBox(
                                          width: 200,
                                          child: V2Btn('Use my location',
                                              onTap: () =>
                                                  Location.locate(s)))),
                                if (list.error != null)
                                  V2Empty('Unable to load stays',
                                      body:
                                          'This filter could not load right now.',
                                      icon: Icons.wifi_off_rounded,
                                      action: SizedBox(
                                          width: 140,
                                          child: V2Btn('Retry',
                                              onTap: () => list.reset()))),
                                if (list.extra['outOfRegion'] == true)
                                  ComingSoon(
                                      city: '${s.where?['city'] ?? ''}',
                                      point: s.point),
                                if (list.extra['outOfRegion'] != true &&
                                    list.error == null &&
                                    !list.busy &&
                                    list.done &&
                                    list.items.isEmpty &&
                                    s.point != null)
                                  const V2Empty('No live stays here right now',
                                      body:
                                          'Try a wider radius or another area.'),
                                const SizedBox(height: 24),
                                Text('Near me, for every need',
                                    style: v2h2(context)),
                                const SizedBox(height: 10),
                                LayoutBuilder(builder: (_, c) {
                                  final n = R.wide(context) ? 4 : 2;
                                  final w = (c.maxWidth - 8 * (n - 1)) / n;
                                  return Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final (k, t, ic) in nearNeeds)
                                          SizedBox(
                                              width: w,
                                              child: Material(
                                                  color: need == k
                                                      ? V2.ink
                                                      : Colors.white,
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              14),
                                                      side: BorderSide(
                                                          color: need == k
                                                              ? V2.ink
                                                              : V2.line)),
                                                  child: InkWell(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              14),
                                                      onTap: () => context
                                                          .push('/near/$k'),
                                                      child: Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(10),
                                                          child: Row(children: [
                                                            Tile(ic,
                                                                tone: 'red',
                                                                small: true),
                                                            const SizedBox(
                                                                width: 8),
                                                            Expanded(
                                                                child: Text(t,
                                                                    style: lato(
                                                                        size:
                                                                            13,
                                                                        weight: FontWeight
                                                                            .w700,
                                                                        color: need ==
                                                                                k
                                                                            ? Colors
                                                                                .white
                                                                            : V2
                                                                                .ink,
                                                                        height:
                                                                            1.25))),
                                                          ]))))),
                                      ]);
                                }),
                                const SizedBox(height: 24),
                                Text('Near places around you',
                                    style: v2h2(context)),
                                const SizedBox(height: 10),
                                Wrap(spacing: 8, runSpacing: 8, children: [
                                  for (final (k, t, ic) in nearPlaces)
                                    V2Chip('Hotels near $t',
                                        icon: ic,
                                        on: need == k,
                                        onTap: () => context.push('/near/$k'))
                                ]),
                              ]))),
                  const MaxWidth(child: AppEnd()),
                ])));
  }
}
