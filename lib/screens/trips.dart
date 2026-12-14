import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/config.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../services/format.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart' show Photo, toast;
import '../widgets/v2.dart';
import 'hotel.dart' show dateTimeText;

/// My trips · Manage booking · Account – same as the website (Booking.jsx Trips / Manage, Info.jsx Account), app mode.
/// Booking status from the back end: CONFIRMED, PROCESSING, FAILED, CANCELLED.

(String, Color, Color) statusOf(dynamic s) => switch ('$s') {
      'PROCESSING' => (
          'Confirming',
          const Color(0xFFFFF4E0),
          const Color(0xFFB7791F)
        ),
      'FAILED' => ('Could not confirm', const Color(0xFFFDECEE), V2.red),
      'CANCELLED' => ('Cancelled', const Color(0xFFFDECEE), V2.red),
      _ => ('Confirmed', V2.greenBg, V2.green),
    };

Widget statusTag(dynamic s) {
  final (l, bg, fg) = statusOf(s);
  return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child:
          Text(l, style: lato(size: 12, weight: FontWeight.w700, color: fg)));
}

/// Red header used by My trips and Account (signed out).
Widget redTop(BuildContext context, Widget child, {double bottom = 20}) =>
    Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFD7263D), Color(0xFFC81F35)]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(R.pad(context),
          MediaQuery.paddingOf(context).top + 16, R.pad(context), bottom),
      child: MaxWidth(child: child),
    );

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});
  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  List? list;
  String tab = 'Upcoming';
  String? _tok = '__';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    if (s.token != _tok) {
      _tok = s.token;
      _load(s.token);
    }
  }

  void _load(String? token) {
    if (token == null) {
      setState(() => list = []);
      return;
    }
    setState(() => list = null);
    api.bookings().then((r) {
      if (mounted) setState(() => list = r is List ? r : []);
    }).catchError((_) {
      if (mounted) setState(() => list = []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>(), p = R.pad(context);
    final today = todayIso();
    String end(Map b) =>
        '${b['dates']?['checkout'] ?? '${b['createdAt'] ?? ''}'.split('T').first}';
    final shown = (list ?? [])
        .whereType<Map>()
        .where((b) => tab == 'Cancelled'
            ? b['status'] == 'CANCELLED'
            : tab == 'Completed'
                ? b['status'] != 'CANCELLED' && end(b).compareTo(today) < 0
                : b['status'] != 'CANCELLED' && end(b).compareTo(today) >= 0)
        .toList();
    final name = '${s.user?['firstName'] ?? ''}';
    final cols = R.cols(context, phone: 1, tablet: 2, desktop: 3);
    const menu = [
      (Icons.favorite_border_rounded, 'Saved stays', '/saved'),
      (Icons.groups_outlined, 'Rooms and guests', '/guests'),
      (Icons.payments_outlined, 'Currency and language', '/locale'),
      (Icons.help_outline_rounded, 'Help center', '/help'),
      (Icons.description_outlined, 'Policies', '/policy/terms'),
      (Icons.apartment_rounded, 'About us', '/about')
    ];
    return Scaffold(
        backgroundColor: V2.page,
        body: RefreshIndicator(
            color: V2.red,
            onRefresh: () async => _load(s.token),
            child: ListView(padding: EdgeInsets.zero, children: [
              redTop(
                  context,
                  Row(children: [
                    Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: Colors.white.withOpacity(.16),
                            shape: BoxShape.circle),
                        child: Text(name.isEmpty ? 'G' : name[0].toUpperCase(),
                            style: lato(
                                size: 18,
                                weight: FontWeight.w800,
                                color: Colors.white))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Hi, ${name.isEmpty ? 'there' : name}',
                              style: lato(
                                  size: 18,
                                  weight: FontWeight.w800,
                                  color: Colors.white)),
                          Text(
                              s.user != null
                                  ? '${s.user?['contact'] ?? s.user?['email'] ?? s.user?['phone'] ?? ''}'
                                  : 'Log in to see all your trips',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: lato(
                                  size: 13,
                                  color: Colors.white.withOpacity(.85))),
                        ])),
                    Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => context.push(s.user != null
                                ? '/profile'
                                : '/account?next=/trips'),
                            child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                child: Text(s.user != null ? 'Edit' : 'Log in',
                                    style: lato(
                                        size: 13, weight: FontWeight.w700))))),
                  ])),
              MaxWidth(
                  child: Padding(
                      padding: EdgeInsets.fromLTRB(p, 14, p, 0),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(spacing: 6, children: [
                              for (final t in const [
                                'Upcoming',
                                'Completed',
                                'Cancelled'
                              ])
                                Material(
                                    color: tab == t
                                        ? const Color(0xFFE8F1FF)
                                        : Colors.white,
                                    shape: StadiumBorder(
                                        side: BorderSide(
                                            color: tab == t
                                                ? const Color(0xFFBBD3FB)
                                                : V2.line)),
                                    child: InkWell(
                                        customBorder: const StadiumBorder(),
                                        onTap: () => setState(() => tab = t),
                                        child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 7),
                                            child: Text(t,
                                                style: lato(
                                                    size: 13,
                                                    weight: FontWeight.w700,
                                                    color: tab == t
                                                        ? const Color(
                                                            0xFF1F55C4)
                                                        : V2.ink))))),
                            ]),
                            const SizedBox(height: 14),
                            if (list == null)
                              Container(
                                  height: 220,
                                  decoration: BoxDecoration(
                                      color: const Color(0xFFF1F2F4),
                                      borderRadius: BorderRadius.circular(18))),
                            if (list != null && shown.isEmpty)
                              V2Empty('No trips yet',
                                  body:
                                      'Your next last minute stay is one search away.',
                                  icon: Icons.luggage_outlined,
                                  action: SizedBox(
                                      width: 160,
                                      child: V2Btn('Find stays',
                                          onTap: () => context.go('/')))),
                            if (shown.isNotEmpty)
                              LayoutBuilder(builder: (_, c) {
                                final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                                return Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: [
                                      for (final b in shown)
                                        SizedBox(
                                            width: w,
                                            child: _tripCard(context, b))
                                    ]);
                              }),
                            const SizedBox(height: 18),
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 4),
                                decoration: v2card(),
                                child: Column(children: [
                                  for (final (i, (ic, t, to)) in menu.indexed)
                                    InkWell(
                                        onTap: () => context.push(to),
                                        child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 14),
                                            decoration: BoxDecoration(
                                                border: i > 0
                                                    ? const Border(
                                                        top: BorderSide(
                                                            color: V2.line))
                                                    : null),
                                            child: Row(children: [
                                              Container(
                                                  width: 34,
                                                  height: 34,
                                                  decoration: BoxDecoration(
                                                      color: V2.soft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              10)),
                                                  child: Icon(ic, size: 18)),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                  child: Text(t,
                                                      style: lato(
                                                          size: 14.5,
                                                          weight: FontWeight
                                                              .w600))),
                                              const Icon(
                                                  Icons.chevron_right_rounded,
                                                  size: 18,
                                                  color: V2.meta),
                                            ]))),
                                ])),
                          ]))),
              const MaxWidth(child: AppEnd()),
            ])));
  }

  Widget _tripCard(BuildContext context, Map b) {
    final h = (b['hotel'] as Map?) ?? {}, d = (b['dates'] as Map?) ?? {};
    final dates = d['checkin'] != null
        ? '${fmtDate('${d['checkin']}')} → ${fmtDate('${d['checkout']}')}'
        : 'Booked on ${fmtDate('${b['createdAt'] ?? todayIso()}'.split('T').first)}';
    return Container(
        clipBehavior: Clip.antiAlias,
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
              height: 130,
              child: Stack(fit: StackFit.expand, children: [
                Photo(h['photo']?.toString(), radius: 0),
                Positioned(top: 10, left: 10, child: statusTag(b['status']))
              ])),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${h['name'] ?? 'Your stay'}',
                        style: lato(size: 16, weight: FontWeight.w800)),
                    Text(
                        '$dates${b['room']?['name'] != null ? ' · ${b['room']['name']}' : ''}',
                        style: lato(size: 12.5, color: V2.meta)),
                    Text('Booking ID ${b['bookingId']}',
                        style: lato(size: 12.5, color: V2.meta)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                          child: V2Btn('Directions',
                              onTap: () =>
                                  context.push('/hotel/${h['hotelId']}/map'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: V2Btn('Manage',
                              ghost: true,
                              onTap: () =>
                                  context.push('/trips/${b['bookingId']}'))),
                    ]),
                  ])),
        ]));
  }
}

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.id});
  final String id;
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  Map? b;
  String? err;
  bool busy = false;
  Timer? _poll;
  int _tries = 0;

  @override
  void initState() {
    super.initState();
    api.booking(widget.id).then((r) {
      if (!mounted) return;
      setState(() => b = r);
      if ((r as Map)['status'] == 'PROCESSING') _startPoll();
    }).catchError((e) {
      if (mounted) setState(() => err = '$e');
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// A booking still PROCESSING (FX-Port) is refreshed every 3 s for about 2 minutes. GET /bookings/:id
  /// also refreshes the supplier status and the voucher.
  void _startPoll() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 3), (t) async {
      if (++_tries > 40) return t.cancel();
      try {
        final r = await api.booking(widget.id) as Map;
        if (!mounted) return t.cancel();
        setState(() => b = r);
        if (r['status'] != 'PROCESSING') t.cancel();
      } catch (_) {/* keep polling */}
    });
  }

  Future<void> cancel() async {
    final payAtHotel = b?['payAtHotel'] == true;
    final viaPartner = b?['paymentMethod'] == 'nuitee';
    final base = b?['rate']?['refundable'] == true
        ? 'This rate has free cancellation until ${b?['rate']?['freeCancelUntil'] ?? 'the time shown'}.'
        : 'This rate is non-refundable. The hotel’s cancellation fee applies.';
    final extra = payAtHotel
        ? '\nNothing was charged, so there is nothing to refund.'
        : viaPartner
            ? '\nAny refund for this card payment is confirmed by our team after cancelling.'
            : '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: Text('$base$extra'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Keep booking')),
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Cancel booking',
                  style: TextStyle(color: V2.red))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => busy = true);
    try {
      final r = await api.cancel(widget.id);
      setState(() => b = r);
      if (mounted) toast(context, 'Booking cancelled');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> editName() async {
    final f = TextEditingController(text: b?['guest']?['firstName'] ?? ''),
        l = TextEditingController(text: b?['guest']?['lastName'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Edit guest name'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          V2Field('First name', controller: f),
          V2Field('Last name', controller: l)
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Close')),
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await api.amend(widget.id, {
        'firstName': f.text.trim(),
        'lastName': l.text.trim(),
        'email': b?['guest']?['email']
      });
      setState(() => b = r);
      if (mounted) toast(context, 'Guest name updated');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>(), p = R.pad(context);
    PreferredSizeWidget bar([String? sub]) =>
        v2Bar(context, 'Manage booking', sub: sub, back: '/trips');
    if (s.token == null)
      return Scaffold(
          backgroundColor: V2.page,
          appBar: bar(),
          body: V2Empty('Log in to manage this booking',
              body: 'Bookings are linked to the account you booked with.',
              icon: Icons.lock_outline_rounded,
              action: SizedBox(
                  width: 160,
                  child: V2Btn('Log in',
                      onTap: () =>
                          context.push('/signin?next=/trips/${widget.id}')))));
    if (err != null)
      return Scaffold(
          backgroundColor: V2.page,
          appBar: bar(),
          body: V2Empty('We could not open this booking',
              body: 'Check My trips or contact support.',
              icon: Icons.receipt_long_outlined,
              action: SizedBox(
                  width: 180,
                  child: V2Btn('Back to my trips',
                      onTap: () => context.go('/trips')))));
    if (b == null)
      return Scaffold(
          backgroundColor: V2.page,
          appBar: bar(),
          body: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                  height: 200,
                  decoration: BoxDecoration(
                      color: const Color(0xFFF1F2F4),
                      borderRadius: BorderRadius.circular(16)))));
    final x = b!;
    final status = '${x['status']}';
    final cancelled = status == 'CANCELLED',
        live = !cancelled && status != 'FAILED';
    final payAtHotel = x['payAtHotel'] == true;
    final voucher = x['voucherUrl'] as String?;
    final h = (x['hotel'] as Map?) ?? {}, d = (x['dates'] as Map?) ?? {};
    final steps =
        ((x['refund']?['steps'] as List?) ?? []).map((e) => '$e').toList();
    final allSteps = steps.isNotEmpty
        ? steps
        : const [
            'Cancellation requested',
            'Approved by hotel',
            'Refund sent',
            'Reached your account'
          ];
    final until = dateTimeText(x['rate']?['freeCancelUntil']);
    Widget block(String t, List<Widget> c, {String? sub}) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: v2card(),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t, style: v2h2(context, 17)),
          if (sub != null)
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(sub,
                    style: lato(size: 13, color: V2.ink2, height: 1.45))),
          const SizedBox(height: 10),
          ...c,
        ]));
    Widget left(Widget w) => Align(
        alignment: Alignment.centerLeft, child: SizedBox(width: 200, child: w));
    return Scaffold(
        backgroundColor: V2.page,
        appBar: bar('Booking ID ${widget.id}'),
        body: MaxWidth(
            max: 760,
            child:
                ListView(padding: EdgeInsets.fromLTRB(p, 4, p, 40), children: [
              Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: v2card(),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Photo(h['photo']?.toString(),
                            width: 80, height: 80, radius: 12),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('${h['name'] ?? 'Your stay'}',
                                  style:
                                      lato(size: 15, weight: FontWeight.w800)),
                              Text(
                                  '${d['checkin'] != null ? '${fmtDate('${d['checkin']}')} → ${fmtDate('${d['checkout']}')}' : ''}${x['room']?['name'] != null ? ' · ${x['room']['name']}' : ''}',
                                  style: lato(size: 12.5, color: V2.meta)),
                              const SizedBox(height: 6),
                              statusTag(status),
                            ])),
                      ])),
              if (status == 'PROCESSING')
                Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: V2.soft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: V2.line)),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.schedule_rounded, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(
                                  'The hotel is still confirming this stay. We will email you as soon as it is confirmed. Do not pay again.',
                                  style: lato(size: 13, height: 1.45))),
                        ])),
              block('Booking details', [
                V2Row('Booking ID', '${x['bookingId']}'),
                V2Row('Guest',
                    '${x['guest']?['firstName'] ?? ''} ${x['guest']?['lastName'] ?? ''}'),
                V2Row(payAtHotel ? 'Pay at property' : 'Paid',
                    money(toNum(x['price']), '${x['currency'] ?? ''}')),
                if (h['checkIn'] != null)
                  V2Row('Check-in', 'From ${h['checkIn']}'),
              ]),
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    if (h['lat'] != null)
                      V2Chip('Directions',
                          icon: Icons.navigation_outlined,
                          onTap: () => launchUrl(
                              Uri.parse(
                                  'https://www.google.com/maps/dir/?api=1&destination=${h['lat']},${h['lng']}'),
                              mode: LaunchMode.externalApplication)),
                    V2Chip('Share',
                        icon: Icons.ios_share_rounded,
                        onTap: () => SharePlus.instance.share(ShareParams(text:
                            'My stay at ${h['name']} · Booking ${x['bookingId']} · ${Config.brand}'))),
                    V2Chip('Help with this booking',
                        icon: Icons.support_agent_rounded,
                        onTap: () => context.push('/contact')),
                  ])),
              if (voucher != null && voucher.isNotEmpty)
                block('Voucher', sub: 'Show this at the front desk.', [
                  left(V2Btn('View voucher',
                      ghost: true,
                      icon: Icons.description_outlined,
                      onTap: () => launchUrl(Uri.parse(voucher),
                          mode: LaunchMode.externalApplication)))
                ]),
              if (live)
                block('Edit guest name', [
                  left(V2Btn('Edit name',
                      ghost: true, icon: Icons.edit_outlined, onTap: editName))
                ]),
              if (live)
                block(
                    'Cancel booking',
                    sub: x['rate']?['refundable'] == false
                        ? 'This rate is non-refundable. If you cancel, the hotel keeps the full amount.'
                        : until.isNotEmpty
                            ? 'Free cancellation until $until. After that the hotel’s cancellation fee applies.'
                            : 'The cancellation rule of your rate applies. You see the refund status here after cancelling.',
                    [
                      left(SizedBox(
                          height: 46,
                          child: Material(
                              color: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                      color: Color(0xFFF3C5CC), width: 1.5)),
                              child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: busy ? null : cancel,
                                  child: Center(
                                      child: busy
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: V2.red))
                                          : Text('Cancel booking',
                                              style: lato(
                                                  size: 14,
                                                  weight: FontWeight.w800,
                                                  color: V2.red)))))))
                    ]),
              if (cancelled)
                block('Refund status', [
                  if (payAtHotel)
                    Text('Nothing was charged for this booking.',
                        style: v2sub(13.5))
                  else ...[
                    for (final (i, t) in allSteps.indexed)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(children: [
                            Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                    color: i < steps.length
                                        ? V2.ink
                                        : const Color(0xFFECECEC),
                                    shape: BoxShape.circle),
                                child: i < steps.length
                                    ? const Icon(Icons.check_rounded,
                                        size: 13, color: Colors.white)
                                    : null),
                            const SizedBox(width: 10),
                            Text(t,
                                style: lato(size: 14, weight: FontWeight.w700)),
                          ])),
                    if (x['refund']?['amount'] != null)
                      V2Row(
                          'Refund amount',
                          money(toNum(x['refund']['amount']),
                              '${x['refund']['currency'] ?? x['currency'] ?? ''}')),
                    if (x['refund']?['pending'] == true)
                      Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                              'Refund initiated. Card refunds reach your account in 5–7 working days.',
                              style: v2sub(12.5))),
                  ],
                ]),
            ])));
  }
}

