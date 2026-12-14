import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/config.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../services/format.dart';
import '../state/app_state.dart';
import 'ui.dart';

/// LMD app design v2 (10 Dec) – the same pieces as the app preview link (website components/v2/parts.jsx).
/// Sizes follow lmd-v2.css; on tablets (>= 600 px) they grow like the website's desktop rules.

class V2 {
  static const red = Color(0xFFD7263D);
  static const ink = Color(0xFF14151A);
  static const ink2 = Color(0xFF41454E);
  static const meta = Color(0xFF7A7F8A);
  static const line = Color(0xFFECEDF0);
  static const soft = Color(0xFFF5F6F8);
  static const page = Color(0xFFFAFAFB);
  static const tileBg =
      Color(0xFFEEF5FF); // icon tiles: one light sky-blue background
  static const gold = Color(0xFF8A5A00), goldBg = Color(0xFFFFF4DB);
  static const green = Color(0xFF17703D), greenBg = Color(0xFFE7F6EC);
}

/// Icon colours (website TONE).
const tones = <String, (Color, Color)>{
  'blue': (Color(0xFF2F6FED), Color(0xFFE8F1FF)),
  'orange': (Color(0xFFD98A00), Color(0xFFFFF4E0)),
  'green': (Color(0xFF1E8A4C), Color(0xFFE7F6EC)),
  'purple': (Color(0xFF7A4CE0), Color(0xFFF0EAFF)),
  'red': (Color(0xFFD7263D), Color(0xFFFDECEE)),
  'teal': (Color(0xFF0E8A8A), Color(0xFFE3F6F6)),
  'grey': (Color(0xFF41454E), Color(0xFFF1F2F4)),
  'pink': (Color(0xFFC2417F), Color(0xFFFCEAF3)),
  'gold': (Color(0xFFB7791F), Color(0xFFFFF4DB)),
};

/// White LMD logo for the red hero (assets/images/lmd/logo_white.png); white: false = the original SVG colours.
class LmdLogo extends StatelessWidget {
  const LmdLogo({super.key, this.height = 44, this.white = true});
  final double height;
  final bool white;
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Last Minutes Deal',
      child: white
          ? Image.asset('assets/images/lmd/logo_white.png',
              height: height, fit: BoxFit.contain)
          : SvgPicture.asset('assets/images/lmd/logo.svg', height: height));
}

/// Small coloured icon tile: m = 32 px, s = 24 px.
class Tile extends StatelessWidget {
  const Tile(this.icon,
      {super.key,
      this.tone = 'grey',
      this.small = false,
      this.round = false,
      this.size});
  final IconData icon;
  final String tone;
  final bool small, round;
  final double? size;
  @override
  Widget build(BuildContext context) {
    final d = size ?? (small ? 24.0 : 32.0);
    return Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: V2.tileBg,
            borderRadius: round ? null : BorderRadius.circular(small ? 7 : 10),
            shape: round ? BoxShape.circle : BoxShape.rectangle),
        child: Icon(icon,
            size: d * .53, color: (tones[tone] ?? tones['grey']!).$1));
  }
}

/// Round icon on its own tint (water, energy, carbon, LMD promise).
class DrawIcon extends StatelessWidget {
  const DrawIcon(this.icon, this.tone, {super.key, this.size = 34});
  final IconData icon;
  final String tone;
  final double size;
  @override
  Widget build(BuildContext context) {
    final t = tones[tone] ?? tones['green']!;
    return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: t.$2, shape: BoxShape.circle),
        child: Icon(icon, size: size * .52, color: t.$1));
  }
}

TextStyle v2h2(BuildContext c, [double? size]) => lato(
    size: size ?? (R.wide(c) ? 21 : 18),
    weight: FontWeight.w800,
    height: 1.3,
    spacing: -.4);
TextStyle v2sub([double size = 12.5]) =>
    lato(size: size, color: V2.meta, height: 1.5);

BoxDecoration v2card(
        {double radius = 18,
        Color color = Colors.white,
        Color border = V2.line}) =>
    BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border));

