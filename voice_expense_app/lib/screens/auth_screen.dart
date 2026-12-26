import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback? onSkip;
  const AuthScreen({super.key, this.onSkip});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await AuthService().signInWithGoogle();
    } catch (e) {
      debugPrint('Sign-in failed: $e');
      if (mounted) {
        toast(context, "Couldn't sign in. Check your connection and try again");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: TfColors.marigold,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('TrakFin', style: display(26, TfColors.indigo)),
                  const Spacer(),
                  const SizedBox(height: 120, child: SpokenWave()),
                  const SizedBox(height: 36),
                  Text('Say it.\nIt\'s logged.',
                      style: display(58, TfColors.indigo)),
                  const SizedBox(height: 16),
                  const Text(
                    'Tell TrakFin what you spent and it keeps the books: '
                    'amount, category and account.',
                    style: TextStyle(
                        fontSize: 19, height: 1.4, color: TfColors.indigo),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _busy ? null : _signIn,
                    style: FilledButton.styleFrom(
                      backgroundColor: TfColors.indigo,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: TfColors.indigo,
                      minimumSize: const Size.fromHeight(64),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                                strokeWidth: 3, color: Colors.white),
                          )
                        : const Text('Continue with Google'),
                  ),
                  if (widget.onSkip != null)
                    TextButton(
                      onPressed: widget.onSkip,
                      style: TextButton.styleFrom(
                          foregroundColor: TfColors.indigo),
                      child: const Text('Skip login (development)'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// A still waveform that draws itself in once, like a phrase being spoken.
class SpokenWave extends StatelessWidget {
  final Color color;
  const SpokenWave({super.key, this.color = TfColors.indigo});

  static const _phrase = [
    .12, .3, .62, .9, .55, .28, .1, .42, .78, 1.0, .7, .36, //
    .16, .1, .5, .84, .6, .92, .48, .22, .1, .34, .2, .1,
  ];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: context.reduceMotion ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.easeOut,
          builder: (_, t, _) => LayoutBuilder(
            builder: (_, box) => Row(
              children: [
                for (final (i, level) in _phrase.indexed)
                  Expanded(
                    child: Center(
                      child: Container(
                        width: box.maxWidth / _phrase.length * 0.5,
                        height: 5 +
                            (box.maxHeight - 5) *
                                level *
                                ((t * 2.2) - i / _phrase.length)
                                    .clamp(0.0, 1.0),
                        decoration: BoxDecoration(
                            color: color, borderRadius: BorderRadius.circular(9)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
