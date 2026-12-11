import 'package:flutter/material.dart';
import '../models/aqualeak_telemetry.dart';

class MetricsSection extends StatelessWidget {
  final AquaLeakTelemetry data;

  const MetricsSection({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final bool isLeak = data.status == SystemStatus.leakDetected;
    final bool isEmergency = data.status == SystemStatus.manualEmergency;

    final Color bannerBg = isLeak
        ? const Color(0xFF2A1215)
        : (isEmergency ? const Color(0xFF291D0B) : const Color(0xFF0D241E));
    final Color bannerBorder = isLeak
        ? const Color(0xFFEF4444).withValues(alpha: 0.6)
        : (isEmergency
            ? const Color(0xFFF59E0B).withValues(alpha: 0.6)
            : const Color(0xFF10B981).withValues(alpha: 0.5));
    final Color statusColor = isLeak
        ? const Color(0xFFEF4444)
        : (isEmergency ? const Color(0xFFF59E0B) : const Color(0xFF10B981));

    final Color gatewayColor = data.isGatewayOnline
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);

    final String statusTitle = isLeak
        ? 'ALERTA - Posible Fuga Detectada'
        : (isEmergency
            ? 'EMERGENCIA - Válvula de Alivio Activa'
            : 'SISTEMA NORMAL - Operación Estable');

    return Column(
      children: [
        // Panel 1: Estado General del Sistema
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bannerBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: bannerBorder),
          ),
          child: Row(
            children: [
              Icon(
                isLeak
                    ? Icons.warning_amber_rounded
                    : (isEmergency ? Icons.crisis_alert : Icons.check_circle_outline),
                color: statusColor,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ESP32 Gateway • Act: ${data.lastUpdate}',
                      style: const TextStyle(color: Colors.white60, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: gatewayColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: gatewayColor.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: gatewayColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      data.isGatewayOnline ? 'ONLINE' : 'OFFLINE',
                      style: TextStyle(
                        color: gatewayColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Panel 2: Cuadrícula 2x2 de Métricas Hidráulicas
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.38,
          children: [
            _metricCard(
              title: 'FLUJO ENTRADA',
              value: data.inputFlow.toStringAsFixed(2),
              unit: 'L/min',
              subtitle: 'Aducción principal',
              accentColor: const Color(0xFF3B82F6),
              icon: Icons.south_west,
            ),
            _metricCard(
              title: 'FLUJO SALIDA',
              value: data.outputFlow.toStringAsFixed(2),
              unit: 'L/min',
              subtitle: 'Red de distribución',
              accentColor: isLeak ? const Color(0xFFEF4444) : const Color(0xFF06B6D4),
              icon: Icons.north_east,
            ),
            _metricCard(
              title: 'DIFERENCIA',
              value: data.flowDifference.toStringAsFixed(2),
              unit: 'L/min',
              subtitle: isLeak ? 'Desbalance crítico' : 'Margen estable',
              accentColor: isLeak ? const Color(0xFFEF4444) : const Color(0xFF10B981),
              icon: Icons.compare_arrows,
            ),
            _metricCard(
              title: 'PRESIÓN RED',
              value: data.systemPressure.toStringAsFixed(2),
              unit: 'bar',
              subtitle: 'Sensor en colector',
              accentColor: const Color(0xFFA855F7),
              icon: Icons.speed,
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricCard({
    required String title,
    required String value,
    required String unit,
    required String subtitle,
    required Color accentColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF151E32),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, color: accentColor, size: 16),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white38, fontSize: 10),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}