/// Section: title, subtitle, "See all ›" and the content. Full-bleed rails use padChild: false.
class Sec extends StatelessWidget {
  const Sec(
      {super.key,
      required this.title,
      this.sub,
      this.more,
      this.to,
      required this.child,
      this.padChild = true,
      this.top = 28});
  final String title;
  final String? sub, more, to;
  final Widget child;
  final bool padChild;
  final double top;
  @override
  Widget build(BuildContext context) {
    final p = R.pad(context);
    return Padding(
        padding: EdgeInsets.only(top: top),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
              padding: EdgeInsets.fromLTRB(p, 0, p, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title, style: v2h2(context)),
                      if (sub != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(sub!, style: v2sub())),
                    ])),
                if (more != null)
                  InkWell(
                      onTap: () => context.push(to ?? '/'),
                      child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Text(more!,
                                style:
                                    lato(size: 12.5, weight: FontWeight.w700)),
                            const Icon(Icons.chevron_right_rounded,
                                size: 17, color: V2.red),
                          ]))),
              ])),
          padChild
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: p), child: child)
              : child,
        ]));
  }
}

/// Horizontal rail with the page padding.
class V2Rail extends StatelessWidget {
  const V2Rail(
      {super.key,
      required this.height,
      required this.children,
      this.gap = 12,
      this.controller});
  final double height, gap;
  final List<Widget> children;
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: height,
      child: ListView.separated(
          controller: controller,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: R.pad(context)),
          itemCount: children.length,
          separatorBuilder: (_, __) => SizedBox(width: gap),
          itemBuilder: (_, i) => children[i]));
}

/// Golden guest rating "★ 8.2 (1,024)"; "New" when there are no reviews.
class Rating extends StatelessWidget {
  const Rating(this.h, {super.key, this.long = false});
  final Map h;
  final bool long;
  @override
  Widget build(BuildContext context) {
    final r = toNum(h['rating']) ?? 0;
    if (r == 0)
      return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
              color: const Color(0xFFEEF4FF),
              borderRadius: BorderRadius.circular(7)),
          child: Text('New',
              style: lato(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: const Color(0xFF2F6FED))));
    final n = toNum(h['reviewCount'])?.toInt() ?? 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
              color: V2.goldBg, borderRadius: BorderRadius.circular(7)),
          child: Text('★ ${r.toStringAsFixed(1)}',
              style:
                  lato(size: 11.5, weight: FontWeight.w800, color: V2.gold))),
      if (n > 0)
        Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(long ? '$n reviews' : '($n)',
                style:
                    lato(size: 11.5, weight: FontWeight.w600, color: V2.meta))),
    ]);
  }
}

/// Red "Live deal" corner tag.
class LiveTag extends StatelessWidget {
  const LiveTag({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 9, 4),
        decoration: const BoxDecoration(
            color: V2.red,
            borderRadius: BorderRadius.only(bottomRight: Radius.circular(10))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 5,
              height: 5,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text('Live deal',
              style: lato(
                  size: 10.5, weight: FontWeight.w700, color: Colors.white)),
        ]),
      );
}

/// Green "Climate impact" chip.
class EcoChip2 extends StatelessWidget {
  const EcoChip2({super.key, this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 6 : 7, vertical: 2),
        decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [
              Color(0xFFE5F6EB),
              Color(0xFFF6FFF9),
              Color(0xFFE5F6EB)
            ], stops: [
              .35,
              .5,
              .65
            ]),
            borderRadius: BorderRadius.circular(6)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.eco_outlined, size: small ? 10 : 11, color: V2.green),
          const SizedBox(width: 4),
          Text('Climate impact',
              style: lato(
                  size: small ? 10 : 11,
                  weight: FontWeight.w700,
                  color: V2.green)),
        ]),
      );
}

String kmText(dynamic d) {
  final n = toNum(d);
  if (n == null) return '';
  return n < 1
      ? '${(n * 1000).round()} m'
      : '${n < 10 ? n.toStringAsFixed(1) : n.round()} km';
}

