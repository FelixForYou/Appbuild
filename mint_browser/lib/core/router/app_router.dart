import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/bookmarks/bookmarks_screen.dart';
import '../../features/browser/browser_screen.dart';
import '../../features/browser/tab_switcher_screen.dart';
import '../../features/downloads/downloads_screen.dart';
import '../../features/history/history_screen.dart';
import '../../features/sessions/sessions_screen.dart';
import '../../features/settings/settings_screen.dart';

/// Fade + small upward slide + subtle scale. GPU-cheap (opacity/transform
/// only), noticeably smoother than the default platform transition.
CustomTransitionPage<void> _page(GoRouterState s, Widget child) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (context, animation, secondary, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeIn);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.035), end: Offset.zero).animate(curved),
            child: ScaleTransition(scale: Tween(begin: 0.985, end: 1.0).animate(curved), child: child),
          ),
        );
      },
    );

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (_, __) => const BrowserScreen()),
    GoRoute(path: '/tabs', pageBuilder: (_, s) => _page(s, const TabSwitcherScreen())),
    GoRoute(path: '/bookmarks', pageBuilder: (_, s) => _page(s, const BookmarksScreen())),
    GoRoute(path: '/history', pageBuilder: (_, s) => _page(s, const HistoryScreen())),
    GoRoute(path: '/downloads', pageBuilder: (_, s) => _page(s, const DownloadsScreen())),
    GoRoute(path: '/sessions', pageBuilder: (_, s) => _page(s, const SessionsScreen())),
    GoRoute(path: '/settings', pageBuilder: (_, s) => _page(s, const SettingsScreen())),
  ],
);
