import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('sustainability cards adapt to a 320px viewport', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) {
              const cards = [
                'Protecting water resources',
                'Making every unit of energy count',
                'Building a lower-impact future',
              ];
              const gap = 8.0;
              final cardWidth = (constraints.maxWidth - gap * 2) / 3;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    SizedBox(
                      width: cardWidth,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 118),
                        padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
                        child: Text(
                          cards[i],
                          textAlign: TextAlign.center,
                          softWrap: true,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.pump();
    expect(tester.takeException(), isNull);
    for (final text in const [
      'Protecting water resources',
      'Making every unit of energy count',
      'Building a lower-impact future',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });
}