/// Account. Signed in: "Hi, name" and buttons (same as the website). Signed out: red header "Log in or sign up" and a card.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>(), p = R.pad(context);
    final next = GoRouterState.of(context).uri.queryParameters['next'];
    String withNext(String path) => next != null && next.startsWith('/')
        ? '$path?next=${Uri.encodeComponent(next)}'
        : path;
    if (s.token != null) {
      Widget btn(String l, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: V2Btn(l, ghost: true, onTap: onTap));
      return Scaffold(
          backgroundColor: V2.page,
          appBar: v2Bar(context, 'Account'),
          body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
            MaxWidth(
                max: 640,
                child: Padding(
                    padding: EdgeInsets.fromLTRB(p, 16, p, 0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Hi, ${s.user?['firstName'] ?? 'there'}',
                              style: lato(size: 18, weight: FontWeight.w800)),
                          Text(
                              '${s.user?['contact'] ?? s.user?['email'] ?? s.user?['phone'] ?? ''}',
                              style: lato(size: 13, color: V2.meta)),
                          const SizedBox(height: 8),
                          btn('Edit profile', () => context.push('/profile')),
                          btn('My trips', () => context.go('/trips')),
                          btn('Join travel', () => context.push('/community')),
                          btn('Moments', () => context.push('/moments')),
                          btn('Saved stays', () => context.push('/saved')),
                          btn('Currency and language',
                              () => context.push('/locale')),
                          btn('Log out', () {
                            api.logout().catchError((_) => null);
                            s.update((x) {
                              x.token = null;
                              x.user = null;
                              x.favs.clear();
                            });
                            toast(context, 'Logged out');
                          }),
                        ]))),
            const MaxWidth(child: AppEnd()),
          ]));
    }
    return Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              redTop(
                  context,
                  bottom: 44,
                  MaxWidth(
                      max: 480,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                                alignment: Alignment.centerLeft,
                                child: Material(
                                    color: Colors.white,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () => context.go('/'),
                                        child: const SizedBox(
                                            width: 38,
                                            height: 38,
                                            child: Icon(
                                                Icons.chevron_left_rounded,
                                                size: 24))))),
                            const SizedBox(height: 18),
                            Text.rich(
                                TextSpan(children: [
                                  TextSpan(
                                      text: 'Log in or ',
                                      style: lato(
                                          size: 26,
                                          weight: FontWeight.w800,
                                          color: Colors.white,
                                          spacing: -.8)),
                                  TextSpan(
                                      text: 'sign up', style: accentItalic(27))
                                ]),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 6),
                            Text(
                                'Track your trips and get your last minute deals faster.',
                                textAlign: TextAlign.center,
                                style: lato(
                                    size: 14,
                                    color: Colors.white.withOpacity(.9))),
                          ]))),
              Transform.translate(
                  offset: const Offset(0, -24),
                  child: MaxWidth(
                      max: 480,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: V2.line)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Sign in to continue',
                                  style:
                                      lato(size: 17, weight: FontWeight.w800)),
                              const SizedBox(height: 6),
                              Text(
                                  'Your trips, saved stays and last minute deals, in one place.',
                                  style: lato(size: 14, color: V2.ink2)),
                              const SizedBox(height: 16),
                              V2Btn('Sign in',
                                  onTap: () =>
                                      context.push(withNext('/signin'))),
                              const SizedBox(height: 10),
                              V2Btn('Create account',
                                  ghost: true,
                                  onTap: () =>
                                      context.push(withNext('/signup'))),
                              if (Config.otpLogin)
                                Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Center(
                                        child: TextButton(
                                            onPressed: () => context
                                                .push(withNext('/verify')),
                                            child: Text(
                                                'Prefer no password? Sign in with a one-time code',
                                                style: lato(
                                                    size: 13,
                                                    weight: FontWeight.w700,
                                                    color: V2.ink))))),
                              const SizedBox(height: 14),
                              Wrap(children: [
                                Text('By continuing you agree to our ',
                                    style: v2sub()),
                                InkWell(
                                    onTap: () => context.push('/policy/terms'),
                                    child: Text('Terms',
                                        style:
                                            lato(size: 12.5, color: V2.ink))),
                                Text(' and ', style: v2sub()),
                                InkWell(
                                    onTap: () =>
                                        context.push('/policy/privacy'),
                                    child: Text('Privacy policy',
                                        style:
                                            lato(size: 12.5, color: V2.ink))),
                                Text('.', style: v2sub()),
                              ]),
                            ]),
                      ))),
              const AppEnd(),
            ])));
  }
}
