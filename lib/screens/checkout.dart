import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/responsive.dart';
import '../app/theme.dart';
import '../data/api.dart';
import '../services/format.dart';
import '../state/app_state.dart';
import '../widgets/payment.dart';
import '../widgets/ui.dart' show Photo, toast;
import '../widgets/v2.dart';
import '../widgets/coming_soon.dart' show Traveller, SlowLoader;
import 'hotel.dart' show cleanText, dateTimeText;

/// Checkout: guest details → POST /app/prebook (rate locked) → [FX-Port: accept new price] →
/// payment (PaymentPanel) → POST /app/book (back end verifies payment) → confirmation.
/// The app never decides that a payment succeeded: only /book does.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final AppState s = context.read<AppState>();
  late final first = TextEditingController(text: s.user?['firstName'] ?? ''),
      last = TextEditingController(),
      email = TextEditingController(text: s.user?['email'] ?? ''),
      phone = TextEditingController(text: s.user?['phone'] ?? ''),
      request = TextEditingController();
  Map<String, String?> errors = {};
  Map? pre;
  bool busy = false, booking = false;
  int? left;
  Timer? timer;

  @override
  void dispose() {
    timer?.cancel();
    first.dispose();
    last.dispose();
    email.dispose();
    phone.dispose();
    request.dispose();
    super.dispose();
  }

  Map<String, dynamic> get guest => {
        'firstName': first.text.trim(),
        'lastName': last.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        'request': request.text.trim()
      };

  bool validate() {
    final e = <String, String?>{
      'firstName': first.text.trim().isEmpty ? 'Enter the first name' : null,
      'lastName': last.text.trim().isEmpty ? 'Enter the last name' : null,
      'email': RegExp(r'^\S+@\S+\.\S+$').hasMatch(email.text.trim())
          ? null
          : 'Enter a valid email',
      'phone': RegExp(r'^\+?[0-9 ]{8,15}$').hasMatch(phone.text.trim())
          ? null
          : 'Enter a valid mobile number',
    };
    setState(() => errors = e);
    return e.values.every((v) => v == null);
  }

  /// expiresAt is an ISO string from the back end (e.g. 2026-11-21T10:20:00Z).
  int _expiryMs(dynamic v) {
    if (v is num) return v.toInt();
    final d = DateTime.tryParse('$v');
    return (d ?? DateTime.now().add(const Duration(minutes: 10)))
        .millisecondsSinceEpoch;
  }

  void _startTimer(dynamic expiresAt) {
    timer?.cancel();
    final exp = _expiryMs(expiresAt);
    void tick() {
      if (mounted)
        setState(() => left =
            ((exp - DateTime.now().millisecondsSinceEpoch) / 1000)
                .round()
                .clamp(0, 99999));
    }

    tick();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  Future<void> prebook(Map p) async {
    if (!validate()) return;
    if (s.token == null || s.user == null) {
      s.update((x) => x.pending = {...p, 'guest': guest});
      toast(context, 'Log in to confirm your stay');
      context.push('/account?next=/checkout');
      return;
    }
    setState(() => busy = true);
    try {
      final nights = s.nights,
          roomCount = (toNum(p['roomCount']) ?? s.rooms.length).toInt();
      final price = toNum(p['rate']['total']) ??
          (toNum(p['rate']['price']) ?? 0) * nights * roomCount;
      final r = await api.prebook({
        'offerId': p['rate']['offerId'],
        'hotelId': p['hotel']?['hotelId'],
        'guest': guest,
        'price': price,
        'roomCount': roomCount,
        'occupancies': p['occupancies'] ?? s.rooms
      }) as Map;
      s.update((x) => x.pending = {...p, 'guest': guest, 'prebook': r});
      setState(() => pre = r);
      _startTimer(r['expiresAt']);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  /// FX-Port: the price changed since the search. /pay and /book answer 409 until the guest accepts.
  Future<void> acceptNewPrice() async {
    setState(() => busy = true);
    try {
      final r = await api.acceptPrice(
          '${pre!['prebookId']}', toNum(pre!['price']) ?? 0) as Map;
      setState(() => pre = {
            ...pre!,
            'price': r['price'] ?? pre!['price'],
            'priceChanged': false
          });
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  /// Called by PaymentPanel after Cashfree/Nuitee return (a hint) or for pay-at-property.
  Future<void> paid(Map<String, String> params) async {
    final prebookId = params['prebookId'] ?? '${pre?['prebookId']}';
    final method = params['method'] ?? 'cashfree';
    setState(() => booking = true);
    try {
      final b = await api.book(prebookId, method) as Map;
      s.update((x) => x.pending = null);
      if (mounted) context.go('/confirmed/${b['bookingId']}');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => booking = false);
      final msg = e.message.toLowerCase();
      if (e.status == 402) {
        // Payment not confirmed by the payment provider (yet). Do not ask them to pay again.
        _dialog('Payment not received yet',
            'We have not received confirmation of your payment. If money was deducted, tap "Check again" in a moment.',
            retry: () => paid(params));
      } else if (e.status == 409 && msg.contains('payment received')) {
        // Money taken, hotel not confirmed yet. Not a failure, never offer pay-again.
        s.update((x) => x.pending = null);
        toast(context, 'Payment received. We are confirming with the hotel.');
        context.go('/trips');
      } else if (e.status == 409) {
        // Price expired, sold out, or price changed and not accepted.
        _dialog('Please choose again', e.message,
            onClose: () => setState(() {
                  pre = null;
                  timer?.cancel();
                  left = null;
                }));
      } else if (e.status == 404) {
        _dialog('This booking attempt has expired',
            'Please select your room again.',
            onClose: () => context.go('/search'));
      } else {
        _dialog('We couldn’t confirm the booking',
            '${e.message}\nIf money was deducted it is safe to try again, you will not be charged twice. Reference: $prebookId',
            retry: () => paid(params));
      }
    } catch (e) {
      if (mounted) {
        setState(() => booking = false);
        _dialog('We couldn’t confirm the booking',
            'Check your connection and try again. You will not be charged twice. Reference: $prebookId',
            retry: () => paid(params));
      }
    }
  }

  void _dialog(String title, String body,
      {VoidCallback? retry, VoidCallback? onClose}) {
    showDialog(
        context: context,
        builder: (dialogCtx) =>
            AlertDialog(title: Text(title), content: Text(body), actions: [
              TextButton(
                  onPressed: () {
                    Navigator.pop(dialogCtx);
                    context.go('/contact');
                  },
                  child: const Text('Contact support')),
              if (retry != null)
                TextButton(
                    onPressed: () {
                      Navigator.pop(dialogCtx);
                      retry();
                    },
                    child: const Text('Check again')),
              TextButton(
                  onPressed: () {
                    Navigator.pop(dialogCtx);
                    onClose?.call();
                  },
                  child: const Text('Close')),
            ]));
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final p = st.pending;
    if (p == null)
      return Scaffold(
          backgroundColor: V2.page,
          appBar: v2Bar(context, 'Checkout'),
          body: V2Empty('Nothing to book yet',
              body: 'Pick a room on any hotel page.',
              icon: Icons.bed_outlined,
              action: SizedBox(
                  width: 180,
                  child: V2Btn('Find stays',
                      onTap: () => context.go('/search')))));
    if (st.token == null || st.user == null)
      return Scaffold(
          appBar: v2Bar(context, 'Checkout'),
          body: V2Empty('Sign in to book',
              action: V2Btn('Sign in',
                  onTap: () => context.push('/account?next=/checkout'))));
    if (booking) {
      return Scaffold(
          backgroundColor: V2.page,
          body: Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Traveller(size: 110),
                    const SizedBox(height: 10),
                    Text('Confirming your booking…',
                        style: lato(size: 19, weight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                        'This can take up to a minute. Please don’t close the app.',
                        textAlign: TextAlign.center,
                        style: lato(size: 13.5, color: V2.ink2)),
                    const SizedBox(height: 14),
                    const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: V2.red)),
                  ]))));
    }
    final rate = p['rate'] as Map;
    final hotel = (p['hotel'] as Map?) ?? {}, room = (p['room'] as Map?) ?? {};
    final roomCount =
        (toNum(p['roomCount']) ?? st.rooms.length).toInt().clamp(1, 20);
    // Once the rate is locked, the prebook price is the one that is charged.
    final locked = pre != null && toNum(pre!['price']) != null;
    final total = locked
        ? toNum(pre!['price'])!
        : (toNum(rate['total']) ?? (toNum(rate['price']) ?? 0) * st.nights) *
            roomCount;
    final cur =
        '${locked ? (pre!['currency'] ?? st.currency) : (rate['currency'] ?? st.currency)}';
    final priceChanged = pre?['priceChanged'] == true;
    final wide = R.wide(context);
    final until = dateTimeText(rate['freeCancelUntil']);
    Widget card(Widget child, {EdgeInsets pad = const EdgeInsets.all(16)}) =>
        Container(
            margin: const EdgeInsets.only(top: 12),
            padding: pad,
            decoration: v2card(),
            child: child);

    final summary = card(
        pad: const EdgeInsets.all(12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Photo(hotel['photo']?.toString(), height: 84, width: 84, radius: 12),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('${hotel['name'] ?? ''}',
                    style: lato(size: 15, weight: FontWeight.w800)),
                Text(
                    [room['name'], cleanText(rate['boardName'])]
                        .where((x) => x != null && '$x'.isNotEmpty)
                        .join(' · '),
                    style: lato(size: 12.5, color: V2.meta)),
                const SizedBox(height: 6),
                Text('${fmtDate(st.checkin)} → ${fmtDate(st.checkout)}',
                    style: lato(size: 13, weight: FontWeight.w700)),
                Text(
                    '${st.nights} night${st.nights > 1 ? 's' : ''} · ${st.guestsLabel}',
                    style: lato(size: 12.5, color: V2.meta)),
                const SizedBox(height: 6),
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: rate['refundable'] == true
                            ? V2.greenBg
                            : const Color(0xFFFDECEE),
                        borderRadius: BorderRadius.circular(7)),
                    child: Text(
                        rate['refundable'] == true
                            ? 'Free cancellation till ${until.isEmpty ? 'check-in' : until}'
                            : 'Non-refundable',
                        style: lato(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: rate['refundable'] == true
                                ? V2.green
                                : V2.red))),
              ])),
        ]));
    final form =
        card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Guest details', style: v2h2(context, 17)),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: V2Field('First name',
                controller: first, error: errors['firstName'])),
        const SizedBox(width: 10),
        Expanded(
            child: V2Field('Last name',
                controller: last, error: errors['lastName']))
      ]),
      V2Field('Email',
          controller: email,
          type: TextInputType.emailAddress,
          hint: 'name@email.com',
          error: errors['email']),
      V2Field('Mobile number',
          controller: phone,
          type: TextInputType.phone,
          hint: '+91 98XXX XXXXX',
          error: errors['phone']),
      V2Field('Special request (optional)',
          controller: request, hint: 'Late check-in, extra pillow'),
      Text('Booking details come to your email and phone.', style: v2sub()),
    ]));
    final price =
        card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Price details', style: v2h2(context, 17)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: Text(
                '${room['name'] ?? 'Room'}, ${st.nights} night${st.nights > 1 ? 's' : ''}${roomCount > 1 ? ' × $roomCount rooms' : ''}',
                style: lato(size: 13.5, color: V2.ink2))),
        Text(money(total, cur),
            style: lato(size: 13.5, weight: FontWeight.w600))
      ]),
      if (st.currency != 'INR')
        Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                'You are charged in Indian rupees (INR). Amounts in ${st.currency} are approximate.',
                style: v2sub(12))),
      const Divider(height: 22, color: V2.line),
      Row(children: [
        Expanded(
            child:
                Text('Total', style: lato(size: 16, weight: FontWeight.w800))),
        Text(money(total, cur), style: lato(size: 20, weight: FontWeight.w800))
      ]),
      const SizedBox(height: 6),
      Row(children: [
        const Icon(Icons.check_rounded, size: 13, color: V2.green),
        const SizedBox(width: 4),
        Expanded(
            child: Text(
                'True last minute price · All inclusive. Nothing added at payment.',
                style:
                    lato(size: 12, weight: FontWeight.w700, color: V2.green)))
      ]),
    ]));

    Widget payBody;
    if (pre == null) {
      payBody = Text(
          'Enter guest details and tap Continue to open the secure payment form.',
          style: v2sub(13.5));
    } else if (left == 0) {
      payBody = Text(
          'The price lock ended. Tap Continue to lock the latest price.',
          style: v2sub(13.5));
    } else if (priceChanged) {
      payBody = Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: V2.soft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: V2.line)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('The hotel changed its price',
                style: lato(size: 15, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
                'This rate moved while we locked it. Accept the new total to continue, or go back and pick another room.',
                style: lato(size: 13, color: V2.ink2, height: 1.45)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text('New total', style: lato(size: 13.5))),
              Text(money(total, cur),
                  style: lato(size: 18, weight: FontWeight.w800))
            ]),
            const SizedBox(height: 10),
            V2Btn('Accept new total and continue',
                busy: busy, onTap: acceptNewPrice),
          ]));
    } else {
      payBody = PaymentPanel(prebook: pre!, guest: guest, onPaid: paid);
    }
    final pay =
        card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Tile(Icons.lock_outline_rounded, tone: 'green'),
        const SizedBox(width: 10),
        Text('Payment', style: v2h2(context, 17))
      ]),
      const SizedBox(height: 12),
      payBody,
    ]));
    final timerBar = left == null
        ? const SizedBox()
        : Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: V2.soft, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: V2.red, borderRadius: BorderRadius.circular(8)),
                  child: Text(
                      '${(left! ~/ 60).toString().padLeft(2, '0')}:${(left! % 60).toString().padLeft(2, '0')}',
                      style: lato(
                          size: 13,
                          weight: FontWeight.w700,
                          color: Colors.white))),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(
                      left! > 0
                          ? 'Price locked for you. Finish booking before the timer ends.'
                          : 'The price lock ended. Tap Continue to lock the latest price.',
                      style: lato(size: 13))),
            ]));
    final p0 = R.pad(context);
    return Scaffold(
      backgroundColor: V2.page,
      appBar:
          v2Bar(context, 'Confirm your stay', sub: '${hotel['name'] ?? ''}'),
      body: MaxWidth(
          max: 1000,
          child:
              ListView(padding: EdgeInsets.fromLTRB(p0, 0, p0, 24), children: [
            timerBar,
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: Column(children: [form, pay])),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: Column(children: [summary, price]))
              ])
            else ...[summary, form, price, pay],
            const SizedBox(height: 14),
            Wrap(children: [
              Text(
                  'By booking you agree to the hotel’s house rules, the cancellation policy and our ',
                  style: v2sub()),
              InkWell(
                  onTap: () => context.push('/policy/terms'),
                  child: Text('Terms',
                      style: lato(size: 12.5, weight: FontWeight.w700)
                          .copyWith(decoration: TextDecoration.underline))),
              Text('.', style: v2sub()),
            ]),
            const SizedBox(height: 20),
          ])),
      bottomNavigationBar: pre != null && (left ?? 1) > 0
          ? null
          : SafeArea(
              child: Container(
                  padding: EdgeInsets.fromLTRB(p0, 10, p0, 10),
                  decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: V2.line))),
                  child: Row(children: [
                    Expanded(
                        child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(money(total, cur),
                              style: lato(size: 20, weight: FontWeight.w800)),
                          Text('Total · secure payment',
                              style: lato(size: 12, color: V2.meta))
                        ])),
                    SizedBox(
                        width: 190,
                        child: V2Btn(
                            busy ? 'Locking price…' : 'Continue to payment',
                            busy: busy, onTap: () {
                          setState(() {
                            pre = null;
                            timer?.cancel();
                            left = null;
                          });
                          prebook(p);
                        })),
                  ]))),
    );
  }
}

