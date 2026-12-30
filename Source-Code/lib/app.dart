import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'providers/keykeeper_provider.dart';
import 'screens/borrowed_screen.dart';
import 'screens/home_screen.dart';
import 'screens/locations_screen.dart';
import 'screens/search_screen.dart';

class KeyKeeperApp extends StatefulWidget {
  const KeyKeeperApp({super.key, this.provider});

  final KeyKeeperProvider? provider;

  @override
  State<KeyKeeperApp> createState() => _KeyKeeperAppState();
}

class _KeyKeeperAppState extends State<KeyKeeperApp> {
  late final KeyKeeperProvider _provider;
  int _tabIndex = 0;
  int _borrowedSubTab = 0;

  @override
  void initState() {
    super.initState();
    _provider = widget.provider ?? KeyKeeperProvider();
    if (_provider.isLoading) {
      _provider.initialize();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        return MaterialApp(
          title: 'KeyKeeper',
          debugShowCheckedModeBanner: false,
          themeMode: _provider.themeMode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: _buildShell(),
        );
      },
    );
  }

  Widget _buildShell() {
    if (_provider.isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text('Opening your private KeyKeeper vault...'),
            ],
          ),
        ),
      );
    }

    if (_provider.errorMessage != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Failed to load database:\n${_provider.errorMessage}',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _provider.initialize,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final screens = [
      HomeScreen(
        provider: _provider,
        onNavigateTab: (index, {bool focusOverdue = false}) {
          setState(() {
            _tabIndex = index;
            if (index == 3 && focusOverdue) {
              _borrowedSubTab = 1;
            }
          });
        },
      ),
      LocationsScreen(provider: _provider),
      SearchScreen(provider: _provider),
      BorrowedScreen(
        provider: _provider,
        initialTabIndex: _borrowedSubTab,
      ),
    ];

    final overdueCount = _provider.overdueBorrows.length;

    return Scaffold(
      body: IndexedStack(
        index: _tabIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) {
          setState(() {
            _tabIndex = idx;
            if (idx == 3) _borrowedSubTab = 0;
          });
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.meeting_room_outlined),
            selectedIcon: Icon(Icons.meeting_room),
            label: 'Locations',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: overdueCount > 0,
              label: Text('$overdueCount'),
              child: const Icon(Icons.handshake_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: overdueCount > 0,
              label: Text('$overdueCount'),
              child: const Icon(Icons.handshake),
            ),
            label: 'Borrowed',
          ),
        ],
      ),
    );
  }
}
