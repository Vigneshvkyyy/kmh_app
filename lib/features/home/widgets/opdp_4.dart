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

/// A standalone widget for testing the Vitals GET API with the same UI design
/// as in PatientListPage.
class VitalsTesterPage4 extends StatefulWidget {
  /// Optional patient data to pre-fill the UI. If null, uses demo data.
  final Map<String, dynamic>? patientData;

  const VitalsTesterPage4({super.key, this.patientData});

  @override
  State<VitalsTesterPage4> createState() => _VitalsTesterPage4State();
}

class _VitalsTesterPage4State extends State<VitalsTesterPage4> {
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

  // Controllers for query params
  final TextEditingController _opAssessmentIdController =
      TextEditingController();
  final TextEditingController _admissionIdController = TextEditingController();

  // Error notifiers for validation
  final ValueNotifier<String?> _temperatureError = ValueNotifier(null);
  final ValueNotifier<String?> _pulseRateError = ValueNotifier(null);
  final ValueNotifier<String?> _respiratoryRateError = ValueNotifier(null);
  final ValueNotifier<String?> _spo2Error = ValueNotifier(null);
  final ValueNotifier<String?> _systolicError = ValueNotifier(null);
  final ValueNotifier<String?> _diastolicError = ValueNotifier(null);
  final ValueNotifier<String?> _painScoreError = ValueNotifier(null);

