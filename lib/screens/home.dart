import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../data/live_places.dart';
import '../data/live_region.dart';
import '../widgets/coming_soon.dart' show ComingSoon, Traveller;
import '../services/format.dart';
import '../services/location.dart';
import '../state/app_state.dart';
import '../widgets/hotel_cards.dart' show DestinationImage;
import '../widgets/paged.dart';
import '../widgets/ui.dart';
import '../widgets/v2.dart';

/// Home of the LMD app – same screen as the app preview link (website HomeV2 in app mode, 10 Dec):
/// red hero (white logo, profile pill, headline, search box) · stay type pills · Nearby stay deals ·
/// Best luxury hotels near you · What's the plan tonight? · Weekend getaways · Popular destinations (4) ·
/// Let's travel. · Travel Together · Make a Memory · Let's Go! · Purpose card · What guests say ·
/// Where we're live · LMD promise · Changing the way the world stays · Partner + Support · big ending.

/// Six stay types → stays of that type nearest first (within 100 km).
const stayPills = [
  (Icons.apartment_rounded, 'blue', 'Hotels', '/search?type=hotel'),
  (Icons.villa_outlined, 'green', 'Villas', '/search?type=villa'),
  (
    Icons.workspace_premium_outlined,
    'gold',
    'Luxury villas',
    '/search?type=luxury-villa',
  ),
  (Icons.pool_rounded, 'orange', 'Resorts', '/search?type=resort'),
  (Icons.holiday_village_outlined, 'teal', 'Camping', '/search?type=camping'),
  (
    Icons.cottage_outlined,
    'purple',
    'Homestays & B&B',
    '/search?type=homestay',
  ),
];

/// Kept for screens that import it (search filters).
const stayTypes = [
  ('hotel', 'Hotels', Icons.apartment_rounded, C.blueTint, C.blue),
  ('villa', 'Villas', Icons.villa_outlined, C.greenTint, C.green),
  (
    'luxury-villa',
    'Luxury villas',
    Icons.workspace_premium_outlined,
    C.sand,
    C.amber,
  ),
  ('resort', 'Resorts', Icons.pool_rounded, C.orangeTint, C.orange),
  ('camping', 'Camping', Icons.holiday_village_outlined, C.tealTint, C.teal),
  ('homestay', 'Homestays', Icons.cottage_outlined, C.violetTint, C.violet),
];

/// "What's the plan tonight?" → search with the matching filters.
const plans = [
  (Icons.family_restroom_rounded, 'green', 'Family stay', 'family'),
  (Icons.groups_outlined, 'orange', 'Group stay', 'group'),
  (Icons.directions_car_outlined, 'blue', 'Road trip', 'roadtrip'),
  (Icons.favorite_border_rounded, 'red', 'Couple stay', 'special'),
  (Icons.work_outline_rounded, 'purple', 'Business trip', 'business'),
  (Icons.pets_outlined, 'teal', 'With my pet', 'pet-friendly'),
];

/// Trip cards: (photo, title, query) → Create a trip with the same photo.
const tripsTogether = [
  ('tt0', 'School Reunion', 'circle=school'),
  ('tt1', 'Alumni Getaway', 'circle=alumni'),
  ('tt2', 'Riding Adventures', 'kind=riders'),
  ('tt3', 'Campus Crew', 'circle=campus'),
  ('tt4', 'Friends Reunited', 'circle=friends'),
  ('tt5', 'Create Your Crew', 'circle=custom'),
];
const tripsMemory = [
  ('mm0', 'Birthday Escape', 'kind=birthday'),
  ('mm1', 'Anniversary Away', 'kind=anniversary'),
  ('mm2', 'Surprise Your Parents', 'kind=parents'),
  ('mm3', 'Celebrate a Win', 'kind=celebrate'),
  ('mm4', 'Farewell Getaway', 'kind=farewell'),
  ('mm5', 'Just Because', 'kind=justbecause'),
];
const tripsLetsGo = [
  ('lg0', 'Nature', 'kind=nature'),
  ('lg1', 'Adventure', 'kind=adventure'),
  ('lg2', 'Romantic', 'kind=romantic'),
  ('lg3', 'Luxury', 'kind=luxury'),
  ('lg4', 'Peace', 'kind=peace'),
  ('lg5', 'Surprise Me', 'kind=surprise'),
];

