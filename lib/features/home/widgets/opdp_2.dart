import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

// Deep Purple color scheme (same as original)
const Color primaryPurple = Color(0xFF673AB7);
const Color primaryDarkPurple = Color(0xFF512DA8);
const Color successGreen = Color(0xFF2E7D32);
const Color warningOrange = Color(0xFFED6C02);
const Color infoBlue = Color(0xFF0288D1);
const Color textPrimary = Color(0xFF1E293B);
const Color textSecondary = Color(0xFF64748B);
const Color textLight = Color(0xFF94A3B8);
const Color backgroundLight = Color(0xFFF8FAFC);
const Color cardBackground = Colors.white;
const Color greyBorder = Color(0xFFE2E8F0);
const Color greyBackground = Color(0xFFF1F5F9);

/// A standalone widget for testing the Vitals API with the same UI design
/// as in PatientListPage.
class VitalsTesterPage extends StatefulWidget {
  /// Optional patient data to pre-fill the UI. If null, uses demo data.
  final Map<String, dynamic>? patientData;

  const VitalsTesterPage({super.key, this.patientData});

  @override
  State<VitalsTesterPage> createState() => _VitalsTesterPageState();
}

class _VitalsTesterPageState extends State<VitalsTesterPage> {
  // Controllers for all vitals fields
  final TextEditingController _temperatureController = TextEditingController();
  final TextEditingController _pulseRateController = TextEditingController();
  final TextEditingController _respiratoryRateController =
      TextEditingController();
  final TextEditingController _spo2Controller = TextEditingController();
  final TextEditingController _systolicController = TextEditingController();
  final TextEditingController _diastolicController = TextEditingController();
  final TextEditingController _painScoreController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();

  // Error notifiers for validation
  final ValueNotifier<String?> _temperatureError = ValueNotifier(null);
  final ValueNotifier<String?> _pulseRateError = ValueNotifier(null);
  final ValueNotifier<String?> _respiratoryRateError = ValueNotifier(null);
  final ValueNotifier<String?> _spo2Error = ValueNotifier(null);
  final ValueNotifier<String?> _systolicError = ValueNotifier(null);
  final ValueNotifier<String?> _diastolicError = ValueNotifier(null);
  final ValueNotifier<String?> _painScoreError = ValueNotifier(null);

  final ValueNotifier<double> _bmi = ValueNotifier(0.0);
  final ValueNotifier<bool> _isSubmitting = ValueNotifier(false);

  // API related variables
  String? _currentAccessToken;
  int _retryCount = 0;
  static const int maxRetries = 2;

  // Patient data (either passed or demo)
  late Map<String, dynamic> _patient;

  // Connectivity for network checks
  final Connectivity _connectivity = Connectivity();
  bool _isConnected = true;

  @override
  void initState() {
    super.initState();

    // Setup patient data
    if (widget.patientData != null) {
      _patient = widget.patientData!;
    } else {
      // Demo patient data for testing
      _patient = {
        'patientName': 'John Doe',
        'uhid': '1234567890',
        'admissionId': 297724, // Using the example admission ID
        'opAssessmentID': 0,
      };
    }

    // Add listeners for BMI calculation
    _heightController.addListener(_calculateBMI);
    _weightController.addListener(_calculateBMI);

    // Initialize connectivity
    _initConnectivity();
    _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);

    // Pre-fill demo values for testing (optional)
    _prefillDemoValues();

