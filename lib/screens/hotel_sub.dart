import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../services/format.dart';
import '../state/app_state.dart';
import '../widgets/coming_soon.dart';
import '../widgets/live_map.dart';
import '../widgets/ui.dart' show Photo;
import '../widgets/v2.dart';
import 'hotel.dart'
    show
        startBooking,
        cleanText,
        nice,
        facIcon,
        nearIcon,
        titleCase,
        dateTimeText;

/// Hotel inner pages (website HotelSub, v2 style): Room details · All photos (+ full screen viewer) · Guest reviews · Amenities · Location.

/// Loads the hotel once and builds the page.
class _HotelPage extends StatelessWidget {
  const _HotelPage({required this.id, required this.builder});
  final String id;
  final Widget Function(BuildContext, Map) builder;
  @override
  Widget build(BuildContext context) => FutureBuilder(
      future: api.hotel(id),
      builder: (c, snap) {
        if (snap.hasError)
          return Scaffold(
              backgroundColor: V2.page,
              appBar: v2Bar(c, 'Stay', back: '/hotel/$id'),
              body: V2Empty('We couldn’t open this stay',
                  body: 'Please check your internet and try again.',
                  icon: Icons.wifi_off_rounded));
        if (!snap.hasData)
          return Scaffold(
              backgroundColor: V2.page,
              appBar: v2Bar(c, '', back: '/hotel/$id'),
              body: const Padding(
                  padding: EdgeInsets.all(16),
                  child: SlowLoader(compact: true)));
        return builder(c, snap.data as Map);
      });
}

String _locality(Map h) {
  final a = [cleanText(h['area']), titleCase(cleanText(h['city']))]
      .where((x) => x.isNotEmpty)
      .join(', ');
  return a.isEmpty ? cleanText(h['address']) : a;
}

// ---------------- Room ----------------
class RoomScreen extends StatelessWidget {
  const RoomScreen({super.key, required this.id, required this.roomId});
  final String id, roomId;
  @override
  Widget build(BuildContext context) => _HotelPage(
      id: id,
      builder: (c, h) => _Room(h: h, roomId: Uri.decodeComponent(roomId)));
}

class _Room extends StatefulWidget {
  const _Room({required this.h, required this.roomId});
  final Map h;
  final String roomId;
  @override
  State<_Room> createState() => _RoomState();
}

