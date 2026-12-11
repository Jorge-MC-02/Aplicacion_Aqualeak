import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._init();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  DateTime? _lastLeakAlertTime;
  DateTime? _lastNoFlowAlertTime;

  NotificationService._init();

  Future<void> init() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(initSettings);

    // Solicitar permiso explícito en Android 13+ (API 33+)
    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  /// Alerta cuando hay discrepancia de caudales o caída de presión (posible fuga)
  Future<void> showPossibleLeakAlert({
    required double flowDiff,
    required double pressure,
    Duration cooldown = const Duration(seconds: 30),
  }) async {
    await init();

    final now = DateTime.now();
    if (_lastLeakAlertTime != null &&
        now.difference(_lastLeakAlertTime!) < cooldown) {
      return;
    }
    _lastLeakAlertTime = now;

    const androidDetails = AndroidNotificationDetails(
      'aqualeak_critical_channel',
      'Alertas Críticas de Fugas',
      channelDescription: 'Notificaciones urgentes por posible fuga en la red hidráulica',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );

    await _plugin.show(
      101,
      'AQUALEAK: Posible Fuga Detectada',
      'Diferencia de caudal: ${flowDiff.toStringAsFixed(2)} L/min • Presión: ${pressure.toStringAsFixed(2)} bar',
      details,
    );
  }

  /// Alerta cuando no hay nada de flujo en el sistema
  Future<void> showNoFlowAlert({
    required bool isMainValveOpen,
    Duration cooldown = const Duration(seconds: 45),
  }) async {
    await init();

    final now = DateTime.now();
    if (_lastNoFlowAlertTime != null &&
        now.difference(_lastNoFlowAlertTime!) < cooldown) {
      return;
    }
    _lastNoFlowAlertTime = now;

    const androidDetails = AndroidNotificationDetails(
      'aqualeak_flow_channel',
      'Alertas de Caudal / Sin Flujo',
      channelDescription: 'Notificaciones cuando se registra ausencia de flujo en la tubería',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );

    final valveNote = isMainValveOpen
        ? 'Válvula principal abierta sin flujo detectado (revisar suministro o sensor).'
        : 'Sin flujo en la red (válvula principal cerrada o sin aducción).';

    await _plugin.show(
      102,
      'AQUALEAK: Sin Flujo de Agua',
      valveNote,
      details,
    );
  }
}