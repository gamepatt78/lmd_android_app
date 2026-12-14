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
import '../widgets/ui.dart';
import '../widgets/v2.dart';

/// Travel together: Join travel (group trips, buddies, riders), one trip, create a trip, and Moments.
/// API (back end team):
///   GET  /app/community/trips?kind=&mine=1      → {items:[trip]} or [trip]
///   GET  /app/community/trips/:id               → trip
///   POST /app/community/trips                   → trip (+ shareUrl)      body {title, kind, dest, a, b, seats, meet, about, circle}
///   POST /app/community/trips/:id/join | leave  → trip
///   POST /app/community/trips/:id/messages      → trip                   body {text}
///   POST /app/community/trips/:id/report        → {ok}                   body {reason}
///   GET/POST /app/moments, DELETE /app/moments/:id
/// Trip: {id, title, kind, dest, km, a, b, seats, members:[name], org, meet, about, photo, circle, q:[{n, t}]}

const tripKinds = [
  ('', 'All', Icons.public),
  ('buddy', 'Travel buddy', Icons.people_outline_rounded),
  ('group', 'Group trips', Icons.groups_outlined),
  ('riders', 'Riders and bikers', Icons.two_wheeler_rounded),
  ('trek', 'Treks', Icons.terrain_rounded),
  ('weekend', 'Weekend', Icons.weekend_outlined),
  ('long-weekend', 'Long weekend', Icons.calendar_month_outlined),
  ('spiritual', 'Spiritual', Icons.temple_hindu_outlined),
  ('solo', 'Solo, open to meet', Icons.person_outline_rounded),
];
const circles = {
  'family': 'Family',
  'friends': 'Friends',
  'batchmates': 'Batchmates',
  'school': 'School buddies',
  'alumni': 'Alumni',
  'oldfriends': 'Old buddies'
};

String kindLabel(String? k) => tripKinds
    .firstWhere((x) => x.$1 == k, orElse: () => ('', 'Trip', Icons.public))
    .$2;
IconData kindIcon(String? k) => tripKinds
    .firstWhere((x) => x.$1 == k, orElse: () => ('', '', Icons.public))
    .$3;
String tripDates(Map t) {
  final a = '${t['a'] ?? ''}', b = '${t['b'] ?? ''}';
  if (a.isEmpty) return '';
  return a == b || b.isEmpty ? fmtShort(a) : '${fmtShort(a)} – ${fmtShort(b)}';
}

List members(Map t) => (t['members'] as List?) ?? const [];
bool isMember(Map t, AppState s) {
  final me = s.user?['firstName'];
  return me != null &&
      (t['org'] == me || members(t).contains(me) || t['joined'] == true);
}

bool isOrganiser(Map t, AppState s) =>
    t['mine'] == true ||
    (s.user?['firstName'] != null && t['org'] == s.user?['firstName']);
List _items(dynamic r) =>
    r is List ? r : (r is Map ? ((r['items'] as List?) ?? const []) : const []);

/// Sign in first for actions that need an account.
bool needSignIn(BuildContext context, String next) {
  if (context.read<AppState>().token != null) return false;
  toast(context, 'Sign in to continue');
  context.push('/signin?next=${Uri.encodeComponent(next)}');
  return true;
}

void shareTrip(Map t) => SharePlus.instance.share(ShareParams(text:
    'Join my trip "${t['title']}" to ${t['dest']} (${tripDates(t)}) on ${Config.brand}: ${t['shareUrl'] ?? '${Config.siteUrl}/community/${t['id']}'}'));

