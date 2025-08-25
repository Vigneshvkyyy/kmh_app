import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  final Future<Widget> Function() onInitializationComplete;
  const SplashScreen({super.key, required this.onInitializationComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  late AnimationController _glowController;
  late Animation<double> _glowAnimation;

  late AnimationController _bgController;
  late Animation<double> _bgAnimation;

  late AnimationController _rotateController;
  late Animation<double> _rotateAnimation;

  final String _logoPath = 'assets/images/logo.png';

  bool _started = false;

  @override
  void initState() {
    super.initState();

    // Logo scale animation
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scaleAnimation = Tween<double>(begin: 3.0, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOutBack),
    );

    // Glow animation
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _glowAnimation = Tween<double>(begin: 0.0, end: 30.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    // Background expand
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _bgAnimation = Tween<double>(begin: 0.0, end: 1.5).animate(
      CurvedAnimation(parent: _bgController, curve: Curves.easeInOutCirc),
    );

    // Subtle rotation
    _rotateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _rotateAnimation = Tween<double>(begin: -0.06, end: 0.04).animate(
      CurvedAnimation(parent: _rotateController, curve: Curves.elasticInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      precacheImage(AssetImage(_logoPath), context).then((_) {
        _startAnimations();
      });
    });
  }

  void _startAnimations() {
    if (_started) return;
    _started = true;

    _scaleController.forward();
    _rotateController.forward();
    _glowController.repeat(reverse: true);

    // Background expand starts after logo almost settled
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) _bgController.forward();
    });

    _navigateNext();
  }

  Future<void> _navigateNext() async {
    await Future.delayed(const Duration(seconds: 2)); // faster navigation
    final nextScreen = await widget.onInitializationComplete();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => nextScreen,
        transitionsBuilder: (_, anim, __, child) {
          return FadeTransition(opacity: anim, child: child);
        },
        transitionDuration: const Duration(milliseconds: 600),
      ),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _glowController.dispose();
    _bgController.dispose();
    _rotateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedBuilder(
        animation: Listenable.merge([
          _scaleController,
          _glowController,
          _bgController,
          _rotateController,
        ]),
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              // FULL SCREEN background expand
              Transform.scale(
                scale: _bgAnimation.value,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.deepPurple, Colors.purpleAccent],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              ),

              // Logo with glow, scale & rotation
              Transform.rotate(
                angle: _rotateAnimation.value,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.deepPurple.withOpacity(0.5),
                        blurRadius: _glowAnimation.value,
                        spreadRadius: _glowAnimation.value / 4,
                      ),
                    ],
                  ),
                  child: Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Image.asset(
                      _logoPath,
                      width: size.width * 0.35,
                      height: size.width * 0.35,
                    ),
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
