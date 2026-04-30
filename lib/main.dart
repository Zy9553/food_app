import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'database/database.dart';
import 'firebase_options.dart';
import 'repository/food_repository.dart';
import 'repository/firebase_food_repository.dart';
import 'repository/local_food_repository.dart';
import 'screens/add_food_page.dart';
import 'screens/daily_log_page.dart';
import 'screens/food_search_page.dart';
import 'screens/game_map_page.dart';
import 'services/food_search_service.dart';
import 'services/usda_food_api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // .env is optional in MVP. USDA search will be skipped if key is missing.
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppDatabase _db;
  late final FoodRepository _repository;
  late final String _userId;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _db = AppDatabase();
    _userId = _resolveUserId();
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

  String _resolveUserId() {
    final envUserId = (dotenv.env['FOOD_APP_USER_ID'] ?? '').trim();
    if (envUserId.isNotEmpty) {
      return envUserId;
    }

    return 'demo_user';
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
          ? MainTabShell(repository: _repository, userId: _userId)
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

  static const List<String> _titles = ['食物查詢', '個人飲食紀錄', '遊戲地圖'];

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
      const GameMapPage(),
    ];
  }

  void _openGameMapTab() {
    setState(() {
      _selectedIndex = 2;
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
            icon: Icon(Icons.map_outlined),
            label: '遊戲地圖',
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