class _RoomState extends State<_Room> {
  List? rooms;
  String rf = 'all', _key = '';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    final k = '${s.currency}|${s.checkin}|${s.checkout}|${s.rooms}';
    if (k != _key) {
      _key = k;
      _loadRates();
    }
  }

  int _generation = 0;
  bool rateError = false;
  Future<void> _loadRates() async {
    final generation = ++_generation;
    setState(() {
      rooms = null;
      rateError = false;
    });
    try {
      final r = await api.rates('${widget.h['hotelId']}');
      if (mounted && generation == _generation)
        setState(() => rooms = r['rooms'] as List);
    } catch (_) {
      if (mounted && generation == _generation)
        setState(() => rateError = true);
    }
  }

  bool _match(Map r) =>
      rf == 'all' ||
      (rf == 'free' && r['refundable'] == true) ||
      (rf == 'nr' && r['refundable'] != true) ||
      (rf == 'bf' &&
          RegExp('breakfast|board|meal', caseSensitive: false)
              .hasMatch('${r['boardName'] ?? ''} ${r['name'] ?? ''}'));

  @override
  Widget build(BuildContext context) {
    final h = widget.h, s = context.watch<AppState>(), p = R.pad(context);
    if (rateError)
      return Scaffold(
          appBar: v2Bar(context, 'Room'),
          body: V2Empty('Unable to check live rooms',
              action: V2Btn('Retry', onTap: _loadRates)));
    Map? room;
    for (final r in rooms ?? []) {
      if (r is Map && '${r['roomId']}' == widget.roomId) room = r;
    }
    if (rooms != null && room == null) {
      return Scaffold(
          backgroundColor: V2.page,
          appBar: v2Bar(context, 'Room', back: '/hotel/${h['hotelId']}'),
          body: V2Empty('This room is no longer available',
              body: 'Pick another room on the hotel page.',
              action: V2Btn('Back to the hotel',
                  onTap: () => context.go('/hotel/${h['hotelId']}'))));
    }
    final rates = [
      for (final x in (room?['rates'] as List?) ?? [])
        if (x is Map && toNum(x['price']) != null && _match(x)) x
    ]..sort(
        (a, b) => (toNum(a['price']) ?? 0).compareTo(toNum(b['price']) ?? 0));
    final photos = ((room?['photos'] as List?) ?? []).isNotEmpty
        ? (room!['photos'] as List)
        : [null, null, null];
    final loc = _locality(h);
    final facts = [
      (
        Icons.square_foot_rounded,
        'blue',
        'Room size',
        cleanText(room?['size'])
      ),
      (Icons.bed_outlined, 'pink', 'Beds', nice(room?['bed'])),
      (
        Icons.groups_outlined,
        'purple',
        'Sleeps',
        room?['maxOccupancy'] != null ? '${room!['maxOccupancy']} guests' : ''
      ),
      (Icons.landscape_outlined, 'green', 'View', cleanText(room?['view']))
    ].where((x) => x.$4.isNotEmpty).toList();
    final amen = ((room?['amenities'] as List?) ?? [])
        .map(nice)
        .where((x) => x.isNotEmpty)
        .toSet()
        .toList();
    final others = [
      for (final r in rooms ?? [])
        if (r is Map && '${r['roomId']}' != widget.roomId) r
    ];
    Widget sec(String t, Widget child, {String? sub}) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t, style: v2h2(context, 17)),
          if (sub != null)
            Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(sub, style: v2sub())),
          const SizedBox(height: 10),
          child,
        ]));

    return Scaffold(
        backgroundColor: V2.page,
        appBar: v2Bar(context, '${room?['name'] ?? 'Room details'}',
            sub: '${h['name'] ?? ''}', back: '/hotel/${h['hotelId']}'),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          MaxWidth(
              max: 900,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                        height: 220,
                        child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: EdgeInsets.fromLTRB(p, 12, p, 0),
                            itemCount: photos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, i) => SizedBox(
                                width: MediaQuery.sizeOf(context).width *
                                    (R.wide(context) ? .4 : .82),
                                child:
                                    Photo(photos[i]?.toString(), radius: 16)))),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: p),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                  margin: const EdgeInsets.only(top: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: v2card(),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('${room?['name'] ?? '…'}',
                                            style: lato(
                                                size: 22,
                                                weight: FontWeight.w800,
                                                height: 1.2,
                                                spacing: -.6)),
                                        const SizedBox(height: 4),
                                        Text(
                                            '${h['name'] ?? ''}${loc.isNotEmpty ? ' · $loc' : ''}',
                                            style:
                                                lato(size: 13, color: V2.meta)),
                                        const SizedBox(height: 8),
                                        const EcoChip2(),
                                        if (facts.isNotEmpty) ...[
                                          const SizedBox(height: 12),
                                          Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                for (final (ic, tone, l, v)
                                                    in facts)
                                                  SizedBox(
                                                      width: (MediaQuery.sizeOf(
                                                                      context)
                                                                  .width
                                                                  .clamp(0.0,
                                                                      900.0) -
                                                              p * 2 -
                                                              32 -
                                                              8) /
                                                          2,
                                                      child: Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(10),
                                                          decoration: BoxDecoration(
                                                              color: V2.soft,
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          12)),
                                                          child: Row(children: [
                                                            Tile(ic,
                                                                tone: tone),
                                                            const SizedBox(
                                                                width: 8),
                                                            Expanded(
                                                                child: Column(
                                                                    crossAxisAlignment:
                                                                        CrossAxisAlignment
                                                                            .start,
                                                                    children: [
                                                                  Text(l,
                                                                      style: lato(
                                                                          size:
                                                                              11,
                                                                          color:
                                                                              V2.meta)),
                                                                  Text(v,
                                                                      maxLines:
                                                                          2,
                                                                      style: lato(
                                                                          size:
                                                                              13,
                                                                          weight:
                                                                              FontWeight.w700))
                                                                ])),
                                                          ])))
                                              ]),
                                        ],
                                        if (cleanText(room?['description'])
                                            .isNotEmpty)
                                          Padding(
                                              padding: const EdgeInsets.only(
                                                  top: 12),
                                              child: Text(
                                                  cleanText(
                                                      room!['description']),
                                                  style: lato(
                                                      size: 13.5,
                                                      color: V2.ink2,
                                                      height: 1.55))),
                                      ])),
                              sec(
                                  'All options for this room',
                                  sub: room != null
                                      ? '${((room['rates'] as List?) ?? []).length} options · all inclusive prices'
                                      : 'Checking live prices…',
                                  Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              for (final (k, l) in const [
                                                ('all', 'All'),
                                                ('free', 'Free cancellation'),
                                                ('bf', 'Breakfast'),
                                                ('nr', 'Non-refundable')
                                              ])
                                                V2Chip(l,
                                                    on: rf == k,
                                                    onTap: () =>
                                                        setState(() => rf = k))
                                            ]),
                                        const SizedBox(height: 10),
                                        if (rooms == null)
                                          const SlowLoader(
                                              what: 'rooms', cards: 1)
                                        else if (rates.isEmpty)
                                          Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                  'No options match. Try another filter.',
                                                  textAlign: TextAlign.center,
                                                  style: v2sub()))
                                        else
                                          Container(
                                              clipBehavior: Clip.antiAlias,
                                              decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                      color: V2.line)),
                                              child: Column(children: [
                                                for (final (i, x)
                                                    in rates.indexed)
                                                  _rateRow(context, h, room!, x,
                                                      i == 0, i > 0, s),
                                              ])),
                                      ])),
                              if (amen.isNotEmpty)
                                sec(
                                    'Room amenities',
                                    Column(children: [
                                      for (var i = 0; i < amen.length; i += 2)
                                        Padding(
                                            padding: EdgeInsets.only(
                                                top: i == 0 ? 0 : 8),
                                            child: Row(children: [
                                              for (final f in [
                                                amen[i],
                                                if (i + 1 < amen.length)
                                                  amen[i + 1]
                                              ])
                                                Expanded(child:
                                                    Builder(builder: (_) {
                                                  final (ic, tone) = facIcon(f);
                                                  return Row(children: [
                                                    Tile(ic,
                                                        tone: tone,
                                                        small: true),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                        child: Text(f,
                                                            style: lato(
                                                                size: 12.5,
                                                                weight:
                                                                    FontWeight
                                                                        .w600)))
                                                  ]);
                                                })),
                                              if (i + 1 >= amen.length)
                                                const Expanded(
                                                    child: SizedBox()),
                                            ])),
                                    ])),
                              sec(
                                  'Good to know',
                                  Column(children: [
                                    if (h['checkIn'] != null)
                                      V2Row('Check-in', 'From ${h['checkIn']}'),
                                    if (h['checkOut'] != null)
                                      V2Row('Check-out', 'By ${h['checkOut']}'),
                                    if (h['policies'] is Map &&
                                        cleanText((h['policies']
                                                as Map)['children'])
                                            .isNotEmpty)
                                      V2Row(
                                          'Children',
                                          cleanText((h['policies']
                                              as Map)['children'])),
                                    const V2Row('Price',
                                        'All inclusive, taxes shown before you pay'),
                                  ])),
                              if (others.isNotEmpty)
                                sec(
                                    'Other rooms in this hotel',
                                    SizedBox(
                                        height: 170,
                                        child: ListView.separated(
                                            scrollDirection: Axis.horizontal,
                                            itemCount: others.length,
                                            separatorBuilder: (_, __) =>
                                                const SizedBox(width: 10),
                                            itemBuilder: (_, i) {
                                              final r = others[i];
                                              final ph =
                                                  (r['photos'] as List?) ?? [];
                                              final lo =
                                                  ((r['rates'] as List?) ?? [])
                                                      .where((x) =>
                                                          x is Map &&
                                                          toNum(x['price']) !=
                                                              null)
                                                      .map((x) => toNum(
                                                          (x as Map)['price'])!)
                                                      .fold<num?>(
                                                          null,
                                                          (m, v) =>
                                                              m == null || v < m
                                                                  ? v
                                                                  : m);
                                              return SizedBox(
                                                  width: 200,
                                                  child: InkWell(
                                                      onTap: () => context
                                                          .pushReplacement(
                                                              '/hotel/${h['hotelId']}/room/${Uri.encodeComponent('${r['roomId']}')}'),
                                                      child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Photo(
                                                                ph.isNotEmpty
                                                                    ? '${ph[0]}'
                                                                    : h['photo']
                                                                        ?.toString(),
                                                                height: 110,
                                                                radius: 12),
                                                            const SizedBox(
                                                                height: 6),
                                                            Text(
                                                                '${r['name'] ?? 'Room'}',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: lato(
                                                                    size: 13.5,
                                                                    weight: FontWeight
                                                                        .w700)),
                                                            if (lo != null)
                                                              Text(
                                                                  'from ${money(lo, s.currency)} / night',
                                                                  style: lato(
                                                                      size: 12,
                                                                      color: V2
                                                                          .meta)),
                                                          ])));
                                            }))),
                            ])),
                  ])),
        ]));
  }

  Widget _rateRow(BuildContext context, Map h, Map room, Map rate, bool best,
      bool line, AppState s) {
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
                      color: ok ? V2.green : V2.ink2)))
        ]));
    return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white,
            border:
                line ? const Border(top: BorderSide(color: V2.line)) : null),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Wrap(
                    spacing: 6,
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
                                color: best ? Colors.white : V2.ink))))),
          ]),
        ]));
  }
}

