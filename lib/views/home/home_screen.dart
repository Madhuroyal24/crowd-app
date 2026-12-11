import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../models/location_model.dart';
import '../../config/theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const Map<String, String> categoryIcons = {
    'All': '🌐',
    'Bank / ATM': '🏦',
    'Hospital': '🏥',
    'Supermarket': '🛒',
    'Shopping Mall': '🏬',
    'Airport': '✈️',
    'Government Office': '🏛️',
    'Post Office': '📮',
  };

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<LocationProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final favoritesProvider = Provider.of<FavoritesProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: () => context.go('/onboarding'),
          borderRadius: BorderRadius.circular(10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withAlpha(40),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.bolt, color: AppTheme.primaryBlue, size: 20),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'CrowdPulse',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'AI LIVE',
                          style: TextStyle(
                            fontSize: 9,
                            color: AppTheme.crowdLow,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Avoid queues & find best visit times',
                      style: TextStyle(fontSize: 10, color: AppTheme.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          // Near Me GPS Button
          IconButton(
            tooltip: 'Near Me',
            onPressed: locationProvider.isDetectingLocation
                ? null
                : () async {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Detecting your live GPS location...'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                    final ok = await locationProvider.detectLiveLocation(
                      requestPermission: true,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? '📍 Near Me calibrated: ${locationProvider.userAreaLabel ?? "Nearest venues sorted"}'
                                : (locationProvider.locationError ??
                                    'Unable to access GPS location.'),
                          ),
                          backgroundColor:
                              ok ? AppTheme.crowdLow : AppTheme.crowdHigh,
                        ),
                      );
                    }
                  },
            icon: locationProvider.isDetectingLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primaryBlue,
                    ),
                  )
                : const Icon(Icons.near_me_rounded,
                    color: AppTheme.primaryBlue, size: 20),
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded, color: Colors.white70),
            onPressed: () => context.push('/notifications'),
          ),
          IconButton(
            tooltip: authProvider.isAuthenticated ? 'My Profile' : 'Sign In',
            onPressed: () => context.push(
              authProvider.isAuthenticated ? '/profile' : '/auth/login',
            ),
            icon: authProvider.isAuthenticated
                ? CircleAvatar(
                    radius: 14,
                    backgroundColor: AppTheme.primaryBlue.withAlpha(55),
                    child: Text(
                      (authProvider.userModel?.name.isNotEmpty == true
                              ? authProvider.userModel!.name[0]
                              : (authProvider.firebaseUser?.email?.isNotEmpty == true
                                  ? authProvider.firebaseUser!.email![0]
                                  : 'U'))
                          .toUpperCase(),
                      style: const TextStyle(
                        color: AppTheme.primaryBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                : const Icon(Icons.account_circle_outlined,
                    color: Colors.white70, size: 22),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live Area GPS Status Banner
          if (locationProvider.hasLiveCoordinates)
            InkWell(
              onTap: () => locationProvider.detectLiveLocation(requestPermission: true),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.cardDark,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.primaryBlue.withAlpha(70)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.my_location_rounded,
                        size: 14, color: AppTheme.crowdLow),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        locationProvider.userAreaLabel != null
                            ? 'Live GPS: ${locationProvider.userAreaLabel}'
                            : 'GPS Active (${locationProvider.activeLat.toStringAsFixed(3)}, ${locationProvider.activeLng.toStringAsFixed(3)})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Text(
                      'Nearest first',
                      style: TextStyle(
                        color: AppTheme.primaryBlue,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Category Filter Chips
          SizedBox(
            height: 52,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: locationProvider.categories.length,
              itemBuilder: (context, index) {
                final category = locationProvider.categories[index];
                final isSelected = locationProvider.selectedCategory == category;
                final icon = categoryIcons[category] ?? '📍';

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text('$icon $category'),
                    selected: isSelected,
                    selectedColor: AppTheme.primaryBlue.withAlpha(50),
                    backgroundColor: AppTheme.cardDark,
                    side: BorderSide(
                      color: isSelected ? AppTheme.primaryBlue : AppTheme.cardBorder,
                      width: isSelected ? 1.5 : 1,
                    ),
                    checkmarkColor: AppTheme.primaryBlue,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textMuted,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                    onSelected: (_) => locationProvider.setCategory(category),
                  ),
                );
              },
            ),
          ),

          // Location Cards List with Pull-to-Refresh
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => locationProvider.refresh(),
              color: AppTheme.primaryBlue,
              backgroundColor: AppTheme.cardDark,
              child: locationProvider.isLoading && locationProvider.locations.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryBlue))
                  : locationProvider.locations.isEmpty
                      ? _buildEmptyState(context)
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: locationProvider.locations.length,
                          itemBuilder: (context, index) {
                            final location = locationProvider.locations[index];
                            final distance = locationProvider.calculateDistanceInKm(
                              location.latitude,
                              location.longitude,
                            );
                            final isFav = favoritesProvider.isFavorite(location.id);

                            return LocationCard(
                              location: location,
                              distanceInKm: distance,
                              isFavorite: isFav,
                              onFavoriteToggle: () {
                                final uid = authProvider.isAuthenticated
                                    ? authProvider.firebaseUser!.uid
                                    : 'guest';
                                favoritesProvider.toggleFavorite(uid, location.id);
                              },
                              onTap: () => context.push('/location/${location.id}'),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.location_off_outlined, size: 64, color: AppTheme.textMuted),
          SizedBox(height: 16),
          Text('No venues found in this category.', style: TextStyle(fontSize: 16, color: Colors.white70)),
          SizedBox(height: 8),
          Text('Try selecting "All" or pull down to refresh.', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
        ],
      ),
    );
  }
}

