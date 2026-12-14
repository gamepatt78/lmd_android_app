# Last Minutes Deal: Flutter app v2.0.0 (98), built new from the latest website

**Keep every previous Flutter zip aside. Use only this one.**
Made by Joel · Checked by Mansi · Approved by Tanishk · Last Minutes Deal | Confidential

## What this is
- A native Flutter app (Android, Play Store id `com.twwios.lmd`; iOS too) for phones, tablets and large screens.
- **UI:** the same as the latest website in app mode, with no SEO content and no footer. Every screen ends with the big grey "True last minute stay deals." Reference: `docs/LMD_App_Screens_10Dec.pdf` (41 screens).
- **Backend:** the same backend as the website (`lib/data/api.dart`). Everything the backend does applies here too:
  - Only Mumbai, Pune and the 64 live places, plus the area around each.
  - Blocker: stays outside the live area cannot be opened, priced or booked.
  - Searching another city shows "Coming soon" with the waitlist form.
  - The wishlist is saved on the account (`/app/me/saved`), so the website and the app show the same hearts.
- **State:** Provider (`lib/state/app_state.dart`) holds dates, guests, location, currency, language, login, wishlist and the booking in progress. It is saved on the device.
- **Responsive:** `lib/app/responsive.dart`.
  - Phones: bottom tab bar.
  - Tablets and desktops: side rail, 2–5 column grids, hotel price card on the side.

## Flow
```
flutter pub get → flutter analyze (fix small errors) → flutter run --dart-define=DEMO=true (compare with the PDF)
→ flutter run (live back end) → test on a phone → flutter build appbundle --release → Play Console
```

## Steps
1. `flutter pub get`
2. `flutter analyze`. This code was written without a Flutter SDK, so it has **not been compiled yet**. Fix the small errors it shows (usually a type or an import).
3. `flutter run --dart-define=DEMO=true` shows every screen with sample data and no backend.
4. `flutter run` uses the live backend (`https://api.lastminutessdeal.com/lmd/api/v1`). Change it with `--dart-define=API_BASE=...`.
5. Real phone test:
   - search → hotel → Select room → checkout → Cashfree → confirmation → My trips → Manage → Cancel
   - Google login
   - Near me (location)
   - wishlist: heart a stay on the website, then check it shows in the app
6. `flutter build appbundle --release --dart-define=PAYMENT_ENV=live`. Sign with the existing upload key (`android/key.properties`), then upload to Play Console.

## Screens (all new v2 design)
| Screen | File |
|---|---|
| Design pieces: tiles, section heads, golden rating, Live deal, Climate impact, deal card, LMD promise, impact, Partner + Support, big ending, buttons, fields, chips | `lib/widgets/v2.dart` |
| Home (white logo, profile pill, search, stay pills, Nearby, Luxury, Plan tonight, Weekend getaways, 4 destinations, Let's travel, 3 trip strips, purpose, reviews, Where we're live) | `lib/screens/home.dart` |
| Search + filters, Near me | `lib/screens/search.dart` |
| Hotel, Room, Photos, Reviews, Amenities, Map | `lib/screens/hotel.dart`, `hotel_sub.dart` |
| Checkout, Confirmation | `lib/screens/checkout.dart` |
| My trips, Manage booking (cancel, refund status, voucher), Account | `lib/screens/trips.dart` |
| Sign in / Sign up / OTP / Forgot / Edit profile | `lib/screens/auth.dart` |
| Calendar, Rooms and guests, Language and currency, Location | `lib/screens/pickers.dart` |
| Saved stays (wishlist) | `lib/screens/saved.dart` |
| Join travel, Trip, Create a trip, Moments | `lib/screens/community.dart` |
| Mission, Where we're live (64 places), city pages | `lib/screens/v2_pages.dart` |
| Weekend getaways, About, Partner, Help, Contact, Policies | `lib/screens/info.dart` |
| Sold out, Loading ("Getting the best deal for you…"), Coming soon (waitlist) | `lib/widgets/coming_soon.dart` |
| Travox (3D explorer button, "Hello! I'm Travox. How can I make your travel special?") | `lib/widgets/triplanner.dart` |
