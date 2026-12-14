import 'package:flutter_test/flutter_test.dart';
import 'dart:io';
import 'package:lmd_app/data/destination_image.dart';

void main() {
  test('Mumbai and Pune use separate destination queries and cache keys', () {
    expect(DestinationImageData.idFor('Mumbai', null), 'city:IN:mumbai');
    expect(DestinationImageData.idFor('Pune', null), 'city:IN:pune');
    expect(
      DestinationImageData.cacheKey('Mumbai', null, 19.0760, 72.8777),
      isNot(DestinationImageData.cacheKey('Pune', null, 18.5204, 73.8567)),
    );
  });

  test('selects first valid image only from the first returned hotel', () {
    expect(
      DestinationImageData.firstHotelFirstValidImage({
        'items': [
          {
            'hotelId': 'hotel-mumbai-1',
            'photo': '',
            'images': [
              {'url': 'not-a-url'},
              {'url': 'https://images.example/mumbai.jpg'},
            ],
          },
          {
            'hotelId': 'hotel-mumbai-2',
            'photo': 'https://images.example/mumbai-other.jpg',
          },
        ],
      }),
      'https://images.example/mumbai.jpg',
    );
  });

  test('empty hotel results and missing images do not invent inventory', () {
    expect(
      DestinationImageData.firstHotelFirstValidImage({'items': []}),
      isNull,
    );
    expect(
      DestinationImageData.firstHotelFirstValidImage({
        'items': [
          {'hotelId': 'pune-1', 'photo': null, 'images': []},
        ],
      }),
      isNull,
    );
  });

  test(
    'API failure is cached briefly and duplicate requests are prevented',
    () async {
      final cache = DestinationImageCache(
        successTtl: const Duration(minutes: 30),
        failureTtl: const Duration(minutes: 2),
        maxConcurrentRequests: 4,
      );
      var calls = 0;
      Future<dynamic> failingSearch() async {
        calls++;
        throw Exception('offline');
      }

      expect(await cache.load('pune-key', failingSearch), isNull);
      expect(await cache.load('pune-key', failingSearch), isNull);
      expect(calls, 1);
    },
  );

  test(
    'cache is isolated by destination and switching destinations does not reuse images',
    () async {
      final cache = DestinationImageCache();
      final mumbai = await cache.load(
        'mumbai-key',
        () async => {
          'items': [
            {'hotelId': 'm1', 'photo': 'https://images.example/mumbai.jpg'},
          ],
        },
      );
      final pune = await cache.load(
        'pune-key',
        () async => {
          'items': [
            {'hotelId': 'p1', 'photo': 'https://images.example/pune.jpg'},
          ],
        },
      );

      expect(mumbai, 'https://images.example/mumbai.jpg');
      expect(pune, 'https://images.example/pune.jpg');
      expect(cache.get('mumbai-key'), mumbai);
      expect(cache.get('pune-key'), pune);
    },
  );

  test('cache expiration removes stale destination results', () async {
    final cache = DestinationImageCache(
      successTtl: const Duration(milliseconds: 1),
      failureTtl: const Duration(milliseconds: 1),
    );
    await cache.load(
      'thane-key',
      () async => {
        'items': [
          {'hotelId': 't1', 'photo': 'https://images.example/thane.jpg'},
        ],
      },
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));

    expect(cache.get('thane-key'), isNull);
  });

  test('approved Make a Memory and Let Go assets exist', () {
    final required = <String>[
      'assets/images/lmd/trip/mm0.jpg',
      'assets/images/lmd/trip/mm1.jpg',
      'assets/images/lmd/trip/mm2.jpg',
      'assets/images/lmd/trip/mm3.jpg',
      'assets/images/lmd/trip/mm4.jpg',
      'assets/images/lmd/trip/mm5.jpg',
      'assets/images/lmd/trip/lg0.jpg',
      'assets/images/lmd/trip/lg1.jpg',
      'assets/images/lmd/trip/lg2.jpg',
      'assets/images/lmd/trip/lg3.jpg',
      'assets/images/lmd/trip/lg4.jpg',
      'assets/images/lmd/trip/lg5.jpg',
    ];
    for (final path in required) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
    }
  });
}
