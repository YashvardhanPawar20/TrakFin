import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';
import '../services/preferences_service.dart';
import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final PreferencesService _prefs = PreferencesService();
  final ImagePicker _picker = ImagePicker();
  
  late bool _notificationsEnabled;
  late double _billThreshold;
  late int _reminderDelay;

  @override
  void initState() {
    super.initState();
    _notificationsEnabled = _prefs.notificationsEnabled;
    _billThreshold = _prefs.billThresholdAmount;
    _reminderDelay = _prefs.billReminderDelayMinutes;
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Main Toggle Card
          _buildMainToggleCard(),
          
          const SizedBox(height: 24),
          
          // Notification Settings (only show when enabled)
          if (_notificationsEnabled) ...[
            _buildSectionHeader('Bill Reminder Settings'),
            const SizedBox(height: 12),
            
            // Threshold Amount Card
            _buildSettingsCard(
              icon: Icons.attach_money,
              title: 'Bill Notification Threshold',
              subtitle: 'Get reminded to add bill when expense exceeds',
              child: _buildThresholdPicker(currencySymbol),
            ),
            
            const SizedBox(height: 16),
            
            // Reminder Delay Card
            _buildSettingsCard(
              icon: Icons.timer_outlined,
              title: 'Reminder Delay',
              subtitle: 'Time after adding expense to show reminder',
              child: _buildDelayPicker(),
            ),
            
            const SizedBox(height: 24),
            
            // Info Card
            _buildInfoCard(),
            
            const SizedBox(height: 24),
            
            // Test Notification Button
            _buildTestNotificationButton(),
          ],
        ],
      ),
    );
  }

  Widget _buildMainToggleCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _notificationsEnabled 
              ? [TrakFinTheme.primary.withValues(alpha: 0.2), TrakFinTheme.primary.withValues(alpha: 0.1)]
              : [TrakFinTheme.getSurface(context), TrakFinTheme.getSurface(context)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _notificationsEnabled ? TrakFinTheme.primary : Colors.grey.shade700,
          width: _notificationsEnabled ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _notificationsEnabled 
                  ? TrakFinTheme.primary 
                  : Colors.grey.shade700,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              _notificationsEnabled ? Icons.notifications_active : Icons.notifications_off,
              color: _notificationsEnabled ? Colors.black : Colors.grey.shade400,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notifications',
                  style: TextStyle(
                    color: TrakFinTheme.getTextPrimary(context),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _notificationsEnabled 
                      ? 'Bill reminders are active'
                      : 'Enable to get bill reminders',
                  style: TextStyle(
                    color: TrakFinTheme.getTextSecondary(context),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _notificationsEnabled,
            onChanged: (val) async {
              await _prefs.setNotificationsEnabled(val);
              setState(() => _notificationsEnabled = val);
            },
            activeColor: TrakFinTheme.primary,
            activeTrackColor: TrakFinTheme.primary.withValues(alpha: 0.3),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: TrakFinTheme.primary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSettingsCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade800),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: TrakFinTheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: TrakFinTheme.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: TrakFinTheme.getTextSecondary(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildThresholdPicker(String currencySymbol) {
    final thresholds = [100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0];
    
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: thresholds.map((amount) {
        final isSelected = _billThreshold == amount;
        return GestureDetector(
          onTap: () async {
            await _prefs.setBillThresholdAmount(amount);
            setState(() => _billThreshold = amount);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? TrakFinTheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? TrakFinTheme.primary : Colors.grey.shade600,
              ),
            ),
            child: Text(
              '$currencySymbol${amount.toInt()}',
              style: TextStyle(
                color: isSelected ? Colors.black : TrakFinTheme.getTextPrimary(context),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDelayPicker() {
    final delays = [
      {'value': 1, 'label': '1 min'},
      {'value': 5, 'label': '5 min'},
      {'value': 10, 'label': '10 min'},
      {'value': 30, 'label': '30 min'},
      {'value': 60, 'label': '1 hour'},
    ];
    
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: delays.map((delay) {
        final isSelected = _reminderDelay == delay['value'];
        return GestureDetector(
          onTap: () async {
            await _prefs.setBillReminderDelayMinutes(delay['value'] as int);
            setState(() => _reminderDelay = delay['value'] as int);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? TrakFinTheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? TrakFinTheme.primary : Colors.grey.shade600,
              ),
            ),
            child: Text(
              delay['label'] as String,
              style: TextStyle(
                color: isSelected ? Colors.black : TrakFinTheme.getTextPrimary(context),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInfoCard() {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: Colors.blue.shade300),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How it works',
                  style: TextStyle(
                    color: Colors.blue.shade200,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'When you add an expense above $currencySymbol${_billThreshold.toInt()}, '
                  'you\'ll get a reminder after ${_formatDelay(_reminderDelay)} to attach a bill/receipt.',
                  style: TextStyle(
                    color: Colors.blue.shade100,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDelay(int minutes) {
    if (minutes >= 60) {
      return '${minutes ~/ 60} hour${minutes >= 120 ? 's' : ''}';
    }
    return '$minutes minute${minutes > 1 ? 's' : ''}';
  }

  Widget _buildTestNotificationButton() {
    return Column(
      children: [
        // Immediate Notification Test
        GestureDetector(
          onTap: () async {
            final notificationService = NotificationService();
            await notificationService.showExpenseNotification(
              title: 'Test Expense',
              amount: 1000,
              category: 'Food',
              merchant: 'Test Restaurant',
              forceShow: true,
            );
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Test notification sent! Check your notification center.'),
                  backgroundColor: Colors.green.shade700,
                ),
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: TrakFinTheme.getSurface(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TrakFinTheme.primary.withValues(alpha: 0.5)),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.notifications_active, color: TrakFinTheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Test Push Notification',
                  style: TextStyle(
                    color: TrakFinTheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 12),
        
        // Bill Reminder Dialog Test  
        GestureDetector(
          onTap: _showBillReminderDialog,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: TrakFinTheme.getSurface(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.receipt_long, color: Colors.orange),
                const SizedBox(width: 8),
                Text(
                  'Preview Bill Reminder Dialog',
                  style: TextStyle(
                    color: Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showBillReminderDialog() {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.receipt_long, color: Colors.orange),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Add Bill?',
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You added an expense of ${currencySymbol}500.',
              style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
            ),
            const SizedBox(height: 8),
            Text(
              'Would you like to attach a bill or receipt?',
              style: TextStyle(color: TrakFinTheme.getTextSecondary(context), fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Skip',
              style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _showBillUploadOptions();
            },
            style: FilledButton.styleFrom(
              backgroundColor: TrakFinTheme.primary,
              foregroundColor: Colors.black,
            ),
            child: const Text('Add Bill'),
          ),
        ],
      ),
    );
  }

  void _showBillUploadOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Upload Bill',
                style: TextStyle(
                  color: TrakFinTheme.getTextPrimary(context),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  // Camera Option
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        Navigator.pop(context);
                        final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
                        if (photo != null) {
                          _showSuccessMessage('Bill captured successfully!');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        decoration: BoxDecoration(
                          color: TrakFinTheme.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: TrakFinTheme.primary.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.camera_alt,
                              color: TrakFinTheme.primary,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Camera',
                              style: TextStyle(
                                color: TrakFinTheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Take photo now',
                              style: TextStyle(
                                color: TrakFinTheme.getTextSecondary(context),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Gallery Option
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        Navigator.pop(context);
                        final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
                        if (image != null) {
                          _showSuccessMessage('Bill uploaded successfully!');
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        decoration: BoxDecoration(
                          color: Colors.purple.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.photo_library,
                              color: Colors.purple.shade300,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Gallery',
                              style: TextStyle(
                                color: Colors.purple.shade300,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Choose from device',
                              style: TextStyle(
                                color: TrakFinTheme.getTextSecondary(context),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text(message),
          ],
        ),
        backgroundColor: Colors.green.shade700,
      ),
    );
  }
}
