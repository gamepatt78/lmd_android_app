import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/live_places.dart';
import '../widgets/coming_soon.dart';
import '../widgets/v2.dart';
import '../data/api.dart';
import 'home.dart' show LivePlaces;

/// Screens of the app preview link that are new in v2 (10 Dec):
///  MissionV2Screen  /mission             – red hero, 3 white cards on the red edge, pillars, footprint, journey 2025–2030, promise
///  WhereLiveScreen  /where-we-are-live   – every live place (64) grouped, each opens its stays
///  CityScreen       /hotels/:city(/:type) – a live place → finds it and opens tonight's stays there

/// Red page header with a round back button, title and text (Mission, Where we're live).
class RedHead extends StatelessWidget {
  const RedHead(
      {super.key,
      required this.title,
      this.lead,
      this.text,
      this.bottom = 28,
      this.side});
  final String title;
  final String? lead, text;
  final double bottom;
  final Widget? side;
  @override
  Widget build(BuildContext context) {
    final wide = R.wide(context), p = R.pad(context);
    return Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFD7263D), Color(0xFFC81F35)])),
      padding: EdgeInsets.fromLTRB(
          p, MediaQuery.viewPaddingOf(context).top + 12, p, bottom),
      child: MaxWidth(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Material(
              color: Colors.white.withOpacity(.16),
              shape: const CircleBorder(),
              child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () =>
                      context.canPop() ? context.pop() : context.go('/'),
                  child: const SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(Icons.chevron_left_rounded,
                          color: Colors.white, size: 22)))),
          const SizedBox(height: 16),
          Text(title,
              style: lato(
                  size: wide ? 40 : 27,
                  weight: FontWeight.w800,
                  height: 1.12,
                  spacing: -.9,
                  color: Colors.white)),
          if (lead != null)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(lead!,
                    style: lato(
                        size: wide ? 21 : 17,
                        weight: FontWeight.w700,
                        height: 1.35,
                        color: Colors.white))),
          if (text != null)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(text!,
                    style: lato(
                        size: 14,
                        height: 1.55,
                        color: Colors.white.withOpacity(.92)))),
        ])),
        if (side != null && wide)
          Padding(padding: const EdgeInsets.only(left: 24), child: side!),
      ])),
    );
  }
}

class MissionV2Screen extends StatelessWidget {
  const MissionV2Screen({super.key});