/// Join travel – same as the website (Community.jsx): kind chips · Open trips / My trips · Start a trip · row cards · Your moments.
const joinKinds = [
  ('', 'All'),
  ('buddy', 'School friends'),
  ('trek', 'Treks'),
  ('riders', 'Riders'),
  ('long-weekend', 'Long weekend'),
  ('alumni', 'Alumni'),
  ('classmates', 'Classmates'),
  ('friends', 'Old friends'),
  ('family', 'Family'),
  ('solo', 'Solo meetups')
];
String joinKindName(dynamic k) => joinKinds
    .firstWhere((x) => x.$1 == '$k', orElse: () => ('', kindLabel('$k')))
    .$2;

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, this.kind = ''});
  final String kind;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late String kind = widget.kind;
  bool mine = false;
  List? list;
  String? err;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      list = null;
      err = null;
    });
    try {
      final r = await api
          .trips({if (kind.isNotEmpty) 'kind': kind, if (mine) 'mine': 1});
      if (mounted) setState(() => list = _items(r));
    } catch (e) {
      if (mounted)
        setState(() {
          err = '$e';
          list = [];
        });
    }
  }

  Widget _chip(String l, bool on, VoidCallback onTap) => Material(
      color: on ? const Color(0xFFE8F1FF) : Colors.white,
      shape: StadiumBorder(
          side: BorderSide(color: on ? const Color(0xFFBBD3FB) : V2.line)),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(l,
                  style: lato(
                      size: 13,
                      weight: FontWeight.w700,
                      color: on ? const Color(0xFF1F55C4) : V2.ink)))));
  @override
  Widget build(BuildContext context) {
    final p = R.pad(context),
        cols = R.cols(context, phone: 1, tablet: 2, desktop: 3);
    final s = context.watch<AppState>();
    return Scaffold(
      backgroundColor: V2.page,
      appBar:
          v2Bar(context, 'Join travel', sub: 'Trips near you, nearest first'),
      body: RefreshIndicator(
          color: V2.red,
          onRefresh: load,
          child: ListView(padding: EdgeInsets.zero, children: [
            const SizedBox(height: 12),
            V2ChipRow(children: [
              for (final (k, l) in joinKinds)
                _chip(l, kind == k, () {
                  setState(() => kind = k);
                  load();
                })
            ]),
            MaxWidth(
                child: Padding(
                    padding: EdgeInsets.fromLTRB(p, 10, p, 0),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            _chip('Open trips', !mine, () {
                              setState(() => mine = false);
                              load();
                            }),
                            const SizedBox(width: 6),
                            _chip('My trips', mine, () {
                              if (needSignIn(context, '/community')) return;
                              setState(() => mine = true);
                              load();
                            }),
                            const Spacer(),
                            SizedBox(
                                width: 132,
                                child: V2Btn('Start a trip',
                                    onTap: () => context.push(s.token != null
                                        ? '/newtrip${kind.isEmpty ? '' : '?kind=$kind'}'
                                        : '/signin?next=/newtrip'))),
                          ]),
                          const SizedBox(height: 14),
                          if (list == null)
                            ...List.generate(
                                3,
                                (_) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Container(
                                        height: 120,
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFF1F2F4),
                                            borderRadius:
                                                BorderRadius.circular(18)))))
                          else if (list!.isEmpty)
                            V2Empty(
                                err != null
                                    ? 'Could not load trips'
                                    : 'No trips here yet',
                                icon: Icons.groups_outlined,
                                body: err != null
                                    ? 'Please check your internet and try again.'
                                    : 'Be the first — start a trip and others nearby can join.',
                                action: SizedBox(
                                    width: 160,
                                    child: V2Btn('Start a trip',
                                        onTap: () => context.push('/newtrip'))))
                          else
                            LayoutBuilder(builder: (_, c) {
                              final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                              return Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    for (final t in list!)
                                      SizedBox(
                                          width: w,
                                          child: TripCard(t as Map,
                                              onChanged: load))
                                  ]);
                            }),
                          const SizedBox(height: 14),
                          V2Btn('Your moments',
                              ghost: true,
                              onTap: () => context.push('/moments')),
                        ]))),
            const MaxWidth(child: AppEnd()),
          ])),
    );
  }
}

