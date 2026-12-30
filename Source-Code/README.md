# Source-Code/

The KeyKeeper Flutter application lives here. All `flutter` commands run from this folder.

```powershell
cd Source-Code
flutter pub get
flutter analyze
flutter test -r expanded
flutter build apk --release
```

## Architecture

- `lib/core/` — Material 3 light/dark themes, category & location type definitions, validators, date helpers
- `lib/models/` — Immutable models (`HouseholdLocation`, `StoredItem`, `ItemPhoto`, `PhotoMarker`, `Borrower`, `BorrowRecord`, `ItemEvent`)
- `lib/services/` — `DatabaseService` (SQLite + migrations), `PhotoStorageService` (private local storage), `BackupService` (local ZIP export/restore)
- `lib/providers/` — `KeyKeeperProvider` (`ChangeNotifier`)
- `lib/widgets/` — `ItemCard`, `LocationPickerSheet`, `PhotoMarkerViewer`, `BorrowCheckoutSheet`, `EmptyStateWidget`, `ConfirmDialog`
- `lib/screens/` — `HomeScreen`, `LocationsScreen`, `LocationDetailScreen`, `SearchScreen`, `BorrowedScreen`, `BorrowerDetailScreen`, `ItemDetailScreen`, `ItemFormScreen`, `SettingsBackupScreen`
