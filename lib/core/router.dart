import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/sign_in_screen.dart';
import '../features/chats/domain/contact.dart';
import '../features/chats/presentation/chat_screen.dart';
import '../features/home/presentation/home_shell.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/presentation/level_screen.dart';
import '../features/profile/presentation/placement_screen.dart';
import '../features/review/presentation/review_screen.dart';
import '../features/scenarios/domain/scenario.dart';
import '../features/scenarios/presentation/scenario_screen.dart';
import 'supabase.dart';

const _onboardingLevel = '/onboarding/level';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(supabaseProvider).auth;
  final refresh = _StreamListenable(auth.onAuthStateChange);
  ref.onDispose(refresh.dispose);
  // Re-run redirects when the profile loads or the level changes.
  ref.listen(profileProvider, (_, _) => refresh.ping());

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = auth.currentSession != null;
      final loc = state.matchedLocation;
      final onAuthPage = loc == '/sign-in';
      if (!signedIn) return onAuthPage ? null : '/sign-in';
      if (onAuthPage) return '/';

      // Signed in: send learners without a level to the level picker first.
      final profile = ref.read(profileProvider);
      if (!profile.hasValue) return null; // still loading (or failed) — don't bounce around
      final needsLevel = profile.value?.level == null;
      if (needsLevel && loc != _onboardingLevel && loc != '/placement') return _onboardingLevel;
      if (!needsLevel && loc == _onboardingLevel) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeShell()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: _onboardingLevel, builder: (_, _) => const LevelScreen(onboarding: true)),
      GoRoute(path: '/level', builder: (_, _) => const LevelScreen()),
      GoRoute(path: '/placement', builder: (_, _) => const PlacementScreen()),
      GoRoute(path: '/review', builder: (_, _) => const ReviewScreen()),
      GoRoute(
        path: '/scenario',
        // The scenario comes from the Escenas list; without it (e.g. a hot restart here) go home.
        redirect: (_, state) => state.extra is Scenario ? null : '/',
        builder: (_, state) => ScenarioScreen(scenario: state.extra! as Scenario),
      ),
      GoRoute(
        path: '/chat/:characterId',
        builder: (_, state) => ChatScreen(
          characterId: state.pathParameters['characterId']!,
          contact: state.extra is Contact ? state.extra! as Contact : null,
        ),
      ),
    ],
  );
});

class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<dynamic> _sub;

  void ping() => notifyListeners();

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
