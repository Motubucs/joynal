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
  UserModel? _profile;

  late AnimationController _controller;
  late Animation<double> _logoFadeOut;
  late Animation<double> _profileFadeIn;
  late Animation<Color?> _bgColorAnimation;
  late Animation<Offset> _profileMove;
  late Animation<double> _contentFadeIn;

  @override
  void initState() {
    super.initState();
    
    if (_hasAnimatedThisSession) {
      _animationCompleted = true;
      return;
    }

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000), // Total sequence duration
    );

    // 0.0 - 0.2: Fade out logo
    _logoFadeOut = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.2, curve: Curves.easeOut)),
    );

    // 0.2 - 0.4: Fade in profile picture + bg color transition
    _profileFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.2, 0.4, curve: Curves.easeIn)),
    );

    // BG color will be initialized once we load the user profile
    _bgColorAnimation = AlwaysStoppedAnimation<Color?>(const Color(0xFF121212));

    // 0.6 - 0.8: Move profile picture up to header position
    _profileMove = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.4), // Approximate translation up (depends on screen size)
    ).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.6, 0.8, curve: Curves.easeInOutCubic)),
    );

    // 0.8 - 1.0: Fade in dashboard content
    _contentFadeIn = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0.8, 1.0, curve: Curves.easeIn)),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _animationCompleted = true;
          _hasAnimatedThisSession = true;
        });
      }
    });

    _loadProfileAndAnimate();
  }

  Future<void> _loadProfileAndAnimate() async {
    final uid = AuthService().currentUser?.uid;
    if (uid != null) {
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
            CurvedAnimation(parent: _controller, curve: const Interval(0.2, 0.4, curve: Curves.easeIn)),
          );
        });
      }
    }
    
    // Slight delay to simulate loading or ensure rendering before starting
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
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
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Container(
            color: _bgColorAnimation.value ?? const Color(0xFF121212),
            child: Stack(
              children: [
                // Real content fading in
                Opacity(
                  opacity: _contentFadeIn.value,
                  child: const DashboardPage(),
                ),

                // Splash Logo fading out
                if (_logoFadeOut.value > 0)
                  Center(
                    child: Transform.translate(
                      offset: const Offset(0, -60), // Nudge up slightly to center the top part of the logo visually
                      child: Opacity(
                        opacity: _logoFadeOut.value,
                        child: Image.asset(
                          'assets/JOYNAL_splash_icon_NEW.png',
                          width: 300,
                          height: 300,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                // Profile picture fading in and moving up
                if (_profile != null && _logoFadeOut.value < 1.0 && _contentFadeIn.value < 1.0)
                  Center(
                    child: Transform.translate(
                      // Magic offset to transition from center of screen to header avatar position
                      offset: Offset(
                        _profileMove.value.dx * MediaQuery.of(context).size.width,
                        _profileMove.value.dy * MediaQuery.of(context).size.height,
                      ),
                      child: Opacity(
                        opacity: _profileFadeIn.value,
                        child: _buildAvatar(),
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

  Widget _buildAvatar() {
    if (_profile!.profileImageUrl.isNotEmpty) {
      return CircleAvatar(
        radius: 50,
        backgroundImage: NetworkImage(_profile!.profileImageUrl),
        backgroundColor: Colors.white.withOpacity(0.3),
      );
    } else {
      return CircleAvatar(
        radius: 50,
        backgroundColor: Colors.white.withOpacity(0.3),
        child: Text(
          _profile!.name.isNotEmpty ? _profile!.name[0].toUpperCase() : 'J',
          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      );
    }
  }
}
