import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'preferences_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();
  
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  
  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;
    
    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      requestCriticalPermission: true, // For important notifications
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
    
    // Request permissions explicitly for iOS
    await _requestPermissions();
    
    _isInitialized = true;
  }
  
  Future<void> _requestPermissions() async {
    // iOS permissions
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
          critical: true,
        );
    
    // Android permissions (for Android 13+)
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }
  
  void _onNotificationTapped(NotificationResponse response) {
    // Handle notification tap - could navigate to specific expense
    debugPrint('Notification tapped: ${response.payload}');
  }
  
  /// Like [showExpenseNotification], but a notification that can't be shown
  /// must never look like a failed save.
  Future<void> announceExpense({
    required String title,
    required double amount,
    required String category,
    String? merchant,
  }) async {
    try {
      await showExpenseNotification(
          title: title, amount: amount, category: category, merchant: merchant);
    } catch (e) {
      debugPrint('Could not show the notification: $e');
    }
  }

  /// Show immediate notification for a new expense
  /// Called when expense amount exceeds user's threshold
  /// Set forceShow to true to bypass settings checks (for testing)
  Future<void> showExpenseNotification({
    required String title,
    required double amount,
    required String category,
    String? merchant,
    bool forceShow = false,
  }) async {
    final prefs = PreferencesService();
    final currencySymbol = PreferencesService.getSymbol(prefs.currency);
    
    // Skip checks if force showing (for tests)
    if (!forceShow) {
      // Check if notifications are enabled
      if (!prefs.notificationsEnabled) {
        debugPrint('📵 Notifications disabled');
        return;
      }
      
      // Check if expense exceeds threshold
      final threshold = prefs.billThresholdAmount;
      if (amount < threshold) {
        debugPrint('💰 Expense $amount below threshold $threshold, no notification');
        return;
      }
    }
    
    debugPrint('🔔 Showing expense notification: $title - $currencySymbol$amount');
    
    // Create notification details for both platforms
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'expense_alerts',
      'Expense Alerts',
      channelDescription: 'Notifications for high-value expenses',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      enableVibration: true,
      playSound: true,
      // Show on lock screen
      visibility: NotificationVisibility.public,
    );
    
    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      // Shows even when phone is in silent mode for critical alerts
      interruptionLevel: InterruptionLevel.timeSensitive,
    );
    
    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    
    final body = merchant != null && merchant.isNotEmpty
        ? 'You spent $currencySymbol${amount.toStringAsFixed(0)} at $merchant ($category)'
        : 'You spent $currencySymbol${amount.toStringAsFixed(0)} on $category';
    
    await flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000, // Unique ID
      '💸 $title',
      body,
      notificationDetails,
      payload: 'expense_$title',
    );
  }
  
  /// Show bill reminder notification after configured delay
  /// A reminder that can't be set must never look like a failed save.
  Future<void> scheduleBillReminder({
    required String expenseTitle,
    required double amount,
    required int captureId,
  }) async {
    try {
      await _scheduleBillReminder(
          expenseTitle: expenseTitle, amount: amount, captureId: captureId);
    } catch (e) {
      debugPrint('Could not set the bill reminder: $e');
    }
  }

  Future<void> _scheduleBillReminder({
    required String expenseTitle,
    required double amount,
    required int captureId,
  }) async {
    final prefs = PreferencesService();
    
    if (!prefs.notificationsEnabled) return;
    if (amount < prefs.billThresholdAmount) return;
    
    final delayMinutes = prefs.billReminderDelayMinutes;
    final currencySymbol = PreferencesService.getSymbol(prefs.currency);
    
    debugPrint('📅 Scheduling bill reminder for $expenseTitle in $delayMinutes minutes');
    
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'bill_reminders',
      'Bill Reminders',
      channelDescription: 'Reminders to attach bills to expenses',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
    );
    
    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );
    
    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    
    await flutterLocalNotificationsPlugin.zonedSchedule(
      captureId, // Use capture ID as notification ID
      '📎 Attach Bill',
      'Don\'t forget to attach the bill for "$expenseTitle" ($currencySymbol${amount.toStringAsFixed(0)})',
      tz.TZDateTime.now(tz.local).add(Duration(minutes: delayMinutes)),
      notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'bill_reminder_$captureId',
    );
  }
  
  /// Cancel a scheduled bill reminder
  Future<void> cancelBillReminder(int captureId) async {
    await flutterLocalNotificationsPlugin.cancel(captureId);
  }

  /// Schedule daily expense tracking reminder
  Future<void> scheduleDailyReminder() async {
    final prefs = PreferencesService();
    if (!prefs.notificationsEnabled) return;
    
    await flutterLocalNotificationsPlugin.zonedSchedule(
      0,
      '🎤 Track Your Expenses',
      'Don\'t forget to record your daily spending!',
      _nextInstanceOf8PM(),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder_channel',
          'Daily Reminder',
          channelDescription: 'Reminds you to track expenses daily',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  tz.TZDateTime _nextInstanceOf8PM() {
    // From the phone's own clock: tz.local is UTC unless it is configured.
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, 20);
    if (!next.isAfter(now)) {
      next = DateTime(now.year, now.month, now.day + 1, 20);
    }
    return tz.TZDateTime.from(next, tz.local);
  }

  /// Match the daily reminder to the current setting.
  Future<void> refreshSchedule() async {
    if (PreferencesService().notificationsEnabled) {
      await _requestPermissions();
      await scheduleDailyReminder();
    } else {
      await flutterLocalNotificationsPlugin.cancelAll();
    }
  }

  /// Test notification - for debugging
  Future<void> showTestNotification() async {
    await showExpenseNotification(
      title: 'Test Expense',
      amount: 1000,
      category: 'Test',
      merchant: 'Test Store',
      forceShow: true,
    );
  }
}