class LocationCard extends StatelessWidget {
  final LocationModel location;
  final double distanceInKm;
  final bool isFavorite;
  final VoidCallback onFavoriteToggle;
  final VoidCallback onTap;

  const LocationCard({
    super.key,
    required this.location,
    required this.distanceInKm,
    required this.isFavorite,
    required this.onFavoriteToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final crowdColor = AppTheme.getCrowdColor(location.currentCrowdLevel.label);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Name, Category, Favorite
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          location.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryBlue.withAlpha(30),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                location.category,
                                style: const TextStyle(color: AppTheme.primaryBlue, fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '📍 ${location.address}',
                                style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.redAccent : AppTheme.textMuted,
                      size: 22,
                    ),
                    onPressed: onFavoriteToggle,
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Crowd Status & Wait Time Wrap
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Live Crowd Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: crowdColor.withAlpha(35),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: crowdColor.withAlpha(120), width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: crowdColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${location.currentCrowdLevel.label} Crowd',
                          style: TextStyle(
                            color: crowdColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Wait Time Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppTheme.bgDark,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined, size: 14, color: AppTheme.primaryBlue),
                        const SizedBox(width: 4),
                        Text(
                          '${location.estimatedWaitTime} min wait',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),

                  // Distance
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppTheme.bgDark.withAlpha(120),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.near_me_outlined, size: 12, color: AppTheme.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          '$distanceInKm km away',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Recommended Best Time to Visit Banner
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.crowdLow.withAlpha(25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.crowdLow.withAlpha(70)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stars_rounded, size: 18, color: AppTheme.crowdLow),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'BEST TIME TO VISIT',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.crowdLow,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            '${location.bestTimeToVisit} (Only ~${location.bestTimeWaitTime} min wait)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 18, color: AppTheme.textMuted),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Bottom Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: AppTheme.cardDark,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        builder: (_) => Padding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.of(context).viewInsets.bottom,
                          ),
                          child: _QuickReportSheet(location: location),
                        ),
                      );
                    },
                    icon: const Icon(Icons.campaign_outlined, size: 14, color: AppTheme.primaryBlue),
                    label: const Text('Report Queue', style: TextStyle(fontSize: 11, color: AppTheme.primaryBlue)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      side: const BorderSide(color: AppTheme.primaryBlue, width: 1),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: onTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('View Details', style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickReportSheet extends StatefulWidget {
  final LocationModel location;
  const _QuickReportSheet({required this.location});

  @override
  State<_QuickReportSheet> createState() => _QuickReportSheetState();
}

class _QuickReportSheetState extends State<_QuickReportSheet> {
  CrowdLevel _selected = CrowdLevel.moderate;
  double _wait = 15;
  final _commentController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<LocationProvider>(context, listen: false);

    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Report Queue: ${widget.location.name}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(icon: const Icon(Icons.close, color: AppTheme.textMuted), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Select Current Crowd Level:', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: CrowdLevel.values.map((lvl) {
              final isSel = _selected == lvl;
              final col = AppTheme.getCrowdColor(lvl.label);
              final displayLabel = lvl.label == 'Moderate' ? 'Mod' : (lvl.label == 'Very High' ? 'V.High' : lvl.label);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.0),
                  child: ChoiceChip(
                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                    showCheckmark: false,
                    label: Center(
                      child: Text(
                        displayLabel,
                        style: TextStyle(
                          color: isSel ? Colors.white : AppTheme.textMuted,
                          fontSize: 11,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                    selected: isSel,
                    selectedColor: col.withAlpha(200),
                    backgroundColor: AppTheme.bgDark,
                    side: BorderSide(color: isSel ? col : AppTheme.cardBorder),
                    onSelected: (_) => setState(() => _selected = lvl),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text('Estimated Wait Time: ${_wait.round()} minutes', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          Slider(
            value: _wait,
            min: 1,
            max: 90,
            divisions: 89,
            activeColor: AppTheme.primaryBlue,
            onChanged: (v) => setState(() => _wait = v),
          ),
          TextField(
            controller: _commentController,
            decoration: const InputDecoration(
              hintText: 'Optional notes (e.g. 2 counters open, fast moving)',
              hintStyle: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitting
                  ? null
                  : () async {
                      setState(() => _submitting = true);
                      final success = await locationProvider.submitObservation(
                        venueId: widget.location.id,
                        crowdLevel: _selected,
                        waitTime: _wait.round(),
                        comment: _commentController.text.trim(),
                      );
                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(success ? 'Crowd report recorded and broadcasted!' : 'Report saved locally!'),
                            backgroundColor: AppTheme.crowdLow,
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _submitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Submit Observation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