  static const pillars = [
    (
      Icons.volunteer_activism_outlined,
      'pink',
      'Connecting hospitality partners',
      'Hotels, resorts, villas and homestays unlock the value of their last minute availability.'
    ),
    (
      Icons.groups_outlined,
      'purple',
      'Connecting travellers',
      'Great stays become easier to find, fairly priced and ready when plans change.'
    ),
    (
      Icons.public,
      'teal',
      'Connecting our planet',
      'Better use of existing hospitality capacity, one night at a time.'
    ),
  ];
  static const journey = [
    (
      '2025',
      'Started in Pune',
      'Our first last minute stays went live in Pune.',
      true,
      Icons.location_on_outlined,
      'red'
    ),
    (
      '2026',
      'Pune and Mumbai',
      'Live across Pune, Mumbai and the getaways around them.',
      true,
      Icons.apartment_rounded,
      'orange'
    ),
    (
      '2027',
      'Connecting India',
      'Last minute stays across India.',
      false,
      Icons.navigation_outlined,
      'blue'
    ),
    (
      '2028',
      'Connecting hospitality',
      'A responsible, resource-efficient hospitality ecosystem.',
      false,
      Icons.bed_outlined,
      'purple'
    ),
    (
      '2029',
      'Beyond hospitality',
      'Measured impact on every stay, and last minute commerce across industries.',
      false,
      Icons.eco_outlined,
      'green'
    ),
    (
      '2030',
      'Global commerce, collective impact',
      'The world’s largest last minute commerce.',
      false,
      Icons.public,
      'teal'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = R.pad(context), wide = R.wide(context);
    return Scaffold(
        backgroundColor: V2.page,
        body: ListView(padding: EdgeInsets.zero, children: [
          Stack(children: [
            const Column(children: [
              RedHead(
                title: 'Building the world’s largest last minute commerce',
                lead:
                    'by creating a win-win ecosystem for consumers, businesses and the environment.',
                text:
                    'Last Minutes Deal connects travellers, hospitality partners and existing resources through a purpose driven marketplace, creating economic opportunities, social value and a path towards measurable environmental impact.',
                bottom: 70,
              ),
              SizedBox(height: 66),
            ]),
            // three white cards on the red edge
            Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MaxWidth(
                    child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: p),
                        child: Row(children: [
                          for (final (i, (ic, tone, b, x)) in const [
                            (
                              Icons.apartment_rounded,
                              'blue',
                              'Partners',
                              'Opportunity'
                            ),
                            (
                              Icons.groups_outlined,
                              'orange',
                              'Travellers',
                              'Access'
                            ),
                            (Icons.public, 'green', 'Planet', 'Impact')
                          ].indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                                child: Container(
                                    height: 104,
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                        boxShadow: const [
                                          BoxShadow(
                                              color: Color(0x1F14151A),
                                              blurRadius: 24,
                                              offset: Offset(0, 8))
                                        ]),
                                    child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Tile(ic, tone: tone),
                                          const SizedBox(height: 8),
                                          Text(b,
                                              style: lato(
                                                  size: 14.5,
                                                  weight: FontWeight.w800)),
                                          Text(x,
                                              style: lato(
                                                  size: 12.5, color: V2.meta))
                                        ]))),
                          ],
                        ])))),
          ]),
          MaxWidth(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Sec(
                    title:
                        'Connecting people. Connecting opportunities. Creating impact.',
                    child: Column(children: [
                      for (final (ic, tone, t, x) in pillars)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: v2card(),
                                child: Row(children: [
                                  DrawIcon(ic, tone, size: 46),
                                  const SizedBox(width: 16),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(t,
                                            style: lato(
                                                size: 14.5,
                                                weight: FontWeight.w800)),
                                        const SizedBox(height: 3),
                                        Text(x,
                                            style: lato(
                                                size: 13,
                                                color: V2.ink2,
                                                height: 1.45))
                                      ])),
                                ]))),
                    ])),
                Sec(
                    title: 'The footprint of one hotel night',
                    sub: 'Every stay. Every resource. Our planet.',
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            for (final (i, (ic, tone, n, u, l)) in const [
                              (
                                Icons.water_drop_outlined,
                                'blue',
                                '900',
                                'litres',
                                'WATER'
                              ),
                              (
                                Icons.lightbulb_outline_rounded,
                                'orange',
                                '101',
                                'kWh',
                                'ENERGY'
                              ),
                              (
                                Icons.eco_outlined,
                                'green',
                                '42.9',
                                'kg CO₂e',
                                'CARBON'
                              )
                            ].indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                  child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      decoration: v2card(radius: 16),
                                      child: Column(children: [
                                        DrawIcon(ic, tone, size: 32),
                                        const SizedBox(height: 8),
                                        Text(n,
                                            style: lato(
                                                size: 17,
                                                weight: FontWeight.w800)),
                                        Text(u,
                                            style: lato(
                                                size: 11.5,
                                                weight: FontWeight.w600,
                                                color: V2.ink2)),
                                        Text(l,
                                            style: lato(
                                                size: 9.5,
                                                weight: FontWeight.w700,
                                                color: V2.meta,
                                                spacing: .6)),
                                      ]))),
                            ],
                          ]),
                          const SizedBox(height: 10),
                          Wrap(children: [
                            Text('Per occupied hotel night. Methodology: ',
                                style: lato(size: 12, color: V2.meta)),
                            InkWell(
                                onTap: () => openExternal(
                                    'https://www.mdpi.com/2071-1050/14/14/8239'),
                                child: Text('hotel-chain study',
                                    style: lato(size: 12, color: V2.meta)
                                        .copyWith(
                                            decoration:
                                                TextDecoration.underline))),
                            Text(' · ', style: lato(size: 12, color: V2.meta)),
                            InkWell(
                                onTap: () => openExternal(
                                    'https://greenview.sg/resources/chsb-index/'),
                                child: Text('global hotel sustainability index',
                                    style: lato(size: 12, color: V2.meta)
                                        .copyWith(
                                            decoration:
                                                TextDecoration.underline))),
                          ]),
                        ])),
                Sec(
                    title: 'Our journey and 5-year vision',
                    sub: 'We started in Pune. This is where we are going.',
                    child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: v2card(),
                        child: Column(children: [
                          for (final (i, (y, t, d, done, ic, tone))
                              in journey.indexed)
                            IntrinsicHeight(
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                  Column(children: [
                                    Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                            color:
                                                (tones[tone] ?? tones['grey']!)
                                                    .$2,
                                            shape: BoxShape.circle,
                                            border: done
                                                ? Border.all(
                                                    color: (tones[tone] ??
                                                            tones['grey']!)
                                                        .$1,
                                                    width: 1.5)
                                                : null),
                                        child: Icon(ic,
                                            size: 18,
                                            color:
                                                (tones[tone] ?? tones['grey']!)
                                                    .$1)),
                                    if (i < journey.length - 1)
                                      Expanded(
                                          child: Container(
                                              width: 2,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 4),
                                              color: done
                                                  ? const Color(0xFFF3C4CA)
                                                  : V2.line)),
                                  ]),
                                  const SizedBox(width: 14),
                                  Expanded(
                                      child: Padding(
                                          padding: EdgeInsets.only(
                                              top: 2,
                                              bottom: i < journey.length - 1
                                                  ? 18
                                                  : 0),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    spacing: 8,
                                                    children: [
                                                      Text('$y · $t',
                                                          style: lato(
                                                              size: 14.5,
                                                              weight: FontWeight
                                                                  .w800)),
                                                      if (done)
                                                        Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        7,
                                                                    vertical:
                                                                        2),
                                                            decoration: BoxDecoration(
                                                                color: V2
                                                                    .greenBg,
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            6)),
                                                            child: Text(
                                                                'Done',
                                                                style: lato(
                                                                    size: 11,
                                                                    weight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color: V2
                                                                        .green))),
                                                    ]),
                                                const SizedBox(height: 3),
                                                Text(d,
                                                    style: lato(
                                                        size: 13,
                                                        color: V2.ink2,
                                                        height: 1.45)),
                                              ]))),
                                ])),
                        ]))),
                Sec(
                    title: 'The LMD promise',
                    child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 6, vertical: wide ? 16 : 14),
                        decoration: v2card(),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (ic, tone, t, x) in const [
                                (
                                  Icons.public,
                                  'teal',
                                  'Climate',
                                  'A lower carbon future'
                                ),
                                (
                                  Icons.park_outlined,
                                  'green',
                                  'Environment',
                                  'Protecting resources'
                                ),
                                (
                                  Icons.groups_outlined,
                                  'purple',
                                  'Community',
                                  'Empowering local business'
                                ),
                                (
                                  Icons.volunteer_activism_outlined,
                                  'pink',
                                  'Social impact',
                                  'Creating opportunities'
                                )
                              ])
                                Expanded(
                                    child: Column(children: [
                                  DrawIcon(ic, tone, size: wide ? 40 : 34),
                                  const SizedBox(height: 6),
                                  Text(t,
                                      textAlign: TextAlign.center,
                                      style: lato(
                                          size: 11.5, weight: FontWeight.w700)),
                                  Text(x,
                                      textAlign: TextAlign.center,
                                      style: lato(
                                          size: 10,
                                          color: V2.meta,
                                          height: 1.3))
                                ])),
                            ]))),
                Padding(
                    padding: EdgeInsets.fromLTRB(p, 28, p, 0),
                    child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: V2.ink,
                            borderRadius: BorderRadius.circular(18)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  'Our goal: a world where every stay creates value, every resource matters and every opportunity makes a difference.',
                                  style: lato(
                                      size: 13.5,
                                      weight: FontWeight.w600,
                                      height: 1.6,
                                      color: Colors.white)),
                              const SizedBox(height: 12),
                              Material(
                                  color: Colors.white.withOpacity(.1),
                                  shape: const StadiumBorder(),
                                  child: InkWell(
                                      customBorder: const StadiumBorder(),
                                      onTap: () => context.go('/search'),
                                      child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              12, 7, 8, 7),
                                          child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text('Explore stays',
                                                    style: lato(
                                                        size: 12,
                                                        weight: FontWeight.w700,
                                                        color: Colors.white)),
                                                const SizedBox(width: 6),
                                                const Icon(
                                                    Icons.chevron_right_rounded,
                                                    size: 16,
                                                    color: Colors.white),
                                              ])))),
                            ]))),
                const EndingV2(helpOnly: true),
              ])),
        ]));
  }
}