/// Shown right after /book. CONFIRMED, PROCESSING (FX-Port confirms 4-14 s later: polled every 3 s
/// for about 2 minutes) or FAILED (the back end refunds).
class ConfirmedScreen extends StatefulWidget {
  const ConfirmedScreen({super.key, required this.id});
  final String id;
  @override
  State<ConfirmedScreen> createState() => _ConfirmedScreenState();
}

class _ConfirmedScreenState extends State<ConfirmedScreen> {
  Map? b;
  String? err;
  Timer? _poll;
  int _tries = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await api.booking(widget.id) as Map;
      if (!mounted) return;
      setState(() => b = r);
      if (r['status'] == 'PROCESSING') _startPoll();
    } catch (e) {
      if (mounted) setState(() => err = '$e');
    }
  }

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

  @override
  Widget build(BuildContext context) {
    final status = '${b?['status'] ?? 'PROCESSING'}';
    final processing = status == 'PROCESSING';
    final failed = status == 'FAILED', cancelled = status == 'CANCELLED';
    final payAtHotel = b?['payAtHotel'] == true;
    final voucher = b?['voucherUrl'] as String?;
    final p = R.pad(context);
    if (err != null && b == null)
      return Scaffold(
          backgroundColor: V2.page,
          appBar: v2Bar(context, 'Booking', back: '/trips'),
          body: V2Empty('Booking not found',
              body: 'Check Trips or contact support.',
              icon: Icons.receipt_long_outlined,
              action: SizedBox(
                  width: 180,
                  child:
                      V2Btn('My trips', onTap: () => context.go('/trips')))));
    final tone =
        failed || cancelled || processing ? V2.red : const Color(0xFF1E8A4C);
    final title = failed
        ? 'We couldn’t confirm this booking'
        : cancelled
            ? 'This booking was cancelled'
            : processing
                ? 'Payment received. Confirming your hotel…'
                : 'You’re booked. See you soon!';
    final sub = failed || cancelled
        ? 'Our team has been alerted. If money was taken it will be refunded automatically.'
        : processing
            ? 'The hotel is confirming your stay. This page updates by itself; you can also check Trips later.'
            : 'Booking ID ${widget.id} · details sent to your email and phone';
    final h = (b?['hotel'] as Map?) ?? {}, d = (b?['dates'] as Map?) ?? {};
    return Scaffold(
        backgroundColor: V2.page,
        body: ListView(padding: EdgeInsets.zero, children: [
          Container(
            decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFD7263D), Color(0xFFC81F35)]),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(26))),
            padding: EdgeInsets.fromLTRB(
                20, MediaQuery.paddingOf(context).top + 30, 20, 56),
            child: MaxWidth(
                max: 640,
                child: Column(children: [
                  Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(.12),
                                blurRadius: 16)
                          ]),
                      child: processing
                          ? const Padding(
                              padding: EdgeInsets.all(18),
                              child: CircularProgressIndicator(
                                  strokeWidth: 3, color: V2.red))
                          : Icon(
                              failed || cancelled
                                  ? Icons.warning_amber_rounded
                                  : Icons.check_rounded,
                              size: 34,
                              color: tone)),
                  const SizedBox(height: 16),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: lato(
                          size: 25,
                          weight: FontWeight.w800,
                          height: 1.2,
                          spacing: -.7,
                          color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(sub,
                      textAlign: TextAlign.center,
                      style: lato(
                          size: 14,
                          color: Colors.white.withOpacity(.92),
                          height: 1.45)),
                ])),
          ),
          MaxWidth(
              max: 640,
              child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: p),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (b != null)
                          Transform.translate(
                              offset: const Offset(0, -28),
                              child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      boxShadow: const [
                                        BoxShadow(
                                            color: Color(0x1A14151A),
                                            blurRadius: 24,
                                            offset: Offset(0, 8))
                                      ]),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text('${h['name'] ?? ''}',
                                            style: lato(
                                                size: 16,
                                                weight: FontWeight.w800)),
                                        Text(
                                            [
                                              b!['room']?['name'],
                                              cleanText(
                                                  b!['rate']?['boardName'])
                                            ]
                                                .where((x) =>
                                                    x != null &&
                                                    '$x'.isNotEmpty)
                                                .join(' · '),
                                            style: lato(
                                                size: 12.5, color: V2.meta)),
                                        const SizedBox(height: 8),
                                        V2Row('Check-in',
                                            '${fmtDate('${d['checkin'] ?? todayIso()}')}${h['checkIn'] != null ? ' · from ${h['checkIn']}' : ''}'),
                                        V2Row(
                                            'Check-out',
                                            fmtDate(
                                                '${d['checkout'] ?? todayIso()}')),
                                        V2Row('Guest',
                                            '${b!['guest']?['firstName'] ?? ''} ${b!['guest']?['lastName'] ?? ''}'),
                                        V2Row(
                                            payAtHotel
                                                ? 'Pay at property'
                                                : 'Paid',
                                            money(toNum(b!['price']),
                                                '${b!['currency'] ?? ''}')),
                                        const SizedBox(height: 12),
                                        Row(children: [
                                          Expanded(
                                              child: V2Btn('Directions',
                                                  icon:
                                                      Icons.navigation_outlined,
                                                  onTap: () => context.push(
                                                      '/hotel/${h['hotelId']}/map'))),
                                          const SizedBox(width: 8),
                                          Expanded(
                                              child: V2Btn('Manage booking',
                                                  ghost: true,
                                                  onTap: () => context.go(
                                                      '/trips/${widget.id}'))),
                                        ]),
                                        if (voucher != null &&
                                            voucher.isNotEmpty)
                                          Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 8),
                                              child: V2Btn('View voucher',
                                                  ghost: true,
                                                  icon: Icons
                                                      .description_outlined,
                                                  onTap: () => launchUrl(
                                                      Uri.parse(voucher),
                                                      mode: LaunchMode
                                                          .externalApplication))),
                                      ]))),
                        if (b == null) const SlowLoader(compact: true),
                        Container(
                            padding: const EdgeInsets.all(16),
                            decoration: v2card(),
                            child: Row(children: [
                              const Tile(Icons.badge_outlined, tone: 'purple'),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text('At check-in',
                                        style: lato(
                                            size: 14.5,
                                            weight: FontWeight.w800)),
                                    Text(
                                        'Show your booking ID and a government photo ID at the front desk.',
                                        style: lato(
                                            size: 13,
                                            color: V2.ink2,
                                            height: 1.45))
                                  ])),
                            ])),
                        if (failed)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: V2Btn('Contact support',
                                  onTap: () => context.go('/contact'))),
                        if (b != null && !failed && !cancelled)
                          Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                  color: V2.ink,
                                  borderRadius: BorderRadius.circular(18)),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('You are part of the change.',
                                        style: lato(
                                            size: 21,
                                            weight: FontWeight.w800,
                                            color: Colors.white,
                                            spacing: -.6)),
                                    const SizedBox(height: 8),
                                    Text(
                                        'Your last minute stay supports local hospitality and our mission for a more resource efficient world.',
                                        style: lato(
                                            size: 13.5,
                                            color: Colors.white70,
                                            height: 1.5)),
                                    const SizedBox(height: 10),
                                    Text(
                                        'For people. For communities. For the planet.',
                                        style: lato(
                                            size: 13.5,
                                            weight: FontWeight.w700,
                                            color: Colors.white)),
                                    const SizedBox(height: 10),
                                    InkWell(
                                        onTap: () => context.push('/mission'),
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('See our mission',
                                                  style: lato(
                                                      size: 13,
                                                      weight: FontWeight.w800,
                                                      color: Colors.white)),
                                              const Icon(
                                                  Icons.chevron_right_rounded,
                                                  color: Colors.white,
                                                  size: 18)
                                            ])),
                                  ])),
                        const SizedBox(height: 12),
                        V2Btn('Back to home',
                            ghost: true, onTap: () => context.go('/')),
                        const SizedBox(height: 24),
                      ]))),
        ]));
  }
}