/// Deal card (Nearby, Luxury, See all grids): photo 4:3 with Live deal + heart, golden rating + type,
/// name, area · km, Climate impact, price / night, All inclusive.
class DealCard extends StatelessWidget {
  const DealCard(this.h, {super.key, this.width});
  final Map h;
  final double? width;
  @override
  Widget build(BuildContext context) {
    final w = width ??
        (R.wide(context)
            ? 220.0
            : (MediaQuery.sizeOf(context).width * .46).clamp(150.0, 200.0));
    final place = [
      h['area'],
      if (h['distanceKm'] != null) kmText(h['distanceKm'])
    ].where((x) => x != null && '$x'.isNotEmpty).join(' · ');
    final price = toNum(h['price']);
    return SizedBox(
        width: w,
        child: Container(
          decoration: v2card(radius: 16),
          clipBehavior: Clip.antiAlias,
          child: Material(
              color: Colors.transparent,
              child: InkWell(
                  onTap: () => context.push('/hotel/${h['hotelId']}'),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AspectRatio(
                            aspectRatio: 4 / 3,
                            child: Stack(fit: StackFit.expand, children: [
                              Photo(h['photo'], radius: 0),
                              const Positioned(
                                  left: 0, top: 0, child: LiveTag()),
                              Positioned(
                                  right: 8,
                                  top: 8,
                                  child:
                                      FavButton('${h['hotelId']}', size: 30)),
                            ])),
                        Expanded(
                            child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 8, 10, 10),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Rating(h),
                                        const Spacer(),
                                        Flexible(
                                            child: Text(
                                                '${h['type'] ?? 'Hotel'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: lato(
                                                    size: 11.5,
                                                    color: V2.meta)))
                                      ]),
                                      const SizedBox(height: 4),
                                      Text('${h['name'] ?? ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: lato(
                                              size: 13.5,
                                              weight: FontWeight.w700)),
                                      const SizedBox(height: 4),
                                      Row(children: [
                                        const Icon(Icons.location_on_outlined,
                                            size: 13, color: V2.red),
                                        const SizedBox(width: 4),
                                        Expanded(
                                            child: Text(
                                                place.isEmpty
                                                    ? '${h['city'] ?? ''}'
                                                    : place,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: lato(
                                                    size: 12, color: V2.meta)))
                                      ]),
                                      const SizedBox(height: 5),
                                      const EcoChip2(),
                                      const Spacer(),
                                      Container(
                                          padding:
                                              const EdgeInsets.only(top: 8),
                                          decoration: const BoxDecoration(
                                              border: Border(
                                                  top: BorderSide(
                                                      color: V2.line))),
                                          child: price == null
                                              ? Text(
                                                  '${h['priceLabel'] ?? 'Check price'}',
                                                  style: lato(
                                                      size: 15,
                                                      weight: FontWeight.w800))
                                              : Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                      Text.rich(
                                                          TextSpan(children: [
                                                        TextSpan(
                                                            text: money(price,
                                                                '${h['currency'] ?? context.read<AppState>().currency}'),
                                                            style: lato(
                                                                size: 15,
                                                                weight:
                                                                    FontWeight
                                                                        .w800)),
                                                        TextSpan(
                                                            text: ' / night',
                                                            style: lato(
                                                                size: 10.5,
                                                                color: V2.meta))
                                                      ])),
                                                      Text('All inclusive',
                                                          style: lato(
                                                              size: 10.5,
                                                              color: V2.meta)),
                                                    ])),
                                    ]))),
                      ]))),
        ));
  }
}

/// Height of a deal card for a rail.
double dealRailHeight(BuildContext context) {
  final w = R.wide(context)
      ? 220.0
      : (MediaQuery.sizeOf(context).width * .46).clamp(150.0, 200.0);
  return w * 3 / 4 + 166; // photo 4:3 + text block (room for 2 lines of price)
}

