import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../main.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  
  static Future<void> initialize() async {
    // Request permission
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      criticalAlert: true,
    );
    
    logger.i('Notification permission: ${settings.authorizationStatus}');
    
    // Configure local notifications
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    
    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );
    
    // Configure FCM
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);
    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
    
    // Get FCM token
    final token = await _messaging.getToken();
    logger.i('FCM Token: $token');
    
    // TODO: Send token to backend
  }
  
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    logger.i('Foreground message: ${message.notification?.title}');
    
    // Show local notification
    const androidDetails = AndroidNotificationDetails(
      'alerts_channel',
      'Security Alerts',
      channelDescription: 'Real-time security alerts from Sentinela AI',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );
    
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    
    await _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? 'Alerta de Segurança',
      message.notification?.body ?? 'Nova detecção registrada',
      details,
      payload: message.data.toString(),
    );
  }
  
  static void _handleBackgroundMessage(RemoteMessage message) {
    logger.i('Background message opened: ${message.notification?.title}');
    // TODO: Navigate to alert details
  }
  
  static void _onNotificationTap(NotificationResponse response) {
    logger.i('Notification tapped: ${response.payload}');
    // TODO: Navigate to alert details
  }
}

// Top-level function for background handler
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  logger.i('Background message received: ${message.notification?.title}');
}