// ---------------- Photos ----------------
class PhotosScreen extends StatelessWidget {
  const PhotosScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) =>
      _HotelPage(id: id, builder: (c, h) => _Photos(h: h));
}

class _Photos extends StatefulWidget {
  const _Photos({required this.h});
  final Map h;
  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  String cat = 'All';
  @override
  Widget build(BuildContext context) {
    final h = widget.h, p = R.pad(context);
    final pg = h['photoGroups'] is Map && (h['photoGroups'] as Map).isNotEmpty
        ? h['photoGroups'] as Map
        : null;
    final photos = ((h['photos'] as List?) ?? []).map((x) => '$x').toList();
    final groups = <String, List<String>>{
      if (pg != null)
        for (final e in pg.entries)
          '${e.key}': ((e.value as List?) ?? []).map((x) => '$x').toList()
      else if (photos.isNotEmpty)
        'All': photos
    };
    final shown = cat == 'All'
        ? groups.entries.toList()
        : groups.entries.where((e) => e.key == cat).toList();
    final flat = [for (final e in shown) ...e.value];
    final chips = {'All', ...groups.keys}.toList();
    final cols = R.cols(context, phone: 2, tablet: 3, desktop: 4);
    var n = 0;
    return Scaffold(
        backgroundColor: V2.page,
        appBar: v2Bar(context, 'All photos',
            sub:
                '${h['name'] ?? ''} · ${h['photoCount'] ?? photos.length} photos',
            back: '/hotel/${h['hotelId']}'),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          if (chips.length > 2)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: V2ChipRow(children: [
                  for (final c in chips)
                    V2Chip(c,
                        on: cat == c, onTap: () => setState(() => cat = c))
                ])),
          if (flat.isEmpty)
            const V2Empty('No photos yet',
                body: 'This property has not shared photos.',
                icon: Icons.photo_outlined),
          for (final e in shown)
            MaxWidth(
                child: Padding(
                    padding: EdgeInsets.fromLTRB(p, 12, p, 0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (pg != null)
                            Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text.rich(TextSpan(children: [
                                  TextSpan(
                                      text: e.key,
                                      style: lato(
                                          size: 15, weight: FontWeight.w800)),
                                  TextSpan(
                                      text: ' · ${e.value.length}',
                                      style: lato(size: 13, color: V2.meta))
                                ]))),
                          LayoutBuilder(builder: (_, c) {
                            final w = (c.maxWidth - 6 * (cols - 1)) / cols;
                            return Wrap(spacing: 6, runSpacing: 6, children: [
                              for (final (j, url) in e.value.indexed)
                                Builder(builder: (_) {
                                  final idx = n++;
                                  final big = j == 0;
                                  return GestureDetector(
                                      onTap: () => _viewer(context, flat, idx,
                                          '${h['name'] ?? ''}'),
                                      child: SizedBox(
                                          width: big ? c.maxWidth : w,
                                          height: big ? 210 : 120,
                                          child: Photo(url, radius: 12)));
                                }),
                            ]);
                          }),
                        ]))),
        ]));
  }

  void _viewer(
          BuildContext context, List<String> list, int start, String label) =>
      Navigator.of(context).push(PageRouteBuilder(
          opaque: false,
          barrierColor: const Color(0xF5080A10),
          pageBuilder: (_, __, ___) =>
              _Viewer(list: list, start: start, label: label)));
}