/// Light button with a black round arrow (Discover our impact); dark = black with a red arrow (Partner with us).
class ArrowBtn extends StatelessWidget {
  const ArrowBtn(this.label,
      {super.key, required this.onTap, this.dark = false});
  final String label;
  final VoidCallback onTap;
  final bool dark;
  @override
  Widget build(BuildContext context) => Material(
      color: dark ? V2.ink : Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: dark ? BorderSide.none : const BorderSide(color: V2.line)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(children: [
              Expanded(
                  child: Text(label,
                      style: lato(
                          size: 13.5,
                          weight: FontWeight.w700,
                          color: dark ? Colors.white : V2.ink))),
              Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                      color: dark ? V2.red : V2.ink, shape: BoxShape.circle),
                  child: const Icon(Icons.chevron_right_rounded,
                      size: 17, color: Colors.white)),
            ])),
      ));
}

/// End of the main screens (same as the website EndingV2 without the footer):
/// The LMD promise · Changing the way the world stays · Partner + Support · big "True last minute stay deals."
class EndingV2 extends StatelessWidget {
  const EndingV2({super.key, this.helpOnly = false});
  final bool helpOnly;
  @override
  Widget build(BuildContext context) {
    final p = R.pad(context), wide = R.wide(context);
    final partner = Container(
        padding: const EdgeInsets.all(14),
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Tile(Icons.apartment_rounded, tone: 'red'),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Own a property?',
                      style: lato(size: 14.5, weight: FontWeight.w700)),
                  Text('List your property and fill tonight’s empty rooms.',
                      style: lato(size: 12.5, color: V2.meta)),
                ]))
          ]),
          const SizedBox(height: 10),
          ArrowBtn('Partner with us',
              dark: true, onTap: () => context.push('/partner')),
        ]));
    final support = Container(
        padding: const EdgeInsets.all(14),
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Tile(Icons.chat_bubble_outline_rounded, tone: 'blue'),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Support, 24×7',
                      style: lato(size: 14.5, weight: FontWeight.w700)),
                  Text('Real people, any hour, any day',
                      style: lato(size: 12.5, color: V2.meta)),
                ]))
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: _softBtn(Icons.mail_outline_rounded, 'Email',
                    () => openExternal('mailto:${Config.supportEmail}'))),
            const SizedBox(width: 8),
            Expanded(
                child: _softBtn(Icons.help_outline_rounded, 'Help center',
                    () => context.push('/help'))),
          ]),
          const SizedBox(height: 8),
          Text(Config.supportEmail,
              textAlign: TextAlign.center,
              style: lato(size: 12, color: V2.meta)),
        ]));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!helpOnly) ...[
        Sec(
            title: 'The LMD promise',
            child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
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
                                  size: wide ? 13 : 11.5,
                                  weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(x,
                              textAlign: TextAlign.center,
                              style: lato(
                                  size: wide ? 11.5 : 10,
                                  color: V2.meta,
                                  height: 1.3)),
                        ])),
                    ]))),
        Padding(
            padding: EdgeInsets.fromLTRB(p, 28, p, 0),
            child: Container(
                decoration: v2card(),
                clipBehavior: Clip.antiAlias,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Changing the way the world stays.',
                                    style: v2h2(context, 16)),
                                const SizedBox(height: 4),
                                Text(
                                    'Every last minute room we fill is a room that isn’t wasted. The footprint of one hotel night:',
                                    style: v2sub()),
                              ])),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
                          child: Row(children: [
                            for (final (ic, tone, n, u, l) in const [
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
                            ])
                              Expanded(
                                  child: Column(children: [
                                DrawIcon(ic, tone, size: 32),
                                const SizedBox(height: 5),
                                Text(n,
                                    style: lato(
                                        size: 16,
                                        weight: FontWeight.w800,
                                        spacing: -.3)),
                                Text(u,
                                    style: lato(
                                        size: 11,
                                        weight: FontWeight.w600,
                                        color: V2.ink2)),
                                Text(l,
                                    style: lato(
                                        size: 9.5,
                                        weight: FontWeight.w700,
                                        color: V2.meta,
                                        spacing: .6)),
                              ])),
                          ])),
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.schedule_rounded,
                                    size: 12, color: V2.meta),
                                const SizedBox(width: 4),
                                Text('Per occupied hotel night',
                                    style: lato(size: 11.5, color: V2.meta))
                              ])),
                      Container(
                          color: V2.ink,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    'Our goal: a world where every stay creates value, every resource matters and every opportunity makes a difference.',
                                    style: lato(
                                        size: 13,
                                        weight: FontWeight.w600,
                                        height: 1.6,
                                        color: Colors.white)),
                                const SizedBox(height: 12),
                                Material(
                                    color: Colors.white.withOpacity(.1),
                                    shape: const StadiumBorder(),
                                    child: InkWell(
                                        customBorder: const StadiumBorder(),
                                        onTap: () => context.push('/mission'),
                                        child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                                12, 7, 8, 7),
                                            child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                      'Our mission & 5-year vision',
                                                      style: lato(
                                                          size: 12,
                                                          weight:
                                                              FontWeight.w700,
                                                          color: Colors.white)),
                                                  const SizedBox(width: 6),
                                                  const Icon(
                                                      Icons
                                                          .chevron_right_rounded,
                                                      size: 16,
                                                      color: Colors.white),
                                                ])))),
                              ])),
                    ]))),
      ],
      Padding(
          padding: EdgeInsets.fromLTRB(p, 28, p, 0),
          child: wide
              ? IntrinsicHeight(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      Expanded(child: partner),
                      const SizedBox(width: 12),
                      Expanded(child: support)
                    ]))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [partner, const SizedBox(height: 12), support])),
      const AppEnd(),
    ]);
  }

  Widget _softBtn(IconData i, String l, VoidCallback onTap) => Material(
      color: V2.soft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i, size: 15),
                const SizedBox(width: 6),
                Text(l, style: lato(size: 13, weight: FontWeight.w700))
              ]))));
}

