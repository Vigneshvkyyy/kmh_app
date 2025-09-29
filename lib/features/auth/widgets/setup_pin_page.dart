// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/auth/widgets/pin_service.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';

class SetupPinPage extends StatefulWidget {
  final bool isFirstTime;
  final String loginId;
  final Map<String, dynamic> loginData;

  const SetupPinPage({
    Key? key,
    required this.isFirstTime,
    required this.loginId,
    required this.loginData,
  }) : super(key: key);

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
        setState(() {
          _isConfirming = true;
          _enteredPin = '';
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

  // New method to handle skip functionality
  void _skipPinSetup() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Skip PIN Setup?'),
          content: const Text('You can set up a PIN later for added security. Are you sure you want to continue without a PIN?',style: TextStyle(color: Colors.grey),),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child:  Text('Cancel',style: TextStyle(color: Colors.black),),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog
                _navigateToHome(); // Navigate to home
              },
              child: const Text(
                'Skip',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  // Common method to navigate to home
  void _navigateToHome() {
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
          _isConfirming ? 'Confirm PIN' : 'Setup PIN',
          style: const TextStyle(color: Colors.deepPurple),
        ),
        centerTitle: true,
      ),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Text(
            _isConfirming 
                ? 'Confirm your 4-digit PIN'
                : 'Create a 4-digit PIN for security',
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

                // Skip button positioned below the 0 button
                if (!_isConfirming && widget.isFirstTime)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 20),
                    child: SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: _skipPinSetup,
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