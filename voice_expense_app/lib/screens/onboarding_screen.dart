import 'package:flutter/material.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;
  
  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  String _selectedCurrency = 'INR'; // Default to INR for Indian users

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              
              // Logo & Title
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: TrakFinTheme.primary.withAlpha(30),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.mic,
                        size: 48,
                        color: TrakFinTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome to TrakFin',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Track expenses with your voice',
                      style: TextStyle(
                        color: TrakFinTheme.getTextSecondary(context),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Currency Selection Header
              Text(
                'Select your currency',
                style: TextStyle(
                  color: TrakFinTheme.getTextPrimary(context),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              
              // Scrollable Currency List
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: TrakFinTheme.getSurface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: TrakFinTheme.primary.withAlpha(50)),
                  ),
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: PreferencesService.currencies.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: Colors.grey.withAlpha(30),
                    ),
                    itemBuilder: (context, index) {
                      final currency = PreferencesService.currencies[index];
                      final isSelected = _selectedCurrency == currency['code'];
                      
                      return ListTile(
                        dense: true,
                        onTap: () {
                          setState(() {
                            _selectedCurrency = currency['code']!;
                          });
                        },
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isSelected 
                                ? TrakFinTheme.primary 
                                : Colors.grey.withAlpha(50),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              currency['symbol']!,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.black : Colors.grey,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          currency['code']!,
                          style: TextStyle(
                            color: TrakFinTheme.getTextPrimary(context),
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          currency['name']!,
                          style: TextStyle(
                            color: TrakFinTheme.getTextSecondary(context),
                            fontSize: 12,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle, color: TrakFinTheme.primary, size: 20)
                            : null,
                      );
                    },
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Continue Button
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final prefs = PreferencesService();
                    await prefs.setCurrency(_selectedCurrency);
                    await prefs.setOnboardingComplete(true);
                    widget.onComplete();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: TrakFinTheme.primary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Get Started',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