/// Trip row (website TripCard): photo left, red kind, title, place · km · dates, "N going · M spots left".
class TripCard extends StatelessWidget {
  const TripCard(this.t, {super.key, this.onChanged});
  final Map t;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) {
    final m = members(t),
        seats = (toNum(t['seats']) ?? 0).toInt(),
        left = seats - m.length;
    return Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: V2.line)),
        child: InkWell(
          onTap: () => context.push('/community/trip/${t['id']}'),
          child: Padding(
              padding: const EdgeInsets.all(14),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 92,
                    height: 92,
                    child: t['photo'] != null
                        ? Photo('${t['photo']}', radius: 12)
                        : Container(
                            decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [
                                  Color(0xFFFEF7DA),
                                  Color(0xFFF4F5F9)
                                ]),
                                borderRadius: BorderRadius.circular(12)))),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(joinKindName(t['kind']),
                          style: lato(
                              size: 13,
                              weight: FontWeight.w700,
                              color: V2.red)),
                      const SizedBox(height: 2),
                      Text('${t['title'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: lato(
                              size: 16,
                              weight: FontWeight.w800,
                              height: 1.3,
                              spacing: -.3)),
                      const SizedBox(height: 3),
                      Text(
                          [
                            t['dest'],
                            if (t['km'] != null && t['km'] != 0)
                              '${t['km']} km',
                            tripDates(t)
                          ]
                              .where((x) => x != null && '$x'.isNotEmpty)
                              .join(' · '),
                          style: lato(size: 13, color: V2.meta)),
                      const SizedBox(height: 3),
                      Text(
                          '${m.length} going · ${seats == 0 ? 'open' : left > 0 ? '$left spots left' : 'Full'}${t['joined'] == true ? ' · You’re in' : ''}',
                          style: lato(size: 13, color: V2.meta)),
                    ])),
              ])),
        ));
  }
}

