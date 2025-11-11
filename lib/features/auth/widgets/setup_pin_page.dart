// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:kmh_my_app/features/auth/widgets/pin_service.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';

class SetupPinPage extends StatefulWidget {
  final bool isFirstTime;
  final String loginId;
  final Map<String, dynamic> loginData;

  const SetupPinPage({
    super.key,
    required this.isFirstTime,
    required this.loginId,
    required this.loginData,
  });

  @override
  State<SetupPinPage> createState() => _SetupPinPageState();
}

class _SetupPinPageState extends State<SetupPinPage> {
  final TextEditingController _pinController = TextEditingController();
  String _enteredPin = '';
  String _confirmPin = '';
  bool _isConfirming = false;
  String _errorMessage = '';

  void _onNumberPressed(String number) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += number;
        _errorMessage = '';
      });
    }

    if (_enteredPin.length == 4) {
      if (!_isConfirming) {
        _pinController.text = _enteredPin;
        Future.delayed(Duration.zero, () {
          setState(() {
            _isConfirming = true;
            _enteredPin = '';
          });
        });
      } else {
        _confirmPin = _enteredPin;
        _verifyPins();
      }
    }
  }

  void _onBackspacePressed() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMessage = '';
      });
    }
  }

  void _verifyPins() async {
    if (_pinController.text == _confirmPin) {
      await PinService.setPin(_pinController.text);

      if (!mounted) return;

      _navigateToHome();
    } else {
      setState(() {
        _errorMessage = 'PINs do not match. Try again.';
        _isConfirming = false;
        _enteredPin = '';
        _pinController.clear();
      });
    }
  }

  void _skipPinSetup() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: Colors.white.withOpacity(0.95),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Animated Icon with bounce effect
                  Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_open_rounded,
                          color: Colors.red,
                          size: 40,
                        ),
                      )
                      .animate()
                      .scaleXY(begin: 0.8, end: 1.0)
                      .then()
                      .scaleXY(begin: 1.0, end: 0.95),

                  const SizedBox(height: 20),

                  // Title
                  const Text(
                    'Skip PIN Setup?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Description
                  const Text(
                    'Setting up a PIN helps secure your account. '
                    'You can always set it later in settings. Are you sure you want to continue without a PIN?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.black54,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.black87,
                            side: BorderSide(color: Colors.black26),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child:
                            ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                    elevation: 4,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    _navigateToHome();
                                  },
                                  child: const Text(
                                    'Skip',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                                .animate()
                                .fadeIn(duration: 500.ms)
                                .slideY(begin: 0.3, end: 0),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Common method to navigate to home
  void _navigateToHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) =>
            HomePage(loginId: widget.loginId, loginData: widget.loginData),
      ),
      (route) => false,
    );
  }

  Widget _buildPinCircle(int index) {
    return Container(
      margin: const EdgeInsets.all(8),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: index < _enteredPin.length
            ? Colors.deepPurple
            : Colors.grey[300],
      ),
    );
  }

  Widget _buildNumberButton(String number) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        child: ElevatedButton(
          onPressed: () => _onNumberPressed(number),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.deepPurple,
            shape: const CircleBorder(),
            padding: const EdgeInsets.all(20),
            elevation: 2,
          ),
          child: Text(
            number,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _isConfirming ? 'Confirm PIN' : 'Setup PIN',
          style: const TextStyle(color: Colors.deepPurple),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Main content with fixed positions
          Column(
            children: [
              // Fixed space from top
              const SizedBox(height: 40),

              // Title with fixed height
              SizedBox(
                height: 60, // Fixed height for title area
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    key: ValueKey(_isConfirming),
                    _isConfirming
                        ? 'Confirm your 4-digit PIN'
                        : 'Create a 4-digit PIN for security',
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),

              // Fixed space between title and PIN circles
              const SizedBox(height: 30),

              // PIN Circles - ALWAYS IN EXACT SAME POSITION
              SizedBox(
                height: 40, // Fixed height for PIN circles
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) => _buildPinCircle(index)),
                ),
              ),

              // Error message with fixed height
              SizedBox(
                height: 60, // Fixed height for error area
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _errorMessage.isNotEmpty
                      ? Padding(
                          key: ValueKey(_errorMessage),
                          padding: const EdgeInsets.all(8.0),
                          child: Text(
                            _errorMessage,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),

              // Flexible spacer that takes remaining space
              Expanded(child: Container()),

              // Keypad section - ALWAYS IN SAME POSITION
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    for (int row = 0; row < 3; row++)
                      Row(
                        children: [
                          for (int col = 1; col <= 3; col++)
                            _buildNumberButton('${row * 3 + col}'),
                        ],
                      ),

                    // Row with 0 button and backspace
                    Row(
                      children: [
                        Expanded(child: Container()),

                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.all(4),
                            child: ElevatedButton(
                              onPressed: () => _onNumberPressed('0'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.deepPurple,
                                shape: const CircleBorder(),
                                padding: const EdgeInsets.all(20),
                                elevation: 2,
                              ),
                              child: const Text(
                                '0',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),

                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.all(4),
                            child: IconButton(
                              onPressed: _onBackspacePressed,
                              icon: const Icon(Icons.backspace, size: 28),
                              color: Colors.deepPurple,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Skip button - ALWAYS IN SAME POSITION (visible or invisible)
                    SizedBox(
                      height: 70, // Fixed height for skip button area
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: (!_isConfirming && widget.isFirstTime)
                            ? Padding(
                                key: const ValueKey('skip_button'),
                                padding: const EdgeInsets.only(
                                  top: 16,
                                  bottom: 20,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: TextButton(
                                    onPressed: _skipPinSetup,
                                    style: TextButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Skip PIN Setup',
                                      style: TextStyle(
                                        color: Colors.deepPurple,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox(
                                key: ValueKey('empty_space'),
                                height: 50,
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              // Fixed bottom spacing
              const SizedBox(height: 40),
            ],
          ),
        ],
      ),
    );
  }
}
