import 'package:flutter/material.dart';
import '../models/aqualeak_telemetry.dart';

class ValvesPanel extends StatelessWidget {
  final AquaLeakTelemetry data;
  final VoidCallback onToggleMainValve;
  final VoidCallback onToggleEmergencyValve;

  const ValvesPanel({
    super.key,
    required this.data,
    required this.onToggleMainValve,
    required this.onToggleEmergencyValve,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
                  Icon(Icons.settings_input_component, color: Color(0xFF3B82F6), size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Panel de Electroválvulas',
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
                  'SUPERVISIÓN SCADA',
                  style: TextStyle(fontSize: 9, color: Colors.white70, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Válvula Principal
          _buildValveTile(
            title: 'Válvula Principal',
            subtitle: 'Línea de Suministro Directo',
            isOpen: data.isMainValveOpen,
            openLabel: 'ABIERTA - Paso Habilitado',
            closedLabel: 'CERRADA - Suministro Cortado',
            activeColor: const Color(0xFF3B82F6),
            onTap: onToggleMainValve,
          ),
          const SizedBox(height: 10),

          // Válvula de Emergencia
          _buildValveTile(
            title: 'Válvula de Emergencia',
            subtitle: 'Vía de Alivio y Derivación',
            isOpen: data.isEmergencyValveOpen,
            openLabel: 'ABIERTA - Desfogue Activo',
            closedLabel: 'CERRADA - En Reposo',
            activeColor: const Color(0xFFF59E0B),
            onTap: onToggleEmergencyValve,
          ),
          const SizedBox(height: 16),

          // Representación del Circuito Hidráulico
          const Text(
            'REPRESENTACIÓN DEL CIRCUITO HIDRÁULICO',
            style: TextStyle(fontSize: 10, color: Colors.white54, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0B1120),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _buildNode('Entrada (${data.inputFlow.toStringAsFixed(1)} L/m)', true),
                    Expanded(
                      child: Container(
                        height: 3,
                        color: data.isMainValveOpen ? const Color(0xFF3B82F6) : Colors.white24,
                      ),
                    ),
                    _buildNode('V. Principal', data.isMainValveOpen),
                    Expanded(
                      child: Container(
                        height: 3,
                        color: data.isMainValveOpen ? const Color(0xFF3B82F6) : Colors.white24,
                      ),
                    ),
                    _buildNode('Salida (${data.outputFlow.toStringAsFixed(1)} L/m)', data.isMainValveOpen),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const SizedBox(width: 24),
                    Icon(
                      Icons.subdirectory_arrow_right,
                      size: 16,
                      color: data.isEmergencyValveOpen ? const Color(0xFFF59E0B) : Colors.white30,
                    ),
                    const SizedBox(width: 6),
                    _buildNode(
                      'V. Emergencia / Desfogue',
                      data.isEmergencyValveOpen,
                      activeColor: const Color(0xFFF59E0B),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValveTile({
    required String title,
    required String subtitle,
    required bool isOpen,
    required String openLabel,
    required String closedLabel,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isOpen ? activeColor.withValues(alpha: 0.12) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isOpen ? activeColor : Colors.white12,
            width: isOpen ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isOpen ? Icons.toggle_on : Icons.toggle_off,
              color: isOpen ? activeColor : Colors.white38,
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isOpen ? activeColor : Colors.white10,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isOpen ? openLabel : closedLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isOpen ? Colors.white : Colors.white60,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNode(String text, bool isActive, {Color activeColor = const Color(0xFF3B82F6)}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? activeColor.withValues(alpha: 0.2) : Colors.white10,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isActive ? activeColor : Colors.white24),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isActive ? Colors.white : Colors.white54,
        ),
      ),
    );
  }
}