/// Big grey "True last minute stay deals." at the very end of the app screens.
class AppEnd extends StatelessWidget {
  const AppEnd({super.key});
  @override
  Widget build(BuildContext context) {
    final size = R.wide(context) ? 72.0 : 54.0;
    return Container(
      margin: const EdgeInsets.only(top: 28),
      color: const Color(0xFFF4F5F7),
      padding: EdgeInsets.fromLTRB(R.pad(context), 44, R.pad(context), 150),
      child: Text('True\nlast minute\nstay deals.',
          style: lato(
              size: size,
              weight: FontWeight.w900,
              height: .98,
              spacing: -.05 * size,
              color: const Color(0xFFC9CCD3))),
    );
  }
}

/// Opens mail, phone, WhatsApp or a website outside the app.
Future<void> openExternal(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

/// White top bar of the inner screens: round back button, title, small grey line, optional actions.
PreferredSizeWidget v2Bar(BuildContext context, String title,
        {String? sub, List<Widget> actions = const [], String? back}) =>
    PreferredSize(
      preferredSize: const Size.fromHeight(64),
      child: Container(
        color: Colors.white,
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: V2.line))),
            child: Row(children: [
              Material(
                  color: Colors.white,
                  shape: const CircleBorder(side: BorderSide(color: V2.line)),
                  child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(back ?? '/');
                        }
                      },
                      child: const SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(Icons.chevron_left_rounded, size: 24)))),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: lato(size: 16, weight: FontWeight.w800)),
                    if (sub != null && sub.isNotEmpty)
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: lato(size: 12.5, color: V2.meta)),
                  ])),
              ...actions,
            ])),
      ),
    );

/// Round chip (filters, tabs): black when selected.
class V2Chip extends StatelessWidget {
  const V2Chip(this.label,
      {super.key, this.on = false, required this.onTap, this.icon});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Material(
      color: on ? V2.ink : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: on ? V2.ink : V2.line)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: on ? Colors.white : V2.ink),
                  const SizedBox(width: 6)
                ],
                Text(label,
                    style: lato(
                        size: 13,
                        weight: FontWeight.w700,
                        color: on ? Colors.white : V2.ink)),
              ]))));
}