const popularCities = [
  'Mumbai',
  'Pune',
  'Lonavala',
  'Mahabaleshwar',
  'Alibaug',
  'Karjat',
  'Nashik',
  'Shirdi',
];
const _avatarColors = [
  Color(0xFFD7263D),
  Color(0xFF2F6FED),
  Color(0xFF1E8A4C),
  Color(0xFF7A4CE0),
  Color(0xFFD98A00),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final near = Paged((o) => api.nearby({'offset': o}));
  final nearScroll = ScrollController();
  List? ga, ds, lux;
  final hubRows = <String, List>{};
  final hubErrors = <String>{};
  bool luxuryError = false;
  bool getawayError = false;
  bool destinationError = false;
  int generation = 0;
  List gr = [];
  bool locating = false;
  int dot = 0;
  String _key = '';

  @override
  void initState() {
    super.initState();
    nearScroll.addListener(() => near.onScroll(nearScroll));
    near.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    final k =
        '${s.point}|${s.locTried}|${s.currency}|${s.checkin}|${s.checkout}|${s.rooms}';
    if ((s.point != null || s.locTried) && k != _key) {
      _key = k;
      _load();
    }
  }

  List _items(dynamic r) {
    final l = r is Map ? r['items'] : r;
    return l is List ? l : [];
  }

  Future<void> _load() async {
    final g = ++generation;
    final hasLocation = context.read<AppState>().point != null;
    setState(() {
      luxuryError = false;
      getawayError = false;
      destinationError = false;
      hubErrors.clear();
      lux = null;
      ga = null;
      ds = null;
    });
    bool current() => mounted && g == generation;
    await Future.wait<void>([
      near.reset(),
      for (final hub in ['mumbai', 'pune'])
        () async {
          try {
            final r = await api.getaways(hub);
            if (current())
              setState(() {
                hubRows[hub] = _items(r);
                hubErrors.remove(hub);
              });
          } catch (_) {
            if (current()) setState(() => hubErrors.add(hub));
          }
        }(),
      if (hasLocation)
        () async {
          try {
            final r = await api.getaways();
            if (current())
              setState(() {
                ga = _items(r);
                getawayError = false;
              });
          } catch (_) {
            if (current())
              setState(() {
                ga = [];
                getawayError = true;
              });
          }
        }(),
      () async {
        try {
          final r = await api.destinations();
          if (current())
            setState(() {
              ds = _items(r);
              destinationError = false;
            });
        } catch (_) {
          if (current())
            setState(() {
              ds = [];
              destinationError = true;
            });
        }
      }(),
      () async {
        try {
          final r = await api.guestReviews();
          if (r is List && current()) setState(() => gr = r);
        } catch (_) {}
      }(),
      () async {
        try {
          final r = await api.nearby({
            'stars': '5',
            'type': 'hotel',
            'sort': 'distance',
          });
          if (current())
            setState(
              () => lux = _items(r)
                  .where((h) => h is Map && (toNum(h['stars']) ?? 0) >= 5)
                  .toList(),
            );
        } catch (_) {
          if (current()) setState(() => luxuryError = true);
        }
      }(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = R.pad(context),
        w = MediaQuery.sizeOf(context).width,
        wide = R.wide(context);
    final city = s.where?['area'] ?? s.where?['city'] ?? 'you';
    final railH = dealRailHeight(context);
    final revs = gr
        .where(
          (r) =>
              r is Map &&
              '${r['text'] ?? ''}'.isNotEmpty &&
              (toNum(r['score']) ?? 10) >= 8,
        )
        .take(6)
        .toList();

    return Scaffold(
      backgroundColor: V2.page,
      body: RefreshIndicator(
        color: V2.red,
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _hero(context, s),
            MaxWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // stay type pills
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: SizedBox(
                      height: 42,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: p),
                        itemCount: stayPills.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final (ic, tone, l, to) = stayPills[i];
                          return Material(
                            color: Colors.white,
                            shape: const StadiumBorder(
                              side: BorderSide(color: V2.line),
                            ),
                            child: InkWell(
                              customBorder: const StadiumBorder(),
                              onTap: () => context.push(to),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Tile(
                                      ic,
                                      tone: tone,
                                      small: true,
                                      round: true,
                                      size: 30,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      l,
                                      style: lato(
                                        size: 13,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  if (s.point == null && s.locTried)
                    Padding(
                      padding: EdgeInsets.fromLTRB(p, 20, p, 0),
                      child: _locationCard(context, s),
                    ),

                  Sec(
                    title: 'Nearby stay deals',
                    sub: 'Live right now, nearest first',
                    more: 'See all',
                    to: '/near',
                    padChild: false,
                    child: near.extra['outOfRegion'] == true
                        ? Padding(
                            padding: EdgeInsets.symmetric(horizontal: p),
                            child: ComingSoon(
                              city: '${s.where?['city'] ?? ''}',
                              point: s.point,
                            ),
                          )
                        : near.error != null
                        ? TextButton(
                            onPressed: () => near.reset(),
                            child: const Text('Unable to load stays. Retry'),
                          )
                        : near.items.isEmpty && !near.done
                        ? const Center(
                            child: Traveller(size: 56, loading: true),
                          )
                        : near.items.isEmpty
                        ? Padding(
                            padding: EdgeInsets.symmetric(horizontal: p),
                            child: Text(
                              'No live stays near you right now.',
                              style: v2sub(14),
                            ),
                          )
                        : SizedBox(
                            height: railH,
                            child: ListView.separated(
                              controller: nearScroll,
                              scrollDirection: Axis.horizontal,
                              padding: EdgeInsets.symmetric(horizontal: p),
                              itemCount:
                                  near.items.length + (near.done ? 0 : 1),
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (_, i) => i < near.items.length
                                  ? DealCard(near.items[i])
                                  : const Center(
                                      child: Traveller(size: 48, loading: true),
                                    ),
                            ),
                          ),
                  ),

                  Sec(
                    title: 'Best luxury hotels near you',
                    sub: '5-star stays at last minute prices',
                    more: 'See all',
                    to: '/near/5-star',
                    padChild: false,
                    child: luxuryError
                        ? TextButton(
                            onPressed: _load,
                            child: const Text(
                              'Unable to load luxury stays. Retry',
                            ),
                          )
                        : lux == null
                        ? const Center(
                            child: Traveller(size: 56, loading: true),
                          )
                        : lux!.isEmpty
                        ? const Center(
                            child: Text(
                              'No live five-star stays near this location.',
                            ),
                          )
                        : V2Rail(
                            height: railH,
                            children: [
                              for (final h in lux!.take(10)) DealCard(h as Map),
                            ],
                          ),
                  ),

                  Sec(
                    title: 'What’s the plan tonight?',
                    padChild: false,
                    child: V2Rail(
                      height: 92,
                      gap: 10,
                      children: [
                        for (final (ic, tone, l, slug) in plans)
                          SizedBox(
                            width: 118,
                            child: Material(
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(color: V2.line),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => context.push('/search?for=$slug'),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Tile(ic, tone: tone),
                                      Text(
                                        l,
                                        style: lato(
                                          size: 12.5,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  Sec(
                    title: 'Weekend getaways',
                    sub: 'Short drives from $city',
                    more: 'See all',
                    to: '/getaways',
                    padChild: false,
                    child: Builder(
                      builder: (_) {
                        final gw = wide ? 240.0 : (w * .66).clamp(200.0, 240.0);
                        if (s.point == null)
                          return TextButton(
                            onPressed: () => context.push('/location'),
                            child: const Text(
                              'Select a location for nearby getaways',
                            ),
                          );
                        if (ga == null)
                          return V2Rail(
                            height: gw * .75,
                            children: List.generate(
                              2,
                              (_) => Skeleton(
                                width: gw,
                                height: gw * .75,
                                radius: 16,
                              ),
                            ),
                          );
                        if (getawayError)
                          return TextButton(
                            onPressed: _load,
                            child: const Text('Unable to load getaways. Retry'),
                          );
                        if (ga!.isEmpty)
                          return const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'No getaways returned for this location.',
                            ),
                          );
                        return V2Rail(
                          height: gw * .75,
                          children: [
                            for (final c in ga!.take(10))
                              _getaway(context, c as Map, gw, s),
                          ],
                        );
                      },
                    ),
                  ),

                  for (final group in liveGroups.take(2))
                    Sec(
                      title: 'Explore ${group.label}',
                      padChild: false,
                      child: hubErrors.contains(group.key)
                          ? Padding(
                              padding: EdgeInsets.symmetric(horizontal: p),
                              child: TextButton(
                                onPressed: _load,
                                child: Text(
                                  'Unable to load ${group.label}. Retry',
                                ),
                              ),
                            )
                          : V2Rail(
                              height: 180,
                              children: [
                                for (final place in group.places.skip(1))
                                  _getaway(
                                    context,
                                    {
                                      'name': place.$1,
                                      for (final lp in livePlaces.where(
                                        (p) => p.name == place.$1,
                                      )) ...{'lat': lp.lat, 'lng': lp.lng},
                                      for (final row
                                          in (hubRows[group.key] ?? [])
                                              .whereType<Map>()
                                              .where(
                                                (r) => r['name'] == place.$1,
                                              ))
                                        ...row,
                                    },
                                    220,
                                    s,
                                  ),
                              ],
                            ),
                    ),

                  Sec(
                    title: 'Popular destinations',
                    sub: 'Fly out, check in tonight',
                    more: 'All',
                    to: '/destinations',
                    child: ds == null
                        ? const Skeleton(height: 96, radius: 16)
                        : destinationError
                        ? TextButton(
                            onPressed: _load,
                            child: const Text(
                              'Unable to load destinations. Retry',
                            ),
                          )
                        : ds!.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'No destinations are available right now.',
                            ),
                          )
                        : _grid(context, [
                            for (final c in ds!.take(4))
                              _dest(context, c as Map),
                          ], cols: wide ? 2 : 1),
                  ),

                  // Let's travel.
                  Padding(
                    padding: EdgeInsets.fromLTRB(p, 40, p, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDECEE),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'Trips with your people',
                            style: lato(
                              size: 12,
                              weight: FontWeight.w800,
                              color: V2.red,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Let’s travel.',
                          style: lato(
                            size: wide ? 48 : 34,
                            weight: FontWeight.w800,
                            height: 1.05,
                            spacing: wide ? -1.9 : -1.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Text(
                            'Plan it together, celebrate a moment, or just get away. We find live last minute stays for everyone.',
                            style: lato(
                              size: wide ? 16 : 14,
                              color: V2.ink2,
                              height: 1.55,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Sec(
                    title: 'Travel Together',
                    sub: 'Plan a trip with your people',
                    more: 'My Trips & Chats',
                    to: '/community',
                    top: 18,
                    padChild: false,
                    child: _tripStrip(
                      context,
                      tripsTogether,
                      const Color(0xFFEEF4FF),
                    ),
                  ),
                  Sec(
                    title: 'Make a Memory',
                    sub: 'Stays for the moments that matter',
                    padChild: false,
                    child: _tripStrip(
                      context,
                      tripsMemory,
                      const Color(0xFFFFF3EA),
                    ),
                  ),
                  Sec(
                    title: 'Let’s Go!',
                    sub: 'Find your escape',
                    padChild: false,
                    child: _tripStrip(
                      context,
                      tripsLetsGo,
                      const Color(0xFFECF7F0),
                    ),
                  ),

                  // purpose
                  Padding(
                    padding: EdgeInsets.fromLTRB(p, 28, p, 0),
                    child: Container(
                      padding: EdgeInsets.all(
                        wide ? 28 : 16,
                      ).copyWith(top: wide ? 28 : 20, bottom: wide ? 28 : 20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF3FBF6), Colors.white],
                          stops: [0, .55],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFDDF0E4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.eco_outlined,
                                size: 13,
                                color: Color(0xFF1E8A4C),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Purpose in every booking',
                                style: lato(
                                  size: 12,
                                  weight: FontWeight.w600,
                                  color: V2.meta,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your stay can be part of a better tomorrow.',
                            style: lato(
                              size: wide ? 26 : 20,
                              weight: FontWeight.w800,
                              height: 1.25,
                              spacing: -.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Every last minute room we fill is a room that already exists: no new building, less waste, more income for local hotels.',
                            style: lato(
                              size: 13.5,
                              color: V2.ink2,
                              height: 1.55,
                            ),
                          ),
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              const cards = [
                                (
                                  Icons.water_drop_outlined,
                                  'blue',
                                  'Protecting water resources',
                                ),
                                (
                                  Icons.lightbulb_outline_rounded,
                                  'orange',
                                  'Making every unit of energy count',
                                ),
                                (
                                  Icons.eco_outlined,
                                  'green',
                                  'Building a lower-impact future',
                                ),
                              ];
                              const gap = 8.0;
                              final cardWidth =
                                  (constraints.maxWidth - gap * 2) / 3;
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (var i = 0; i < cards.length; i++) ...[
                                    if (i > 0) SizedBox(width: gap),
                                    SizedBox(
                                      width: cardWidth,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Container(
                                            constraints: const BoxConstraints(
                                              minHeight: 118,
                                            ),
                                            padding: const EdgeInsets.fromLTRB(
                                              6,
                                              14,
                                              6,
                                              12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: const Color(0xFFE3F1E8),
                                              ),
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                DrawIcon(
                                                  cards[i].$1,
                                                  cards[i].$2,
                                                  size: wide ? 52 : 40,
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  cards[i].$3,
                                                  textAlign: TextAlign.center,
                                                  softWrap: true,
                                                  style: lato(
                                                    size: wide ? 13.5 : 12,
                                                    weight: FontWeight.w700,
                                                    height: 1.3,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Positioned(
                                            top: 6,
                                            right: 6,
                                            child: Container(
                                              width: 16,
                                              height: 16,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF1E8A4C),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.check_rounded,
                                                size: 11,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          ArrowBtn(
                            'Discover our impact',
                            onTap: () => context.push('/mission'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (revs.isNotEmpty)
                    Sec(
                      title: 'What guests say',
                      sub: 'Verified reviews, 8/10 and above',
                      padChild: false,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 200,
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (n) {
                                final cw = (w * .78).clamp(220.0, 300.0) + 12;
                                final d = (n.metrics.pixels / cw).round();
                                if (d != dot) setState(() => dot = d);
                                return false;
                              },
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: EdgeInsets.symmetric(horizontal: p),
                                itemCount: revs.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (_, i) => _review(
                                  context,
                                  revs[i] as Map,
                                  i,
                                  (w * .78).clamp(220.0, 300.0),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < revs.length; i++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  width: i == dot ? 18 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: i == dot
                                        ? V2.ink
                                        : const Color(0xFFD5D7DC),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                  Sec(
                    title: 'Where we’re live',
                    sub:
                        'Hotels, villas, resorts and camping near Mumbai and Pune',
                    more: 'See all',
                    to: '/where-we-are-live',
                    child: const LivePlaces(),
                  ),

                  const EndingV2(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grid(
    BuildContext context,
    List<Widget> items, {
    int cols = 1,
    double gap = 10,
  }) => Column(
    children: [
      for (var i = 0; i < items.length; i += cols)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < cols; j++) ...[
                  if (j > 0) SizedBox(width: gap),
                  Expanded(
                    child: i + j < items.length
                        ? items[i + j]
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        ),
    ],
  );

  Widget _getaway(
    BuildContext context,
    Map c,
    double width,
    AppState s,
  ) => SizedBox(
    width: width,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Material(
        color: const Color(0xFFCCCCCC),
        child: InkWell(
          onTap: () => context.push(
            Uri(
              path: '/search',
              queryParameters: {
                'place': '${c['name']}',
                'placeId': DestinationImage.idFor(
                  '${c['name']}',
                  c['placeId']?.toString(),
                ),
                if (c['lat'] != null) 'lat': '${c['lat']}',
                if (c['lng'] != null) 'lng': '${c['lng']}',
              },
            ).toString(),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              DestinationImage(
                name: '${c['name']}',
                placeId: c['placeId']?.toString(),
                lat: (c['lat'] is num) ? (c['lat'] as num).toDouble() : null,
                lng: (c['lng'] is num) ? (c['lng'] as num).toDouble() : null,
                radius: 0,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [.4, 1],
                    colors: [Colors.transparent, Color(0xA6000000)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    c['distanceKm'] != null
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: const ShapeDecoration(
                              color: Colors.white,
                              shape: StadiumBorder(),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.directions_car_outlined,
                                  size: 12,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  kmText(c['distanceKm']),
                                  style: lato(
                                    size: 11,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${c['name']}',
                          style: lato(
                            size: 15,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (toNum(c['minPrice']) != null)
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'from ',
                                  style: lato(
                                    size: 11.5,
                                    color: Colors.white.withOpacity(.88),
                                  ),
                                ),
                                TextSpan(
                                  text: money(
                                    toNum(c['minPrice']),
                                    '${c['currency'] ?? s.currency}',
                                  ),
                                  style: lato(
                                    size: 11.5,
                                    weight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                TextSpan(
                                  text: ' / night',
                                  style: lato(
                                    size: 11.5,
                                    color: Colors.white.withOpacity(.88),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Text(
                            '${c['country'] ?? ''}',
                            style: lato(
                              size: 11.5,
                              color: Colors.white.withOpacity(.88),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _dest(BuildContext context, Map c) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: V2.line),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push(
        Uri(
          path: '/search',
          queryParameters: {
            'place': '${c['name']}',
            'placeId': DestinationImage.idFor(
              '${c['name']}',
              c['placeId']?.toString(),
            ),
            if (c['lat'] != null) 'lat': '${c['lat']}',
            if (c['lng'] != null) 'lng': '${c['lng']}',
          },
        ).toString(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            DestinationImage(
              name: '${c['name']}',
              placeId: c['placeId']?.toString(),
              lat: (c['lat'] is num) ? (c['lat'] as num).toDouble() : null,
              lng: (c['lng'] is num) ? (c['lng'] as num).toDouble() : null,
              width: 76,
              height: 76,
              radius: 12,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${c['name']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: lato(size: 16, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Tile(
                        Icons.flight_rounded,
                        tone: 'blue',
                        small: true,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          c['distanceKm'] != null
                              ? '${kmText(c['distanceKm'])} away'
                              : '${c['country'] ?? 'Worldwide'}',
                          style: lato(size: 12, color: V2.meta),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: V2.meta),
          ],
        ),
      ),
    ),
  );

  /// Three cards per screen, scroll sideways; coloured strip behind.
  Widget _tripStrip(
    BuildContext context,
    List<(String, String, String)> cards,
    Color bg,
  ) {
    final p = R.pad(context), w = MediaQuery.sizeOf(context).width;
    final inner = (w.clamp(0.0, 1240.0)) - p * 2;
    final cw = R.desktop(context) ? (inner - 28) / 3 : (inner - 16) / 3;
    final imgH = R.wide(context) ? cw * 9 / 16 : cw * .9;
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SizedBox(
        height: imgH + 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: p),
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final (img, label, q) = cards[i];
            void go() => context.push('/newtrip?$q&hero=$img');
            return SizedBox(
              width: cw,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                elevation: .5,
                shadowColor: const Color(0x14000000),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: go,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 5, 9),
                    child: Column(
                      children: [
                        Photo(
                          'asset:lmd/trip/$img.jpg',
                          height: imgH,
                          radius: 10,
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: lato(
                                size: R.wide(context) ? 13.5 : 12,
                                weight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          height: R.wide(context) ? 38 : 34,
                          child: OutlinedButton(
                            onPressed: go,
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              foregroundColor: V2.ink,
                              side: const BorderSide(color: V2.ink, width: 1.2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              'Plan trip →',
                              style: lato(
                                size: R.wide(context) ? 13 : 12,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _review(BuildContext context, Map r, int i, double width) {
    String cap(String t) => t
        .split(' ')
        .map((x) => x.isEmpty ? x : x[0].toUpperCase() + x.substring(1))
        .join(' ');
    final name = cap('${r['name'] ?? 'Guest'}');
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF23252D), Color(0xFF14151A)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -2,
            top: -22,
            child: Text(
              '”',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: 64,
                fontWeight: FontWeight.w700,
                color: Colors.white.withOpacity(.08),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (r['score'] != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x29FFC94D),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '★ ${r['score']}',
                          style: lato(
                            size: 12,
                            weight: FontWeight.w800,
                            color: const Color(0xFFFFC94D),
                          ),
                        ),
                        TextSpan(
                          text: '/10',
                          style: lato(size: 10, color: const Color(0xFFFFC94D)),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Expanded(
                child: Text(
                  '“${r['text']}”',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: lato(
                    size: 14,
                    weight: FontWeight.w700,
                    height: 1.55,
                    color: Colors.white,
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _avatarColors[i % _avatarColors.length],
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      name.isEmpty ? 'G' : name[0],
                      style: lato(
                        size: 13,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: lato(
                            size: 13,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '${r['hotelName'] ?? r['city'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: lato(
                            size: 11.5,
                            color: Colors.white.withOpacity(.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context, AppState s) {
    final wide = R.wide(context);
    final fs = wide ? 36.0 : 25.0;
    final first = '${s.user?['firstName'] ?? ''}';
    final pill = [
      s.where?['city'],
      s.currency,
      s.lang.toUpperCase(),
    ].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
    TextSpan plain(String t) => TextSpan(
      text: t,
      style: lato(
        size: fs,
        weight: FontWeight.w800,
        color: Colors.white,
        height: 1.15,
        spacing: -.03 * fs,
      ),
    );
    TextSpan it(String t) => TextSpan(text: t, style: accentItalic(fs * 1.04));
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD7263D), Color(0xFFC81F35)],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(wide ? 32 : 26),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        R.pad(context),
        MediaQuery.viewPaddingOf(context).top + 12,
        R.pad(context),
        wide ? 34 : 20,
      ),
      child: MaxWidth(
        max: 1080,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => context.go('/'),
                  child: const LmdLogo(height: 44),
                ),
                const Spacer(),
                // one profile pill: location, currency and language live inside Account
                Semantics(
                  label: 'Location, currency, language and account',
                  button: true,
                  child: Material(
                    color: Colors.white.withOpacity(.16),
                    shape: StadiumBorder(
                      side: BorderSide(color: Colors.white.withOpacity(.35)),
                    ),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => context.go('/account'),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              pill,
                              style: lato(
                                size: 12,
                                weight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              width: 26,
                              height: 26,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: first.isNotEmpty
                                  ? Text(
                                      first[0].toUpperCase(),
                                      style: lato(
                                        size: 13,
                                        weight: FontWeight.w800,
                                        color: V2.red,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.person_outline_rounded,
                                      size: 15,
                                      color: V2.red,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: wide ? 26 : 18),
            Text.rich(
              TextSpan(
                children: [
                  plain('True '),
                  it('Last Minute'),
                  plain('\n'),
                  it('Stay'),
                  plain(' Deals For You'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: wide ? 22 : 16),
            const SearchBox(),
          ],
        ),
      ),
    );
  }

  Widget _locationCard(BuildContext context, AppState s) => Container(
    padding: const EdgeInsets.all(14),
    decoration: v2card(border: const Color(0xFFF3C4CA)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.location_off_outlined, color: V2.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Turn on location, or pick a city',
                style: lato(size: 15, weight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'We use it to show live last minute stays closest to you.',
          style: v2sub(13),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Btn(
                locating ? 'Locating…' : 'Use my location',
                small: true,
                busy: locating,
                icon: Icons.my_location,
                onTap: () async {
                  setState(() => locating = true);
                  await locateMe(s);
                  if (mounted) setState(() => locating = false);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Btn(
                'Pick a city',
                small: true,
                ghost: true,
                icon: Icons.search,
                onTap: () => context.push('/location'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// "Where we're live": tabs (Near Mumbai, Near Pune, Hill stations…) and the places of the chosen tab, 2 per row.
/// all = every group with its title (the /where-we-are-live screen).
class LivePlaces extends StatefulWidget {
  const LivePlaces({super.key, this.all = false});
  final bool all;
  @override
  State<LivePlaces> createState() => _LivePlacesState();
}

class _LivePlacesState extends State<LivePlaces> {
  String tab = liveGroups.first.key;
  @override
  Widget build(BuildContext context) {
    final cols = R.desktop(context)
        ? 5
        : R.wide(context)
        ? 4
        : 2;
    Widget chips(LiveGroup g) => LayoutBuilder(
      builder: (_, c) {
        final cw = (c.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (n, dist, href) in g.places)
              SizedBox(
                width: cw,
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: V2.line),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => context.push(href),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          DestinationImage(
                            name: n,
                            lat: livePlaces
                                .where((p) => p.name == n)
                                .fold<double?>(null, (v, p) => v ?? p.lat),
                            lng: livePlaces
                                .where((p) => p.name == n)
                                .fold<double?>(null, (v, p) => v ?? p.lng),
                            width: 44,
                            height: 44,
                            radius: 10,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: lato(
                                    size: 13.5,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  dist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: lato(size: 11.5, color: V2.meta),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (widget.all) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in liveGroups)
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(g.title, style: v2h2(context)),
                  ),
                  chips(g),
                ],
              ),
            ),
        ],
      );
    }
    final g = liveGroups.firstWhere((x) => x.key == tab);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 50,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 12),
            itemCount: liveGroups.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final x = liveGroups[i], on = x.key == tab;
              return Material(
                color: on ? const Color(0xFF141519) : Colors.white,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: on ? const Color(0xFF141519) : V2.line,
                  ),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => setState(() => tab = x.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: Text(
                        x.label,
                        style: lato(
                          size: 13,
                          weight: FontWeight.w700,
                          color: on ? Colors.white : const Color(0xFF2A2C31),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        chips(g),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () => context.push('/where-we-are-live'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'See all $liveCount live places',
                    style: lato(size: 13, weight: FontWeight.w700),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 17),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Search box: place (with suggestions) · Nearby · dates · guests · Search deals (red outline).
class SearchBox extends StatelessWidget {
  const SearchBox({super.key, this.red = false});

  /// red = filled red "Search deals" (Near me, Edit search); otherwise red outline (Home).
  final bool red;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    Widget field(IconData i, String l, String v, String? v2, String route) =>
        Expanded(
          child: InkWell(
            onTap: () => context.push(route),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(i, size: 19, color: C.navy),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l, style: metaStyle(13)),
                        Text(
                          v,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: lato(
                            size: 14,
                            weight: FontWeight.w900,
                            height: 1.3,
                          ),
                        ),
                        if (v2 != null) Text(v2, style: metaStyle(13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return Container(
      constraints: const BoxConstraints(maxWidth: 760),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6E0A14).withOpacity(.3),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => pickPlace(context),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: C.border)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, size: 22, color: C.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'City, area or hotel',
                      style: lato(size: 16, color: const Color(0xFF8A8D9B)),
                    ),
                  ),
                  Material(
                    color: C.soft,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => context.push('/near'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.my_location_rounded, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'Nearby',
                              style: lato(size: 14, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IntrinsicHeight(
            child: Row(
              children: [
                field(
                  Icons.calendar_today_outlined,
                  'Dates',
                  '${fmtShort(s.checkin)} → ${fmtShort(s.checkout)}',
                  '${s.nights} night${s.nights > 1 ? 's' : ''}',
                  '/calendar',
                ),
                const VerticalDivider(width: 1, color: C.border),
                field(
                  Icons.people_outline_rounded,
                  'Guests',
                  s.guestsLabel,
                  null,
                  '/guests',
                ),
              ],
            ),
          ),
          Material(
            color: red ? C.red : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: red
                  ? BorderSide.none
                  : const BorderSide(color: C.red, width: 2),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/search'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: red ? Colors.white : C.ink,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Search deals',
                      style: lato(
                        size: 17,
                        weight: FontWeight.w800,
                        color: red ? Colors.white : C.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Find a city by name (GET /places) and open its live stays.
Future<void> openCity(BuildContext context, String name) async {
  try {
    final r = await api.places(name) as List;
    if (!context.mounted) return;
    final c = r.isNotEmpty ? r.first as Map : null;
    _rememberAndGo(context, {
      'name': name,
      if (c != null) 'lat': c['lat'],
      if (c != null) 'lng': c['lng'],
    });
  } catch (_) {
    if (context.mounted) _rememberAndGo(context, {'name': name});
  }
}

void _rememberAndGo(BuildContext context, Map p) {
  context.read<AppState>().update((s) {
    s.last = {'place': '${p['name']}', 'lat': p['lat'], 'lng': p['lng']};
    if (p['lat'] != null && p['lng'] != null) {
      s.point = {'lat': p['lat'], 'lng': p['lng']};
      s.where = {
        'city': p['name'],
        if (p['area'] != null) 'area': p['area'],
        if (p['country'] != null) 'country': p['country'],
        'lat': p['lat'],
        'lng': p['lng'],
      };
    }
  });
  context.push(
    Uri(
      path: '/search',
      queryParameters: {
        'place': '${p['name']}',
        if (p['lat'] != null) 'lat': '${p['lat']}',
        if (p['lng'] != null) 'lng': '${p['lng']}',
      },
    ).toString(),
  );
}

/// Place search with live suggestions (GET /places). Before typing: current location and popular cities.
Future<void> pickPlace(BuildContext context) async {
  final picked = await showModalBottomSheet<Map>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _PlaceSheet(),
  );
  if (picked != null && context.mounted) {
    if (picked['hotelId'] != null) {
      context.push('/hotel/${picked['hotelId']}');
      return;
    }
    if (picked['_lookup'] == true) {
      await openCity(context, '${picked['name']}');
      return;
    }
    _rememberAndGo(context, picked);
  }
}

class _PlaceSheet extends StatefulWidget {
  const _PlaceSheet();
  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  List list = [];
  String q = '';
  int _n = 0;
  void _find(String v) async {
    setState(() => q = v);
    final n = ++_n;
    if (v.trim().length < 2) {
      setState(() => list = []);
      return;
    }
    await Future.delayed(const Duration(milliseconds: 250));
    if (n != _n) return;
    try {
      final r = await api.places(v);
      if (mounted && n == _n) setState(() => list = r as List);
    } catch (_) {}
  }

  Widget _row(IconData i, String t, String? sub, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Icon(i, size: 19, color: C.red),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t, style: lato(size: 14.5, weight: FontWeight.w700)),
                if (sub != null && sub.isNotEmpty)
                  Text(sub, style: metaStyle(12)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: true,
              onChanged: _find,
              style: lato(size: 16),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'City, area or hotel',
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                if (q.trim().length < 2) ...[
                  _row(
                    Icons.my_location_rounded,
                    'Use my current location',
                    'Stays around you, nearest first',
                    () {
                      Navigator.pop(context);
                      context.push('/near');
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'Popular cities',
                      style: lato(
                        size: 12,
                        weight: FontWeight.w800,
                        color: C.meta,
                      ),
                    ),
                  ),
                  for (final c in popularCities)
                    _row(
                      Icons.location_on_outlined,
                      c,
                      null,
                      () =>
                          Navigator.pop(context, {'name': c, '_lookup': true}),
                    ),
                ] else ...[
                  for (final p in list)
                    _row(
                      p['type'] == 'hotel'
                          ? Icons.apartment_rounded
                          : Icons.location_on_outlined,
                      '${p['name']}',
                      '${p['country'] ?? p['city'] ?? ''}',
                      () => Navigator.pop(context, p as Map),
                    ),
                  if (list.isEmpty)
                    _row(
                      Icons.search_rounded,
                      'Search “${q.trim()}”',
                      'Any city, area or hotel worldwide',
                      () => Navigator.pop(context, {
                        'name': q.trim(),
                        '_lookup': true,
                      }),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// GPS → /where. Shared by Home and the location screen.
Future<void> locateMe(AppState s) => Location.locate(s);

/// Opens a link outside the app.
Future<void> openUrl(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
