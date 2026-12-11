import 'package:flutter/material.dart';

void showAqualeakControlPanel({
  required BuildContext context,
  required double maxFlowRate,
  required ValueChanged<double> onMaxFlowChanged,
  required bool mainValveOpen,
  required bool emergencyValveOpen,
  required ValueChanged<bool> onToggleMainValve,
  required ValueChanged<bool> onToggleEmergencyValve,
  String? rfidStatus,
  String? aiDiagnosis,
  VoidCallback? onRunAiDiagnosis,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF0F172A),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (innerContext, setModalState) {
          return DefaultTabController(
            length: 3,
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  bottom: MediaQuery.of(innerContext).viewInsets.bottom + 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Control y Configuración SCADA',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const TabBar(
                      isScrollable: false,
                      labelColor: Colors.cyanAccent,
                      unselectedLabelColor: Colors.white60,
                      indicatorColor: Colors.cyanAccent,
                      tabs: [
                        Tab(icon: Icon(Icons.speed), text: 'Caudal'),
                        Tab(icon: Icon(Icons.tune), text: 'Válvulas'),
                        Tab(icon: Icon(Icons.security), text: 'RFID / IA'),
                      ],
                    ),
                    SizedBox(
                      height: 290,
                      child: TabBarView(
                        children: [
                          // PANEL 1: CAUDAL MÁXIMO PERMITIDO
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Caudal Máximo Permitido: ${maxFlowRate.toStringAsFixed(1)} L/min',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Se disparará alerta si el flujo supera este umbral.',
                                  style: TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                Slider(
                                  value: maxFlowRate,
                                  min: 5,
                                  max: 120,
                                  divisions: 115,
                                  activeColor: Colors.cyanAccent,
                                  onChanged: (val) {
                                    setModalState(() => maxFlowRate = val);
                                    onMaxFlowChanged(val);
                                  },
                                ),
                              ],
                            ),
                          ),

                          // PANEL 2: ELECTROVÁLVULAS
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Column(
                              children: [
                                SwitchListTile(
                                  title: const Text(
                                    'Electroválvula Principal',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    mainValveOpen ? 'Abierta' : 'Cerrada',
                                    style: TextStyle(
                                      color: mainValveOpen ? Colors.greenAccent : Colors.orangeAccent,
                                    ),
                                  ),
                                  value: mainValveOpen,
                                  onChanged: (val) {
                                    setModalState(() => mainValveOpen = val);
                                    onToggleMainValve(val);
                                  },
                                ),
                                const Divider(color: Colors.white12),
                                SwitchListTile(
                                  title: const Text(
                                    'Electroválvula de Emergencia',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    emergencyValveOpen ? 'Activada / Abierta' : 'En reposo / Cerrada',
                                    style: TextStyle(
                                      color: emergencyValveOpen ? Colors.redAccent : Colors.white70,
                                    ),
                                  ),
                                  value: emergencyValveOpen,
                                  onChanged: (val) {
                                    setModalState(() => emergencyValveOpen = val);
                                    onToggleEmergencyValve(val);
                                  },
                                ),
                              ],
                            ),
                          ),

                          // PANEL 3: SEGURIDAD RFID Y DIAGNÓSTICO IA
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.nfc, color: Colors.cyanAccent),
                                  title: const Text(
                                    'Estado Seguridad RFID',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    rfidStatus ?? 'Sin lectura reciente de tarjeta/llavero',
                                    style: const TextStyle(color: Colors.white70),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Diagnóstico IA',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Expanded(
                                  child: SingleChildScrollView(
                                    child: Text(
                                      aiDiagnosis ?? 'Sistema estable sin anomalías detectadas.',
                                      style: const TextStyle(color: Colors.white70),
                                    ),
                                  ),
                                ),
                                if (onRunAiDiagnosis != null)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: ElevatedButton.icon(
                                      onPressed: onRunAiDiagnosis,
                                      icon: const Icon(Icons.auto_awesome, size: 18),
                                      label: const Text('Analizar ahora'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}