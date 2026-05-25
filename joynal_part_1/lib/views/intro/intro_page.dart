import 'package:flutter/material.dart';
import '../../controllers/auth_wrapper.dart';
import '../../services/auth_service.dart';

class IntroPage extends StatefulWidget {
  const IntroPage({super.key});

  @override
  State<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends State<IntroPage> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _splashOpacity;
  late Animation<double> _profileOpacity;
  late Animation<double> _bgTransition;
  
  String? _photoUrl;
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    
    // Check auth status early
    final user = AuthService().currentUser;
    _isLoggedIn = user != null;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3500), // Total duration
    );

    // 0.0 - 0.3: Hold splash
    // 0.3 - 0.5: Fade out splash
    _splashOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 20),
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 50),
    ]).animate(_controller);

    // 0.5 - 0.7: Fade in profile pic
    // 0.7 - 0.9: Hold profile pic
    // 0.9 - 1.0: Fade out profile pic
    _profileOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 20),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 10),
    ]).animate(_controller);

    // 0.8 - 1.0: Background transition (fade out dark background)
    _bgTransition = TweenSequence<double>([
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 80),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 20),
    ]).animate(_controller);

    _initSequence();
  }

  Future<void> _initSequence() async {
    if (_isLoggedIn) {
      try {
        final userData = await AuthService().getUserData();
        if (mounted && userData != null) {
          setState(() {
            _photoUrl = userData['photoUrl'];
          });
        }
      } catch (_) {}
    }

    await _controller.forward();
    
    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const AuthWrapper(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            // Page content slides in from bottom
            const begin = Offset(0.0, 0.05);
            const end = Offset.zero;
            const curve = Curves.easeOutCubic;
            
            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
            var fadeTween = Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: curve));

            return SlideTransition(
              position: animation.drive(tween),
              child: FadeTransition(
                opacity: animation.drive(fadeTween),
                child: child,
              ),
            );
          },
          transitionDuration: const Duration(milliseconds: 800),
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // Dynamic Background overlay fading out
              Container(
                color: const Color(0xFF121212).withOpacity(_bgTransition.value),
              ),
              
              // Splash Icon
              Center(
                child: Opacity(
                  opacity: _splashOpacity.value,
                  child: Image.asset(
                    'assets/JOYNAL_splash_icon_NEW.png',
                    width: 300,
                    height: 300,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              
              // Profile Picture
              if (_isLoggedIn)
                Center(
                  child: Opacity(
                    opacity: _profileOpacity.value,
                    child: CircleAvatar(
                      radius: 60,
                      backgroundColor: theme.colorScheme.primary.withOpacity(0.2),
                      backgroundImage: _photoUrl != null && _photoUrl!.isNotEmpty
                          ? NetworkImage(_photoUrl!)
                          : null,
                      child: _photoUrl == null || _photoUrl!.isEmpty
                          ? Icon(Icons.person, size: 60, color: theme.colorScheme.primary)
                          : null,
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
