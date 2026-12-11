import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../models/location_model.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/location_provider.dart';
import '../../services/api_service.dart';
import '../../config/theme.dart';

class LocationDetailScreen extends StatefulWidget {
  final String locationId;

  const LocationDetailScreen({super.key, required this.locationId});

  @override
  State<LocationDetailScreen> createState() => _LocationDetailScreenState();
}

class _LocationDetailScreenState extends State<LocationDetailScreen> {
  final ApiService _apiService = ApiService();
  LocationModel? _venue;
  Map<String, dynamic>? _predictionData;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchDetail();
  }

  Future<void> _fetchDetail() async {
    final locationProvider = Provider.of<LocationProvider>(context, listen: false);
    LocationModel? v = await _apiService.getVenue(widget.locationId);
    v ??= locationProvider.getLocationById(widget.locationId);

    final preds = await _apiService.getPredictions(widget.locationId);

    if (mounted) {
      setState(() {
        _venue = v;
        _predictionData = preds;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final favoritesProvider = Provider.of<FavoritesProvider>(context);
    final locationProvider = Provider.of<LocationProvider>(context);
    final location = _venue ?? locationProvider.getLocationById(widget.locationId);

    if (_loading && location == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppTheme.primaryBlue)),
      );
    }

    if (location == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Venue Not Found')),
        body: const Center(
          child: Text('This venue was not found.', style: TextStyle(color: Colors.white70)),
        ),
      );
    }

    final crowdColor = AppTheme.getCrowdColor(location.currentCrowdLevel.label);
    final isFav = favoritesProvider.isFavorite(location.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(location.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Icon(
              isFav ? Icons.favorite : Icons.favorite_border,
              color: isFav ? Colors.redAccent : AppTheme.textMuted,
            ),
            onPressed: () => favoritesProvider.toggleFavorite('guest', location.id),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchDetail,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Venue Header Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue.withAlpha(40),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          location.category,
                          style: const TextStyle(color: AppTheme.primaryBlue, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '🕒 Open: ${location.openHours}',
                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    location.name,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '📍 ${location.address}, ${location.city}',
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Live Crowd & Wait Time Grid
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: crowdColor.withAlpha(25),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: crowdColor.withAlpha(100)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('CURRENT CROWD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(width: 10, height: 10, decoration: BoxDecoration(color: crowdColor, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Text(
                              location.currentCrowdLevel.label,
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crowdColor),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(location.confidence * 100).toInt()}% AI Confidence',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.cardDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('QUEUE WAIT TIME', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted)),
                        const SizedBox(height: 4),
                        Text(
                          '~${location.estimatedWaitTime} min',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.primaryBlue),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          location.note.isNotEmpty ? location.note : 'Live estimate from reports',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Recommended Best Time to Visit Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.crowdLow.withAlpha(20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.crowdLow.withAlpha(80), width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.stars_rounded, color: AppTheme.crowdLow, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'RECOMMENDED BEST TIME TO VISIT',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.crowdLow,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    location.bestTimeToVisit,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Average wait during this window is only ~${location.bestTimeWaitTime} minutes, avoiding peak queues.',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 24-Hour Hourly Crowd Prediction Chart
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.insights_rounded, color: AppTheme.primaryBlue, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Hourly Crowd Predictions',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'AI predicted wait time & occupancy throughout the day',
                    style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 150,
                    child: _buildPredictionChart(location),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Live Community Observations Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Community Observations',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                Text(
                  '${location.reports.length} verified reports',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (location.reports.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.cardDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Center(
                  child: Text(
                    'No community reports submitted today. Be the first to report!',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: location.reports.length > 5 ? 5 : location.reports.length,
                itemBuilder: (context, index) {
                  final rep = location.reports[index];
                  final repColor = AppTheme.getCrowdColor(rep.crowdLevel.label);
                  final timeAgo = DateFormat('h:mm a').format(rep.timestamp);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.cardDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: repColor.withAlpha(30),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: repColor.withAlpha(100)),
                          ),
                          child: Text(
                            rep.crowdLevel.label,
                            style: TextStyle(color: repColor, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${rep.userName} • ~${rep.waitingTime}m wait',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              if (rep.comment.isNotEmpty)
                                Text(
                                  rep.comment,
                                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          timeAgo,
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                        ),
                      ],
                    ),
                  );
                },
              ),

            const SizedBox(height: 24),

            // Submit Observation Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _openReportSheet(context, location),
                icon: const Icon(Icons.campaign_outlined, color: Colors.white),
                label: const Text('Submit Live Observation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBlue,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildPredictionChart(LocationModel location) {
    List<String> hours = ['8 AM', '10 AM', '12 PM', '2 PM', '4 PM', '6 PM', '8 PM'];
    List<double> occupancies = [25.0, 50.0, 85.0, 60.0, 70.0, 95.0, 40.0];

    final timeline = _predictionData?['timeline'] as List<dynamic>?;
    if (timeline != null && timeline.isNotEmpty) {
      hours = [];
      occupancies = [];
      // Pick representative daytime hours: 8, 10, 12, 14, 16, 18, 20
      final targetHours = [8, 10, 12, 14, 16, 18, 20];
      for (final th in targetHours) {
        final slot = timeline.firstWhere(
          (item) => (item['hour'] as num?)?.toInt() == th,
          orElse: () => null,
        );
        if (slot != null) {
          hours.add(slot['label'] ?? '$th:00');
          occupancies.add((slot['occupancy'] as num?)?.toDouble() ?? 30.0);
        }
      }
      if (hours.isEmpty) {
        hours = ['8 AM', '10 AM', '12 PM', '2 PM', '4 PM', '6 PM', '8 PM'];
        occupancies = [25.0, 50.0, 85.0, 60.0, 70.0, 95.0, 40.0];
      }
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 100,
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) {
                final idx = val.toInt();
                if (idx >= 0 && idx < hours.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(hours[idx], style: const TextStyle(color: AppTheme.textMuted, fontSize: 9)),
                  );
                }
                return const SizedBox();
              },
            ),
          ),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(hours.length, (i) {
          final occ = occupancies[i];
          final col = occ > 75 ? AppTheme.crowdHigh : (occ > 45 ? AppTheme.crowdModerate : AppTheme.crowdLow);
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: occ,
                color: col,
                width: 14,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          );
        }),
      ),
    );
  }

  void _openReportSheet(BuildContext context, LocationModel location) {
    final locationProvider = Provider.of<LocationProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        CrowdLevel selectedLevel = CrowdLevel.moderate;
        double wait = 15;
        final commentCtrl = TextEditingController();
        bool isPosting = false;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Report Queue: ${location.name}',
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.close, color: AppTheme.textMuted), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Observed Crowd Level:', style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: CrowdLevel.values.map((lvl) {
                      final sel = selectedLevel == lvl;
                      final col = AppTheme.getCrowdColor(lvl.label);
                      final displayLabel = lvl.label == 'Moderate' ? 'Mod' : (lvl.label == 'Very High' ? 'V.High' : lvl.label);
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ChoiceChip(
                            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                            showCheckmark: false,
                            label: Center(
                              child: Text(
                                displayLabel,
                                style: TextStyle(
                                  color: sel ? Colors.white : AppTheme.textMuted,
                                  fontSize: 11,
                                  fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                            selected: sel,
                            selectedColor: col.withAlpha(200),
                            backgroundColor: AppTheme.bgDark,
                            side: BorderSide(color: sel ? col : AppTheme.cardBorder),
                            onSelected: (_) => setSheetState(() => selectedLevel = lvl),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text('Estimated Wait Time: ${wait.round()} min', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  Slider(
                    value: wait,
                    min: 1,
                    max: 90,
                    divisions: 89,
                    activeColor: AppTheme.primaryBlue,
                    onChanged: (v) => setSheetState(() => wait = v),
                  ),
                  TextField(
                    controller: commentCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Comments (e.g. 3 counters open, fast line)',
                      hintStyle: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isPosting
                          ? null
                          : () async {
                              setSheetState(() => isPosting = true);
                              final ok = await locationProvider.submitObservation(
                                venueId: location.id,
                                crowdLevel: selectedLevel,
                                waitTime: wait.round(),
                                comment: commentCtrl.text.trim(),
                              );
                              if (mounted) {
                                Navigator.pop(ctx);
                                _fetchDetail();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(ok ? 'Observation recorded & synchronized with web network!' : 'Report saved!'),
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
                      child: isPosting
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text('Broadcast Observation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
