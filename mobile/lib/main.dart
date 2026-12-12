import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'screens/auth/otp_verify.dart';
import 'screens/auth/phone_entry.dart';
import 'screens/calls/active_call.dart';
import 'screens/history/call_history.dart';
import 'screens/home/dialer.dart';
import 'screens/profile/profile.dart';
import 'screens/wallet/topup_card.dart';
import 'screens/wallet/topup_mpesa.dart';
import 'services/api_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient.instance.init();
  runApp(const ProviderScope(child: KonvoApp()));
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) async {
      final loggedIn = await ApiClient.instance.isLoggedIn();
      final onAuthFlow = state.matchedLocation.startsWith('/login');
      if (!loggedIn && !onAuthFlow) return '/login';
      if (loggedIn && onAuthFlow) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const PhoneEntryScreen()),
      GoRoute(
        path: '/login/otp',
        builder: (_, state) =>
            OtpVerifyScreen(phone: state.uri.queryParameters['phone'] ?? ''),
      ),
      GoRoute(path: '/', builder: (_, __) => const DialerScreen()),
      GoRoute(path: '/topup/mpesa', builder: (_, __) => const TopUpMpesaScreen()),
      GoRoute(path: '/topup/card', builder: (_, __) => const TopUpCardScreen()),
      GoRoute(path: '/calls/active', builder: (_, __) => const ActiveCallScreen()),
      GoRoute(path: '/history', builder: (_, __) => const CallHistoryScreen()),
      GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
    ],
  );
});

class KonvoApp extends ConsumerWidget {
  const KonvoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Konvo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0E7C66)),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
