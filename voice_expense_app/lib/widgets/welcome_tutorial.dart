import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/preferences_service.dart';

class WelcomeTutorial extends StatefulWidget {
  final VoidCallback onDismiss;
  
  const WelcomeTutorial({super.key, required this.onDismiss});

  @override
  State<WelcomeTutorial> createState() => _WelcomeTutorialState();
}

class _WelcomeTutorialState extends State<WelcomeTutorial> 
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  int _currentFeature = 0;

  final List<Map<String, dynamic>> _features = [
    {
      'icon': Icons.mic,
      'color': Color(0xFF00E5FF),
      'title': 'Voice Recording',
      'description': 'Tap the mic button and speak your expense.\nExample: "Coffee at Starbucks, 250 rupees"',
    },
    {
      'icon': Icons.auto_awesome,
      'color': Color(0xFFFFD700),
      'title': 'AI Processing',
      'description': 'Our AI automatically extracts the amount,\ncategory, and merchant from your voice.',
    },
    {
      'icon': Icons.account_balance_wallet,
      'color': Color(0xFF4CAF50),
      'title': 'Balance Tracking',
      'description': 'Your payment source balance updates\nautomatically when you add expenses.',
    },
    {
      'icon': Icons.cloud_sync,
      'color': Color(0xFF2196F3),
      'title': 'Offline Support',
      'description': 'Works offline! Expenses sync automatically\nwhen you\'re back online.',
    },
    {
      'icon': Icons.receipt_long,
      'color': Color(0xFFFF9800),
      'title': 'Bill Attachments',
      'description': 'Get reminders to attach bills for\nlarge expenses. Never lose a receipt!',
    },
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _nextFeature() {
    if (_currentFeature < _features.length - 1) {
      setState(() {
        _currentFeature++;
      });
    } else {
      _dismiss();
    }
  }

  void _previousFeature() {
    if (_currentFeature > 0) {
      setState(() {
        _currentFeature--;
      });
    }
  }

  void _dismiss() async {
    await _controller.reverse();
    final prefs = PreferencesService();
    await prefs.setWelcomeTutorialShown(true);
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final feature = _features[_currentFeature];
    
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeAnimation.value,
          child: Container(
            color: Colors.black.withOpacity(0.7 * _fadeAnimation.value),
            child: Center(
              child: Transform.scale(
                scale: _scaleAnimation.value,
                child: Container(
                  margin: const EdgeInsets.all(24),
                  constraints: const BoxConstraints(maxWidth: 400),
                  decoration: BoxDecoration(
                    color: TrakFinTheme.getSurface(context),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: TrakFinTheme.primary.withOpacity(0.3),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with gradient
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              (feature['color'] as Color).withOpacity(0.2),
                              Colors.transparent,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                        child: Column(
                          children: [
                            // Welcome Title (only on first page)
                            if (_currentFeature == 0) ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.celebration,
                                    color: TrakFinTheme.primary,
                                    size: 28,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Welcome to TrakFin!',
                                    style: TextStyle(
                                      color: TrakFinTheme.getTextPrimary(context),
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Here\'s how to use the app',
                                style: TextStyle(
                                  color: TrakFinTheme.getTextSecondary(context),
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                            
                            // Feature Icon
                            Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    feature['color'] as Color,
                                    (feature['color'] as Color).withOpacity(0.6),
                                  ],
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: (feature['color'] as Color).withOpacity(0.4),
                                    blurRadius: 20,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: Icon(
                                feature['icon'] as IconData,
                                size: 50,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      // Content
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Column(
                          children: [
                            Text(
                              feature['title'] as String,
                              style: TextStyle(
                                color: TrakFinTheme.getTextPrimary(context),
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              feature['description'] as String,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: TrakFinTheme.getTextSecondary(context),
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                            
                            const SizedBox(height: 24),
                            
                            // Progress Dots
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                _features.length,
                                (index) => Container(
                                  width: index == _currentFeature ? 24 : 8,
                                  height: 8,
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  decoration: BoxDecoration(
                                    color: index == _currentFeature
                                        ? feature['color'] as Color
                                        : Colors.grey.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                            
                            const SizedBox(height: 24),
                            
                            // Navigation Buttons
                            Row(
                              children: [
                                // Back Button
                                if (_currentFeature > 0)
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _previousFeature,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: TrakFinTheme.getTextSecondary(context),
                                        side: BorderSide(
                                          color: Colors.grey.withOpacity(0.3),
                                        ),
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: const Text('Back'),
                                    ),
                                  )
                                else
                                  const Spacer(),
                                
                                const SizedBox(width: 12),
                                
                                // Next/Thank You Button
                                Expanded(
                                  flex: 2,
                                  child: FilledButton(
                                    onPressed: _nextFeature,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: feature['color'] as Color,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: Text(
                                      _currentFeature == _features.length - 1 
                                          ? 'Thank You!' 
                                          : 'Next',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            
                            // Skip Button
                            if (_currentFeature < _features.length - 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: TextButton(
                                  onPressed: _dismiss,
                                  child: Text(
                                    'Skip tutorial',
                                    style: TextStyle(
                                      color: TrakFinTheme.getTextSecondary(context).withOpacity(0.6),
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shows the welcome tutorial overlay
Future<void> showWelcomeTutorial(BuildContext context) {
  return showDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    builder: (context) => WelcomeTutorial(
      onDismiss: () => Navigator.of(context).pop(),
    ),
  );
}