  final ValueNotifier<double> _bmi = ValueNotifier(0.0);
  final ValueNotifier<bool> _isFetching = ValueNotifier(false);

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
      // Pre-fill query params from patient data
      _admissionIdController.text = (_patient['admissionId'] ?? 297724)
          .toString();
      _opAssessmentIdController.text = (_patient['opAssessmentID'] ?? 1)
          .toString();
    } else {
      // Demo patient data for testing
      _patient = {
        'patientName': 'John Doe',
        'uhid': '1234567890',
        'admissionId': 297724,
        'opAssessmentID': 1,
      };
      _admissionIdController.text = '297724';
      _opAssessmentIdController.text = '1';
    }

    // Add listeners for BMI calculation
    _heightController.addListener(_calculateBMI);
    _weightController.addListener(_calculateBMI);

    // Initialize connectivity
    _initConnectivity();
    _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);

    // Get initial token on start
    _getInitialToken();

    // Auto-fetch vitals on load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchVitals();
    });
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

  void _populateFormFromData(Map<String, dynamic> vitalsData) {
    // Check if vitals data exists
    if (vitalsData['vitals'] != null) {
      final vitals = vitalsData['vitals'];

      _temperatureController.text = (vitals['temperature'] ?? '').toString();
      _pulseRateController.text = (vitals['pulseRate'] ?? '').toString();
      _respiratoryRateController.text = (vitals['respRate'] ?? '').toString();
      _spo2Controller.text = (vitals['spO2'] ?? '').toString();

      // Parse blood pressure
      if (vitals['bloodPressure'] != null &&
          vitals['bloodPressure'].contains('/')) {
        final bpParts = vitals['bloodPressure'].split('/');
        if (bpParts.length == 2) {
          _systolicController.text = bpParts[0];
          _diastolicController.text = bpParts[1];
        }
      }

      _painScoreController.text = (vitals['painScore'] ?? '').toString();
      _heightController.text = (vitals['height'] ?? '').toString();
      _weightController.text = (vitals['weight'] ?? '').toString();

      _calculateBMI();
    } else {
      // If no nested vitals object, try direct fields
      _temperatureController.text = (vitalsData['temperature'] ?? '')
          .toString();
      _pulseRateController.text = (vitalsData['pulseRate'] ?? '').toString();
      _respiratoryRateController.text = (vitalsData['respiratoryRate'] ?? '')
          .toString();
      _spo2Controller.text = (vitalsData['spO2'] ?? '').toString();

      if (vitalsData['systolic'] != null && vitalsData['diastolic'] != null) {
        _systolicController.text = vitalsData['systolic'].toString();
        _diastolicController.text = vitalsData['diastolic'].toString();
      }

      _painScoreController.text = (vitalsData['painScore'] ?? '').toString();
      _heightController.text = (vitalsData['height'] ?? '').toString();
      _weightController.text = (vitalsData['weight'] ?? '').toString();

      _calculateBMI();
    }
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

  /// Vitals GET API Method
  Future<void> _fetchVitals() async {
    if (_isFetching.value) return;

    // Validate query params
    String opAssessmentId = _opAssessmentIdController.text.trim();
    String admissionId = _admissionIdController.text.trim();

    if (opAssessmentId.isEmpty || admissionId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter OPAssessmentID and AdmissionID'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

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

    _isFetching.value = true;

    final location = '300300';
    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/get/Vitals/$location?OPAssessmentID=$opAssessmentId&AdmissionID=$admissionId',
    );

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              [Vitals] GET REQUEST                                 ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ URL: $url');
    print('║ OPAssessmentID: $opAssessmentId');
    print('║ AdmissionID: $admissionId');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.getUrl(url);
      request.headers.set('Authorization', 'Bearer $_currentAccessToken');
      request.headers.set('Accept', 'application/json');

      final response = await request.close();

      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals] GET RESPONSE                                ║',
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
        print('║ ✅ Vitals fetched successfully!');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        try {
          final jsonData = json.decode(responseBody);
          print('✅ Vitals API Response Data: $jsonData');

          if (jsonData['success'] == true) {
            final data = jsonData['data'];

            // Print the data in a readable format
            print(
              '\n╔══════════════════════════════════════════════════════════════════╗',
            );
            print(
              '║              [Vitals] FETCHED DATA                              ║',
            );
            print(
              '╠══════════════════════════════════════════════════════════════════╣',
            );
            print('║ Admission ID: ${data['admissionId']}');
            print('║ OPD Vitals ID: ${data['opdVitalsId']}');
            print('║ OPD Assessment ID: ${data['opdAssessmentId']}');
            print('║ Created By: ${data['createdBy']}');
            print('║ Created On: ${data['createdOn']}');
            print('║ Updated By: ${data['updatedBy']}');
            print('║ Updated On: ${data['updatedOn']}');
            print('║ Is Deleted: ${data['isDeleted']}');

            if (data['vitals'] != null) {
              final vitals = data['vitals'];
              print(
                '╠══════════════════════════════════════════════════════════════════╣',
              );
              print('║ VITALS DATA:');
              print('║   Temperature: ${vitals['temperature']} °F');
              print('║   Pulse Rate: ${vitals['pulseRate']} /min');
              print('║   Respiratory Rate: ${vitals['respRate']} /min');
              print('║   SPO2: ${vitals['spO2']} %');
              print('║   Blood Pressure: ${vitals['bloodPressure']} mmHg');
              print('║   Pain Score: ${vitals['painScore']} /10');
              print('║   Height: ${vitals['height']} cm');
              print('║   Weight: ${vitals['weight']} kg');
            }
            print(
              '╚══════════════════════════════════════════════════════════════════╝\n',
            );

            if (mounted) {
              // Populate the form with fetched data
              _populateFormFromData(data);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Vitals fetched successfully for ${_patient['patientName']}',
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
                  content: Text('Failed to fetch vitals: $message'),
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
                content: Text('Vitals fetched, but response parsing failed'),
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
            await _fetchVitals();
            if (currentRetry == _retryCount) {
              _retryCount = 0;
            }
            return;
          } else {
            print('❌ Token refresh failed for vitals fetch');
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
                'Error ${response.statusCode}: Failed to fetch vitals',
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
      _isFetching.value = false;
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
    _opAssessmentIdController.dispose();
    _admissionIdController.dispose();

    _temperatureError.dispose();
    _pulseRateError.dispose();
    _respiratoryRateError.dispose();
    _spo2Error.dispose();
    _systolicError.dispose();
    _diastolicError.dispose();
    _painScoreError.dispose();

    _bmi.dispose();
    _isFetching.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundLight,
      appBar: AppBar(
        title: const Text('Vitals Tester (GET API)'),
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

                    // Query Parameters Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBackground,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: greyBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.search,
                                size: 18,
                                color: primaryPurple,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Query Parameters',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'OPAssessmentID',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: greyBorder),
                                      ),
                                      child: TextField(
                                        controller: _opAssessmentIdController,
                                        decoration: const InputDecoration(
                                          hintText: 'Enter OPAssessmentID',
                                          hintStyle: TextStyle(fontSize: 14),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                        ),
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'AdmissionID',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: greyBorder),
                                      ),
                                      child: TextField(
                                        controller: _admissionIdController,
                                        decoration: const InputDecoration(
                                          hintText: 'Enter AdmissionID',
                                          hintStyle: TextStyle(fontSize: 14),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 12,
                                          ),
                                        ),
                                        keyboardType: TextInputType.number,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ValueListenableBuilder(
                            valueListenable: _isFetching,
                            builder: (context, fetching, child) {
                              return ElevatedButton.icon(
                                onPressed: fetching ? null : _fetchVitals,
                                icon: fetching
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.download_rounded,
                                        size: 18,
                                      ),
                                label: fetching
                                    ? const Text('Fetching...')
                                    : const Text('Fetch Vitals'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: infoBlue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Vitals Section
                    const Text(
                      'VITALS DATA',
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
                          false,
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
                          false,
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
                          false,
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
                          false,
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
                          false,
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

                    // Reset Button
                    Row(
                      children: [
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
                              'Reset Form',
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
                _fetchVitals();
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

/// Helper widget to easily test the Vitals GET API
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
            builder: (context) => VitalsTesterPage4(patientData: patientData),
          ),
        );
      },
      icon: const Icon(Icons.medical_services),
      label: const Text('Test Vitals GET API'),
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryPurple,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
