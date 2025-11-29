import 'package:flutter/material.dart';

/// Simple trend marker for a metric card.
enum Trend { up, down, none }

/// Display model for one health metric card.
class HealthMetric {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value; 
  final String unit;
  final String status; 
  final Trend trend;

  HealthMetric({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.unit,
    required this.status,
    this.trend = Trend.none,
  });
}

/// Overview list UI. Purely presentational: it receives data from the parent.
class HealthOverviewContent extends StatelessWidget {
  final List<HealthMetric> metrics;

  // Personal info displayed at the top card
  final String gender;
  final String ageText;     
  final String heightText;  
  final String weightText;  

  // Overall score card
  final String scoreText;   
  final double scoreRatio;  

  const HealthOverviewContent({
    super.key,
    required this.metrics,
    this.gender = '—',
    this.ageText = '—',
    this.heightText = '—',
    this.weightText = '—',
    this.scoreText = '—',
    this.scoreRatio = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        _buildPersonalInfoCard(),
        const SizedBox(height: 16),
        _buildHealthScoreCard(),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.0,
          ),
          itemCount: metrics.length,
          itemBuilder: (context, index) => _buildMetricCard(metrics[index]),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // --- Helpers ---

  Widget _buildMetricCard(HealthMetric metric) {
    Widget trendIcon;
    switch (metric.trend) {
      case Trend.up:
        trendIcon = const Icon(Icons.trending_up, color: Colors.green, size: 24);
        break;
      case Trend.down:
        trendIcon = const Icon(Icons.trending_down, color: Colors.red, size: 24);
        break;
      case Trend.none:
        trendIcon = const SizedBox(width: 24, height: 24);
        break;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: metric.iconColor.withValues(alpha: 0.15),
                child: Icon(metric.icon, color: metric.iconColor, size: 28),
              ),
              trendIcon,
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(metric.title, style: const TextStyle(color: Colors.grey, fontSize: 14)),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(metric.value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
                  const SizedBox(width: 4),
                  Text(metric.unit, style: const TextStyle(color: Colors.grey, fontSize: 14)),
                ],
              ),
              const SizedBox(height: 4),
              Text(metric.status, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Personal Information', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildInfoColumn('Gender', gender, 'Height', heightText),
              _buildInfoColumn('Age', ageText, 'Weight', weightText),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoColumn(String label1, String value1, String label2, String value2) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label1, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        Text(value1, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 12),
        Text(label2, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        Text(value2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }

  Widget _buildHealthScoreCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.favorite_border, color: Colors.green, size: 32),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Health / Score', style: TextStyle(color: Colors.grey)),
                  Text(scoreText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 24)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: scoreRatio.clamp(0, 1),
              minHeight: 10,
              backgroundColor: const Color(0xFFE0E0E0),
              color: Colors.green,
            ),
          ),
          const SizedBox(height: 8),
          const Text('Excellent health metrics', style: TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    );
  }
}
