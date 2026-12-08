import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'services/auth_api.dart';
import 'services/instagram_api.dart';
import 'services/notification_service.dart';
import 'views/brand/my_campaign/home_screen.dart';
import 'views/brand/my_campaign/onboarding_screen.dart';
import 'views/creator/creator_home_screen.dart';
import 'widgets/app_back_icon.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initialize();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

enum _SessionCheck { checking, unavailable }

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _instagramLinkSubscription;
  StreamSubscription<DateTime?>? _sessionSubscription;
  Timer? _sessionTimer;
  DateTime? _sessionExpiry;
  int _sessionRevision = 0;
  int _verificationRevision = 0;
  bool _sessionOpened = false;
  _SessionCheck? _resumeCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionSubscription = AuthApi.sessionEvents.listen(_onSessionChanged);
    unawaited(_checkSession());
    _instagramLinkSubscription = _appLinks.uriLinkStream.listen(
      _handleInstagramCallback,
      onError: (Object _) {},
    );
    unawaited(_checkInitialLink());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_sessionOpened) unawaited(_verifyOnResume());
    }
  }

  void _onSessionChanged(DateTime? expiry) {
    _verificationRevision++;
    _sessionOpened = expiry != null;
    _setSessionExpiry(expiry);
    if (mounted && expiry != null && _resumeCheck != null) {
      setState(() => _resumeCheck = null);
    }
  }

  Future<void> _verifyOnResume() async {
    if (_resumeCheck == _SessionCheck.checking) return;
    final revision = ++_verificationRevision;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _resumeCheck = _SessionCheck.checking);
    try {
      final role = await AuthApi.verifyStoredSessionRole();
      if (!mounted || revision != _verificationRevision) return;
      if (role == null) {
        _setSessionExpiry(null);
        return;
      }
      setState(() => _resumeCheck = null);
    } on Exception {
      if (mounted && revision == _verificationRevision) {
        setState(() => _resumeCheck = _SessionCheck.unavailable);
      }
    }
  }

  Future<void> _checkSession() async {
    final revision = _sessionRevision;
    try {
      final expiry = await AuthApi.activeSessionExpiry();
      if (!mounted || revision != _sessionRevision) return;
      _setSessionExpiry(expiry);
    } on PlatformException {
      if (mounted && revision == _sessionRevision) _setSessionExpiry(null);
    } on MissingPluginException {
      if (mounted && revision == _sessionRevision) _setSessionExpiry(null);
    }
  }

  void _setSessionExpiry(DateTime? expiry) {
    final hadSession = _sessionExpiry != null;
    if (expiry == null && !hadSession) return;
    _sessionExpiry = expiry;
    final revision = ++_sessionRevision;
    _sessionTimer?.cancel();
    if (expiry == null) {
      _sessionOpened = false;
      unawaited(_returnToOnboarding(revision));
      return;
    }
    const interval = Duration(seconds: 30);
    final remaining = expiry.difference(DateTime.now());
    _sessionTimer = Timer(
      remaining < interval ? remaining : interval,
      _checkSession,
    );
  }

  Future<void> _returnToOnboarding(int revision) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _sessionExpiry != null || revision != _sessionRevision) {
      return;
    }
    if (Get.key.currentState == null) return;
    Get.offAll(
      () => const OnboardingScreen(),
      transition: Transition.noTransition,
    );
    if (_resumeCheck != null) setState(() => _resumeCheck = null);
  }

  Future<void> _checkInitialLink() async {
    try {
      final link = await _appLinks.getInitialLink();
      if (link != null && mounted) await _handleInstagramCallback(link);
    } on PlatformException {
      // The app can still open when the platform cannot supply a deep link.
    } on MissingPluginException {
      // App links are unavailable where there is no native implementation.
    }
  }

  Future<void> _handleInstagramCallback(Uri uri) async {
    if (uri.scheme != 'snapii' ||
        !const {'instagram-connected', 'instagram-failed'}.contains(uri.host)) {
      return;
    }
    final token = await AuthApi.readToken();
    if (token == null || !mounted) return;
    if (uri.host == 'instagram-failed') {
      Get.snackbar(
        'Instagram connection failed',
        'Please try connecting Instagram again.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    try {
      final status = await InstagramApi.refreshConnection();
      if (await AuthApi.readToken() != token || !mounted) return;
      Get.snackbar(
        status.connected ? 'Instagram connected' : 'Instagram connection',
        status.connected
            ? 'Your Instagram account is connected.'
            : 'Instagram has not confirmed the connection. Check your profile.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } on ApiException {
      if (mounted) {
        Get.snackbar(
          'Instagram connection',
          'Could not verify the connection. Check your profile to try again.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionSubscription?.cancel();
    _sessionTimer?.cancel();
    _instagramLinkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Snaapii',
      debugShowCheckedModeBanner: false,
      routingCallback: (_) {
        if (_sessionExpiry != null) unawaited(_checkSession());
      },
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Poppins',
        actionIconTheme: ActionIconThemeData(
          backButtonIconBuilder: (_) => const AppBackIcon(),
        ),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6B4EFF)),
      ),
      builder: (_, child) {
        final check = _resumeCheck;
        return Stack(
          fit: StackFit.expand,
          children: [
            Offstage(offstage: check != null, child: child),
            if (check != null)
              _SessionCheckScreen(check: check, onRetry: _verifyOnResume),
          ],
        );
      },
      home: _SessionGate(onVerified: () => _sessionOpened = true),
    );
  }
}

class _SessionGate extends StatefulWidget {
  const _SessionGate({required this.onVerified});

  final VoidCallback onVerified;

  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  int? _roleId;
  _SessionCheck? _check = _SessionCheck.checking;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() => _check = _SessionCheck.checking);
    try {
      final roleId = await AuthApi.verifyStoredSessionRole();
      if (!mounted) return;
      if (roleId != null) {
        widget.onVerified();
        unawaited(NotificationService.registerCurrentToken());
      }
      setState(() {
        _roleId = roleId;
        _check = null;
      });
    } on Exception {
      if (mounted) setState(() => _check = _SessionCheck.unavailable);
    }
  }

  @override
  Widget build(BuildContext context) {
    final check = _check;
    if (check != null) {
      return _SessionCheckScreen(check: check, onRetry: _restoreSession);
    }
    if (_roleId == 2) {
      return const CreatorHomeScreen();
    }
    if (_roleId == 3) {
      return const HomeScreen();
    }
    return const OnboardingScreen();
  }
}

class _SessionCheckScreen extends StatelessWidget {
  const _SessionCheckScreen({required this.check, required this.onRetry});

  final _SessionCheck check;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Center(
        child: check == _SessionCheck.checking
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Could not verify your session. Check your connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: onRetry,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}
