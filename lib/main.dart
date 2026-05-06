import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'database/database.dart';
import 'firebase_options.dart';
import 'repository/food_repository.dart';
import 'repository/firebase_food_repository.dart';
import 'repository/local_food_repository.dart';
import 'screens/add_food_page.dart';
import 'screens/ai_nutrition_coach_page.dart';
import 'screens/daily_log_page.dart';
import 'screens/food_search_page.dart';
import 'screens/game_map_page.dart';
import 'screens/profile_setup_page.dart';
import 'screens/settings_page.dart';
import 'services/food_search_service.dart';
import 'services/usda_food_api_service.dart';
import 'repository/user_profile_repository.dart';
import 'models/user_profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // .env is optional in MVP. USDA search will be skipped if key is missing.
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _configureEmulators();

  runApp(const MyApp());
}

Future<void> _configureEmulators() async {
  if (!kDebugMode) return;

  final hostOverride = dotenv.env['FUNCTIONS_EMULATOR_HOST'];
  const dartDefineHost = String.fromEnvironment('FUNCTIONS_EMULATOR_HOST');
  final host = _pickFirstHost([
    hostOverride,
    dartDefineHost,
    _defaultEmulatorHost(),
  ]);

  FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);

  final firestoreHostOverride = dotenv.env['FIRESTORE_EMULATOR_HOST'];
  const dartDefineFirestoreHost = String.fromEnvironment(
    'FIRESTORE_EMULATOR_HOST',
  );
  final firestoreHost = _pickFirstHost([
    firestoreHostOverride,
    dartDefineFirestoreHost,
    _defaultEmulatorHost(),
  ]);

  FirebaseFirestore.instance.useFirestoreEmulator(firestoreHost, 8080);
}

String _defaultEmulatorHost() {
  if (kIsWeb) return 'localhost';
  if (defaultTargetPlatform == TargetPlatform.android) {
    return '127.0.0.1';
  }
  return 'localhost';
}

String _pickFirstHost(List<String?> candidates) {
  for (final value in candidates) {
    if (value == null) continue;
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return 'localhost';
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppDatabase _db;
  late final FoodRepository _repository;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _db = AppDatabase();
    _initializeAppData();
  }

  Future<void> _initializeAppData() async {
    await _db.seedInitialFoods();

    final localFoodRepository = LocalFoodRepository(_db);
    final firebaseFoodRepository = FirebaseFoodRepository();
    final usdaFoodApiService = UsdaFoodApiService(
      apiKey: dotenv.env['USDA_API_KEY'] ?? '',
    );

    final foodSearchService = FoodSearchService(
      localFoodRepository: localFoodRepository,
      firebaseFoodRepository: firebaseFoodRepository,
      usdaFoodApiService: usdaFoodApiService,
    );

    _repository = FoodRepository(
      foodSearchService: foodSearchService,
      localFoodRepository: localFoodRepository,
      firebaseFoodRepository: firebaseFoodRepository,
    );

    if (!mounted) return;
    setState(() {
      _isReady = true;
    });
  }

  @override
  void dispose() {
    _db.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Food App',
      debugShowCheckedModeBanner: false,
      home: _isReady
          ? _ProfileGate(repository: _repository)
          : const _LoadingPage(),
    );
  }
}

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _ProfileGate extends StatefulWidget {
  final FoodRepository repository;

  const _ProfileGate({required this.repository});

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  final UserProfileRepository _profileRepository = UserProfileRepository();
  int _reloadToken = 0;

  void _reloadProfile() {
    setState(() {
      _reloadToken++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingPage();
        }

        final user = snapshot.data;
        if (user == null) {
          return const _AuthRequiredPage();
        }

        return FutureBuilder<UserProfile?>(
          key: ValueKey(_reloadToken),
          future: _profileRepository.fetchProfile(user.uid),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const _LoadingPage();
            }
            if (profileSnapshot.hasError) {
              return _ProfileErrorPage(onRetry: _reloadProfile);
            }
            if (profileSnapshot.data == null) {
              return ProfileSetupPage(onSaved: _reloadProfile);
            }

            return MainTabShell(repository: widget.repository, userId: user.uid);
          },
        );
      },
    );
  }
}

class _AuthRequiredPage extends StatefulWidget {
  const _AuthRequiredPage();

  @override
  State<_AuthRequiredPage> createState() => _AuthRequiredPageState();
}

class _AuthRequiredPageState extends State<_AuthRequiredPage> {
  bool _isSigningIn = false;
  String? _errorMessage;

  Future<void> _signInAnonymously() async {
    if (_isSigningIn) return;
    setState(() {
      _isSigningIn = true;
      _errorMessage = null;
    });

    try {
      await FirebaseAuth.instance.signInAnonymously();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = StringBuffer('登入失敗 (${error.code})');
      final detail = error.message?.trim();
      if (detail != null && detail.isNotEmpty) {
        message.write('\n$detail');
      }
      setState(() {
        _errorMessage = message.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errorMessage!)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '登入失敗：$error';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errorMessage!)),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _isSigningIn = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('請先登入以使用基本資料設定功能。'),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSigningIn ? null : _signInAnonymously,
                icon: _isSigningIn
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.login),
                label: Text(_isSigningIn ? '登入中...' : '匿名登入'),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileErrorPage extends StatelessWidget {
  final VoidCallback onRetry;

  const _ProfileErrorPage({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('載入使用者資料失敗。'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onRetry,
              child: const Text('重新載入'),
            ),
          ],
        ),
      ),
    );
  }
}

class MainTabShell extends StatefulWidget {
  final FoodRepository repository;
  final String userId;

  const MainTabShell({
    super.key,
    required this.repository,
    required this.userId,
  });

  @override
  State<MainTabShell> createState() => _MainTabShellState();
}

class _MainTabShellState extends State<MainTabShell> {
  int _selectedIndex = 0;

  late final List<Widget> _pages;

  static const List<String> _titles = [
    '食物查詢',
    '個人飲食紀錄',
    'AI 營養師',
    '遊戲地圖',
    '設定',
  ];

  @override
  void initState() {
    super.initState();
    _pages = [
      FoodSearchPage(repository: widget.repository, userId: widget.userId),
      DailyLogPage(
        repository: widget.repository,
        userId: widget.userId,
        onOpenGameMap: _openGameMapTab,
      ),
      const AiNutritionCoachPage(),
      const GameMapPage(),
      const SettingsPage(),
    ];
  }

  void _openGameMapTab() {
    setState(() {
      _selectedIndex = 3;
    });
  }

  Future<void> _openAddFoodPage() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddFoodPage(userId: widget.userId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          if (_selectedIndex == 0)
            IconButton(
              onPressed: _openAddFoodPage,
              icon: const Icon(Icons.photo_camera_outlined),
              tooltip: '拍照辨識',
            ),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: '食物查詢'),
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            label: '飲食紀錄',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            label: 'AI 營養師',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            label: '遊戲地圖',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: '設定',
          ),
        ],
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
      ), 
    );
  }
}
