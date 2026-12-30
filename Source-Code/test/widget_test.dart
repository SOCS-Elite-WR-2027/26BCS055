import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:keykeeper/app.dart';
import 'package:keykeeper/providers/keykeeper_provider.dart';
import 'package:keykeeper/services/database_service.dart';
import 'package:keykeeper/services/photo_storage_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;

  testWidgets('KeyKeeper navigation, sample household, search, and return flow',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tempDir = Directory.systemTemp.createTempSync('kk_widget_test_');
    final db = DatabaseService(dbPathOverride: p.join(tempDir.path, 'ui.db'));
    final photoStorage = PhotoStorageService(
      rootDirectoryProvider: () async => tempDir,
    );
    final provider = KeyKeeperProvider(db: db, photoStorage: photoStorage);

    await tester.runAsync(() => provider.initialize());

    await tester.pumpWidget(KeyKeeperApp(provider: provider));
    await tester.pumpAndSettle();

    // Empty onboarding state is visible on Home
    expect(find.text('Welcome to KeyKeeper'), findsOneWidget);
    expect(find.text('Load Sample Household'), findsOneWidget);

    // Load sample household
    await tester.runAsync(() => provider.loadDemoHousehold());
    await tester.pumpAndSettle();

    expect(find.text('Spare Front Door Keys'), findsWidgets);
    expect(find.textContaining('overdue item(s)'), findsOneWidget);

    // Navigate to Locations tab
    await tester.tap(find.byIcon(Icons.meeting_room_outlined).last);
    await tester.pumpAndSettle();
    expect(find.text('Entry Hallway'), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);

    // Drill down into Kitchen -> Pantry Cupboard -> Top Utility Drawer
    await tester.tap(find.text('Kitchen'));
    await tester.pumpAndSettle();
    expect(find.text('Pantry Cupboard'), findsOneWidget);
    await tester.tap(find.text('Pantry Cupboard'));
    await tester.pumpAndSettle();
    expect(find.text('Top Utility Drawer'), findsOneWidget);

    // Navigate back to shell
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Navigate to Search tab and filter
    await tester.tap(find.byIcon(Icons.search_outlined));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => provider.updateSearchQuery(
        provider.searchQuery.copyWith(text: 'drill'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 item(s) found'), findsOneWidget);
    expect(find.text('Cordless Drill Kit'), findsOneWidget);

    // Navigate to Borrowed tab and verify overdue item appears
    await tester.tap(find.byIcon(Icons.handshake_outlined).last);
    await tester.pumpAndSettle();
    expect(find.text('Active (1)'), findsOneWidget);
    expect(find.text('Overdue (1)'), findsOneWidget);

    await tester.runAsync(() async {
      await db.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
  });
}
