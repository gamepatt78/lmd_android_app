import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../data/destination_image.dart';
import '../services/format.dart';
import 'ui.dart';
import 'v2.dart';

class DestinationImage extends StatefulWidget {
  const DestinationImage({
    super.key,
    required this.name,
    this.placeId,
    this.lat,
    this.lng,
    this.width,
    this.height,
    this.radius = 16,
  });

  final String name;
  final String? placeId;
  final double? lat, lng;
  final double? width, height;
  final double radius;

  static final DestinationImageCache _cache = DestinationImageCache();

  static String idFor(String name, String? placeId) {
    return DestinationImageData.idFor(name, placeId);
  }

  static String? validImageUrl(dynamic value) {
    return DestinationImageData.validImageUrl(value);
  }

  static Future<String?> _load(
    String name,
    String placeId,
    double? lat,
    double? lng,
  ) {
    final key = DestinationImageData.cacheKey(name, placeId, lat, lng);
    return _cache.load(key, () async {
      final r = await Api.i
          .search({
            'place': name,
            'placeId': placeId,
            'size': 1,
            'radiusKm': 20,
            if (lat != null) 'lat': lat,
            if (lng != null) 'lng': lng,
          })
          .timeout(const Duration(seconds: 12));
      return r;
    });
  }

  @override
  State<DestinationImage> createState() => _DestinationImageState();
}

class _DestinationImageState extends State<DestinationImage> {
  Future<String?>? _future;

  void _startRequest() {
    final id = DestinationImage.idFor(widget.name, widget.placeId);
    final key = DestinationImageData.cacheKey(
      widget.name,
      widget.placeId,
      widget.lat,
      widget.lng,
    );
    if (!DestinationImage._cache.contains(key)) {
      _future = DestinationImage._load(widget.name, id, widget.lat, widget.lng);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startRequest();
  }

  @override
  void didUpdateWidget(covariant DestinationImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name ||
        oldWidget.placeId != widget.placeId ||
        oldWidget.lat != widget.lat ||
        oldWidget.lng != widget.lng) {
      _future = null;
      _startRequest();
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = DestinationImageData.cacheKey(
      widget.name,
      widget.placeId,
      widget.lat,
      widget.lng,
    );
    final cached = DestinationImage._cache.get(key);
    const fallback = 'asset:places/hotel.jpg';

    if (cached != null) {
      return Photo(
        cached,
        width: widget.width,
        height: widget.height,
        radius: widget.radius,
      );
    }
    return FutureBuilder<String?>(
      future: _future,
      builder: (_, snapshot) {
        final url = snapshot.data;
        if (snapshot.connectionState == ConnectionState.done) {
          return Photo(
            url ?? fallback,
            width: widget.width,
            height: widget.height,
            radius: widget.radius,
          );
        }
        return Container(
          width: widget.width,
          height: widget.height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: C.soft,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }
}

/// Stay cards of the LMD app design:
///  'rail' / 'grid' = deal card (photo 4:3, red "Live deal" corner, heart, name, rating, area · km, Climate impact, price)
///  'list'          = result card (photo on the left, score, tags, price)
/// Partner stays with no live rate come with price null and priceLabel ("Get live deal").

class LiveCorner extends StatelessWidget {
  const LiveCorner({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(9, 5, 10, 5),
    decoration: const BoxDecoration(
      color: C.red,
      borderRadius: BorderRadius.only(bottomRight: Radius.circular(12)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          'Live deal',
          style: lato(size: 11, weight: FontWeight.w900, color: Colors.white),
        ),
      ],
    ),
  );
}

String metaLine(Map h) => [
  h['area'],
  if (h['distanceKm'] != null) '${h['distanceKm']} km',
].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
String ratingLabel(num r) => r >= 9
    ? 'Exceptional'
    : r >= 8.5
    ? 'Excellent'
    : r >= 8
    ? 'Very good'
    : r >= 7
    ? 'Good'
    : 'Rated';

Widget priceText(Map h, {double size = 17, bool allIn = false}) =>
    toNum(h['price']) == null
    ? Text(
        '${h['priceLabel'] ?? 'Get live deal'}',
        style: lato(size: size, weight: FontWeight.w900),
      )
    : Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: money(toNum(h['price']), h['currency']),
              style: lato(size: size, weight: FontWeight.w900),
            ),
            TextSpan(
              text: allIn ? ' / night · All inclusive' : ' / night',
              style: lato(size: 12.5, color: C.meta),
            ),
          ],
        ),
      );

