import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../auth_service.dart';

class AuthScreen extends StatelessWidget {
  final VoidCallback? onBypass;
  const AuthScreen({super.key, this.onBypass});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.mic, size: 80, color: TrakFinTheme.primary),
            const SizedBox(height: 20),
            Text(
              "TrakFin",
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: TrakFinTheme.getTextPrimary(context),
                fontWeight: FontWeight.bold,
                fontSize: 40,
              ),
            ),
            const SizedBox(height: 48),
            ElevatedButton.icon(
              icon: const Icon(Icons.login),
              label: const Text("Sign in with Google"),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                backgroundColor: TrakFinTheme.primary,
                foregroundColor: Colors.black,
              ),
              onPressed: () async {
                 final auth = AuthService();
                 await auth.signInWithGoogle();
              },
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onBypass,
              child: Text(
                "Skip Login (Dev Mode)",
                style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
