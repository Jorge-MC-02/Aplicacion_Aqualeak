import 'package:flutter/material.dart';
import '../models/aqualeak_telemetry.dart';

class SecurityAndAiPanel extends StatelessWidget {
  final AquaLeakTelemetry data;

  const SecurityAndAiPanel({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Panel de Seguridad Física y Control RFID
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF151E32),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.shield_outlined, color: Color(0xFF10B981), size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Seguridad Física y RFID',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'CONTROL DE ACCESO',
                      style: TextStyle(fontSize: 9, color: Colors.white70, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildStateRow('Sistema Normal', data.status == SystemStatus.normal, const Color(0xFF10B981)),
              const SizedBox(height: 8),
              _buildStateRow('Fuga Detectada', data.status == SystemStatus.leakDetected, const Color(0xFFEF4444)),
              const SizedBox(height: 8),
              _buildStateRow('Emergencia Manual', data.status == SystemStatus.manualEmergency, const Color(0xFFF59E0B)),
              const SizedBox(height: 14),

              // Lector RFID
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1120),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.contactless, color: Colors.white70, size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Lector RFID de Autorización',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            data.isRfidAuthorized ? 'Tarjeta Autorizada' : 'No Autorizada',
                            style: const TextStyle(
                              color: Color(0xFF10B981),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text(
                          'UID de Última Tarjeta: ',
                          style: TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            data.lastRfidUid,
                            style: const TextStyle(
                              color: Color(0xFF38BDF8),
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // AQUALEAK AI - Motor de Diagnóstico Predictivo
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF151E32),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'AQUALEAK AI – Diagnóstico Predictivo',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      '• MOTOR ACTIVO',
                      style: TextStyle(
                        color: Color(0xFF818CF8),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildAiRow('Balance de Caudales', data.flowBalanceStatus, const Color(0xFF10B981)),
              _buildAiRow('Análisis de Microfugas', data.microLeakStatus, const Color(0xFF06B6D4)),
              _buildAiRow('Estabilidad Operativa', data.operationalStability, const Color(0xFF10B981)),
              _buildAiRow('Mantenimiento Inteligente', data.maintenanceStatus, const Color(0xFF3B82F6)),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Resumen del Comportamiento Hidráulico
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: data.status == SystemStatus.leakDetected
                  ? const Color(0xFFEF4444).withValues(alpha: 0.5)
                  : const Color(0xFF10B981).withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'RESUMEN DEL COMPORTAMIENTO HIDRÁULICO:',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                data.status == SystemStatus.leakDetected
                    ? 'ALERTA DE ESTANQUEIDAD: Discrepancia crítica entre aducción y distribución. Válvula principal cerrada automáticamente.'
                    : data.status == SystemStatus.manualEmergency
                        ? 'PROTOCOLO DE ALIVIO: Válvula de emergencia abierta. Presión de colector en descarga controlada.'
                        : 'OPERACIÓN ÓPTIMA: Invarianza de caudal y presión continua. Rendimiento del 100% en estanqueidad hidráulica.',
                style: TextStyle(
                  color: data.status == SystemStatus.leakDetected
                      ? const Color(0xFFFCA5A5)
                      : const Color(0xFF6EE7B7),
                  fontSize: 12,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStateRow(String label, bool isActive, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.12) : const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isActive ? color.withValues(alpha: 0.5) : Colors.white10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.white : Colors.white54,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              fontSize: 13,
            ),
          ),
          Text(
            isActive ? 'ACTIVO' : 'INACTIVO',
            style: TextStyle(
              color: isActive ? color : Colors.white30,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiRow(String title, String badge, Color badgeColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge,
              style: TextStyle(color: badgeColor, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}