/// Full screen photo viewer: swipe, pinch to zoom, close.
class _Viewer extends StatefulWidget {
  const _Viewer({required this.list, required this.start, required this.label});
  final List<String> list;
  final int start;
  final String label;
  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final pc = PageController(initialPage: widget.start);
  late int i = widget.start;
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
          child: Stack(children: [
        PageView.builder(
            controller: pc,
            itemCount: widget.list.length,
            onPageChanged: (x) => setState(() => i = x),
            itemBuilder: (_, k) => InteractiveViewer(
                child: Center(child: Photo(widget.list[k], radius: 8)))),
        Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
                child: Text('${i + 1} / ${widget.list.length}',
                    style: lato(
                        size: 13,
                        weight: FontWeight.w700,
                        color: Colors.white)))),
        Positioned(
            top: 4,
            right: 8,
            child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 26),
                style: IconButton.styleFrom(backgroundColor: Colors.white24))),
      ])));
}

// ---------------- Reviews ----------------
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) =>
      _HotelPage(id: id, builder: (c, h) => _Reviews(h: h));
}

class _Reviews extends StatefulWidget {
  const _Reviews({required this.h});
  final Map h;
  @override
  State<_Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends State<_Reviews> {
  static const types = ['All', 'Couple', 'Family', 'Solo', 'Business', 'Group'];
  Map? data;
  bool error = false;
  String type = 'All', sort = 'recent';
  int limit = 10;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      data = null;
      error = false;
    });
    api.reviews('${widget.h['hotelId']}').then((r) {
      if (mounted)
        setState(() => data = r is Map ? r : {'items': r is List ? r : []});
    }).catchError((_) {
      if (mounted) setState(() => error = true);
    });
  }

  Color _scoreColor(num s) => s >= 8.5
      ? const Color(0xFF1E8A4C)
      : s >= 7
          ? const Color(0xFF2F6FED)
          : s >= 5
              ? const Color(0xFFD98A00)
              : V2.red;

  @override
  Widget build(BuildContext context) {
    final h = widget.h, p = R.pad(context);
    final sc = (data?['scores'] ?? h['scores']) is Map
        ? (data?['scores'] ?? h['scores']) as Map
        : const {};
    final all = ((data?['items'] as List?) ?? []).whereType<Map>().toList();
    final items = all.where((r) => type == 'All' || r['type'] == type).toList()
      ..sort((a, b) {
        if (sort == 'recent')
          return (DateTime.tryParse('${b['date']}') ?? DateTime(2000))
              .compareTo(DateTime.tryParse('${a['date']}') ?? DateTime(2000));
        final x = toNum(a['score']), y = toNum(b['score']);
        if (x == null) return 1;
        if (y == null) return -1;
        return sort == 'high' ? y.compareTo(x) : x.compareTo(y);
      });
    final rating = toNum(h['rating']) ?? 0,
        count = toNum(h['reviewCount'])?.toInt() ?? 0;
    return Scaffold(
        backgroundColor: V2.page,
        appBar: v2Bar(context, 'Guest reviews',
            sub: '${h['name'] ?? ''}', back: '/hotel/${h['hotelId']}'),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          MaxWidth(
              max: 900,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                        margin: EdgeInsets.fromLTRB(p, 12, p, 0),
                        padding: const EdgeInsets.all(16),
                        decoration: v2card(),
                        child: Row(children: [
                          SizedBox(
                              width: 96,
                              child: Column(
                                  children: rating > 0
                                      ? [
                                          Text('${h['rating']}',
                                              style: lato(
                                                  size: 38,
                                                  weight: FontWeight.w900,
                                                  height: 1.05)),
                                          Text(
                                              '${h['ratingLabel'] ?? 'Very good'}',
                                              style: lato(
                                                  size: 13,
                                                  weight: FontWeight.w700)),
                                          Text('$count reviews',
                                              style: lato(
                                                  size: 12, color: V2.meta)),
                                        ]
                                      : [
                                          Text('New',
                                              style: lato(
                                                  size: 24,
                                                  weight: FontWeight.w900)),
                                          Text('No reviews yet',
                                              textAlign: TextAlign.center,
                                              style: lato(
                                                  size: 12, color: V2.meta))
                                        ])),
                          const SizedBox(width: 16),
                          Expanded(
                              child: Column(children: [
                            for (final e in sc.entries)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 7),
                                  child: Column(children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text('${e.key}',
                                              style: lato(size: 12))),
                                      Text('${e.value}',
                                          style: lato(
                                              size: 12,
                                              weight: FontWeight.w800))
                                    ]),
                                    const SizedBox(height: 3),
                                    ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: LinearProgressIndicator(
                                            value: ((toNum(e.value) ?? 0) / 10)
                                                .clamp(0.0, 1.0)
                                                .toDouble(),
                                            minHeight: 6,
                                            color: const Color(0xFF1E8A4C),
                                            backgroundColor: V2.soft)),
                                  ])),
                          ])),
                        ])),
                    const SizedBox(height: 12),
                    V2ChipRow(children: [
                      for (final t in types.where((t) =>
                          t == 'All' ||
                          data == null ||
                          all.any((r) => r['type'] == t)))
                        V2Chip(t == 'All' && count > 0 ? 'All $count' : t,
                            on: type == t,
                            onTap: () => setState(() {
                                  type = t;
                                  limit = 10;
                                }))
                    ]),
                    const SizedBox(height: 6),
                    V2ChipRow(children: [
                      for (final (k, l) in const [
                        ('recent', 'Most recent'),
                        ('high', 'Highest score'),
                        ('low', 'Lowest score')
                      ])
                        V2Chip(l,
                            on: sort == k,
                            onTap: () => setState(() {
                                  sort = k;
                                  limit = 10;
                                }))
                    ]),
                    Padding(
                        padding: EdgeInsets.fromLTRB(p, 8, p, 0),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (error)
                                V2Empty('Reviews could not be loaded',
                                    icon: Icons.wifi_off_rounded,
                                    action: SizedBox(
                                        width: 160,
                                        child: V2Btn('Retry',
                                            ghost: true, onTap: _load))),
                              if (data == null && !error)
                                const SlowLoader(compact: true),
                              if (data != null && items.isEmpty)
                                const V2Empty('No reviews of this type yet',
                                    body: 'Try All.',
                                    icon: Icons.rate_review_outlined),
                              for (final r in items.take(limit))
                                Container(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.all(14),
                                    decoration: v2card(radius: 16),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                    width: 36,
                                                    height: 36,
                                                    alignment: Alignment.center,
                                                    decoration:
                                                        const BoxDecoration(
                                                            color: V2.tileBg,
                                                            shape: BoxShape
                                                                .circle),
                                                    child: Text(
                                                        '${r['name'] ?? 'G'}'
                                                                .isEmpty
                                                            ? 'G'
                                                            : '${r['name']}'[0]
                                                                .toUpperCase(),
                                                        style: lato(
                                                            size: 14,
                                                            weight:
                                                                FontWeight.w800,
                                                            color: const Color(
                                                                0xFF2F6FED)))),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                    child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                      Text(
                                                          '${r['name'] ?? 'Guest'}',
                                                          style: lato(
                                                              size: 14.5,
                                                              weight: FontWeight
                                                                  .w700)),
                                                      Text(
                                                          [
                                                            r['type'],
                                                            r['country'],
                                                            r['date'] != null
                                                                ? fmtShort(
                                                                    '${r['date']}'
                                                                        .split(
                                                                            'T')
                                                                        .first)
                                                                : null
                                                          ]
                                                              .where((x) =>
                                                                  x != null &&
                                                                  '$x'
                                                                      .isNotEmpty)
                                                              .join(' · '),
                                                          style: lato(
                                                              size: 12,
                                                              color: V2.meta)),
                                                    ])),
                                                if (toNum(r['score']) != null)
                                                  Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3),
                                                      decoration: BoxDecoration(
                                                          color: _scoreColor(
                                                              toNum(
                                                                  r['score'])!),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8)),
                                                      child: Text('${r['score']}',
                                                          style: lato(
                                                              size: 13,
                                                              weight: FontWeight
                                                                  .w800,
                                                              color: Colors
                                                                  .white))),
                                              ]),
                                          if (r['headline'] != null)
                                            Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 10),
                                                child: Text('${r['headline']}',
                                                    style: lato(
                                                        size: 15,
                                                        weight:
                                                            FontWeight.w800))),
                                          if (r['pros'] != null)
                                            _line('Liked: ', '${r['pros']}',
                                                V2.red),
                                          if (r['cons'] != null)
                                            _line('Could be better: ',
                                                '${r['cons']}', V2.ink2),
                                          if (r['text'] != null)
                                            _line(null, '${r['text']}', null),
                                          if (r['headline'] == null &&
                                              r['pros'] == null &&
                                              r['cons'] == null &&
                                              r['text'] == null)
                                            _line(
                                                null,
                                                '${toNum(r['score']) != null ? 'Rated ${r['score']}/10. ' : ''}This guest did not write a comment.',
                                                null,
                                                meta: true),
                                        ])),
                              if (items.length > limit)
                                Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: V2Btn('Load more reviews',
                                        ghost: true,
                                        onTap: () =>
                                            setState(() => limit += 10))),
                            ])),
                  ])),
        ]));
  }

  Widget _line(String? b, String t, Color? c, {bool meta = false}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text.rich(TextSpan(
          style: lato(size: 13.5, color: meta ? V2.meta : V2.ink2, height: 1.5),
          children: [
            if (b != null)
              TextSpan(
                  text: b,
                  style: TextStyle(fontWeight: FontWeight.w800, color: c)),
            TextSpan(text: t),
          ])));
}

