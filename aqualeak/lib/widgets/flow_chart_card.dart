import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/telemetry_db.dart';

enum ChartTimeRange { live, last24h, last7d }

class FlowChartCard extends StatelessWidget {
  final List<TelemetryRecord> records;
  final ChartTimeRange selectedRange;
  final ValueChanged<ChartTimeRange> onRangeChanged;
  final bool isLeak;

  const FlowChartCard({
    super.key,
    required this.records,
    required this.selectedRange,
    required this.onRangeChanged,
    required this.isLeak,
  });

  @override
  Widget build(BuildContext context) {
    final List<FlSpot> inputSpots = [];
    final List<FlSpot> outputSpots = [];

    for (int i = 0; i < records.length; i++) {
      inputSpots.add(FlSpot(i.toDouble(), records[i].inputFlow));
      outputSpots.add(FlSpot(i.toDouble(), records[i].outputFlow));
    }

    if (inputSpots.isEmpty) {
      inputSpots.add(const FlSpot(0, 0));
      outputSpots.add(const FlSpot(0, 0));
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF151E32),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Encabezado + Selector de Rango (En Vivo / 24h / 7 Días)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.show_chart, color: Color(0xFF3B82F6), size: 18),
                  SizedBox(width: 6),
                  Text(
                    'Historial Hidráulico',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1120),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    _rangeButton('En Vivo', ChartTimeRange.live),
                    _rangeButton('24h', ChartTimeRange.last24h),
                    _rangeButton('7 Días', ChartTimeRange.last7d),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Leyenda y contador de puntos guardados en BD
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _buildLegend('Entrada', const Color(0xFF3B82F6)),
                  const SizedBox(width: 12),
                  _buildLegend(
                    'Salida',
                    isLeak ? const Color(0xFFEF4444) : const Color(0xFF06B6D4),
                  ),
                ],
              ),
              Text(
                '${records.length} lecturas en BD',
                style: const TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Gráfica Lineal con Tooltip de Fecha/Hora
          SizedBox(
            height: 155,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: 25,
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFF0F172A),
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final int idx = spot.x.toInt();
                        if (idx < 0 || idx >= records.length) return null;
                        final rec = records[idx];
                        final dt = DateTime.fromMillisecondsSinceEpoch(rec.timestamp);
                        final dateStr =
                            '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

                        if (spot.barIndex == 0) {
                          return LineTooltipItem(
                            '$dateStr\nEnt: ${rec.inputFlow.toStringAsFixed(2)} L/m',
                            const TextStyle(
                              color: Color(0xFF60A5FA),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        } else {
                          return LineTooltipItem(
                            'Sal: ${rec.outputFlow.toStringAsFixed(2)} L/m\nPres: ${rec.systemPressure.toStringAsFixed(2)} bar',
                            TextStyle(
                              color: rec.isLeak ? const Color(0xFFF87171) : const Color(0xFF22D3EE),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        }
                      }).toList();
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 5,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.white.withValues(alpha: 0.06),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: (records.length / 4).clamp(1, 50).toDouble(),
                      getTitlesWidget: (value, meta) {
                        final int idx = value.toInt();
                        if (idx < 0 || idx >= records.length) return const SizedBox.shrink();
                        final dt = DateTime.fromMillisecondsSinceEpoch(records[idx].timestamp);
                        final label = selectedRange == ChartTimeRange.last7d
                            ? '${dt.day}/${dt.month}'
                            : '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            label,
                            style: const TextStyle(color: Colors.white38, fontSize: 9),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 5,
                      getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
                        style: const TextStyle(color: Colors.white38, fontSize: 10),
                      ),
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: inputSpots,
                    isCurved: true,
                    color: const Color(0xFF3B82F6),
                    barWidth: 2.2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.12),
                    ),
                  ),
                  LineChartBarData(
                    spots: outputSpots,
                    isCurved: true,
                    color: isLeak ? const Color(0xFFEF4444) : const Color(0xFF06B6D4),
                    barWidth: 2.2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: (isLeak ? const Color(0xFFEF4444) : const Color(0xFF06B6D4))
                          .withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangeButton(String text, ChartTimeRange range) {
    final bool isSelected = selectedRange == range;
    return GestureDetector(
      onTap: () => onRangeChanged(range),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3B82F6) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildLegend(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
      ],
    );
  }
}