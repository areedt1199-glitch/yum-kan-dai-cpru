import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';
import 'models/app_user.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_screen.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/notification_service.dart';
import 'theme.dart';
import 'widgets/empty_state.dart';
import 'utils/share_item.dart';

const bool kUseEmulator = bool.fromEnvironment('USE_EMULATOR');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  DeepLink.capture();
  Object? firebaseError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kUseEmulator) {
      await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8085);
    }
  } catch (e) {
    firebaseError = e;
  }
  await NotificationService.init();
  runApp(YumKanDaiApp(firebaseError: firebaseError));
}

class YumKanDaiApp extends StatelessWidget {
  final Object? firebaseError;
  const YumKanDaiApp({super.key, this.firebaseError});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ยืมกันได้',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      locale: const Locale('th', 'TH'),
      supportedLocales: const [Locale('th', 'TH'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final app = AuroraBackground(child: child!);
        if (!kIsWeb) return app;
        // บนจอกว้าง แสดงแอพเป็นกรอบขนาดมือถือกลางจอ
        return ColoredBox(
          color: AppColors.backgroundDeep,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.blue.withValues(alpha: 0.25),
                      blurRadius: 60,
                    ),
                  ],
                ),
                child: app,
              ),
            ),
          ),
        );
      },
      home: firebaseError == null
          ? const AuthGate()
          : SetupRequiredScreen(error: firebaseError!),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.authChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: LoadingView());
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return _ProfileLoader(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class _ProfileLoader extends StatefulWidget {
  final User user;
  const _ProfileLoader({super.key, required this.user});

  @override
  State<_ProfileLoader> createState() => _ProfileLoaderState();
}

class _ProfileLoaderState extends State<_ProfileLoader> {
  late Future<void> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _load() async {
    await AuthService.ensureUserDoc(widget.user);
    await AuthService.syncVerifiedFlag();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: LoadingView());
        }
        if (snap.hasError) {
          return Scaffold(
            body: EmptyState(
              icon: Icons.cloud_off_rounded,
              title: 'โหลดข้อมูลผู้ใช้ไม่สำเร็จ',
              subtitle: '${snap.error}',
              action: FilledButton(
                onPressed: () => setState(() {
                  _future = _load();
                }),
                child: const Text('ลองใหม่'),
              ),
            ),
          );
        }
        return const _BanGate();
      },
    );
  }
}

class SetupRequiredScreen extends StatelessWidget {
  final Object error;
  const SetupRequiredScreen({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    const steps = [
      'สร้างโปรเจกต์ที่ console.firebase.google.com',
      'เปิด Authentication แบบ Email/Password และ Google',
      'สร้าง Firestore Database แล้ววางกฎจากไฟล์ firestore.rules',
      'รันคำสั่ง flutterfire configure แล้วเลือก web (และ android)',
      'รันแอพใหม่อีกครั้ง',
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            const Icon(
              Icons.handshake_rounded,
              size: 64,
              color: AppColors.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'ยืมกันได้',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'ยังเชื่อมต่อ Firebase ไม่ได้ ทำตามขั้นตอนนี้ก่อนใช้งาน',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.primary,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(steps[i]),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _BanGate extends StatefulWidget {
  const _BanGate();

  @override
  State<_BanGate> createState() => _BanGateState();
}

class _BanGateState extends State<_BanGate> {
  late final Stream<AppUser> _me = FirestoreService.userStream(AuthService.uid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser>(
      stream: _me,
      builder: (context, snap) {
        if (snap.data?.banned ?? false) return const BannedScreen();
        return const HomeScreen();
      },
    );
  }
}

class BannedScreen extends StatelessWidget {
  const BannedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyState(
        icon: Icons.block_rounded,
        title: 'บัญชีของคุณถูกระงับการใช้งาน',
        subtitle:
            'ผู้ดูแลระบบระงับบัญชีนี้เนื่องจากมีการรายงานว่าทำผิดกติกาชุมชน '
            'หากคิดว่าเป็นความผิดพลาด กรุณาติดต่อผู้ดูแลระบบ',
        action: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
          onPressed: AuthService.signOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('ออกจากระบบ'),
        ),
      ),
    );
  }
}