/// Row of chips that scrolls sideways.
class V2ChipRow extends StatelessWidget {
  const V2ChipRow({super.key, required this.children, this.pad});
  final List<Widget> children;
  final double? pad;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 40,
      child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: pad ?? R.pad(context)),
          itemCount: children.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) => Center(child: children[i])));
}

/// Big red button (Continue, Pay, Sign in…).
class V2Btn extends StatelessWidget {
  const V2Btn(this.label,
      {super.key,
      required this.onTap,
      this.busy = false,
      this.ghost = false,
      this.icon,
      this.dark = false});
  final String label;
  final VoidCallback? onTap;
  final bool busy, ghost, dark;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final bg = ghost
            ? Colors.white
            : dark
                ? V2.ink
                : V2.red,
        fg = ghost ? V2.ink : Colors.white;
    return SizedBox(
        height: 50,
        child: Material(
            color: onTap == null && !busy ? bg.withOpacity(.5) : bg,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: ghost
                    ? const BorderSide(color: V2.line, width: 1.5)
                    : BorderSide.none),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: busy ? null : onTap,
              child: Center(
                  child: busy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.2, color: fg))
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: fg),
                            const SizedBox(width: 8)
                          ],
                          Text(label,
                              style: lato(
                                  size: 15,
                                  weight: FontWeight.w800,
                                  color: fg)),
                        ])),
            )));
  }
}

/// Text field with a small label above (forms).
class V2Field extends StatelessWidget {
  const V2Field(this.label,
      {super.key,
      required this.controller,
      this.hint,
      this.type,
      this.obscure = false,
      this.maxLines = 1,
      this.error,
      this.onChanged,
      this.suffix});
  final String label;
  final TextEditingController controller;
  final String? hint, error;
  final TextInputType? type;
  final bool obscure;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: lato(size: 12.5, weight: FontWeight.w700, color: V2.ink2)),
        const SizedBox(height: 6),
        TextField(
            controller: controller,
            keyboardType: type,
            obscureText: obscure,
            maxLines: obscure ? 1 : maxLines,
            onChanged: onChanged,
            style: lato(size: 15),
            decoration: InputDecoration(
                hintText: hint,
                errorText: error,
                suffixIcon: suffix,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: V2.line, width: 1.5)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: V2.line, width: 1.5)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: V2.ink, width: 1.5)))),
      ]));
}

/// Empty / message state with a title, text and an optional button.
class V2Empty extends StatelessWidget {
  const V2Empty(this.title,
      {super.key,
      this.body,
      this.action,
      this.icon = Icons.search_off_rounded});
  final String title;
  final String? body;
  final Widget? action;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(children: [
        Container(
            width: 56,
            height: 56,
            decoration:
                const BoxDecoration(color: V2.tileBg, shape: BoxShape.circle),
            child: Icon(icon, color: const Color(0xFF2F6FED), size: 26)),
        const SizedBox(height: 12),
        Text(title,
            textAlign: TextAlign.center,
            style: lato(size: 17, weight: FontWeight.w800)),
        if (body != null)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(body!,
                  textAlign: TextAlign.center,
                  style: lato(size: 13.5, color: V2.ink2, height: 1.5))),
        if (action != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: action!),
      ]));
}

/// Label – value row with a line on top (Good to know, booking details).
class V2Row extends StatelessWidget {
  const V2Row(this.label, this.value,
      {super.key, this.bold = true, this.color});
  final String label, value;
  final bool bold;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration:
          const BoxDecoration(border: Border(top: BorderSide(color: V2.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: lato(size: 13.5, color: V2.ink2)),
        const SizedBox(width: 12),
        Expanded(
            child: Text(value,
                textAlign: TextAlign.right,
                style: lato(
                    size: 13.5,
                    weight: bold ? FontWeight.w700 : FontWeight.w400,
                    color: color ?? V2.ink))),
      ]));
}