class HotelCard extends StatelessWidget {
  const HotelCard(this.h, {super.key, this.kind = 'grid', this.width});
  final Map h;
  final String kind;
  final double? width;
  @override
  Widget build(BuildContext context) =>
      kind == 'list' ? _list(context) : _deal(context);

  void _open(BuildContext context) => context.push('/hotel/${h['hotelId']}');

  /// Grid / rail deal card = the v2 DealCard (same as the app preview link).
  Widget _deal(BuildContext context) => kind == 'rail'
      ? DealCard(h, width: width)
      : LayoutBuilder(
          builder: (_, c) => SizedBox(
            height: c.maxWidth * 3 / 4 + 166,
            child: DealCard(h, width: c.maxWidth),
          ),
        );

  /// Search result card (link design): photo with Live deal, heart and "300 m away"; name with golden rating;
  /// type · area · reviews; tags; Climate impact; price / night and All inclusive.
  Widget _list(BuildContext context) {
    final tags = ((h['tags'] as List?) ?? const [])
        .map((e) => '$e')
        .where(
          (t) =>
              !t.toLowerCase().contains('pay at hotel') &&
              !t.toLowerCase().contains('room only'),
        )
        .toList();
    final r = toNum(h['rating']), n = toNum(h['reviewCount'])?.toInt();
    final price = toNum(h['price']);
    return Container(
      decoration: v2card(radius: 18),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _open(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Photo(h['photo'], radius: 0),
                    const Positioned(left: 0, top: 0, child: LiveTag()),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: FavButton('${h['hotelId']}', size: 34),
                    ),
                    if (h['distanceKm'] != null)
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: const ShapeDecoration(
                            color: Colors.white,
                            shape: StadiumBorder(),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: V2.red,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${kmText(h['distanceKm'])} away',
                                style: lato(size: 12, weight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            str(h['name']),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: lato(
                              size: 17,
                              weight: FontWeight.w800,
                              height: 1.25,
                              spacing: -.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (r != null && r > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: V2.goldBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '★ ${r.toStringAsFixed(1)}',
                              style: lato(
                                size: 12.5,
                                weight: FontWeight.w800,
                                color: V2.gold,
                              ),
                            ),
                          )
                        else
                          const Rating({}),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        h['type'] ?? 'Hotel',
                        h['area'],
                        if (n != null && n > 0) '$n reviews',
                      ].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
                      style: lato(size: 13, color: V2.meta),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final t in tags.take(2))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: V2.soft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                t,
                                style: lato(
                                  size: 12,
                                  weight: FontWeight.w700,
                                  color: V2.ink2,
                                ),
                              ),
                            ),
                          const EcoChip2(),
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 12),
                      padding: const EdgeInsets.only(top: 12),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: V2.line)),
                      ),
                      child: price == null
                          ? Text(
                              '${h['priceLabel'] ?? 'Get live deal'}',
                              style: lato(size: 18, weight: FontWeight.w800),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: money(price, h['currency']),
                                        style: lato(
                                          size: 20,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' / night',
                                        style: lato(size: 12.5, color: V2.meta),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'All inclusive',
                                  style: lato(size: 12, color: V2.meta),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Weekend getaway poster (photo 4:5, white frame, km chip, name and "from" price).
class CityCard extends StatelessWidget {
  const CityCard(this.c, {super.key, this.width = 220, this.height = 275});
  final Map c;
  final double? width;
  final double height;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: GestureDetector(
        onTap: () => context.push(
          Uri(
            path: '/search',
            queryParameters: {
              'place': '${c['name']}',
              'placeId': DestinationImage.idFor(
                '${c['name']}',
                c['placeId']?.toString(),
              ),
              'lat': '${c['lat']}',
              'lng': '${c['lng']}',
            },
          ).toString(),
        ),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFD9DCE5), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: C.ink.withOpacity(.1),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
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
                      colors: [Color(0x00000000), Color(0xB8000000)],
                      stops: [.5, 1],
                    ),
                  ),
                ),
                if (c['distanceKm'] != null)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.92),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.directions_car_outlined,
                            size: 14,
                            color: C.navy,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${c['distanceKm']} km',
                            style: lato(
                              size: 13,
                              weight: FontWeight.w700,
                              color: C.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        str(c['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: lato(
                          size: 20,
                          weight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      if (c['minPrice'] != null)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'from ',
                                  style: lato(size: 12, color: Colors.black),
                                ),
                                TextSpan(
                                  text: money(
                                    toNum(c['minPrice']),
                                    c['currency'],
                                  ),
                                  style: lato(
                                    size: 15,
                                    weight: FontWeight.w900,
                                    color: Colors.black,
                                  ),
                                ),
                                TextSpan(
                                  text: ' / night',
                                  style: lato(size: 12, color: Colors.black),
                                ),
                              ],
                            ),
                          ),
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
  }
}

