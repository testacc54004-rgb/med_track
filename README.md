# MedTrack (AyurDues)

A pocket ledger for a small Ayurvedic medicine shop: customers, products/stock, udhaar (credit), local + cloud reminders, invoices/receipts PDF, and offline-first sync — all on free tiers.

## Stack
- Flutter (Android / iOS / Windows desktop) · Riverpod · go_router · sqflite
- Local notifications: flutter_local_notifications + timezone
- Barcode + OCR: mobile_scanner + google_mlkit_text_recognition (on-device, free)
- PDF: pdf + printing
- Cloud: Supabase Free (Postgres + Auth + RLS)
- Web admin: Next.js deployed on Vercel Hobby (`vercel-admin/`)

## Free-tier rules respected
- Scanned/OCR images are read on-device and deleted immediately — never uploaded.
- No product/customer images stored in cloud. Text rows use < 10 MB/year.
- Offline-first SQLite keeps the app working if Supabase pauses (1 week idle).

## Run the Flutter app
```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d windows
# or connect Android phone/emulator:
flutter run