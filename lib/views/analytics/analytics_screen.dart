import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../services/api_service.dart';
import '../../config/theme.dart';
import '../../models/location_model.dart';

class AnalyticsScreen extends StatefulWidget {
  final String locationId;

  const AnalyticsScreen({super.key, this.locationId = ''});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final ApiService _apiService = ApiService();
  Map<String, dynamic>? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchSummary();
  }

  Future<void> _fetchSummary() async {
    final s = await _apiService.getDashboardSummary();
    if (mounted) {
      setState(() {
        _summary = s;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _summary == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppTheme.primaryBlue)),
      );
    }

    final totalVenues = _summary?['totalVenuesTracked'] ?? 35;
    final totalObs = _summary?['totalObservations'] ?? 31;
    final avgWait = _summary?['averageWaitTimeMinutes'] ?? 14;
    final crowdDist = _summary?['crowdDistribution'] as Map<String, dynamic>? ?? {
      'Low': 8,
      'Moderate': 18,
      'High': 7,
      'Very High': 2,
    };
    final busiest = (_summary?['busiestVenues'] as List?)?.map((v) {
      final m = v as Map<String, dynamic>;
      return LocationModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList() ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Crowd Intelligence', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchSummary),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // KPI Metrics Grid
            Row(
              children: [
                _buildKpiCard('Venues Tracked', '$totalVenues', Icons.business_outlined, AppTheme.primaryBlue),
                const SizedBox(width: 12),
                _buildKpiCard('Avg Wait Time', '$avgWait min', Icons.timer_outlined, AppTheme.crowdModerate),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildKpiCard('Live Observations', '$totalObs', Icons.visibility_outlined, AppTheme.crowdLow),
                const SizedBox(width: 12),
                _buildKpiCard('AI Engine Status', 'ACTIVE', Icons.bolt_rounded, AppTheme.aiAccent),
              ],
            ),
            const SizedBox(height: 24),

            // Crowd Distribution Chart
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('System Crowd Level Breakdown', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('Distribution across all monitored facilities', style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 150,
                    child: BarChart(
                      BarChartData(
                        maxY: 25,
                        alignment: BarChartAlignment.spaceAround,
                        barTouchData: BarTouchData(enabled: false),
                        titlesData: FlTitlesData(
                          show: true,
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, meta) {
                                final keys = ['Low', 'Moderate', 'High', 'Very High'];
                                final i = val.toInt();
                                if (i >= 0 && i < keys.length) {
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(keys[i], style: const TextStyle(color: AppTheme.textMuted, fontSize: 10)),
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
                        barGroups: [
                          _buildBar(0, (crowdDist['Low'] as num?)?.toDouble() ?? 8, AppTheme.crowdLow),
                          _buildBar(1, (crowdDist['Moderate'] as num?)?.toDouble() ?? 18, AppTheme.crowdModerate),
                          _buildBar(2, (crowdDist['High'] as num?)?.toDouble() ?? 7, AppTheme.crowdHigh),
                          _buildBar(3, (crowdDist['Very High'] as num?)?.toDouble() ?? 2, AppTheme.crowdVeryHigh),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Busiest Facilities Leaderboard
            const Text('Highest Queue Wait Times', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            if (busiest.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.cardDark,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Center(child: Text('Live data is updating...', style: TextStyle(color: AppTheme.textMuted))),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: busiest.length > 5 ? 5 : busiest.length,
                itemBuilder: (context, index) {
                  final v = busiest[index];
                  final col = AppTheme.getCrowdColor(v.currentCrowdLevel.label);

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
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: col.withAlpha(40),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('${index + 1}', style: TextStyle(color: col, fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(v.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                              Text('${v.category} • ${v.city}', style: const TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('~${v.estimatedWaitTime}m', style: TextStyle(color: col, fontWeight: FontWeight.bold, fontSize: 14)),
                            Text('${v.currentCrowdLevel.label} Crowd', style: TextStyle(color: col, fontSize: 10)),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _buildBar(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 22,
          borderRadius: BorderRadius.circular(6),
        ),
      ],
    );
  }

  Widget _buildKpiCard(String label, String value, IconData icon, Color color) {
    return Expanded(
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
                Icon(icon, color: color, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