    // Get initial token on start
    _getInitialToken();
  }

  void _prefillDemoValues() {
    // Uncomment to pre-fill demo values for easier testing
    // _temperatureController.text = '96';
    // _pulseRateController.text = '40';
    // _respiratoryRateController.text = '25';
    // _spo2Controller.text = '60';
    // _systolicController.text = '80';
    // _diastolicController.text = '70';
    // _painScoreController.text = '5';
    // _heightController.text = '158';
    // _weightController.text = '57';
    // _calculateBMI();
  }

  Future<void> _getInitialToken() async {
    await _refreshAccessToken();
  }

  void _calculateBMI() {
    double height = double.tryParse(_heightController.text) ?? 0;
    double weight = double.tryParse(_weightController.text) ?? 0;

    if (height > 0 && weight > 0) {
      double heightInMeters = height / 100;
      _bmi.value = weight / (heightInMeters * heightInMeters);
    } else {
      _bmi.value = 0;
    }
  }

  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      _updateConnectionStatus(result);
    } catch (e) {
      print('Connectivity error: $e');
    }
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    final isConnected =
        results.isNotEmpty &&
        results.any((result) => result != ConnectivityResult.none);

    if (mounted) {
      setState(() {
        _isConnected = isConnected;
      });
    }
  }

  void _resetForm() {
    _temperatureController.clear();
    _pulseRateController.clear();
    _respiratoryRateController.clear();
    _spo2Controller.clear();
    _systolicController.clear();
    _diastolicController.clear();
    _painScoreController.clear();
    _heightController.clear();
    _weightController.clear();

    _temperatureError.value = null;
    _pulseRateError.value = null;
    _respiratoryRateError.value = null;
    _spo2Error.value = null;
    _systolicError.value = null;
    _diastolicError.value = null;
    _painScoreError.value = null;

    _bmi.value = 0.0;
  }

  bool _validateForm() {
    bool isValid = true;

    // Temperature validation
    double? temp = double.tryParse(_temperatureController.text);
    if (temp == null) {
      _temperatureError.value = 'Temperature is required';
      isValid = false;
    } else if (temp < 95 || temp > 106) {
      _temperatureError.value = 'Temperature should be between 95°F to 106°F';
      isValid = false;
    } else {
      _temperatureError.value = null;
    }

    // Pulse rate validation - must be integer
    int? pulse = int.tryParse(_pulseRateController.text);
    if (pulse == null) {
      _pulseRateError.value = 'Pulse rate is required';
      isValid = false;
    } else if (pulse < 30 || pulse > 220) {
      _pulseRateError.value = 'Pulse rate should be between 30 to 220 bpm';
      isValid = false;
    } else {
      _pulseRateError.value = null;
    }

    // Respiratory rate validation - must be integer
    int? respiratory = int.tryParse(_respiratoryRateController.text);
    if (respiratory == null) {
      _respiratoryRateError.value = 'Respiratory rate is required';
      isValid = false;
    } else if (respiratory < 8 || respiratory > 60) {
      _respiratoryRateError.value =
          'Respiratory rate should be between 8 to 60 breaths/min';
      isValid = false;
    } else {
      _respiratoryRateError.value = null;
    }

    // SPO2 validation - must be integer
    int? spo2 = int.tryParse(_spo2Controller.text);
    if (spo2 == null) {
      _spo2Error.value = 'SPO2 is required';
      isValid = false;
    } else if (spo2 < 50 || spo2 > 100) {
      _spo2Error.value = 'SPO2 should be between 50% to 100%';
      isValid = false;
    } else {
      _spo2Error.value = null;
    }

    // Systolic validation - must be integer
    int? systolic = int.tryParse(_systolicController.text);
    if (systolic == null) {
      _systolicError.value = 'Systolic pressure is required';
      isValid = false;
    } else if (systolic < 70 || systolic > 250) {
      _systolicError.value = 'Systolic should be between 70 and 250 mmHg';
      isValid = false;
    } else {
      _systolicError.value = null;
    }

    // Diastolic validation - must be integer
    int? diastolic = int.tryParse(_diastolicController.text);
    if (diastolic == null) {
      _diastolicError.value = 'Diastolic pressure is required';
      isValid = false;
    } else if (diastolic < 40 || diastolic > 150) {
      _diastolicError.value = 'Diastolic should be between 40 and 150 mmHg';
      isValid = false;
    } else {
      _diastolicError.value = null;
    }

    // Pain score validation - must be integer
    int? painScore = int.tryParse(_painScoreController.text);
    if (painScore == null) {
      _painScoreError.value = 'Pain score is required';
      isValid = false;
    } else if (painScore < 0 || painScore > 10) {
      _painScoreError.value = 'Pain score must be between 0 and 10';
      isValid = false;
    } else {
      _painScoreError.value = null;
    }

    return isValid;
  }

  Map<String, dynamic> _buildVitalsData() {
    // Parse values as integers
    int temperature = int.tryParse(_temperatureController.text) ?? 0;
    int pulseRate = int.tryParse(_pulseRateController.text) ?? 0;
    int respRate = int.tryParse(_respiratoryRateController.text) ?? 0;
    int spO2 = int.tryParse(_spo2Controller.text) ?? 0;
    int systolic = int.tryParse(_systolicController.text) ?? 0;
    int diastolic = int.tryParse(_diastolicController.text) ?? 0;
    int painScore = int.tryParse(_painScoreController.text) ?? 0;
    int height = int.tryParse(_heightController.text) ?? 0;
    int weight = int.tryParse(_weightController.text) ?? 0;

    String bloodPressure = '$systolic/$diastolic';
    String createdOn = DateTime.now().toUtc().toIso8601String();

    int admissionId = _patient['admissionId'] ?? 0;
    int opAssessmentID = _patient['opAssessmentID'] ?? 0;

    return {
      "admissionId": admissionId,
      "opdVitalsID": 0,
      "opdAssessmentID": opAssessmentID,
      "createdBy": 2708,
      "createdOn": createdOn,
      "updatedBy": 0,
      "updatedOn": createdOn,
      "isDeleted": false,
      "vitals": {
        "temperature": temperature,
        "pulseRate": pulseRate,
        "respRate": respRate,
        "spO2": spO2,
        "bloodPressure": bloodPressure,
        "painScore": painScore,
        "height": height,
        "weight": weight,
      },
    };
  }

  /// Refresh Token API
  Future<bool> _refreshAccessToken() async {
    try {
      final url = Uri.parse('https://drkmh.net/OneApiTest/api/v2/auth/refresh');

      final client = HttpClient();
      client.badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
      client.connectionTimeout = const Duration(seconds: 30);

      try {
        final request = await client.postUrl(url);

        request.headers.set('Content-Type', 'application/json');
        request.headers.set('Accept', 'application/json');

        final Map<String, dynamic> refreshBody = {
          "refreshToken": "MDY2MzM5NDc3MUBJUEFFTk9ITUs4MDcy",
          "userId": "2708",
          "roles": "Development",
        };

        final String body = json.encode(refreshBody);
        request.write(body);

        final response = await request.close();

        print(
          '\n╔══════════════════════════════════════════════════════════════════╗',
        );
        print(
          '║              [Vitals] REFRESH TOKEN RESPONSE                     ║',
        );
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ Status Code: ${response.statusCode}');

        if (response.statusCode == 200) {
          final responseBody = await response.transform(utf8.decoder).join();
          print('║ Response Body: $responseBody');
          print(
            '╠══════════════════════════════════════════════════════════════════╣',
          );
          print('║ ✅ TOKEN REFRESH SUCCESSFUL');

          final jsonData = json.decode(responseBody);

          if (jsonData['success'] == true) {
            final data = jsonData['data'];
            if (data != null && data['accessToken'] != null) {
              _currentAccessToken = data['accessToken'];
              print(
                '║ New Access Token: ${_currentAccessToken?.substring(0, 50)}...',
              );
              print(
                '╚══════════════════════════════════════════════════════════════════╝\n',
              );
              return true;
            }
          }
          print('║ ⚠️ API returned success=false or missing accessToken');
          print(
            '╚══════════════════════════════════════════════════════════════════╝\n',
          );
          return false;
        } else {
          final responseBody = await response.transform(utf8.decoder).join();
          print('║ Response Body: $responseBody');
          print(
            '╠══════════════════════════════════════════════════════════════════╣',
          );
          print('║ ❌ REFRESH TOKEN FAILED');
          print(
            '╚══════════════════════════════════════════════════════════════════╝\n',
          );
          return false;
        }
      } catch (e) {
        print(
          '\n╔══════════════════════════════════════════════════════════════════╗',
        );
        print(
          '║              [Vitals] REFRESH TOKEN ERROR                         ║',
        );
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ Error: $e');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        return false;
      } finally {
        client.close();
      }
    } catch (e) {
      print('Refresh token error: $e');
      return false;
    }
  }

  /// Vitals API Submission Method
  Future<void> _submitVitals() async {
    if (_isSubmitting.value) return;

    // Check if we have a valid token, if not get one
    if (_currentAccessToken == null) {
      bool tokenRefreshed = await _refreshAccessToken();
      if (!tokenRefreshed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unable to authenticate. Please try again.'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
    }

    // Check connectivity first
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (!currentlyConnected) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No internet connection. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // Validate form
    if (!_validateForm()) {
      return;
    }

    _isSubmitting.value = true;

    final location = '300300';
    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/add/Vitals/$location?location=$location',
    );

    final vitalsData = _buildVitalsData();

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              [Vitals] SUBMISSION REQUEST                          ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ URL: $url');
    print('║ Patient: ${_patient['patientName']}');
    print('║ UHID: ${_patient['uhid']}');
    print('║ Admission ID: ${_patient['admissionId']}');
    print('║ Assessment ID: ${_patient['opAssessmentID']}');
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ Vitals Data:');
    print('║   Temperature: ${vitalsData['vitals']['temperature']} °F');
    print('║   Pulse Rate: ${vitalsData['vitals']['pulseRate']} /min');
    print('║   Respiratory Rate: ${vitalsData['vitals']['respRate']} /min');
    print('║   SPO2: ${vitalsData['vitals']['spO2']} %');
    print('║   Blood Pressure: ${vitalsData['vitals']['bloodPressure']} mmHg');
    print('║   Pain Score: ${vitalsData['vitals']['painScore']} /10');
    print('║   Height: ${vitalsData['vitals']['height']} cm');
    print('║   Weight: ${vitalsData['vitals']['weight']} kg');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.postUrl(url);
      request.headers.set('Authorization', 'Bearer $_currentAccessToken');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');

      final String body = json.encode(vitalsData);
      print('📤 Request Body:');
      print('   $body');

      request.write(body);

      final response = await request.close();

      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals] SUBMISSION RESPONSE                         ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Status Code: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseBody = await response.transform(utf8.decoder).join();
        print('║ Response Body: $responseBody');
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ✅ Vitals saved successfully!');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        try {
          final jsonData = json.decode(responseBody);
          print('✅ Vitals API Response Data: $jsonData');

          if (jsonData['success'] == true) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Vitals saved successfully for ${_patient['patientName']}',
                  ),
                  backgroundColor: successGreen,
                  behavior: SnackBarBehavior.floating,
                ),
              );
              // Reset retry count on success
              _retryCount = 0;
            }
          } else {
            final message = jsonData['message'] ?? 'Unknown error';
            print('⚠️ Vitals API Error: $message');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to save vitals: $message'),
                  backgroundColor: Colors.red.shade400,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        } catch (e) {
          print('⚠️ Vitals API JSON parsing error: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Vitals saved, but response parsing failed'),
                backgroundColor: warningOrange,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } else if (response.statusCode == 401) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ⚠️ Unauthorized - Attempting token refresh...');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        if (_retryCount < maxRetries) {
          _retryCount++;
          bool tokenRefreshed = await _refreshAccessToken();

          if (tokenRefreshed && mounted) {
            // Reset retry count before retry
            int currentRetry = _retryCount;
            await _submitVitals();
            if (currentRetry == _retryCount) {
              _retryCount = 0;
            }
            return;
          } else {
            print('❌ Token refresh failed for vitals submission');
            _retryCount = 0;
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Session expired. Please try again.'),
                  backgroundColor: Colors.red,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        } else {
          _retryCount = 0;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Authentication failed. Please try again later.'),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } else {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ Vitals API Error Response:');
        print('║ Status: ${response.statusCode}');
        print('║ Body: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error ${response.statusCode}: Failed to save vitals',
              ),
              backgroundColor: Colors.red.shade400,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }

      client.close();
    } on SocketException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals] SOCKET EXCEPTION                            ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No internet connection. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on TimeoutException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals] TIMEOUT EXCEPTION                           ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Connection timeout. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals] UNEXPECTED ERROR                            ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      _isSubmitting.value = false;
      client.close();
    }
  }

  @override
  void dispose() {
    _temperatureController.dispose();
    _pulseRateController.dispose();
    _respiratoryRateController.dispose();
    _spo2Controller.dispose();
    _systolicController.dispose();
    _diastolicController.dispose();
    _painScoreController.dispose();
    _heightController.dispose();
    _weightController.dispose();

    _temperatureError.dispose();
    _pulseRateError.dispose();
    _respiratoryRateError.dispose();
    _spo2Error.dispose();
    _systolicError.dispose();
    _diastolicError.dispose();
    _painScoreError.dispose();

    _bmi.dispose();
    _isSubmitting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundLight,
      appBar: AppBar(
        title: const Text('Vitals Tester'),
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: !_isConnected
          ? _buildNoInternetUI()
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Patient Info Card
                    _buildPatientInfoCard(),
                    const SizedBox(height: 20),

                    // Vitals Section
                    const Text(
                      'VITALS',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Temperature
                    ValueListenableBuilder(
                      valueListenable: _temperatureError,
                      builder: (context, error, child) {
                        return _buildVitalInputField(
                          'Temperature',
                          '°F',
                          true,
                          Icons.thermostat_rounded,
                          _temperatureController,
                          error,
                          (value) => _temperatureError.value = null,
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Pulse Rate
                    ValueListenableBuilder(
                      valueListenable: _pulseRateError,
                      builder: (context, error, child) {
                        return _buildVitalInputField(
                          'Pulse Rate',
                          '/min',
                          true,
                          Icons.favorite_rounded,
                          _pulseRateController,
                          error,
                          (value) => _pulseRateError.value = null,
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Respiratory Rate
                    ValueListenableBuilder(
                      valueListenable: _respiratoryRateError,
                      builder: (context, error, child) {
                        return _buildVitalInputField(
                          'Respiratory Rate',
                          '/min',
                          true,
                          Icons.air_rounded,
                          _respiratoryRateController,
                          error,
                          (value) => _respiratoryRateError.value = null,
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // SPO2
                    ValueListenableBuilder(
                      valueListenable: _spo2Error,
                      builder: (context, error, child) {
                        return _buildVitalInputField(
                          'SPO2',
                          '%',
                          true,
                          Icons.bloodtype_rounded,
                          _spo2Controller,
                          error,
                          (value) => _spo2Error.value = null,
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Blood Pressure
                    ValueListenableBuilder(
                      valueListenable: _systolicError,
                      builder: (context, systolicErr, child) {
                        return ValueListenableBuilder(
                          valueListenable: _diastolicError,
                          builder: (context, diastolicErr, child) {
                            return _buildBloodPressureField(
                              _systolicController,
                              _diastolicController,
                              systolicErr,
                              diastolicErr,
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Pain Score
                    ValueListenableBuilder(
                      valueListenable: _painScoreError,
                      builder: (context, error, child) {
                        return _buildVitalInputField(
                          'Pain Score',
                          '/10',
                          true,
                          Icons.heart_broken_rounded,
                          _painScoreController,
                          error,
                          (value) => _painScoreError.value = null,
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Height & Weight Row
                    Row(
                      children: [
                        Expanded(
                          child: _buildVitalInputField(
                            'Height',
                            'cm',
                            false,
                            Icons.height_rounded,
                            _heightController,
                            null,
                            (value) {},
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildVitalInputField(
                            'Weight',
                            'kg',
                            false,
                            Icons.monitor_weight_rounded,
                            _weightController,
                            null,
                            (value) {},
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // BMI Display
                    ValueListenableBuilder(
                      valueListenable: _bmi,
                      builder: (context, bmiValue, child) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: greyBackground,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'BMI',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: textSecondary,
                                ),
                              ),
                              Text(
                                bmiValue > 0
                                    ? '${bmiValue.toStringAsFixed(1)} kg/m²'
                                    : '-- kg/m²',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // Submit and Reset Buttons
                    Row(
                      children: [
                        Expanded(
                          child: ValueListenableBuilder(
                            valueListenable: _isSubmitting,
                            builder: (context, submitting, child) {
                              return ElevatedButton(
                                onPressed: submitting ? null : _submitVitals,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  backgroundColor: primaryPurple,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: submitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Text('Submit'),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _resetForm,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: BorderSide(color: greyBorder),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Text(
                              'Reset',
                              style: TextStyle(color: textSecondary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildPatientInfoCard() {
    String name = _patient['patientName'] ?? 'Unknown Patient';
    String uhid = _patient['uhid']?.toString() ?? 'N/A';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primaryPurple, primaryDarkPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primaryPurple.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'UHID: $uhid',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalInputField(
    String label,
    String unit,
    bool required,
    IconData icon,
    TextEditingController controller,
    String? errorText,
    Function(String) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
            if (required) ...[
              const SizedBox(width: 4),
              Text(
                '*',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.red.shade400,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: errorText != null ? Colors.red.shade300 : greyBorder,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: greyBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    decoration: InputDecoration(
                      hintText: 'Enter value',
                      hintStyle: TextStyle(color: textLight, fontSize: 14),
                      border: InputBorder.none,
                      errorText: null,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 14,
                    color: textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 8),
            child: Text(
              errorText,
              style: TextStyle(fontSize: 12, color: Colors.red.shade600),
            ),
          ),
      ],
    );
  }

  Widget _buildBloodPressureField(
    TextEditingController systolicController,
    TextEditingController diastolicController,
    String? systolicError,
    String? diastolicError,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.speed_rounded, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            const Text(
              'Blood Pressure',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            Text(
              '*',
              style: TextStyle(
                fontSize: 16,
                color: Colors.red.shade400,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: systolicError != null
                            ? Colors.red.shade300
                            : greyBorder,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: greyBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: systolicController,
                        decoration: InputDecoration(
                          hintText: 'Systolic',
                          hintStyle: TextStyle(color: textLight, fontSize: 14),
                          border: InputBorder.none,
                          errorText: null,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ),
                  if (systolicError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        systolicError,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.red.shade600,
                        ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '/',
                style: TextStyle(
                  fontSize: 24,
                  color: textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: diastolicError != null
                            ? Colors.red.shade300
                            : greyBorder,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: greyBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: diastolicController,
                        decoration: InputDecoration(
                          hintText: 'Diastolic',
                          hintStyle: TextStyle(color: textLight, fontSize: 14),
                          border: InputBorder.none,
                          errorText: null,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ),
                  if (diastolicError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        diastolicError,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.red.shade600,
                        ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'mmHg',
                style: TextStyle(
                  fontSize: 14,
                  color: textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNoInternetUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: warningOrange.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off_rounded,
                size: 32,
                color: warningOrange,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "No Internet",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Check your connection",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {});
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                "RETRY",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Helper widget to easily test the Vitals API
class VitalsTesterButton extends StatelessWidget {
  /// Optional patient data to pass to the tester page
  final Map<String, dynamic>? patientData;

  const VitalsTesterButton({super.key, this.patientData});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VitalsTesterPage(patientData: patientData),
          ),
        );
      },
      icon: const Icon(Icons.medical_services),
      label: const Text('Test Vitals API'),
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
