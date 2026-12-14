import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app/responsive.dart';
import '../data/api.dart';
import '../state/app_state.dart';
import '../widgets/v2.dart';

/// Saved stays (wishlist): hotels the guest hearted, with live details from GET /app/hotels/:id.
/// Signed in, the list is the account's list (same as the website, see AppState.syncSaved).
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  List<Map>? items;
  String _key = '';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Provider.of<AppState>(context);
    final k = '${s.favs.join(',')}|${s.currency}';
    if (k != _key) {
      _key = k;
      _load(s.favs.toList());
    }
  }

  Future<void> _load(List<String> ids) async {
    final r = await Future.wait(ids.map((id) => api
        .hotel(id)
        .then<Map?>((h) => h is Map ? h : null)
        .catchError((_) => null)));
    if (mounted) setState(() => items = r.whereType<Map>().toList());
  }

  @override
  Widget build(BuildContext context) {
    final p = R.pad(context),
        cols = R.cols(context, phone: 2, tablet: 3, desktop: 4);
    return Scaffold(
        backgroundColor: V2.page,
        appBar: v2Bar(context, 'Saved stays', back: '/trips'),
        body: ListView(padding: EdgeInsets.zero, children: [
          MaxWidth(
              child: Padding(
                  padding: EdgeInsets.fromLTRB(p, 16, p, 0),
                  child: items == null
                      ? Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: List.generate(
                              2,
                              (_) => Container(
                                  width: 160,
                                  height: 280,
                                  decoration: BoxDecoration(
                                      color: const Color(0xFFF1F2F4),
                                      borderRadius:
                                          BorderRadius.circular(16)))))
                      : items!.isEmpty
                          ? V2Empty('No saved stays yet',
                              body:
                                  'Tap the heart on any stay to keep it here.',
                              icon: Icons.favorite_border_rounded,
                              action: SizedBox(
                                  width: 160,
                                  child: V2Btn('Find stays',
                                      onTap: () => context.push('/search'))))
                          : LayoutBuilder(builder: (_, c) {
                              final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                              return Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    for (final h in items!)
                                      SizedBox(
                                          width: w,
                                          height: w * 3 / 4 + 166,
                                          child: DealCard(h, width: w))
                                  ]);
                            }))),
          const MaxWidth(child: AppEnd()),
        ]));
  }
}
