// ignore_for_file: deprecated_member_use, avoid_print, use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kmh_my_app/core/constants/logger_service.dart';
import 'package:kmh_my_app/features/auth/widgets/api_service.dart';
import 'package:kmh_my_app/features/auth/widgets/setup_pin_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Add this import for the LoggerService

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
  int _resendCooldown = 60; // cooldown set to 60 seconds
  Timer? _timer;
  Map<String, dynamic>? _loginData;

  // === NEW: OTP attempt/lockout ===
  final int _maxOtpAttempts = 5;
  int _otpAttemptsLeft = 5;
  DateTime? _lockoutUntil;
  bool _showAttemptsMessage = false; // Control when to show attempts message

  @override
  void initState() {
    super.initState();

    // keyboard auto-dismiss and update label color when content changes
    _loginIdController.addListener(() {
      // Close keyboard when 5 digits entered (your request)
      if (_loginIdController.text.length >= 5) {
        if (mounted) FocusScope.of(context).unfocus();
      }
      // trigger rebuild so label color updates based on validation
      if (mounted) setState(() {});
    });

    _otpController.addListener(() {
      // Close keyboard when 6 digits entered
      if (_otpController.text.length >= 6) {
        if (mounted) FocusScope.of(context).unfocus();
      }
      // trigger rebuild so label color updates based on validation
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _loginIdController.dispose();
    _otpController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  // --- Helpers for attempts/lockout ---
  String _attemptsKey(String loginId) => 'otp_attempts_$loginId';
  String _lockoutKey(String loginId) => 'otp_lockout_$loginId';

  bool get _isOtpLocked {
    return _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);
  }

  String _formatDurationShort(Duration d) {
    if (d.inHours >= 1) {
      final h = d.inHours;
      final m = d.inMinutes.remainder(60);
      return '${h}h ${m}m';
    } else if (d.inMinutes >= 1) {
      return '${d.inMinutes}m ${d.inSeconds.remainder(60)}s';
    } else {
      return '${d.inSeconds}s';
    }
  }

  Future<void> _loadOtpStateFor(String loginId) async {
    final prefs = await SharedPreferences.getInstance();
    final left = prefs.getInt(_attemptsKey(loginId)) ?? _maxOtpAttempts;
    final lockEpoch = prefs.getInt(_lockoutKey(loginId));
    DateTime? until;
    if (lockEpoch != null) {
      until = DateTime.fromMillisecondsSinceEpoch(lockEpoch);
      if (until.isBefore(DateTime.now())) {
        await prefs.remove(_lockoutKey(loginId));
        until = null;
      }
    }
    setState(() {
      _otpAttemptsLeft = left;
      _lockoutUntil = until;
    });
  }

  Future<void> _resetOtpAttemptsFor(String loginId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_attemptsKey(loginId), _maxOtpAttempts);
    await prefs.remove(_lockoutKey(loginId));
    setState(() {
      _otpAttemptsLeft = _maxOtpAttempts;
      _lockoutUntil = null;
      _showAttemptsMessage = false; // Reset attempts message visibility
    });
  }

  Future<void> _decrementOtpAttemptsFor(String loginId) async {
    final prefs = await SharedPreferences.getInstance();
    int left = prefs.getInt(_attemptsKey(loginId)) ?? _maxOtpAttempts;
    left = (left > 0) ? left - 1 : 0;
    await prefs.setInt(_attemptsKey(loginId), left);

    // Show attempts message only after the first incorrect attempt
    bool showMessage = left < _maxOtpAttempts;

    setState(() {
      _otpAttemptsLeft = left;
      _showAttemptsMessage = showMessage;
    });

    if (left <= 0) {
      final until = DateTime.now().add(const Duration(hours: 1));
      await prefs.setInt(_lockoutKey(loginId), until.millisecondsSinceEpoch);
      setState(() => _lockoutUntil = until);
    }
  }

  // --- Cooldown for resend ---
  void _startCooldown() {
    setState(() {
      _resendEnabled = false;
      _resendCooldown = 60;
    });
    _timer?.cancel();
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

  // --- Validators (moved to methods so we can reuse them to set label color) ---
  String? _loginValidator(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter Login ID';
    }
    // Enforce exactly 5 digits as you requested
    if (!RegExp(r'^\d{5}$').hasMatch(value)) {
      return 'Login ID must be 5 digits';
    }
    final intVal = int.tryParse(value);
    if (intVal == null || intVal <= 0) {
      return 'Login ID must be a number greater than 0';
    }
    return null;
  }

  String? _otpValidator(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter the OTP';
    } else if (value.length != 6) {
      return 'OTP must be 6 digits';
    } else if (RegExp(r'^(\d)\1{5}$').hasMatch(value)) {
      return 'Invalid OTP (repeated digits)';
    }
    return null;
  }

  bool _loginHasError() => _loginValidator(_loginIdController.text) != null;
  bool _otpHasError() => _otpValidator(_otpController.text) != null;

  // --- Submit login ---
  Future<void> _submitLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;

    final loginId = _loginIdController.text;

    setState(() => _isLoading = true);

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      path: "/KmhInternalsApi/skyranger/auth/verifyuser",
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
      // Log login attempt
      LoggerService().logInfo(
        'Login attempt started',
        userId: loginId,
        details: 'Attempting to verify user',
      );

      final response = await ApiService.instance.getJson(apiUrl);

      if (response is Map && response['AuthenticationCode'] == 1) {
        print("[[[[[[[[[[ APP TOKEN ]]]]]]]]]]  $response");
        print("[[[[[[[[[[ APP TOKEN ]]]]]]]]]]  ${response['UserAuthToken']}");

        // Log successful user verification
        LoggerService().logInfo(
          'User verification successful',
          userId: loginId,
          details: 'Authentication code: 1, UserAuthToken received',
        );

        setState(() {
          _showOtp = true;
          _loginData = response.cast<String, dynamic>();
        });

        await _resetOtpAttemptsFor(loginId); // reset attempts on new login
        await _callResendOtpApi();
        _startCooldown();
      } else {
        // Log failed user verification
        LoggerService().logError(
          'Invalid Login ID',
          userId: loginId,
          details: 'Authentication failed - AuthenticationCode: ${response['AuthenticationCode']}',
        );
        _showErrorDialog("Invalid Login ID");
      }
    } on SocketException catch (e) {
      // Log network error
      LoggerService().logError(
        'No internet connection',
        userId: loginId,
        details: 'SocketException: $e',
      );
      _showErrorDialog('No internet connection.');
    } on TimeoutException catch (e) {
      // Log timeout error
      LoggerService().logError(
        'Request timed out',
        userId: loginId,
        details: 'TimeoutException: $e',
      );
      _showErrorDialog('Request timed out.');
    } catch (e, stackTrace) {
      // Log unexpected error
      LoggerService().logError(
        'Unexpected error during login',
        userId: loginId,
        details: 'Error: $e, StackTrace: $stackTrace',
      );
      debugPrint("Login Error: $e");
      debugPrint("StackTrace: $stackTrace");
      _showErrorDialog('Unexpected error occurred.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // --- Submit OTP (with attempts + lockout) ---
  Future<void> _submitOtp() async {
    if (!_otpFormKey.currentState!.validate()) return;

    final enteredOtp = _otpController.text.trim();
    final loginId = _loginIdController.text.trim();

    if (!RegExp(r'^\d{6}$').hasMatch(enteredOtp)) {
      // Log invalid OTP format
      LoggerService().logWarning(
        'Invalid OTP format',
        userId: loginId,
        details: 'OTP must be exactly 6 digits',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("OTP must be exactly 6 digits")),
      );
      return;
    }

    await _loadOtpStateFor(loginId);

    if (_isOtpLocked) {
      final remaining = _lockoutUntil!.difference(DateTime.now());
      final lockoutMessage = "Too many incorrect attempts. Try again in ${_formatDurationShort(remaining)}.";
      
      // Log lockout attempt
      LoggerService().logWarning(
        'OTP verification attempted during lockout',
        userId: loginId,
        details: 'Lockout period remaining: ${_formatDurationShort(remaining)}',
      );
      
      _showErrorDialog(lockoutMessage);
      return;
    }

    setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    groupText = prefs.getString('groupText') ?? '';

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      port: 80,
      path: "/KmhInternalsApi/aircare/otp/verify",
      queryParameters: {
        "RequestId": _loginIdController.text.trim(),
        "OTP": enteredOtp,
        "RequestType": groupText,
      },
    );

    try {
      // Log OTP verification attempt
      LoggerService().logInfo(
        'OTP verification started',
        userId: loginId,
        details: 'Attempting to verify OTP',
      );

      final client = HttpClient();
      final request = await client.getUrl(apiUrl);
      final response = await request.close();

      if (response.statusCode == 200) {
        final contents = await response.transform(utf8.decoder).join();
        final jsonData = json.decode(contents);

        final int value = jsonData["Value"] ?? 0;
        final String message = jsonData["Text"] ?? "Unknown error";

       if (value == 1) {
  // Log successful OTP verification
  LoggerService().logUserLogin(
    loginId,
    details: 'OTP verification successful - Value: $value, Message: $message',
  );

  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_attemptsKey(loginId));
  await prefs.remove(_lockoutKey(loginId));
  setState(() {
    _otpAttemptsLeft = _maxOtpAttempts;
    _lockoutUntil = null;
    _showAttemptsMessage = false; // Hide attempts message on success
  });

  showMasterMessage(context, jsonData["Text"], success: true);
  
  // === ADD THIS LINE TO TRACK USER INSTALLATION ===
  await LoggerService().trackUserInstallation(loginId, 'User $loginId');
  
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(
      builder: (_) => SetupPinPage(
        isFirstTime: true,
        loginId: loginId,
        loginData: _loginData ?? {},
      ),
    ),
  );
} else {
          await _decrementOtpAttemptsFor(loginId);

          // Log failed OTP attempt
          LoggerService().logWarning(
            'Incorrect OTP entered',
            userId: loginId,
            details: 'Value: $value, Message: $message, Attempts left: $_otpAttemptsLeft',
          );

          if (_otpAttemptsLeft <= 0) {
            _showErrorDialog(
              "Incorrect OTP. All attempts used. Try again after 1 hour.",
            );
          } else {
            _showErrorDialog("Incorrect OTP. Attempts left: $_otpAttemptsLeft");
          }
        }
      } else {
        // Log OTP verification HTTP error
        LoggerService().logError(
          'OTP verification HTTP error',
          userId: loginId,
          details: 'Status code: ${response.statusCode}',
        );
        _showErrorDialog("Failed to verify OTP: ${response.statusCode}");
      }
    } catch (e, stackTrace) {
      // Log OTP verification unexpected error
      LoggerService().logError(
        'Unexpected error during OTP verification',
        userId: loginId,
        details: 'Error: $e, StackTrace: $stackTrace',
      );
      debugPrint("OTP Verify Error: $e");
      debugPrint("StackTrace: $stackTrace");
      _showErrorDialog("Unexpected error occurred while verifying OTP.");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // --- Resend OTP ---
  void _resendOtp() {
    if (!_resendEnabled) return;

    setState(() {
      _otpController.text = '';
    });

    // Log OTP resend request
    LoggerService().logInfo(
      'OTP resend requested',
      userId: _loginIdController.text.trim(),
      details: 'User requested to resend OTP',
    );

    _callResendOtpApi();
    _startCooldown();
  }

  Future<void> _callResendOtpApi() async {
    final loginId = _loginIdController.text.trim();
    final queryParams = {
      "RequestType": "13",
      "RequestId": loginId,
    };

    final apiUrl = Uri(
      scheme: "http",
      host: "111.93.118.27",
      port: 80,
      path: "KmhInternalsApi/aircare/otp/generate",
      queryParameters: queryParams,
    );

    final client = HttpClient();

    try {
      // Log OTP generation attempt
      LoggerService().logInfo(
        'OTP generation started',
        userId: loginId,
        details: 'Attempting to generate new OTP',
      );

      final request = await client.getUrl(apiUrl);
      final response = await request.close();

      if (response.statusCode == 200) {
        final contents = await response.transform(const Utf8Decoder()).join();
        final jsonData = json.decode(contents);
        final groupText = jsonData['GroupText'] ?? 'N/A';

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('groupText', groupText);

        // Log successful OTP generation
        LoggerService().logInfo(
          'OTP generated successfully',
          userId: loginId,
          details: 'GroupText: $groupText',
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.white,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Colors.grey, width: 1),
            ),
            content: Row(
              children: const [
                Icon(Icons.check_circle, color: Colors.green, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "OTP has been sent to your mobile",
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            duration: const Duration(seconds: 1),
          ),
        );
      } else {
        // Log OTP generation failure
        LoggerService().logError(
          'OTP generation API failed',
          userId: loginId,
          details: 'Status code: ${response.statusCode}',
        );
        debugPrint('OTP API failed: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      // Log OTP generation error
      LoggerService().logError(
        'OTP generation error',
        userId: loginId,
        details: 'Error: $e, StackTrace: $stackTrace',
      );
      debugPrint('OTP API Error: $e');
      debugPrint('StackTrace: $stackTrace');
    }
  }

  // --- Error Dialog ---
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

  // --- UI Build ---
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
              Align(
                alignment: Alignment.topCenter,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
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
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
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
                                      vertical: 20,
                                      horizontal: 24,
                                    ),
                                    child: _showOtp
                                        ? _buildOtpCard()
                                        : _buildLoginCard(),
                                  ),
                                ),
                              ),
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
            decoration: InputDecoration(
              labelText: 'Enter Employee ID',
              labelStyle: TextStyle(
                color: _loginHasError() ? Colors.red : Colors.grey,
              ),
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.person, color: Colors.deepPurple),
              errorStyle: const TextStyle(color: Colors.red, fontSize: 12),
              focusedErrorBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 2),
              ),
              errorBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.red, width: 2),
              ),
            ),
            validator: _loginValidator,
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
            "Enter the 6-digit OTP sent to your mobile",
            style: TextStyle(fontSize: 14, color: Colors.grey),
          ),
          SizedBox(height: size.height * 0.01),
          if (_isOtpLocked) ...[
            const SizedBox(height: 8),
            Text(
              "Locked due to too many attempts.\nTry again later.",
              style: TextStyle(color: Colors.red[700], fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ] else ...[
            SizedBox(height: size.height * 0.01),
            TextFormField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: 'OTP',
                labelStyle: TextStyle(
                  color: _otpHasError() ? Colors.red : Colors.grey,
                ),
                border: const OutlineInputBorder(),
                errorStyle: const TextStyle(color: Colors.red, fontSize: 12),
                focusedErrorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
                errorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red, width: 2),
                ),
              ),
              validator: _otpValidator,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submitOtp,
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
                    : const Text('Verify OTP'),
              ),
            ),
          ],
          const SizedBox(height: 20),
          TextButton(
            onPressed: _resendEnabled ? _resendOtp : null,
            child: _resendEnabled
                ? Text(
                    "Resend OTP",
                    style: const TextStyle(
                      color: Colors.deepPurple,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.grey, // default color
                      ),
                      children: [
                        const TextSpan(text: "Resend OTP in "),
                        TextSpan(
                          text: "$_resendCooldown s",
                          style: const TextStyle(
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          // Only show attempts message if attempts have been used
          if (_showAttemptsMessage && !_isOtpLocked)
            Text(
              "Attempts left: $_otpAttemptsLeft",
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

// --- Success/Error Snack ---
void showMasterMessage(
  BuildContext context,
  String message, {
  bool success = false,
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Icon(
              success ? Icons.check_circle : Icons.error,
              color: success ? Colors.green : Colors.red,
              size: 20,
            ),
          ),
        ],
      ),
      backgroundColor: Colors.white,
      behavior: SnackBarBehavior.floating,
      width: MediaQuery.of(context).size.width * 0.8,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(seconds: 1),
    ),
  );
}