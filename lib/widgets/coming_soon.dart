import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../app/config.dart';
import '../app/theme.dart';
import '../data/api.dart';
import 'v2.dart';

/// States of the link design (website components/v2/SoldOut, SlowLoader, Waitlist):
///  Traveller   – the small 3D explorer (wave = hello, sorry = sold out)
///  SoldOut     – "Sorry, we're sold out" with Change dates / Stays nearby / Check again
///  SlowLoader  – "Getting the best deal for you…" → "Checking live prices…" → "Still checking…" + progress + skeletons
///  ComingSoon  – waitlist form for places outside the live region (POST /app/waitlist → Admin → City requests)

class Traveller extends StatelessWidget {
  const Traveller(
      {super.key, this.size = 96, this.sorry = false, this.loading = false});
  final double size;
  final bool sorry, loading;
  @override
  Widget build(BuildContext context) => Image.asset(
      MediaQuery.of(context).disableAnimations
          ? 'assets/images/lmd/santa_still.webp'
          : sorry
              ? 'assets/images/lmd/santa_sorry.webp'
              : loading
                  ? 'assets/images/lmd/santa_loading.webp'
                  : 'assets/images/lmd/santa_wave.webp',
      width: size,
      height: size,
      fit: BoxFit.contain);
}

class SoldOut extends StatelessWidget {
  const SoldOut(
      {super.key,
      this.where = '',
      this.what = 'rooms',
      this.onRetry,
      this.nearTo = '/near'});
  final String where, what, nearTo;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
        decoration: v2card(radius: 18),
        child: Column(children: [
          const Traveller(size: 96, sorry: true),
          const SizedBox(height: 6),
          Text('Sorry, we’re sold out${where.isEmpty ? '' : ' in $where'}',
              textAlign: TextAlign.center,
              style: lato(size: 18, weight: FontWeight.w800, spacing: -.3)),
          const SizedBox(height: 6),
          Text(
              'No last minute $what are available for these dates right now. New rooms open up all the time: try other dates, or see stays nearby.',
              textAlign: TextAlign.center,
              style: lato(size: 13.5, color: V2.ink2, height: 1.55)),
          const SizedBox(height: 14),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _btn('Change dates', true, () => context.push('/calendar')),
                _btn('Stays nearby', false, () => context.push(nearTo)),
                if (onRetry != null) _btn('Check again', false, onRetry!),
              ]),
        ]),
      );
  Widget _btn(String l, bool red, VoidCallback onTap) => Material(
      color: red ? V2.red : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: red ? V2.red : V2.line)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(l,
                  style: lato(
                      size: 13.5,
                      weight: FontWeight.w700,
                      color: red ? Colors.white : V2.ink)))));
}

/// Live prices can take a few seconds: the guest sees what is happening.
class SlowLoader extends StatefulWidget {
  const SlowLoader(
      {super.key,
      this.what = 'stays',
      this.cards = 3,
      this.onRetry,
      this.compact = false});
  final String what;
  final int cards;
  final VoidCallback? onRetry;
  final bool compact;
  @override
  State<SlowLoader> createState() => _SlowLoaderState();
}

class _SlowLoaderState extends State<SlowLoader> {
  int sec = 0;
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => sec++);
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, sub) = sec >= 10
        ? ('Still checking…', 'This is taking longer than usual')
        : sec >= 4
            ? (
                'Checking live prices with hotels…',
                'Prices are confirmed live, so this can take a few seconds'
              )
            : (
                widget.what == 'rooms'
                    ? 'Getting the best room price for you…'
                    : 'Getting the best deal for you…',
                'Looking at live last minute stays'
              );
    final pct = math.min(.92, 1 - math.exp(-sec / 6));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          decoration: v2card(radius: 16),
          child: Row(children: [
            const Traveller(size: 50, loading: true),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title, style: lato(size: 14, weight: FontWeight.w800)),
                  Text(sub, style: lato(size: 12, color: V2.meta)),
                ])),
            const SizedBox(
                width: 16,
                height: 16,
                child:
                    CircularProgressIndicator(strokeWidth: 2.2, color: V2.red)),
            if (widget.onRetry != null && sec >= 10)
              Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: TextButton(
                      onPressed: widget.onRetry,
                      child: const Text('Try again'))),
          ])),
      Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 4,
                  color: V2.red,
                  backgroundColor: const Color(0xFFF1F2F4)))),
      if (!widget.compact)
        for (var i = 0; i < widget.cards; i++)
          Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(10),
              decoration: v2card(radius: 16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sk(double.infinity, 150),
                    const SizedBox(height: 10),
                    _sk(220, 14),
                    const SizedBox(height: 8),
                    _sk(140, 12),
                    const SizedBox(height: 8),
                    _sk(90, 16),
                  ])),
    ]);
  }

  Widget _sk(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
          color: const Color(0xFFF1F2F4),
          borderRadius: BorderRadius.circular(8)));
}