/// One trip: details, who is going, questions (group chat), join / leave, share on WhatsApp, report.
class TripScreen extends StatefulWidget {
  const TripScreen({super.key, required this.id});
  final String id;
  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  Map? t;
  String? err;
  bool busy = false;
  final msg = TextEditingController();
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await api.trip(widget.id);
      if (mounted) setState(() => t = Map.from(r as Map));
    } catch (e) {
      if (mounted) setState(() => err = '$e');
    }
  }

  Future<void> act(Future<dynamic> Function() f, String done) async {
    if (needSignIn(context, '/community/trip/${widget.id}')) return;
    setState(() => busy = true);
    try {
      final r = await f();
      if (r is Map && r['id'] != null) {
        t = Map.from(r);
      } else {
        await load();
      }
      if (mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => busy = false);
    if (t == null && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (t == null)
      return Scaffold(
          appBar: topBar(context, 'Trip'),
          body: err != null
              ? Empty('Trip not found', body: err)
              : const Center(child: CircularProgressIndicator()));
    final tt = t!,
        m = members(tt),
        seats = (toNum(tt['seats']) ?? 0).toInt(),
        joined = isMember(tt, s),
        org = isOrganiser(tt, s);
    final qs = (tt['q'] as List?) ?? const [];
    Widget fact(IconData i, String l, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: C.redTint, borderRadius: BorderRadius.circular(11)),
              child: Icon(i, size: 18, color: C.red)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(l, style: metaStyle(12)),
                Text(v, style: lato(size: 14.5, weight: FontWeight.w700))
              ])),
        ]));
    return Scaffold(
      appBar: topBar(context, kindLabel(tt['kind']),
          sub: tt['dest'] == null ? null : '${tt['dest']}',
          actions: [
            RoundIcon(Icons.ios_share_rounded,
                onTap: () => shareTrip(tt), tooltip: 'Share'),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (_) => _report(),
                itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'report', child: Text('Report this trip'))
                    ]),
          ]),
      body: MaxWidth(
          max: 760,
          child:
              ListView(padding: const EdgeInsets.only(bottom: 30), children: [
            Photo(tt['photo'], height: 190, radius: 0),
            Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (tt['circle'] != null)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Tag(
                                'Private · ${circles[tt['circle']] ?? tt['circle']} · invite only',
                                color: Colors.white,
                                bg: C.navy)),
                      Text('${tt['title']}', style: display(23)),
                      const SizedBox(height: 14),
                      fact(
                          Icons.place_outlined,
                          'Where',
                          [
                            tt['dest'],
                            if (tt['km'] != null && tt['km'] != 0)
                              '${tt['km']} km from you'
                          ].where((x) => x != null).join(' · ')),
                      fact(
                          Icons.calendar_today_outlined, 'When', tripDates(tt)),
                      if (tt['meet'] != null)
                        fact(Icons.flag_outlined, 'Meeting point',
                            '${tt['meet']}'),
                      fact(Icons.person_outline_rounded, 'Organised by',
                          '${tt['org'] ?? ''}'),
                      if ('${tt['about'] ?? ''}'.isNotEmpty)
                        Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('${tt['about']}',
                                style: lato(
                                    size: 15, color: C.ink2, height: 1.55))),
                    ])),
            Block('Who is going',
                sub: '${m.length}${seats > 0 ? ' of $seats' : ''} joined',
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final (i, n) in m.indexed)
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Avatar('$n', size: 44, color: palette[i % 7].$2),
                      const SizedBox(height: 4),
                      Text('$n', style: lato(size: 12, weight: FontWeight.w700))
                    ]),
                ])),
            Block('Questions and chat',
                sub: joined ? 'Talk to the group' : 'Ask before you join',
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (qs.isEmpty)
                        Text('No questions yet.', style: metaStyle(14)),
                      for (final q in qs)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Avatar('${q['n']}', size: 30, color: C.navy2),
                                  const SizedBox(width: 10),
                                  Expanded(
                                      child: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                              color: C.soft,
                                              borderRadius:
                                                  BorderRadius.circular(14)),
                                          child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text('${q['n']}',
                                                    style: lato(
                                                        size: 12.5,
                                                        weight:
                                                            FontWeight.w900)),
                                                Text('${q['t']}',
                                                    style: lato(
                                                        size: 14, height: 1.4))
                                              ]))),
                                ])),
                      Row(children: [
                        Expanded(
                            child: TextField(
                                controller: msg,
                                style: lato(size: 14.5),
                                decoration: const InputDecoration(
                                    hintText: 'Write a message'))),
                        const SizedBox(width: 8),
                        GoBtn('Send', onTap: () {
                          final v = msg.text.trim();
                          if (v.isEmpty) return;
                          msg.clear();
                          act(() => api.tripMessage(widget.id, v), 'Sent');
                        }),
                      ]),
                    ])),
            Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                    'Meet in public places, share your trip with family, and report anything that feels wrong.',
                    style: metaStyle(12.5))),
          ])),
      bottomNavigationBar: BottomBar(
        price: joined
            ? (org ? 'You organise this' : 'You are going')
            : (seats > 0 ? '${seats - m.length} seats left' : 'Open trip'),
        sub: tripDates(tt),
        button: joined
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                GoBtn('Invite', white: true, onTap: () => shareTrip(tt)),
                const SizedBox(width: 8),
                GoBtn(org ? 'Cancel trip' : 'Leave',
                    busy: busy,
                    onTap: () => act(() => api.leaveTrip(widget.id),
                        org ? 'Trip cancelled' : 'You left the trip')),
              ])
            : GoBtn('Join trip',
                busy: busy,
                onTap: seats > 0 && m.length >= seats
                    ? null
                    : () => act(() => api.joinTrip(widget.id),
                        'You joined. Say hi to the group!')),
      ),
    );
  }

  void _report() async {
    final why = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text('Why are you reporting this trip?',
                      style: lato(size: 16, weight: FontWeight.w900))),
              for (final r in [
                'Spam or fake',
                'Unsafe or suspicious',
                'Asking for money outside the app',
                'Offensive content',
                'Something else'
              ])
                ListTile(title: Text(r), onTap: () => Navigator.pop(c, r)),
            ])));
    if (why != null)
      act(() => api.reportTrip(widget.id, why),
          'Thanks. Our team will review it.');
  }
}

