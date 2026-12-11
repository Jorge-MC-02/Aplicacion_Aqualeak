enum SystemStatus { normal, leakDetected, manualEmergency }

class AquaLeakTelemetry {
  final double inputFlow; // Flujo de entrada (L/min)
  final double outputFlow; // Flujo de salida (L/min)
  final double flowDifference; // Diferencia de flujo (L/min)
  final double systemPressure; // Presión del sistema (bar)
  final bool isGatewayOnline;
  final String lastUpdate;

  // Electroválvulas
  final bool isMainValveOpen;
  final bool isEmergencyValveOpen;

  // Seguridad y RFID
  final SystemStatus status;
  final String lastRfidUid;
  final bool isRfidAuthorized;

  // Diagnóstico Predictivo IA
  final String flowBalanceStatus;
  final String microLeakStatus;
  final String operationalStability;
  final String maintenanceStatus;

  const AquaLeakTelemetry({
    required this.inputFlow,
    required this.outputFlow,
    required this.flowDifference,
    required this.systemPressure,
    required this.isGatewayOnline,
    required this.lastUpdate,
    required this.isMainValveOpen,
    required this.isEmergencyValveOpen,
    required this.status,
    required this.lastRfidUid,
    required this.isRfidAuthorized,
    required this.flowBalanceStatus,
    required this.microLeakStatus,
    required this.operationalStability,
    required this.maintenanceStatus,
  });

  factory AquaLeakTelemetry.initial() {
    return const AquaLeakTelemetry(
      inputFlow: 0.00,
      outputFlow: 0.00,
      flowDifference: 0.00,
      systemPressure: 0.00,
      isGatewayOnline: false,
      lastUpdate: '6:51:41 PM',
      isMainValveOpen: true,
      isEmergencyValveOpen: false,
      status: SystemStatus.normal,
      lastRfidUid: '89:27:CD:E6',
      isRfidAuthorized: true,
      flowBalanceStatus: 'EQUILIBRADO',
      microLeakStatus: 'VIGILANCIA',
      operationalStability: 'ESTABLE',
      maintenanceStatus: 'PREVENTIVO',
    );
  }
}