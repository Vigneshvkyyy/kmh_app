import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  final Future<Widget> Function() onInitializationComplete;
  const SplashScreen({super.key, required this.onInitializationComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _scaleDownController;
  late Animation<double> _scaleDownAnimation;

  late AnimationController _scaleUpController;
  late Animation<double> _scaleUpAnimation;

  late AnimationController _jumpController;
  late Animation<double> _jumpAnimation;

  final String _logoPath = 'assets/images/logo.png';
  bool _started = false;

  @override
  void initState() {
    super.initState();

    // Step 1 → Big to small
    _scaleDownController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    _scaleDownAnimation = Tween<double>(begin: 3.5, end: 1.0).animate(
      CurvedAnimation(parent: _scaleDownController, curve: Curves.easeOutQuart),
    );

    // Step 2 → Small to pop
    _scaleUpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scaleUpAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _scaleUpController, curve: Curves.easeOutBack),
    );

    // Step 3 → Jump (instead of shake)
    _jumpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _jumpAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -30.0), weight: 1), // jump up
      TweenSequenceItem(tween: Tween(begin: -30.0, end: 0.0), weight: 1), // fall down
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -12.0), weight: 0.7), // small bounce up
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 0.0), weight: 0.7), // settle down
    ]).animate(CurvedAnimation(parent: _jumpController, curve: Curves.easeOut));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      precacheImage(AssetImage(_logoPath), context).then((_) {
        _startAnimations();
      });
    });
  }

  void _startAnimations() {
    if (_started) return;
    _started = true;

    // Step 1
    _scaleDownController.forward();

    // Step 2
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) _scaleUpController.forward();
    });

    // Step 3
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) {
        _jumpController.forward().whenComplete(() {
          _navigateNext();
        });
      }
    });
  }

  Future<void> _navigateNext() async {
    final nextScreen = await widget.onInitializationComplete();
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => nextScreen,
        transitionsBuilder: (_, anim, __, child) {
          return FadeTransition(opacity: anim, child: child);
        },
        transitionDuration: const Duration(milliseconds: 700),
      ),
      (_) => false,
    );
  }

  @override
  void dispose() {
    _scaleDownController.dispose();
    _scaleUpController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedBuilder(
        animation: Listenable.merge([
          _scaleDownController,
          _scaleUpController,
          _jumpController,
        ]),
        builder: (context, child) {
          double scale = _scaleDownAnimation.value;

          if (_scaleUpController.isAnimating || _scaleUpController.isCompleted) {
            scale *= _scaleUpAnimation.value;
          }

          return Center(
            child: Transform.translate(
              offset: Offset(0, _jumpAnimation.value),
              child: Transform.scale(
                scale: scale,
                child: Image.asset(
                  _logoPath,
                  width: size.width * 0.55,
                  height: size.width * 0.55,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