/// Create a trip: open to people nearby, or private for a circle (family, friends, batchmates…) shared on WhatsApp.
class NewTripScreen extends StatefulWidget {
  const NewTripScreen({super.key, this.kind, this.circle, this.hero});
  final String? kind, circle, hero;
  @override
  State<NewTripScreen> createState() => _NewTripScreenState();
}

class _NewTripScreenState extends State<NewTripScreen> {
  late String kind = (widget.kind ?? '').isEmpty
      ? (widget.circle != null ? 'group' : 'weekend')
      : widget.kind!;
  late String? circle = widget.circle;
  final title = TextEditingController(),
      dest = TextEditingController(),
      meet = TextEditingController(),
      about = TextEditingController();
  DateTime a = DateTime.now().add(const Duration(days: 5)),
      b = DateTime.now().add(const Duration(days: 6));
  int seats = 6;
  bool busy = false;
  String? err;

  Future<void> create() async {
    if (needSignIn(context, '/newtrip')) return;
    if (title.text.trim().length < 4)
      return setState(() => err = 'Give your trip a title');
    if (dest.text.trim().length < 2)
      return setState(() => err = 'Where are you going?');
    setState(() {
      err = null;
      busy = true;
    });
    try {
      final t = await api.createTrip({
        'title': title.text.trim(),
        'kind': kind,
        'dest': dest.text.trim(),
        'a': iso(a),
        'b': iso(b),
        'seats': seats,
        'meet': meet.text.trim(),
        'about': about.text.trim(),
        if (circle != null) 'circle': circle
      }) as Map;
      if (!mounted) return;
      toast(
          context,
          circle != null
              ? 'Trip created. Invite your ${circles[circle]?.toLowerCase() ?? 'people'}.'
              : 'Trip is live. Travellers nearby can join now.');
      shareTrip(t);
      context.pushReplacement('/community/trip/${t['id']}');
    } catch (e) {
      setState(() => err = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> pick(bool start) async {
    final d = await showDateRangePicker(
        context: context,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDateRange: DateTimeRange(start: a, end: b));
    if (d != null)
      setState(() {
        a = d.start;
        b = d.end;
      });
  }

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('EEE, d MMM');
    // Photo hero: the same photo as the card that was tapped on Home (tt*, mm*, lg*).
    final img = RegExp(r'^(tt|mm|lg)[0-2]$').hasMatch(widget.hero ?? '')
        ? widget.hero!
        : (circle != null ? 'tt0' : 'mm0');
    final heroH = (MediaQuery.sizeOf(context).height * .3).clamp(200.0, 320.0);
    return Scaffold(
      backgroundColor: C.page,
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(
            height: heroH + MediaQuery.paddingOf(context).top,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/images/lmd/trip/$img.jpg', fit: BoxFit.cover),
              const DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                    Color(0x66000000),
                    Colors.transparent,
                    Color(0xCC000000)
                  ],
                          stops: [
                    0,
                    .4,
                    1
                  ]))),
              Positioned(
                  left: 12,
                  top: MediaQuery.paddingOf(context).top + 6,
                  child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: IconButton(
                          icon: const Icon(Icons.arrow_back_rounded,
                              color: C.ink),
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go('/')))),
              Positioned(
                  left: R.pad(context),
                  right: R.pad(context),
                  bottom: 18,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Chalo, plan it together!',
                            style: lato(
                                size: 25,
                                weight: FontWeight.w800,
                                color: Colors.white,
                                spacing: -.6)),
                        const SizedBox(height: 4),
                        Text(
                            circle != null
                                ? 'Private trip for your ${circles[circle]?.toLowerCase()}. Only people with the link can join.'
                                : 'Open to travellers near you, or keep it private for your people.',
                            style: lato(
                                size: 13,
                                color: Colors.white.withOpacity(.85),
                                height: 1.4)),
                      ])),
            ])),
        MaxWidth(
            max: 640,
            child: Padding(
                padding:
                    EdgeInsets.fromLTRB(R.pad(context), 18, R.pad(context), 30),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Who can join',
                          style: lato(
                              size: 12.5,
                              weight: FontWeight.w700,
                              color: C.meta)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        Pill('Anyone nearby',
                            icon: Icons.public,
                            on: circle == null,
                            onTap: () => setState(() => circle = null)),
                        for (final e in circles.entries)
                          Pill(e.value,
                              on: circle == e.key,
                              onTap: () => setState(() => circle = e.key)),
                      ]),
                      const SizedBox(height: 14),
                      Text('Type of trip',
                          style: lato(
                              size: 12.5,
                              weight: FontWeight.w700,
                              color: C.meta)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final (k, l, i) in tripKinds.skip(1))
                          Pill(l,
                              icon: i,
                              on: kind == k,
                              onTap: () => setState(() => kind = k))
                      ]),
                      Field('Trip title',
                          controller: title,
                          hint: 'Sunrise trek at Rajmachi',
                          maxLength: 80),
                      Field('Destination',
                          controller: dest, hint: 'City or place'),
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Dates',
                                    style: lato(
                                        size: 12.5,
                                        weight: FontWeight.w700,
                                        color: C.meta)),
                                const SizedBox(height: 5),
                                CardBox(
                                    padding: const EdgeInsets.all(14),
                                    radius: 12,
                                    onTap: () => pick(true),
                                    child: Row(children: [
                                      const Icon(Icons.calendar_today_outlined,
                                          size: 18, color: C.red),
                                      const SizedBox(width: 10),
                                      Text('${f.format(a)} → ${f.format(b)}',
                                          style: lato(
                                              size: 15,
                                              weight: FontWeight.w700))
                                    ])),
                              ])),
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(children: [
                            Expanded(
                                child: Text('People (including you)',
                                    style: lato(
                                        size: 14.5, weight: FontWeight.w700))),
                            RoundIcon(Icons.remove_rounded,
                                size: 36,
                                onTap: seats > 2
                                    ? () => setState(() => seats--)
                                    : null),
                            SizedBox(
                                width: 40,
                                child: Text('$seats',
                                    textAlign: TextAlign.center,
                                    style: lato(
                                        size: 17, weight: FontWeight.w900))),
                            RoundIcon(Icons.add_rounded,
                                size: 36,
                                onTap: seats < 50
                                    ? () => setState(() => seats++)
                                    : null),
                          ])),
                      Field('Meeting point',
                          controller: meet, hint: 'Pune station, 6 am'),
                      Field('About the trip',
                          controller: about,
                          lines: 4,
                          hint: 'Plan, budget, what to carry, who it suits',
                          maxLength: 600),
                      if (err != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(err!,
                                style: lato(size: 13, color: C.red))),
                      const SizedBox(height: 16),
                      Btn(
                          circle != null
                              ? 'Create and invite on WhatsApp'
                              : 'Create trip',
                          busy: busy,
                          onTap: create),
                      const SizedBox(height: 8),
                      Text(
                          'Stays for the group can be booked on LMD once people join.',
                          textAlign: TextAlign.center,
                          style: metaStyle(12.5)),
                    ]))),
      ]),
    );
  }
}