// ---------------- Amenities ----------------
class AmenitiesScreen extends StatelessWidget {
  const AmenitiesScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => _HotelPage(
      id: id,
      builder: (c, h) {
        final facilities = ((h['facilities'] as List?) ?? [])
            .map(nice)
            .where((x) => x.isNotEmpty)
            .toList();
        final groups =
            h['facilityGroups'] is Map ? h['facilityGroups'] as Map : const {};
        final rows = <(String, List<String>)>[
          if (facilities.isNotEmpty) ('Popular', facilities.take(8).toList()),
          for (final e in groups.entries)
            (
              '${e.key}',
              (e.value is List
                      ? (e.value as List).map(nice)
                      : '${e.value}'.split(' · ').map(nice))
                  .where((x) => x.isNotEmpty)
                  .toSet()
                  .toList()
            ),
        ].where((r) => r.$2.isNotEmpty).toList();
        final p = R.pad(c);
        return Scaffold(
            backgroundColor: V2.page,
            appBar: v2Bar(c, 'Amenities',
                sub: '${h['name'] ?? ''}', back: '/hotel/${h['hotelId']}'),
            body:
                ListView(padding: EdgeInsets.fromLTRB(p, 4, p, 40), children: [
              if (rows.isEmpty)
                const V2Empty('Amenities not listed yet',
                    body:
                        'This property has not shared its facilities. Ask the hotel at check-in.',
                    icon: Icons.room_service_outlined),
              for (final (k, list) in rows)
                MaxWidth(
                    max: 900,
                    child: Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: v2card(),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(k, style: v2h2(c, 16)),
                              const SizedBox(height: 10),
                              LayoutBuilder(builder: (_, cs) {
                                final cols = cs.maxWidth > 600 ? 3 : 2;
                                final w =
                                    (cs.maxWidth - 12 * (cols - 1)) / cols;
                                return Wrap(
                                    spacing: 12,
                                    runSpacing: 10,
                                    children: [
                                      for (final f in list)
                                        SizedBox(
                                            width: w,
                                            child: Builder(builder: (_) {
                                              final (ic, tone) = facIcon(f);
                                              return Row(children: [
                                                Tile(ic,
                                                    tone: tone, small: true),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                    child: Text(f,
                                                        style: lato(
                                                            size: 13,
                                                            weight: FontWeight
                                                                .w600)))
                                              ]);
                                            }))
                                    ]);
                              }),
                            ]))),
            ]));
      });
}

