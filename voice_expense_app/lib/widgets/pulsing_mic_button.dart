import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PulsingMicButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool isRecording;

  const PulsingMicButton({super.key, required this.onTap, this.isRecording = false});

  @override
  State<PulsingMicButton> createState() => _PulsingMicButtonState();
}

class _PulsingMicButtonState extends State<PulsingMicButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulseAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonSize = 100.0; // Smaller button
    final pressOffset = _isPressed ? 4.0 : 0.0;
    
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              // Pulse ring when recording
              if (widget.isRecording)
                Container(
                  width: buttonSize + 40 + (_pulseAnimation.value * 30),
                  height: buttonSize + 40 + (_pulseAnimation.value * 30),
                  decoration: BoxDecoration(
                    shape: BoxShape.rectangle,
                    borderRadius: BorderRadius.circular(35),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.3 - (_pulseAnimation.value * 0.2)),
                      width: 2,
                    ),
                  ),
                ),
              
              // 3D Button Shadow (bottom layer)
              Transform.translate(
                offset: Offset(0, 8 - pressOffset),
                child: Container(
                  width: buttonSize,
                  height: buttonSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    color: widget.isRecording 
                        ? const Color(0xFF8B0000) // Dark red
                        : const Color(0xFF008B8B), // Dark cyan
                  ),
                ),
              ),
              
              // Main Button (top layer with 3D effect)
              Transform.translate(
                offset: Offset(0, pressOffset),
                child: Container(
                  width: buttonSize,
                  height: buttonSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: widget.isRecording
                          ? [
                              const Color(0xFFFF6B6B),
                              const Color(0xFFEE5A5A),
                              const Color(0xFFDC3545),
                            ]
                          : [
                              const Color(0xFF5CFFFF),
                              TrakFinTheme.primary,
                              const Color(0xFF00CED1),
                            ],
                    ),
                    boxShadow: [
                      // Inner highlight
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.3),
                        blurRadius: 0,
                        spreadRadius: 0,
                        offset: const Offset(-2, -2),
                      ),
                      // Outer glow
                      BoxShadow(
                        color: (widget.isRecording ? Colors.redAccent : TrakFinTheme.primary)
                            .withValues(alpha: 0.4),
                        blurRadius: 20,
                        spreadRadius: _isPressed ? 2 : 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    widget.isRecording ? Icons.stop_rounded : Icons.mic,
                    size: 42,
                    color: Colors.white,
                    shadows: const [
                      Shadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(1, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