/// Moments: short travel memories (title, text, place, date). Travox can save them too.
class MomentsScreen extends StatefulWidget {
  const MomentsScreen({super.key});
  @override
  State<MomentsScreen> createState() => _MomentsScreenState();
}

class _MomentsScreenState extends State<MomentsScreen> {
  List? list;
  String? err;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (needSignIn(context, '/moments')) {
        setState(() => list = []);
      } else {
        load();
      }
    });
  }

  Future<void> load() async {
    try {
      final r = await api.moments();
      if (mounted) setState(() => list = _items(r));
    } catch (e) {
      if (mounted)
        setState(() {
          err = '$e';
          list = [];
        });
    }
  }

  Future<void> add() async {
    final s = context.read<AppState>();
    final t = TextEditingController(),
        x = TextEditingController(),
        pl = TextEditingController(text: '${s.where?['city'] ?? ''}');
    final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 18, 20, MediaQuery.viewInsetsOf(c).bottom + 20),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Save a moment',
                        style: lato(size: 18, weight: FontWeight.w900)),
                    Field('Title', controller: t, hint: 'Sunset at Dal Lake'),
                    Field('What happened',
                        controller: x,
                        lines: 4,
                        hint: 'Write a few lines to remember it'),
                    Field('Place', controller: pl),
                    const SizedBox(height: 16),
                    Btn('Save moment', onTap: () {
                      if (x.text.trim().isEmpty)
                        return toast(c, 'Write your moment');
                      Navigator.pop(c, true);
                    }),
                  ]),
            ));
    if (ok != true) return;
    try {
      await api.addMoment({
        'title': t.text.trim().isEmpty ? 'A moment' : t.text.trim(),
        'text': x.text.trim(),
        'place': pl.text.trim(),
        'date': todayIso()
      });
      if (mounted) toast(context, 'Moment saved');
      load();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: topBar(context, 'Moments', sub: 'Your travel memories'),
        floatingActionButton: FloatingActionButton.extended(
            heroTag: 'moment',
            backgroundColor: C.red,
            foregroundColor: Colors.white,
            onPressed: add,
            icon: const Icon(Icons.add_rounded),
            label: Text('Add moment',
                style: lato(
                    size: 14, weight: FontWeight.w900, color: Colors.white))),
        body: MaxWidth(
            max: 760,
            child: RefreshIndicator(
                onRefresh: load,
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                    children: [
                      if (list == null)
                        ...List.generate(
                            3,
                            (_) => const Padding(
                                padding: EdgeInsets.only(bottom: 12),
                                child: Skeleton(height: 110)))
                      else if (list!.isEmpty)
                        Empty('No moments yet',
                            icon: Icons.star_border_rounded,
                            body: err ??
                                'Save the best parts of your trips here, or ask Travox to save one for you.')
                      else
                        for (final m in list!)
                          Dismissible(
                            key: ValueKey('${m['id']}'),
                            direction: DismissDirection.endToStart,
                            background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                    color: C.redTint,
                                    borderRadius: BorderRadius.circular(18)),
                                child: const Icon(Icons.delete_outline_rounded,
                                    color: C.red)),
                            onDismissed: (_) {
                              api.deleteMoment('${m['id']}').catchError((_) {});
                              setState(() => list!.remove(m));
                              toast(context, 'Moment deleted');
                            },
                            child: CardBox(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        const Icon(Icons.star_rounded,
                                            size: 18, color: C.red),
                                        const SizedBox(width: 6),
                                        Expanded(
                                            child: Text(
                                                '${m['title'] ?? 'A moment'}',
                                                style: lato(
                                                    size: 16,
                                                    weight: FontWeight.w900)))
                                      ]),
                                      const SizedBox(height: 6),
                                      Text('${m['text'] ?? ''}',
                                          style: lato(
                                              size: 14.5,
                                              height: 1.5,
                                              color: C.ink2)),
                                      const SizedBox(height: 8),
                                      Text(
                                          [
                                            m['place'],
                                            if (m['date'] != null)
                                              fmtShort('${m['date']}')
                                          ]
                                              .where((x) =>
                                                  x != null && '$x'.isNotEmpty)
                                              .join(' · '),
                                          style: metaStyle(12.5)),
                                    ])),
                          ),
                    ]))),
      );
}
