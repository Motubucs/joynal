import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../models/user_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dashboard/dashboard_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  static bool _hasAnimatedThisSession = false;
  
  bool _animationCompleted = false;
  bool _isLoading = true;
  UserModel? _profile;

  late AnimationController _controller;
  late Animation<double> _logoFadeOut;
  late Animation<double> _dashboardFadeIn;
  late Animation<Offset> _dashboardSlideUp;
  late Animation<Color?> _bgColorAnimation;

  @override
  void initState() {
    super.initState();
    
    if (_hasAnimatedThisSession) {
      _animationCompleted = true;
      _isLoading = false;
      return;
    }

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    // 0.0 - 0.4: Fade out logo
    _logoFadeOut = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.4, curve: Curves.easeOut)),
    );

    // 0.4 - 1.0: Fade in dashboard
    _dashboardFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.4, 1.0, curve: Curves.easeOut)),
    );

    // 0.4 - 1.0: Slide up dashboard
    _dashboardSlideUp = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.4, 1.0, curve: Curves.easeOutCubic)),
    );

    _bgColorAnimation = AlwaysStoppedAnimation<Color?>(const Color(0xFF121212));

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _animationCompleted = true;
          _hasAnimatedThisSession = true;
        });
      }
    });

    _loadDataAndAnimate();
  }

  Future<void> _loadDataAndAnimate() async {
    final uid = AuthService().currentUser?.uid;
    if (uid != null) {
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        if (doc.exists && mounted) {
          final profile = UserModel.fromFirestore(doc);
          setState(() {
            _profile = profile;
            final accentColor = Color(int.parse(profile.accentColorHex, radix: 16));
            _bgColorAnimation = ColorTween(
              begin: const Color(0xFF121212),
              end: accentColor,
            ).animate(
              CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.4, curve: Curves.easeIn)),
            );
          });
        }
      } catch (e) {
        debugPrint("Error loading profile: $e");
      }
    }
    
    // Simulate slight loading to ensure data fetches like thumbnails have a moment
    await Future.delayed(const Duration(milliseconds: 800));
    
    if (mounted) {
      setState(() => _isLoading = false);
      _controller.forward();
    }
  }

  @override
  void dispose() {
    if (!_hasAnimatedThisSession) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_animationCompleted) {
      return const DashboardPage();
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Container(
            color: _bgColorAnimation.value ?? const Color(0xFF121212),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Real content fading and sliding in
                if (!_isLoading)
                  SlideTransition(
                    position: _dashboardSlideUp,
                    child: FadeTransition(
                      opacity: _dashboardFadeIn,
                      child: const DashboardPage(),
                    ),
                  ),

                // Splash Logo & Spinner fading out
                if (_logoFadeOut.value > 0)
                  Center(
                    child: Opacity(
                      opacity: _logoFadeOut.value,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/JOYNAL_splash_icon_NEW.png',
                            width: 250,
                            height: 250,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 40),
                          if (_isLoading)
                            const CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white54),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
