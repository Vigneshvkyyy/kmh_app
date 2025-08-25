// ignore_for_file: deprecated_member_use, avoid_print, use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:kmh_my_app/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_page.dart.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _loginFormKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  final _loginIdController = TextEditingController();
  final _otpController = TextEditingController();

  var groupText = "";

  bool _isLoading = false;
  bool _showOtp = false;
  bool _resendEnabled = true;
  int _resendCooldown = 30;
  Timer? _timer;
  Map<String, dynamic>? _loginData;

  @override
  void dispose() {
    _loginIdController.dispose();
    _otpController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    setState(() {
      _resendEnabled = false;
      _resendCooldown = 30;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (_resendCooldown > 0) {
          _resendCooldown--;
        } else {
          _resendEnabled = true;
          timer.cancel();
        }
      });
    });
  }

  Future<void> _submitLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;

    final loginId = _loginIdController.text;

    setState(() => _isLoading = true);

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      path: "/KmhIApi/skyranger/auth/verifyuser",
      port: 80,
      queryParameters: {
        "PhysicianEmpId": loginId,
        "IMEI": "99",
        "DeviceId": "99",
        "ApkVersion": "99",
        "Latitude": "99",
        "Longitude": "99",
      },
    );

    try {
      final response = await ApiService.instance.getJson(apiUrl);

      if (response is Map && response['AuthenticationCode'] == 1) {
        setState(() {
          _showOtp = true;
          _loginData = response.cast<String, dynamic>();
        });
        await _getOtpFromApi(); // 👈 fetch OTP after successful login
        _startCooldown();
      } else {
        _showErrorDialog("Invalid Login ID");
      }
    } on SocketException {
      _showErrorDialog('No internet connection.');
    } on TimeoutException {
      _showErrorDialog('Request timed out.');
    } catch (e, stackTrace) {
      debugPrint("Login Error: $e");
      debugPrint("StackTrace: $stackTrace");
      _showErrorDialog('Unexpected error occurred.');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  //================================================================//

  //================================================================//
  Future<void> _getOtpFromApi() async {
    final queryParams = {
      "RequestType": "13",
      "RequestId": _loginIdController.text.trim(), // ✅ fixed trim
    };

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      port: 80,
      path: "KmhIApi/aircare/otp/generate",
      queryParameters: queryParams,
    );

    final client = HttpClient();

    try {
      final request = await client.getUrl(apiUrl); // ✅ fixed method
      final response = await request.close();

      if (response.statusCode == 200) {
        final contents = await response.transform(const Utf8Decoder()).join();
        final jsonData = json.decode(contents);
        final groupText = jsonData['GroupText'] ?? 'N/A';

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('groupText', groupText);

        // print("OTP Response:33333333333333 ${jsonData["GroupText"]}");

        // final otpMsg = jsonData['Text'] ?? 'OTP sent';
        final otpVal = jsonData['Value'] ?? '';

        // debugPrint('OTP Message:00000000000000 $otpMsg');
        // debugPrint('OTP Value:11111111111111 $otpVal');

        if (mounted) {
          // ScaffoldMessenger.of(context).showSnackBar(
          //   SnackBar(
          //     content: Text('$otpMsg\nOTP: $otpVal'),
          //     duration: const Duration(seconds: 2), // 👈 show for 3 seconds
          //   ),
          // );

          _otpController.text = otpVal.toString();
        }
      } else {
        debugPrint('OTP API failed: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      debugPrint('OTP API Error: $e');
      debugPrint('StackTrace: $stackTrace');
    }
  }

  Future<void> _submitOtp() async {
    if (!_otpFormKey.currentState!.validate()) return;

    final enteredOtp = _otpController.text.trim();
    final loginId = _loginIdController.text.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(enteredOtp)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("OTP must be exactly 6 digits")),
      );
      return;
    }

    setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    groupText = prefs.getString('groupText') ?? '';

    print("OTP Response GroupText000000000000000000000: $groupText");

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      port: 80,
      path: "/KmhIApi/aircare/otp/verify",
      queryParameters: {
        "RequestId": _loginIdController.text.trim(),
        "OTP": enteredOtp,
        "RequestType": groupText,
      },
    );
    print("RequestId: ${apiUrl.queryParameters['RequestId']}");
    print("OTP: ${apiUrl.queryParameters['OTP']}");
    print("RequestType: ${apiUrl.queryParameters['RequestType']}");

    try {
      final client = HttpClient();
      final request = await client.getUrl(apiUrl);
      final response = await request.close();

      if (response.statusCode == 200) {
        final contents = await response.transform(utf8.decoder).join();
        final jsonData = json.decode(contents);

        // debugPrint(
        //   "OTP Verify Response'''''''''''''''''''': ${jsonData["Text"]}",
        // );

        final int value = jsonData["Value"] ?? 0;
        final String message = jsonData["Text"] ?? "Unknown error";

        if (value == 1) {
          // ✅ OTP matched
          showMasterMessage(context, jsonData["Text"], success: true);

          // ✅ Proceed navigation directly after showing message
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  HomePage(loginId: loginId, loginData: _loginData ?? {}),
            ),
          );
        } else {
          // ❌ OTP did not match
          _showErrorDialog("OTP does not match! $message");
        }
      } else {
        _showErrorDialog("Failed to verify OTP: ${response.statusCode}");
      }
    } catch (e, stackTrace) {
      debugPrint("OTP Verify Error: $e");
      debugPrint("StackTrace: $stackTrace");
      _showErrorDialog("Unexpected error occurred while verifying OTP.");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _resendOtp() {
    if (!_resendEnabled) return;

    _getOtpFromApi(); // 👈 ADD THIS
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("OTP code sended..")));
    _startCooldown();
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return WillPopScope(
      onWillPop: () async {
        if (_showOtp) {
          setState(() => _showOtp = false);
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        body: SafeArea(
          child: Stack(
            children: [
              // Top fixed content
              Align(
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: size.height * 0.01),
                    Image.asset(
                      "assets/images/kmh_logo_kb.png",
                      height: size.height * 0.2,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Dr.Kamakshi Memorial Hospital",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      "UTMOST the ULTIMATE health care services\n               for you & LOVED ONES",
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),

              // Bottom card that shifts on keyboard
              Align(
                alignment: Alignment.bottomCenter,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      reverse: true,
                      padding: EdgeInsets.only(
                        left: 20,
                        right: 20,
                        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight * 0.3,
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            children: [
                              const Spacer(flex: 6),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 450),
                                switchInCurve: Curves.fastOutSlowIn,
                                switchOutCurve: Curves.easeInOut,
                                transitionBuilder: (child, animation) {
                                  return ScaleTransition(
                                    scale: Tween<double>(
                                      begin: 0.95,
                                      end: 1.0,
                                    ).animate(animation),
                                    child: FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                  );
                                },
                                child: Container(
                                  key: ValueKey(_showOtp),
                                  decoration: BoxDecoration(
                                    color: Colors.white, // clean white card
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: Colors
                                          .grey
                                          .shade300, // subtle grey border
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.08),
                                        offset: const Offset(0, 4),
                                        blurRadius: 12,
                                      ),
                                      BoxShadow(
                                        color: Colors.white.withOpacity(0.6),
                                        offset: const Offset(-2, -2),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 32,
                                      horizontal: 24,
                                    ),
                                    child: _showOtp
                                        ? _buildOtpCard()
                                        : _buildLoginCard(),
                                  ),
                                ),
                              ),

                              const Spacer(flex: 2),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginCard() {
    return Form(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      key: _loginFormKey,
      child: Column(
        children: [
          TextFormField(
            controller: _loginIdController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(5),
            ],
            decoration: const InputDecoration(
              labelText: 'Enter Employee ID',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person, color: Colors.deepPurple),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter Login ID';
              }

              if (!RegExp(r'^\d{4,6}$').hasMatch(value)) {
                return 'Login ID must be greater than 4 digits';
              }

              final intVal = int.tryParse(value);
              if (intVal == null || intVal <= 0) {
                return 'Login ID must be a number greater than 0';
              }

              return null;
            },
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _submitLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                textStyle: const TextStyle(fontSize: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    )
                  : const Text('Get OTP'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpCard() {
    final size = MediaQuery.of(context).size;

    return Form(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      key: _otpFormKey,
      child: Column(
        children: [
          const Text(
            "Enter the 6-digit OTP",
            style: TextStyle(fontSize: 16, color: Colors.black),
          ),
          SizedBox(height: size.height * 0.01),
          TextFormField(
            controller: _otpController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: const InputDecoration(
              labelText: 'OTP',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter the OTP';
              } else if (value.length != 6) {
                return 'OTP must be 6 digits';
              } else if (RegExp(r'^(\d)\1{5}$').hasMatch(value)) {
                return 'OTP cannot be 6 identical digits';
              }
              return null;
            },
            onChanged: (value) {
              // 👇 This triggers validator again
              if (_loginFormKey.currentState != null) {
                _loginFormKey.currentState!.validate();
              }
            },
          ),
          SizedBox(height: size.height * 0.01),
          SizedBox(
            width: double.infinity,
            height: size.height * 0.06,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _submitOtp,

              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                textStyle: const TextStyle(fontSize: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Submit'),
            ),
          ),
          SizedBox(height: size.height * 0.01),
          TextButton(
            onPressed: _resendEnabled ? _resendOtp : null,
            child: Text(
              _resendEnabled ? 'Resend OTP' : 'Resend in $_resendCooldown sec',
            ),
          ),
        ],
      ),
    );
  }

  void showMasterMessage(
    BuildContext context,
    String message, {
    bool success = true,
  }) {
    final snackBar = SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent, // we style container instead
      elevation: 0,
      content: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: success ? Colors.green.shade200 : Colors.red.shade200,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              success ? Icons.check_circle : Icons.error,
              color: success ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
      duration: const Duration(seconds: 3),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
  }
}