// ---------------- Map ----------------
class MapScreen extends StatelessWidget {
  const MapScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => _HotelPage(
      id: id,
      builder: (c, h) {
        final p = R.pad(c), address = cleanText(h['address']);
        Widget btn(IconData i, String l, VoidCallback onTap,
                {bool red = false}) =>
            Expanded(
                child: Material(
                    color: red ? V2.red : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: red
                            ? BorderSide.none
                            : const BorderSide(color: V2.line)),
                    child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onTap,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(i,
                                      size: 16,
                                      color: red ? Colors.white : V2.ink),
                                  const SizedBox(width: 6),
                                  Text(l,
                                      style: lato(
                                          size: 13,
                                          weight: FontWeight.w700,
                                          color: red ? Colors.white : V2.ink))
                                ])))));
        return Scaffold(
            backgroundColor: V2.page,
            appBar: v2Bar(c, 'Location',
                sub: _locality(h).isEmpty ? '${h['name'] ?? ''}' : _locality(h),
                back: '/hotel/${h['hotelId']}'),
            body:
                ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              if (h['lat'] != null && h['lng'] != null)
                SizedBox(
                    height: 440,
                    child: LiveMap(hotels: [
                      {...h, 'price': null}
                    ], centre: {
                      'lat': h['lat'],
                      'lng': h['lng']
                    }, zoom: 15, single: true)),
              MaxWidth(
                  max: 900,
                  child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: p),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                                margin: const EdgeInsets.only(top: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: v2card(),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text('${h['name'] ?? ''}',
                                          style: lato(
                                              size: 16,
                                              weight: FontWeight.w800)),
                                      if (address.isNotEmpty)
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(address,
                                                style: lato(
                                                    size: 13, color: V2.meta))),
                                      const SizedBox(height: 12),
                                      Row(children: [
                                        btn(
                                            Icons.navigation_outlined,
                                            'Directions',
                                            () => openExternal(
                                                'https://www.google.com/maps/dir/?api=1&destination=${h['lat']},${h['lng']}'),
                                            red: true),
                                        if (h['phone'] != null) ...[
                                          const SizedBox(width: 6),
                                          btn(
                                              Icons.phone_outlined,
                                              'Call',
                                              () => openExternal(
                                                  'tel:${'${h['phone']}'.replaceAll(' ', '')}'))
                                        ],
                                        const SizedBox(width: 6),
                                        btn(
                                            Icons.ios_share_rounded,
                                            'Share',
                                            () => SharePlus.instance.share(ShareParams(text:
                                                '${h['name']} · $address · https://www.google.com/maps/search/?api=1&query=${h['lat']},${h['lng']}'))),
                                      ]),
                                    ])),
                            if ((h['nearby'] as List?)?.isNotEmpty == true)
                              Container(
                                  margin: const EdgeInsets.only(top: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: v2card(),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text('Around the property',
                                            style: v2h2(c, 16)),
                                        const SizedBox(height: 6),
                                        for (final n in (h['nearby'] as List)
                                            .whereType<Map>())
                                          Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 10),
                                              decoration: const BoxDecoration(
                                                  border: Border(
                                                      top: BorderSide(
                                                          color: V2.line))),
                                              child: Row(children: [
                                                Tile(nearIcon('${n['type']}'),
                                                    tone: 'grey', small: true),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                    child: Text('${n['name']}',
                                                        style: lato(
                                                            size: 13.5,
                                                            weight: FontWeight
                                                                .w600))),
                                                Text(kmText(n['distanceKm']),
                                                    style: lato(
                                                        size: 13,
                                                        color: V2.meta)),
                                              ])),
                                      ])),
                          ]))),
            ]));
      });
}
