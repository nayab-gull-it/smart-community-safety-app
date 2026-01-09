import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({Key? key}) : super(key: key);

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String selectedTimeRange = 'Week';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final hintColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Safety Analytics',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF2196F3),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // Time Range Selector
          PopupMenuButton<String>(
            icon: const Icon(Icons.calendar_today, color: Colors.white),
            onSelected: (value) {
              setState(() => selectedTimeRange = value);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'Today', child: Text('Today')),
              const PopupMenuItem(value: 'Week', child: Text('This Week')),
              const PopupMenuItem(value: 'Month', child: Text('This Month')),
              const PopupMenuItem(value: 'Year', child: Text('This Year')),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Time Range Header
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2196F3).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF2196F3).withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.bar_chart, color: const Color(0xFF2196F3)),
                    const SizedBox(width: 8),
                    Text(
                      'Showing data for: $selectedTimeRange',
                      style: TextStyle(
                        color: const Color(0xFF2196F3),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // OVERVIEW STATS
              Text(
                '📊 Overview',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 16),

              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('incidents').snapshots(),
                builder: (context, incidentSnapshot) {
                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('sos_alerts').snapshots(),
                    builder: (context, sosSnapshot) {
                      if (!incidentSnapshot.hasData || !sosSnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final incidents = incidentSnapshot.data!.docs;
                      final sosAlerts = sosSnapshot.data!.docs;

                      // Filter by time range
                      final now = DateTime.now();
                      DateTime startDate;

                      switch (selectedTimeRange) {
                        case 'Today':
                          startDate = DateTime(now.year, now.month, now.day);
                          break;
                        case 'Week':
                          startDate = now.subtract(const Duration(days: 7));
                          break;
                        case 'Month':
                          startDate = DateTime(now.year, now.month, 1);
                          break;
                        case 'Year':
                          startDate = DateTime(now.year, 1, 1);
                          break;
                        default:
                          startDate = now.subtract(const Duration(days: 7));
                      }

                      final filteredIncidents = incidents.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final timestamp = data['created_at'] as Timestamp?;
                        if (timestamp == null) return false;
                        return timestamp.toDate().isAfter(startDate);
                      }).toList();

                      final filteredSOS = sosAlerts.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final timestamp = data['timestamp'] as Timestamp?;
                        if (timestamp == null) return false;
                        return timestamp.toDate().isAfter(startDate);
                      }).toList();

                      // Count by severity
                      int highCount = 0, mediumCount = 0, lowCount = 0;
                      for (var doc in filteredIncidents) {
                        final data = doc.data() as Map<String, dynamic>;
                        final severity = data['severity'] ?? 'Low';
                        if (severity == 'High') highCount++;
                        else if (severity == 'Medium') mediumCount++;
                        else lowCount++;
                      }

                      // Count by category
                      Map<String, int> categoryCount = {};
                      for (var doc in filteredIncidents) {
                        final data = doc.data() as Map<String, dynamic>;
                        final category = data['category'] ?? 'Other';
                        categoryCount[category] = (categoryCount[category] ?? 0) + 1;
                      }

                      return Column(
                        children: [
                          // Overview Cards
                          Row(
                            children: [
                              _buildStatCard(
                                'Total Incidents',
                                filteredIncidents.length.toString(),
                                Icons.warning_amber,
                                Colors.orange,
                                cardColor,
                                textColor,
                              ),
                              const SizedBox(width: 12),
                              _buildStatCard(
                                'SOS Alerts',
                                filteredSOS.length.toString(),
                                Icons.emergency,
                                Colors.red,
                                cardColor,
                                textColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildStatCard(
                                'High Priority',
                                highCount.toString(),
                                Icons.error,
                                Colors.red,
                                cardColor,
                                textColor,
                              ),
                              const SizedBox(width: 12),
                              _buildStatCard(
                                'Medium Priority',
                                mediumCount.toString(),
                                Icons.error_outline,
                                Colors.orange,
                                cardColor,
                                textColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),

                          // SEVERITY DISTRIBUTION CHART
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.06),
                                  blurRadius: 8,
                                )
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.pie_chart, color: textColor, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Incidents by Severity',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  height: 200,
                                  child: Row(
                                    children: [
                                      // Pie Chart
                                      Expanded(
                                        flex: 2,
                                        child: PieChart(
                                          PieChartData(
                                            sectionsSpace: 2,
                                            centerSpaceRadius: 50,
                                            sections: [
                                              PieChartSectionData(
                                                value: highCount.toDouble(),
                                                title: '$highCount',
                                                color: Colors.red,
                                                radius: 50,
                                                titleStyle: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              PieChartSectionData(
                                                value: mediumCount.toDouble(),
                                                title: '$mediumCount',
                                                color: Colors.orange,
                                                radius: 50,
                                                titleStyle: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              PieChartSectionData(
                                                value: lowCount.toDouble(),
                                                title: '$lowCount',
                                                color: Colors.green,
                                                radius: 50,
                                                titleStyle: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 20),
                                      // Legend
                                      Expanded(
                                        flex: 1,
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            _buildLegendItem('High', Colors.red, highCount),
                                            const SizedBox(height: 12),
                                            _buildLegendItem('Medium', Colors.orange, mediumCount),
                                            const SizedBox(height: 12),
                                            _buildLegendItem('Low', Colors.green, lowCount),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // CATEGORY BREAKDOWN
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.06),
                                  blurRadius: 8,
                                )
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.category, color: textColor, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Incidents by Category',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                if (categoryCount.isEmpty)
                                  Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Text(
                                        'No data available',
                                        style: TextStyle(color: hintColor),
                                      ),
                                    ),
                                  )
                                else
                                  ...categoryCount.entries.map((entry) {
                                    final total = filteredIncidents.length;
                                    final percentage = total > 0
                                        ? (entry.value / total * 100).toStringAsFixed(1)
                                        : '0.0';

                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                entry.key,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: textColor,
                                                ),
                                              ),
                                              Text(
                                                '${entry.value} ($percentage%)',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: hintColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: LinearProgressIndicator(
                                              value: total > 0 ? entry.value / total : 0,
                                              backgroundColor: Colors.grey[200],
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                _getCategoryColor(entry.key),
                                              ),
                                              minHeight: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // TREND CHART (Last 7 Days)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.06),
                                  blurRadius: 8,
                                )
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.trending_up, color: textColor, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      '7-Day Trend',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  height: 200,
                                  child: _build7DayChart(incidents, textColor, hintColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
      String title,
      String value,
      IconData icon,
      Color color,
      Color cardColor,
      Color textColor,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
            )
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color, int count) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '$label ($count)',
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    );
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'theft':
      case 'robbery':
        return Colors.red;
      case 'accident':
      case 'traffic':
        return Colors.orange;
      case 'fire':
        return Colors.deepOrange;
      case 'medical':
        return Colors.purple;
      case 'suspicious':
        return Colors.amber;
      case 'sos emergency':
        return Colors.red[900]!;
      default:
        return Colors.blue;
    }
  }

  Widget _build7DayChart(List<QueryDocumentSnapshot> incidents, Color textColor, Color? hintColor) {
    // Group incidents by day
    Map<int, int> dailyCounts = {};
    final now = DateTime.now();

    for (int i = 6; i >= 0; i--) {
      dailyCounts[i] = 0;
    }

    for (var doc in incidents) {
      final data = doc.data() as Map<String, dynamic>;
      final timestamp = data['created_at'] as Timestamp?;
      if (timestamp != null) {
        final date = timestamp.toDate();
        final diff = now.difference(date).inDays;
        if (diff >= 0 && diff < 7) {
          dailyCounts[6 - diff] = (dailyCounts[6 - diff] ?? 0) + 1;
        }
      }
    }

    final maxCount = dailyCounts.values.isEmpty
        ? 10
        : dailyCounts.values.reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: (maxCount + 2).toDouble(),
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final daysAgo = 6 - value.toInt();
                final date = now.subtract(Duration(days: daysAgo));
                final day = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][date.weekday % 7];
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    day,
                    style: TextStyle(fontSize: 11, color: hintColor),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: TextStyle(fontSize: 11, color: hintColor),
                );
              },
            ),
          ),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.2),
              strokeWidth: 1,
            );
          },
        ),
        borderData: FlBorderData(show: false),
        barGroups: dailyCounts.entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value.toDouble(),
                color: const Color(0xFF2196F3),
                width: 16,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(6),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}