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

  final String _logoPath = 'assets/images/logo.png';

  bool _started = false; // to avoid starting before precache

  @override
  void initState() {
    super.initState();

    // Initialize controllers right away (prevents LateError)
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );
    _scaleAnimation = Tween<double>(begin: 6.0, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOutExpo),
    );

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _glowAnimation = Tween<double>(begin: 0.0, end: 40.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    // Precache the image for instant load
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
    _glowController.repeat(reverse: true);

    _navigateNext();
  }

  Future<void> _navigateNext() async {
    await Future.delayed(const Duration(seconds: 3));
    final nextScreen = await widget.onInitializationComplete();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => nextScreen),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: AnimatedBuilder(
          animation: Listenable.merge([_scaleController, _glowController]),
          builder: (context, child) {
            return Container(
              decoration: BoxDecoration(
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
            );
          },
        ),
      ),
    );
  }
}
