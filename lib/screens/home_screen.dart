import 'package:material_ui/material_ui.dart';

import '../models/home_data.dart';
import '../services/home_demo_data.dart';
import '../services/app_services.dart';
import '../theme/app_colors.dart';
import '../widgets/daily_tip_card.dart';
import '../widgets/eco_points_card.dart';
import '../widgets/environmental_impact_card.dart';
import '../widgets/home_header.dart';
import '../widgets/home_shortcuts.dart';
import '../widgets/home_card.dart';
import '../widgets/ecoquest_navigation_bar.dart';
import 'eco_points_screen.dart';
import 'ecopoints_screen.dart';
import 'recycling_guide_screen.dart';
import 'collection_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.initialIndex = 0});
  final int initialIndex;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _tabs = [
    null,
    HomeModule.ecopoints,
    HomeModule.collection,
    HomeModule.rewards,
    HomeModule.profile,
  ];
  final _scrollController = ScrollController();
  int _selectedIndex = 0;
  bool _isUseful = false;
  bool _showGuide = false;
  AppServices? _services;
  bool _pointsLoading = true;
  String? _pointsError;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex.clamp(0, 4);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_services == services) return;
    _services = services;
    _loadPoints();
  }

  Future<void> _loadPoints() async {
    setState(() {
      _pointsLoading = true;
      _pointsError = null;
    });
    try {
      await _services!.ecoPoints.load();
      if (mounted) setState(() => _pointsLoading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _pointsLoading = false;
          _pointsError = 'No se pudo consultar el saldo local.';
        });
      }
    }
  }

  Widget _pointsCard() => ListenableBuilder(
    listenable: _services!.ecoPoints,
    builder: (context, _) {
      if (_pointsLoading) {
        return const HomeCard(
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (_pointsError != null) {
        return HomeCard(
          child: Column(
            children: [
              Text(_pointsError!),
              TextButton(
                onPressed: _loadPoints,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        );
      }
      return EcoPointsCard(
        summary: _services!.ecoPoints.summary,
        onRewards: () => _openModule(HomeModule.rewards),
      );
    },
  );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _openModule(HomeModule module) {
    if (module == HomeModule.guide) {
      setState(() => _showGuide = true);
      return;
    }
    setState(() {
      _showGuide = false;
      _selectedIndex = _tabs.indexOf(module);
    });
  }

  Widget _dashboard(BuildContext context) {
    const data = HomeDemoData.dashboard;
    return SingleChildScrollView(
      key: const PageStorageKey('home-dashboard'),
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HomeHeader(
                location: data.location,
                onProfile: () => _openModule(HomeModule.profile),
              ),
              const SizedBox(height: 14),
              Text(
                '¡Hola, ${AppScope.of(context).session.user?.name.split(' ').first ?? data.name}! 👋',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 6),
              const Text('Juntos construimos un Cusco más limpio y sostenible'),
              const SizedBox(height: 6),
              const Text(
                'Prototipo · EcoPuntos y datos ambientales demostrativos',
                style: TextStyle(fontSize: 10, color: Color(0xFF67736C)),
              ),
              const SizedBox(height: 12),
              _pointsCard(),
              const SizedBox(height: 16),
              HomeShortcuts(
                shortcuts: HomeDemoData.shortcuts,
                onOpen: _openModule,
              ),
              const SizedBox(height: 14),
              DailyTipCard(
                data: data,
                isUseful: _isUseful,
                onToggleUseful: () => setState(() => _isUseful = !_isUseful),
              ),
              const SizedBox(height: 12),
              const EnvironmentalImpactCard(data: data),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _services!.session,
    builder: (context, _) => PopScope(
      canPop: !_showGuide,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _showGuide) setState(() => _showGuide = false);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: _showGuide
              ? RecyclingGuideScreen(
                  onBack: () => setState(() => _showGuide = false),
                  onProfile: () => _openModule(HomeModule.profile),
                )
              : _selectedIndex == 0
              ? _dashboard(context)
              : _selectedIndex == 1
              ? EcopointsScreen(
                  onProfile: () => _openModule(HomeModule.profile),
                )
              : _selectedIndex == 2
              ? CollectionScreen(
                  onHome: () => setState(() => _selectedIndex = 0),
                  onProfile: () => _openModule(HomeModule.profile),
                )
              : _selectedIndex == 4
              ? ProfileScreen(onHome: () => setState(() => _selectedIndex = 0))
              : EcoPointsScreen(
                  onBack: () => setState(() => _selectedIndex = 0),
                  onProfile: () => _openModule(HomeModule.profile),
                  onEcopoints: () => _openModule(HomeModule.ecopoints),
                ),
        ),
        bottomNavigationBar: EcoQuestNavigationBar(
          selectedIndex: _selectedIndex,
          onSelected: (index) => setState(() {
            _showGuide = false;
            _selectedIndex = index;
          }),
        ),
      ),
    ),
  );
}