/// Wide destination card (photo, name, km · country, price chip).
class DestCard extends StatelessWidget {
  const DestCard(this.c, {super.key, this.height = 176});
  final Map c;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: GestureDetector(
      onTap: () => context.push(
        Uri(
          path: '/search',
          queryParameters: {
            'place': '${c['name']}',
            'placeId': DestinationImage.idFor(
              '${c['name']}',
              c['placeId']?.toString(),
            ),
            'lat': '${c['lat']}',
            'lng': '${c['lng']}',
          },
        ).toString(),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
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
                  colors: [Color(0x00000000), Color(0xB3000000)],
                  stops: [.35, 1],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 120,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    str(c['name']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: lato(
                      size: 22,
                      weight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    ['✈ ${c['distanceKm'] ?? ''} km', c['country']]
                        .where((x) => x != null && '$x'.trim().isNotEmpty)
                        .join(' · '),
                    style: lato(size: 13, color: Colors.white.withOpacity(.85)),
                  ),
                ],
              ),
            ),
            if (c['minPrice'] != null)
              Positioned(
                right: 12,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'from ',
                          style: lato(size: 12.5, weight: FontWeight.w800),
                        ),
                        TextSpan(
                          text: money(toNum(c['minPrice']), c['currency']),
                          style: lato(size: 12.5, weight: FontWeight.w900),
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
  );
}

/// Bundled photos used when a place has no photo from the API.
const _placePics = {
  'matheran': 'matheran',
  'mahabaleshwar': 'mahabaleshwar',
  'alibaug': 'alibaug',
  'mumbai': 'hotel',
  'navi mumbai': 'hotel',
  'thane': 'hotel',
  'pune': 'hotel',
  'panvel': 'hotel',
  'lonavala': 'matheran',
  'khandala': 'matheran',
  'karjat': 'matheran',
  'kashid': 'alibaug',
  'kolad': 'alibaug',
  'igatpuri': 'mahabaleshwar',
  'istanbul': 'istanbul',
  'new york': 'newyork',
};
String? placeAsset(String name) {
  final normalized = name.trim().toLowerCase();
  final k = _placePics[normalized] ?? 'hotel';
  return 'asset:places/$k.jpg';
}

/// Horizontal swipe row.
class Rail extends StatelessWidget {
  const Rail({
    super.key,
    required this.children,
    this.height = 300,
    this.controller,
    this.gap = 14,
    this.pad = 16,
  });
  final List<Widget> children;
  final double height, gap, pad;
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: ListView.separated(
      controller: controller,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: 2),
      itemCount: children.length,
      separatorBuilder: (_, __) => SizedBox(width: gap),
      itemBuilder: (_, i) => children[i],
    ),
  );
}

/// Grid that wraps cards in N columns.
class CardGrid extends StatelessWidget {
  const CardGrid({
    super.key,
    required this.children,
    required this.cols,
    this.pad = 16,
    this.gap = 12,
  });
  final List<Widget> children;
  final int cols;
  final double pad, gap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: pad),
    child: LayoutBuilder(
      builder: (_, c) {
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final ch in children) SizedBox(width: w, child: ch)],
        );
      },
    ),
  );
}
