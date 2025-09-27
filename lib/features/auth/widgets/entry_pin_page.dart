import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/pin_service.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';

class EnterPinPage extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginData;
  final bool isForgotPasswordFlow;
  final Function(String)? onPinVerified; // For forgot password flow

  const EnterPinPage({
    super.key,
    required this.loginId,
    required this.loginData,
    this.isForgotPasswordFlow = false,
    this.onPinVerified,
  });

  @override
  State<EnterPinPage> createState() => _EnterPinPageState();
}

class _EnterPinPageState extends State<EnterPinPage> {
  String _enteredPin = '';
  String _errorMessage = '';

  void _onNumberPressed(String number) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += number;
        _errorMessage = '';
      });
    }

    if (_enteredPin.length == 4) {
      _validatePin();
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

  void _validatePin() async {
    final isValid = await PinService.validatePin(_enteredPin);
    
    if (!mounted) return;
    
    if (isValid) {
      if (widget.isForgotPasswordFlow) {
        // Return to forgot password flow with verified PIN
        if (widget.onPinVerified != null) {
          widget.onPinVerified!(_enteredPin);
        }
        Navigator.pop(context, _enteredPin); // Return the PIN
      } else {
        // Normal flow - go to home page
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => HomePage(
              loginId: widget.loginId,
              loginData: widget.loginData,
            ),
          ),
          (route) => false,
        );
      }
    } else {
      setState(() {
        _errorMessage = 'Invalid PIN. Try again.';
        _enteredPin = '';
      });
    }
  }

  void _onForgotPasswordPressed() {
    // Navigate to ForgotPasswordPinPage which will handle the PIN setup/verification
    // for password reset flow
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LoginPage(),
      ),
    );
  }

  Widget _buildPinCircle(int index) {
    return Container(
      margin: const EdgeInsets.all(8),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: index < _enteredPin.length ? Colors.deepPurple : Colors.grey[300],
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
          widget.isForgotPasswordFlow ? 'Verify PIN' : 'Enter PIN',
          style: const TextStyle(color: Colors.deepPurple),
        ),
        centerTitle: true,
        leading: widget.isForgotPasswordFlow 
            ? IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.deepPurple),
                onPressed: () => Navigator.pop(context),
              )
            : null,
      ),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Text(
            widget.isForgotPasswordFlow 
                ? 'Enter your PIN to verify identity'
                : 'Enter your 4-digit PIN',
            style: const TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 30),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (index) => _buildPinCircle(index)),
          ),
          
          if (_errorMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _errorMessage,
                style: const TextStyle(color: Colors.red, fontSize: 14),
              ),
            ),
          
          // Forgot Password Button (only show in normal flow, not in forgot password flow)
          if (!widget.isForgotPasswordFlow)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: TextButton(
                onPressed: _onForgotPasswordPressed,
                child: const Text(
                  'Forgot PIN?',
                  style: TextStyle(
                    color: Colors.deepPurple,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          
          const Spacer(),
          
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
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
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
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}