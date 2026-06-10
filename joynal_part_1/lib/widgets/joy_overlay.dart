import 'dart:ui';
import 'package:flutter/material.dart';

class JOYLoadingOverlay extends StatefulWidget {
  final String? action;
  final String? stage;

  const JOYLoadingOverlay({
    super.key,
    this.action,
    this.stage,
  });

  @override
  State<JOYLoadingOverlay> createState() => _JOYLoadingOverlayState();
}

class _JOYLoadingOverlayState extends State<JOYLoadingOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          // Orange gradient background with blur effect
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFFF6D2E).withOpacity(0.3),
                  const Color(0xFFFF8A50).withOpacity(0.2),
                ],
              ),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
              child: Container(
                color: Colors.black.withOpacity(0.1),
              ),
            ),
          ),
          
          // Center content
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated sparkles
                SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Rotating circle
                      RotationTransition(
                        turns: _shimmerController,
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                      
                      // Pulsing center circle
                      ScaleTransition(
                        scale: Tween<double>(begin: 0.8, end: 1.0).animate(
                          CurvedAnimation(
                            parent: _shimmerController,
                            curve: Curves.easeInOut,
                          ),
                        ),
                        child: Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.2),
                          ),
                        ),
                      ),
                      
                      // Center icon
                      const Icon(
                        Icons.auto_awesome,
                        color: Colors.white,
                        size: 40,
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                
                // Action text
                Text(
                  widget.action ?? 'JOY is thinking...',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                
                const SizedBox(height: 8),
                
                // Stage text with animated dots
                _buildLoadingStage(),
                
                const SizedBox(height: 24),
                
                // Animated progress dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildAnimatedDot(0),
                    const SizedBox(width: 8),
                    _buildAnimatedDot(1),
                    const SizedBox(width: 8),
                    _buildAnimatedDot(2),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingStage() {
    final stages = [
      'Capturing journal...',
      'Analyzing mood...',
      'Generating insights...',
      'Preparing JOY response...',
    ];

    String displayStage = widget.stage ?? stages[0];
    if (!stages.contains(displayStage)) {
      displayStage = stages[0];
    }

    return Text(
      displayStage,
      style: TextStyle(
        color: Colors.white.withOpacity(0.8),
        fontSize: 14,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildAnimatedDot(int index) {
    return ScaleTransition(
      scale: Tween<double>(begin: 0.5, end: 1.0).animate(
        CurvedAnimation(
          parent: _shimmerController,
          curve: Interval(
            index * 0.1,
            (index * 0.1) + 0.5,
            curve: Curves.easeInOut,
          ),
        ),
      ),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withOpacity(0.8),
        ),
      ),
    );
  }
}

// Note: Requires 'dart:ui' import for ImageFilter
// Add to journal_canvas_page.dart if not already present
