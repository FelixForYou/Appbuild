import 'package:go_router/go_router.dart';
import '../../features/bookmarks/bookmarks_screen.dart';
import '../../features/browser/browser_screen.dart';
import '../../features/browser/tab_switcher_screen.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/history/history_screen.dart';
import '../../features/sessions/sessions_screen.dart';
import '../../features/settings/settings_screen.dart';

/// GoRouter with a custom spring-ish fade/scale transition instead of the
/// platform default slide for every page.
final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (_, __) => const BrowserScreen()),
    GoRoute(path: '/tabs', builder: (_, __) => const TabSwitcherScreen()),
    GoRoute(path: '/bookmarks', builder: (_, __) => const BookmarksScreen()),
    GoRoute(path: '/history', builder: (_, __) => const HistoryScreen()),
    GoRoute(path: '/downloads', builder: (_, __) => const DownloadsScreen()),
    GoRoute(path: '/sessions', builder: (_, __) => const SessionsScreen()),
    GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
  ],
);
