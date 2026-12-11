import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/aqualeak_telemetry.dart';

void showControlPanelSheet({
  required BuildContext context,
  required AquaLeakTelemetry telemetry,
  required double maxAllowedFlow,
  required Future<void> Function(double) onSaveAllowedFlow,
  required VoidCallback onSimulateRfidTap,
  String supportEmail = 'jorgemendez080402@gmail.com',
  String supportPhone = '+52 6351173056',
}) {
  double draftMaxFlow = maxAllowedFlow;
  bool isSavingFlow = false;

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
                        Tab(icon: Icon(Icons.security), text: 'RFID / IA'),
                        Tab(icon: Icon(Icons.help_outline), text: 'Ayuda / Info'),
                      ],
                    ),
                    SizedBox(
                      height: 310,
                      child: TabBarView(
                        children: [
                          // PANEL 1: CAUDAL MÁXIMO
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Caudal Máximo: ${draftMaxFlow.toStringAsFixed(1)} L/min',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Alerta automática si el flujo supera este límite.',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                Slider(
                                  value: draftMaxFlow.clamp(5.0, 120.0),
                                  min: 5.0,
                                  max: 120.0,
                                  divisions: 115,
                                  activeColor: Colors.cyanAccent,
                                  onChanged: (val) {
                                    setModalState(() => draftMaxFlow = val);
                                  },
                                ),
                                const Spacer(),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: isSavingFlow
                                        ? null
                                        : () async {
                                            setModalState(() => isSavingFlow = true);
                                            await onSaveAllowedFlow(draftMaxFlow);
                                            if (innerContext.mounted) {
                                              setModalState(() => isSavingFlow = false);
                                              ScaffoldMessenger.of(innerContext).showSnackBar(
                                                const SnackBar(
                                                  content: Text('Umbral de caudal guardado'),
                                                ),
                                              );
                                            }
                                          },
                                    icon: const Icon(Icons.save),
                                    label: Text(isSavingFlow ? 'Guardando...' : 'Guardar Umbral'),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // PANEL 2: SEGURIDAD RFID Y DIAGNÓSTICO IA
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Column(
                              children: [
                                Expanded(
                                  child: ListView(
                                    children: [
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(Icons.nfc, color: Colors.cyanAccent),
                                        title: const Text(
                                          'Última Lectura RFID',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                        subtitle: Text(
                                          'UID: ${telemetry.lastRfidUid} • ${telemetry.isRfidAuthorized ? "Autorizada" : "No autorizada"}',
                                          style: const TextStyle(color: Colors.white70),
                                        ),
                                      ),
                                      const Divider(color: Colors.white12),
                                      ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(Icons.auto_awesome, color: Colors.amberAccent),
                                        title: const Text(
                                          'Diagnóstico del Sistema',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                        subtitle: Text(
                                          'Balance: ${telemetry.flowBalanceStatus}\nFugas: ${telemetry.microLeakStatus}\nEstabilidad: ${telemetry.operationalStability}',
                                          style: const TextStyle(color: Colors.white70),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      onSimulateRfidTap();
                                      setModalState(() {});
                                      ScaffoldMessenger.of(innerContext).showSnackBar(
                                        const SnackBar(
                                          content: Text('Lectura RFID simulada y registrada'),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.nfc),
                                    label: const Text('Simular pasar tarjeta RFID'),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // PANEL 3: AYUDA Y ACERCA DE
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: ListView(
                              children: [
                                const Text(
                                  'Ayuda rápida',
                                  style: TextStyle(
                                    color: Colors.cyanAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  '• Revisa el balance de flujo de entrada y salida en Monitor SCADA.\n'
                                  '• Ajusta el caudal máximo si cambian las condiciones de suministro.\n'
                                  '• Usa Bitácora y RFID para consultar eventos y validaciones.',
                                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                                ),
                                const Divider(color: Colors.white12, height: 22),
                                const Text(
                                  'Acerca de AQUALEAK',
                                  style: TextStyle(
                                    color: Colors.cyanAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.email_outlined, color: Colors.white70),
                                  title: const Text(
                                    'Correo de contacto',
                                    style: TextStyle(color: Colors.white, fontSize: 13),
                                  ),
                                  subtitle: Text(
                                    supportEmail,
                                    style: const TextStyle(color: Colors.white70),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.copy, color: Colors.cyanAccent, size: 18),
                                    onPressed: () {
                                      Clipboard.setData(ClipboardData(text: supportEmail));
                                      ScaffoldMessenger.of(innerContext).showSnackBar(
                                        const SnackBar(content: Text('Correo copiado')),
                                      );
                                    },
                                  ),
                                ),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.phone_outlined, color: Colors.white70),
                                  title: const Text(
                                    'Teléfono de soporte',
                                    style: TextStyle(color: Colors.white, fontSize: 13),
                                  ),
                                  subtitle: Text(
                                    supportPhone,
                                    style: const TextStyle(color: Colors.white70),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.copy, color: Colors.cyanAccent, size: 18),
                                    onPressed: () {
                                      Clipboard.setData(ClipboardData(text: supportPhone));
                                      ScaffoldMessenger.of(innerContext).showSnackBar(
                                        const SnackBar(content: Text('Teléfono copiado')),
                                      );
                                    },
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