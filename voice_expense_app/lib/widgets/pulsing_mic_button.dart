import 'package:flutter/material.dart';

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
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 1.0, end: 1.2).animate(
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
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          // Pulse faster and bigger if recording
          final scale = widget.isRecording ? _animation.value * 1.1 : 1.0;
          final color = widget.isRecording ? Colors.redAccent : Theme.of(context).primaryColor;
          
          return Container(
            width: 120 * scale,
            height: 120 * scale,
            decoration: BoxDecoration(
              shape: BoxShape.rectangle,
              borderRadius: BorderRadius.circular(40),
              gradient: LinearGradient(
                colors: widget.isRecording 
                    ? [Colors.red, Colors.redAccent] 
                    : [Theme.of(context).primaryColor, Theme.of(context).colorScheme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: widget.isRecording ? 40 : 20,
                  spreadRadius: widget.isRecording ? 10 : 5,
                ),
              ],
            ),
            child: Icon(
              widget.isRecording ? Icons.stop : Icons.mic,
              size: 50,
              color: Colors.white,
            ),
          );
        },
      ),
    );
  }
}
