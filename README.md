# KeyKeeper (`26BCS055`)

> Student repository — Mounica Sri P (`26BCS055`)

Offline-first Android household inventory, storage locator, and lending tracker built with Flutter and Material 3.

## Overview

KeyKeeper helps households remember **where important items live** and **who borrowed them**, without requiring any login, internet connection, or cloud upload. All records live in a local SQLite database, and all photographs are stored inside private app storage.

## Completed Features

1. **Home Dashboard**: Live counts for Total Items, Locations, Borrowed Out, and Overdue items, overdue alert banner, pinned essentials, rooms strip, quick actions, and recently updated items.
2. **Room & Household Location Management**: Create, edit, color-code, and safely delete Rooms and storage areas.
3. **Nested Storage Hierarchy**: Unlimited nesting (`Room > Cupboard > Drawer > Shelf > Box`) with automatic breadcrumb paths and subtree item counts.
4. **Camera & Gallery Integration**: Capture or pick item photos on demand with runtime permissions requested only when needed.
5. **Private Local Photo Storage**: Copies photos directly into private app storage (`keykeeper_photos/`), isolated from cloud sync or gallery deletions.
6. **Item Tagging & Categorization**: Built-in categories (`Keys`, `Documents`, `Electronics`, `Tools`, `Medicine`, `Valuables`, `Kitchen`, `Clothing`, `Seasonal`, `Other`) plus custom tags.
7. **Rich Item Details**: Item names, searchable aliases, quantity stepper, notes, pinned essentials, and full activity timeline.
8. **Global Instant Search**: Real-time search across names, aliases, notes, categories, tags, and full location breadcrumbs.
9. **Search Filters & Sorting**: Filter by Category, Location subtree, Borrow status (`All`, `Available`, `Borrowed`, `Overdue`), Has Photo, and Pinned; sort by Recently Updated, Name (A-Z / Z-A), Quantity, or Newest.
10. **Move Items Between Locations**: Interactive hierarchical location picker with move audit logging.
11. **Optional Manual Photo-Region Markers**: Tap any item photo to place numbered, color-coded pinpoint markers with labels and notes.
12. **Borrower Management**: Maintain local borrower profiles (name, relationship, phone, notes) with active loan protection against accidental deletion.
13. **Item Checkout & Borrowing History**: Lend full or partial item quantities with preset or custom due dates and checkout notes.
14. **Item Return Functionality**: One-tap return workflow with optional return condition notes and automatic availability restoration.
15. **Overdue Item Tracking**: Automatic overdue detection, overdue day counters, Home warning banner, and Borrowed tab badge.
16. **Borrowed Items Dashboard**: Dedicated tabs for Active, Overdue, Return History, and Borrowers directory.
17. **Detailed Item Information Screens**: Photo carousel with interactive markers, location jump/move, checkout/return controls, and audit log.
18. **Local SQLite Database**: Relational schema with foreign keys enabled (`PRAGMA foreign_keys = ON`).
19. **Database Migrations & Data Validation**: Schema v1 → v2 migration support plus domain validation (non-empty names, positive quantities, normalized marker bounds, location cycle prevention).
20. **Local Backup & Restore + Trash Recovery**: Export/restore complete `.zip` archives (`backup.json` + private photos) locally, plus soft-delete Trash with restore or permanent purge.
21. **Material 3 Light & Dark Themes**: System, Light, and Dark theme support persisted locally.

## Project Structure

```text
Common-Template/
├── apk/
│   ├── KeyKeeper.apk          # Final verified Android release APK
│   └── README.md
├── assets/
│   └── screenshots/
├── setup/                     # Template agent & tooling scaffolding
├── Source-Code/               # Flutter application root
│   ├── android/               # Android Gradle & Manifest configuration
│   ├── lib/
│   │   ├── core/              # Theme, categories, validators, date formatting
│   │   ├── models/            # Location, Item, Photo, Marker, Borrower, BorrowRecord
│   │   ├── providers/         # KeyKeeperProvider state coordinator
│   │   ├── screens/           # Home, Locations, Search, Borrowed, Item Detail/Form, Settings
│   │   ├── services/          # DatabaseService (SQLite), PhotoStorageService, BackupService
│   │   ├── widgets/           # Reusable Material 3 cards, pickers, dialogs, marker viewer
│   │   ├── app.dart
│   │   └── main.dart
│   ├── test/                  # Unit, migration, backup, and widget tests
│   └── pubspec.yaml
├── CHANGELOG.md
└── README.md
```

## Setup & Build Instructions

Prerequisites:
- Flutter SDK (`3.29.3` / Dart `3.7.2` or compatible)
- Java JDK 17
- Android SDK (API 35 platform & build-tools `35.0.0`)

Commands (run from `Source-Code/`):

```powershell
flutter pub get
flutter analyze
flutter test -r expanded
flutter build apk --release
```

Copy the release APK to `apk/KeyKeeper.apk`:

```powershell
Copy-Item Source-Code\build\app\outputs\flutter-apk\app-release.apk apk\KeyKeeper.apk -Force
```

## Known Limitations

- Release APKs currently use the default Flutter debug signing config (`signingConfigs.getByName("debug")`); configure a release keystore in `android/app/build.gradle.kts` before publishing to Google Play.
- Backup files are unencrypted local ZIP archives; store exported backup files in a trusted location.
- Camera and gallery capture depend on Android device hardware/emulator availability and user-granted permissions at runtime.