/// Kept name: small loading line used by a few screens.
class DealLoading extends StatelessWidget {
  const DealLoading({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
      padding: EdgeInsets.all(16), child: SlowLoader(compact: true));
}

class ComingSoon extends StatefulWidget {
  const ComingSoon({super.key, this.city = '', this.point});
  final String city;
  final Map? point;
  @override
  State<ComingSoon> createState() => _ComingSoonState();
}

class _ComingSoonState extends State<ComingSoon> {
  static const types = [
    ('any', 'Any stay'),
    ('hotel', 'Hotel'),
    ('villa', 'Villa'),
    ('resort', 'Resort'),
    ('camping', 'Camping'),
    ('homestay', 'Homestay')
  ];
  static const whens = [
    ('this-week', 'This week'),
    ('this-month', 'This month'),
    ('next-3-months', 'Next 3 months'),
    ('just-exploring', 'Just exploring')
  ];
  final name = TextEditingController(),
      phone = TextEditingController(),
      email = TextEditingController();
  late final city = TextEditingController(text: widget.city);
  String stayType = 'any', when = 'this-month';
  bool busy = false;
  String? err;
  Map? done;

  Future<void> send() async {
    final ph = phone.text.replaceAll(RegExp(r'[\s-]'), '');
    if (name.text.trim().isEmpty)
      return setState(() => err = 'Please add your name');
    if (!RegExp(r'^\+?\d{10,14}$').hasMatch(ph))
      return setState(() => err = 'Please add a valid 10 digit mobile number');
    if (city.text.trim().isEmpty)
      return setState(() => err = 'Please add your city or area');
    setState(() {
      busy = true;
      err = null;
    });
    try {
      final r = await api.waitlist({
        'name': name.text.trim(),
        'phone': ph,
        'email': email.text.trim(),
        'city': city.text.trim(),
        'stayType': stayType,
        'when': when,
        if (widget.point?['lat'] != null) 'lat': widget.point!['lat'],
        if (widget.point?['lng'] != null) 'lng': widget.point!['lng'],
        'source': 'app'
      });
      setState(() => done = {
            'city': (r is Map ? r['city'] : null) ?? city.text.trim(),
            'count': (r is Map ? r['count'] : null) ?? 1
          });
    } catch (e) {
      setState(() => err = 'Could not send. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _field(String l, TextEditingController c,
          {String? hint, TextInputType? type}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l,
                style:
                    lato(size: 12.5, weight: FontWeight.w700, color: V2.ink2)),
            const SizedBox(height: 5),
            TextField(
                controller: c,
                keyboardType: type,
                style: lato(size: 15),
                decoration: InputDecoration(hintText: hint)),
          ]));
  Widget _drop(String l, String v, List<(String, String)> items,
          ValueChanged<String> on) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l,
                style:
                    lato(size: 12.5, weight: FontWeight.w700, color: V2.ink2)),
            const SizedBox(height: 5),
            DropdownButtonFormField<String>(
                value: v,
                items: [
                  for (final (k, t) in items)
                    DropdownMenuItem(
                        value: k, child: Text(t, style: lato(size: 15)))
                ],
                onChanged: (x) {
                  if (x != null) on(x);
                }),
          ]));

  @override
  Widget build(BuildContext context) {
    const site = Config.siteUrl;
    if (done != null) {
      final c = '${done!['city']}', n = (done!['count'] as num?)?.toInt() ?? 1;
      return Container(
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsets.all(18),
          decoration: v2card(),
          child: Column(children: [
            Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                    color: V2.greenBg, shape: BoxShape.circle),
                child:
                    const Icon(Icons.check_rounded, color: V2.green, size: 28)),
            const SizedBox(height: 10),
            Text('You’re on the list for $c',
                textAlign: TextAlign.center,
                style: lato(size: 18, weight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
                '${n > 1 ? '$n people have asked for $c. ' : ''}We’ll message you on WhatsApp the day we go live there.',
                textAlign: TextAlign.center,
                style: lato(size: 13.5, color: V2.ink2, height: 1.5)),
            const SizedBox(height: 14),
            Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: V2.red),
                      onPressed: () => SharePlus.instance.share(ShareParams(text:
                          'I just asked Last Minutes Deal to come to $c. Add your vote too, more requests bring it live sooner: $site')),
                      child: const Text('Share with friends')),
                  OutlinedButton(
                      onPressed: () => context.push('/hotels/mumbai'),
                      child: const Text('Stays in Mumbai')),
                  OutlinedButton(
                      onPressed: () => context.push('/hotels/pune'),
                      child: const Text('Stays in Pune')),
                ]),
            const SizedBox(height: 10),
            Text('More requests from a city bring it live sooner.',
                style: lato(size: 12, color: V2.meta)),
          ]));
    }
    return Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.all(18),
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(
              alignment: Alignment.centerLeft,
              child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFDECEE),
                      borderRadius: BorderRadius.circular(99)),
                  child: Text('Coming soon',
                      style: lato(
                          size: 12, weight: FontWeight.w800, color: V2.red)))),
          const SizedBox(height: 10),
          ValueListenableBuilder(
              valueListenable: city,
              builder: (_, v, __) => Text(
                  'We’re coming to ${v.text.trim().isEmpty ? 'your area' : v.text.trim()} soon',
                  style:
                      lato(size: 19, weight: FontWeight.w800, spacing: -.3))),
          const SizedBox(height: 6),
          Text(
              'We’re live in Mumbai, Pune and 60+ getaways around them. Tell us where you want us next and we’ll message you the day we go live.',
              style: lato(size: 13.5, color: V2.ink2, height: 1.5)),
          const SizedBox(height: 14),
          _field('Your name', name, hint: 'Full name'),
          _field('Mobile (WhatsApp)', phone,
              hint: '98XXXXXXXX', type: TextInputType.phone),
          _field('City or area you want', city, hint: 'Your city or area'),
          _field('Email (optional)', email,
              hint: 'you@email.com', type: TextInputType.emailAddress),
          _drop('Stay type', stayType, types,
              (x) => setState(() => stayType = x)),
          _drop('When are you travelling?', when, whens,
              (x) => setState(() => when = x)),
          if (err != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(err!,
                    style: lato(
                        size: 13, weight: FontWeight.w700, color: V2.red))),
          SizedBox(
              height: 48,
              child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: V2.red,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12))),
                  onPressed: busy ? null : send,
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text('Notify me when you’re live',
                          style: lato(
                              size: 15,
                              weight: FontWeight.w800,
                              color: Colors.white)))),
          const SizedBox(height: 10),
          Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Meanwhile: ', style: lato(size: 12.5, color: V2.meta)),
                for (final (i, (l, to)) in const [
                  ('Mumbai', '/hotels/mumbai'),
                  ('Pune', '/hotels/pune'),
                  ('Getaways', '/getaways')
                ].indexed) ...[
                  if (i > 0)
                    Text(' · ', style: lato(size: 12.5, color: V2.meta)),
                  InkWell(
                      onTap: () => context.push(to),
                      child: Text(l,
                          style: lato(size: 12.5, weight: FontWeight.w700)
                              .copyWith(decoration: TextDecoration.underline))),
                ],
              ]),
        ]));
  }
}