class WhereLiveScreen extends StatelessWidget {
  const WhereLiveScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: V2.page,
      body: ListView(padding: EdgeInsets.zero, children: [
        RedHead(
          title: 'Where we’re live',
          text:
              'Last minute stays in $liveCount places around Mumbai and Pune: cities, hill stations, Konkan beaches, forts, temples, lakes and business hubs. Pick a place to see tonight’s deals.',
          side: Container(
              width: 160,
              height: 120,
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.12),
                  borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.map_outlined,
                  size: 56, color: Colors.white)),
        ),
        MaxWidth(
            child: Padding(
                padding:
                    EdgeInsets.fromLTRB(R.pad(context), 24, R.pad(context), 0),
                child: const LivePlaces(all: true))),
        const MaxWidth(child: EndingV2(helpOnly: true)),
      ]));
}

/// /hotels/<place>[/<type>]: finds the place (GET /places) and opens tonight's stays there.
class CityScreen extends StatefulWidget {
  const CityScreen({super.key, required this.slug, this.type});
  final String slug;
  final String? type;
  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen> {
  String get name {
    for (final g in liveGroups) {
      for (final (n, _, href) in g.places) {
        if (href == '/hotels/${widget.slug}') return n;
      }
    }
    return widget.slug
        .split('-')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  static const _types = {
    'villas': 'villa',
    'luxury-villas': 'luxury-villa',
    'resorts': 'resort',
    'camping': 'camping',
    'homestays': 'homestay',
    'hotels': 'hotel'
  };
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    Map? c;
    try {
      final r = await api.places(name);
      if (r is List && r.isNotEmpty) c = r.first as Map;
    } catch (_) {}
    if (!mounted) return;
    final t = _types[widget.type] ?? widget.type;
    context.replace(Uri(path: '/search', queryParameters: {
      'place': name,
      if (c?['lat'] != null) 'lat': '${c!['lat']}',
      if (c?['lng'] != null) 'lng': '${c!['lng']}',
      if (t != null) 'type': t
    }).toString());
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
      backgroundColor: V2.page, body: Center(child: DealLoading()));
}
