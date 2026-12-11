import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/location_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _pulseController;
  Timer? _debounce;
  String _draftQuery = '';
  List<Map<String, dynamic>> _remotePlaces = [];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onDraftChanged(String val) {
    setState(() => _draftQuery = val);
    _debounce?.cancel();
    final q = val.trim();
    if (q.length < 2) {
      setState(() => _remotePlaces = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 240), () async {
      final locationProvider =
          Provider.of<LocationProvider>(context, listen: false);
      final res = await locationProvider.suggestLocations(q);
      if (!mounted) return;
      final locs = res['locations'];
      setState(() {
        _remotePlaces = locs is List
            ? locs
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .take(3)
                .toList()
            : [];
      });
    });
  }

  void _performHeroSearch(BuildContext context) {
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);
    locationProvider.setCategory('All');
    locationProvider.setSearchQuery(_searchController.text.trim());
    context.go('/?tab=1');
  }

  void _enterApp(BuildContext context, {String category = 'All'}) {
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);
    locationProvider.setSearchQuery('');
    locationProvider.setCategory(category);
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<LocationProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);

    final allVenues = locationProvider.allVenues;
    final totalReports = allVenues.fold<int>(
      0,
      (sum, v) => sum + v.reports.length,
    );

    final List<LocationModel> quickMatches = _draftQuery.trim().isEmpty
        ? const []
        : allVenues.where((v) {
            final q = _draftQuery.toLowerCase().trim();
            return v.name.toLowerCase().contains(q) ||
                v.category.toLowerCase().contains(q) ||
                v.address.toLowerCase().contains(q) ||
                v.city.toLowerCase().contains(q) ||
                v.area.toLowerCase().contains(q);
          }).take(4).toList();

    const quickCategories = [
      ('Bank / ATM', '🏦'),
      ('Hospital', '🏥'),
      ('Supermarket', '🛒'),
      ('Shopping Mall', '🏬'),
      ('Airport', '✈️'),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF060C18),
      body: Stack(
        children: [
          // Subtle Web-Matched Ambient Orbs + Masked Grid Background
          const Positioned.fill(
            child: _HeroGridBackground(),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Brand & Auth Bar matching Web Navbar
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF7C3AED), Color(0xFF3B82F6)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryBlue.withAlpha(80),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.bolt_rounded,
                          color: Color(0xFFF97316),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'CrowdPulse',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              'AI PREDICTION',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!authProvider.isAuthenticated)
                        TextButton(
                          onPressed: () => context.push('/auth/login'),
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(color: AppTheme.cardBorder),
                            ),
                          ),
                          child: const Text(
                            'Sign In',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        )
                      else
                        TextButton.icon(
                          onPressed: () => context.push('/profile'),
                          icon: const Icon(Icons.verified_user_rounded,
                              size: 14, color: AppTheme.crowdLow),
                          label: Text(
                            authProvider.userModel?.name.split(' ').first ??
                                'Account',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white),
                          ),
                        ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => _enterApp(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Get Started',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Center Hero Body
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Live Eyebrow Pill
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xCC0E1524),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withAlpha(28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FadeTransition(
                                opacity: Tween<double>(begin: 0.45, end: 1.0)
                                    .animate(_pulseController),
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: AppTheme.crowdLow,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppTheme.crowdLow.withAlpha(150),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Flexible(
                                child: Text(
                                  'Real-Time Queue & Crowd Intelligence — Powered by AI',
                                  style: TextStyle(
                                    color: Color(0xFFE2E8F0),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 26),

                        // Hero Main Title
                        const Text(
                          'Never Wait in Long\nLines Again.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            height: 1.12,
                            letterSpacing: -1.1,
                          ),
                        ),

                        const SizedBox(height: 4),

                        // Gradient Highlight Title
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFFA78BFA),
                              Color(0xFF60A5FA),
                              Color(0xFF38BDF8),
                            ],
                          ).createShader(bounds),
                          child: const Text(
                            'AI Smart Queue\nPrediction.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 33,
                              fontWeight: FontWeight.w800,
                              height: 1.14,
                              letterSpacing: -0.9,
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Subtitle
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            'Know the exact crowd level, live queue wait times, and the recommended best time to visit — before stepping out. Powered by AI prediction models and real-time community reports.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 13.5,
                              height: 1.55,
                            ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Hero Search Pill Bar matching Screenshot
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xE60E1626),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withAlpha(38),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(110),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                              BoxShadow(
                                color: AppTheme.primaryBlue.withAlpha(24),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(left: 8, right: 6),
                                child: Icon(
                                  Icons.search_rounded,
                                  color: Color(0xFF60A5FA),
                                  size: 20,
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  onChanged: _onDraftChanged,
                                  onSubmitted: (_) =>
                                      _performHeroSearch(context),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText:
                                        'Search bank, hospital, mall, supermarket...',
                                    hintStyle: TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 12.5,
                                    ),
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    isDense: true,
                                    contentPadding:
                                        EdgeInsets.symmetric(vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ElevatedButton(
                                onPressed: () => _performHeroSearch(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2563EB),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: const Text(
                                  'Search Live Crowd',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Real-time Autocomplete Results if user types
                        if (quickMatches.isNotEmpty || _remotePlaces.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.cardDark,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Column(
                              children: [
                                ..._remotePlaces.map((place) {
                                  return InkWell(
                                    onTap: () {
                                      _searchController.text =
                                          place['name']?.toString() ?? _draftQuery;
                                      _performHeroSearch(context);
                                    },
                                    borderRadius: BorderRadius.circular(16),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 11),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.location_on_rounded,
                                            color: AppTheme.primaryBlue,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  place['name']?.toString() ?? '',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  '${place['category'] ?? 'Place'} • ${place['address'] ?? place['city'] ?? ''}',
                                                  style: const TextStyle(
                                                    color: AppTheme.textMuted,
                                                    fontSize: 11,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Text(
                                            'Live Radar',
                                            style: TextStyle(
                                              color: Color(0xFF38BDF8),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                                ...quickMatches.map((venue) {
                                  final crowdColor = AppTheme.getCrowdColor(
                                      venue.currentCrowdLevel.label);
                                  return InkWell(
                                    onTap: () =>
                                        context.push('/location/${venue.id}'),
                                    borderRadius: BorderRadius.circular(16),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 11),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: crowdColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  venue.name,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  '${venue.category} • ${venue.city}',
                                                  style: const TextStyle(
                                                    color: AppTheme.textMuted,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            '${venue.estimatedWaitTime}m wait',
                                            style: TextStyle(
                                              color: crowdColor,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // Quick Category Pills
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: quickCategories.map((entry) {
                            return InkWell(
                              onTap: () =>
                                  _enterApp(context, category: entry.$1),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: const Color(0xB30E1524),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withAlpha(24),
                                  ),
                                ),
                                child: Text(
                                  '${entry.$2} ${entry.$1}',
                                  style: const TextStyle(
                                    color: Color(0xFFCBD5E1),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 28),

                        // Live Backend Stats Cards
                        Row(
                          children: [
                            Expanded(
                              child: _StatCard(
                                value: '${allVenues.length}',
                                label: 'Live Venues',
                                accentColor: const Color(0xFF60A5FA),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: _StatCard(
                                value: 'Live SSE',
                                label: 'Real-Time Sync',
                                accentColor: AppTheme.crowdLow,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _StatCard(
                                value: '$totalReports',
                                label: 'Verified Reports',
                                accentColor: const Color(0xFFA78BFA),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 22),

                        // Primary Enter Feed + Near Me GPS Row
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: locationProvider.isDetectingLocation
                                    ? null
                                    : () async {
                                        final ok = await locationProvider
                                            .detectLiveLocation(
                                                requestPermission: true);
                                        if (context.mounted) {
                                          if (!ok) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  locationProvider
                                                          .locationError ??
                                                      'Could not detect GPS.',
                                                ),
                                                backgroundColor:
                                                    AppTheme.crowdHigh,
                                              ),
                                            );
                                          } else {
                                            _enterApp(context);
                                          }
                                        }
                                      },
                                icon: locationProvider.isDetectingLocation
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppTheme.primaryBlue,
                                        ),
                                      )
                                    : const Icon(Icons.near_me_rounded,
                                        size: 16, color: AppTheme.primaryBlue),
                                label: Text(
                                  locationProvider.isDetectingLocation
                                      ? 'Detecting...'
                                      : 'Near Me (GPS)',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  side: const BorderSide(
                                      color: AppTheme.cardBorder),
                                  backgroundColor: const Color(0xAA0D1829),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _enterApp(context),
                                icon: const Icon(Icons.arrow_forward_rounded,
                                    size: 17),
                                label: const Text(
                                  'Explore Venues',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryBlue,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color accentColor;

  const _StatCard({
    required this.value,
    required this.label,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xB80E1524),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withAlpha(24)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: accentColor,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _HeroGridBackground extends StatelessWidget {
  const _HeroGridBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Top-center blue glow orb
        Positioned(
          top: -90,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF3B82F6).withAlpha(56),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        // Left purple glow orb
        Positioned(
          top: 80,
          left: -120,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF8B5CF6).withAlpha(42),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        // Right subtle emerald glow orb
        Positioned(
          top: 130,
          right: -110,
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF10B981).withAlpha(28),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        // Masked geometric grid overlay
        Positioned.fill(
          child: CustomPaint(
            painter: _GridPainter(),
          ),
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double cellSize = 46;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..strokeWidth = 1
      ..shader = RadialGradient(
        center: const Alignment(0, -0.25),
        radius: 0.85,
        colors: [
          Colors.white.withAlpha(20),
          Colors.white.withAlpha(8),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);

    for (double x = 0; x <= size.width; x += cellSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += cellSize) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
