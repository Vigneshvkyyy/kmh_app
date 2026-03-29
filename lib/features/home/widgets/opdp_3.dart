// test_outpatient_api.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';

class OutPatientAppointmentsTest extends StatefulWidget {
  const OutPatientAppointmentsTest({super.key});

  @override
  State<OutPatientAppointmentsTest> createState() =>
      _OutPatientAppointmentsTestState();
}

class _OutPatientAppointmentsTestState
    extends State<OutPatientAppointmentsTest> {
  bool _isLoading = false;
  String _apiResponse = '';
  String _errorMessage = '';
  List<Map<String, dynamic>> _appointments = [];
  bool _hasData = false;

  // Token management
  String? _currentAccessToken;
  bool _isRefreshingToken = false;
  int _retryCount = 0;
  static const int maxRetries = 2;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  bool _isConnected = true;

  final TextEditingController _uhidController = TextEditingController(
    text: '547666',
  );
  final TextEditingController _fromDateController = TextEditingController(
    text: '2025-03-29',
  );
  final TextEditingController _toDateController = TextEditingController(
    text: '2025-03-29',
  );

  @override
  void initState() {
    super.initState();
    _initConnectivity();
    _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);
    // Get initial token when page loads
    _getInitialToken();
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

  Future<void> _getInitialToken() async {
    await _refreshAccessToken();
  }

  /// Refresh Token API - Gets new access token
  Future<bool> _refreshAccessToken() async {
    if (_isRefreshingToken) return false;
    _isRefreshingToken = true;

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
          '║              REFRESH TOKEN API RESPONSE                           ║',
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
              setState(() {
                _currentAccessToken = data['accessToken'];
              });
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
          '║              REFRESH TOKEN ERROR                                   ║',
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
    } finally {
      _isRefreshingToken = false;
    }
  }

  Future<void> _fetchAppointments() async {
    // Check if we have a valid token
    if (_currentAccessToken == null) {
      bool tokenRefreshed = await _refreshAccessToken();
      if (!tokenRefreshed) {
        setState(() {
          _errorMessage = 'Unable to authenticate. Please try again.';
        });
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _apiResponse = '';
      _errorMessage = '';
      _appointments = [];
      _hasData = false;
    });

    const location = '300300';
    final fromDate = _fromDateController.text.trim();
    final toDate = _toDateController.text.trim();
    final uhid = _uhidController.text.trim();

    if (uhid.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Please enter UHID';
      });
      return;
    }

    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/get/OutPatientAppointments/$location?fromDate=$fromDate&toDate=$toDate&uhid=$uhid',
    );

    print('\n');
    print(
      '╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              OUTPATIENT APPOINTMENTS API TEST                    ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ URL: $url');
    print('║ Location: $location');
    print('║ From Date: $fromDate');
    print('║ To Date: $toDate');
    print('║ UHID: $uhid');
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
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');

      final response = await request.close();

      final responseBody = await response.transform(utf8.decoder).join();

      print(
        '╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              API RESPONSE                                         ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Status Code: ${response.statusCode}');
      print('║ Status Reason: ${response.reasonPhrase}');
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ RESPONSE BODY:');
      print('║ ');

      final lines = responseBody.split('\n');
      for (var line in lines) {
        print('║ $line');
      }

      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );

      if (response.statusCode == 200) {
        try {
          final jsonData = json.decode(responseBody);
          print('║ PARSED JSON DATA:');
          print('║ Success: ${jsonData['success']}');
          print('║ Message: ${jsonData['message']}');

          setState(() {
            _apiResponse = json.encode(jsonData);
            _hasData = true;
          });

          if (jsonData['success'] == true && jsonData['data'] != null) {
            final data = jsonData['data'];
            if (data is List) {
              print('║ Data Type: List');
              print('║ Number of appointments: ${data.length}');

              List<Map<String, dynamic>> appointmentsList = [];

              if (data.isNotEmpty) {
                print(
                  '╠══════════════════════════════════════════════════════════════════╣',
                );
                print('║ APPOINTMENT DETAILS:');
                for (var i = 0; i < data.length; i++) {
                  final appointment = data[i];
                  print('║ ');
                  print('║ Appointment ${i + 1}:');
                  print(
                    '║   - Patient Name: ${appointment['patientName'] ?? 'N/A'}',
                  );
                  print('║   - UHID: ${appointment['uhid'] ?? 'N/A'}');
                  print('║   - Age: ${appointment['age1'] ?? 'N/A'}');
                  print('║   - Gender: ${appointment['gender'] ?? 'N/A'}');
                  print('║   - Mobile: ${appointment['mobileNo'] ?? 'N/A'}');
                  print(
                    '║   - Appointment Date: ${appointment['appointmentDate'] ?? 'N/A'}',
                  );
                  print(
                    '║   - Appointment Time: ${appointment['approxOPTime'] ?? 'N/A'}',
                  );
                  print(
                    '║   - Booking Mode: ${appointment['bookingMode'] ?? 'N/A'}',
                  );
                  print('║   - Status: ${appointment['app_Status'] ?? 'N/A'}');
                  print(
                    '║   - Purpose: ${appointment['purposeofVisit'] ?? 'N/A'}',
                  );
                  print(
                    '║   - Appointment ID: ${appointment['opAppointmentID'] ?? 'N/A'}',
                  );
                  print(
                    '║   - Physician Visit ID: ${appointment['physicianVisitID'] ?? 'N/A'}',
                  );

                  Map<String, dynamic> mappedAppointment = {
                    'patientName': appointment['patientName'] ?? 'Unknown',
                    'uhid': appointment['uhid']?.toString() ?? '',
                    'age': appointment['age1']?.toString() ?? '0 Years',
                    'gender': appointment['gender'] ?? 'Male',
                    'mobileNo': appointment['mobileNo']?.toString() ?? '',
                    'appointmentDate':
                        appointment['appointmentDate']?.toString() ?? '',
                    'approxOPTime':
                        appointment['approxOPTime']?.toString() ?? '',
                    'bookingMode': appointment['bookingMode'] ?? 'Appointment',
                    'app_Status': appointment['app_Status'] ?? 'Scheduled',
                    'purposeofVisit': appointment['purposeofVisit'] ?? 'C',
                    'opAppointmentID': appointment['opAppointmentID'] ?? 0,
                    'physicianVisitID': appointment['physicianVisitID'] ?? 0,
                  };
                  appointmentsList.add(mappedAppointment);
                }

                setState(() {
                  _appointments = appointmentsList;
                });
              } else {
                print('║ No appointments found for this UHID');
                setState(() {
                  _errorMessage = 'No appointments found for UHID: $uhid';
                });
              }
            } else {
              print('║ Data Type: ${data.runtimeType}');
              print('║ Data: $data');
              setState(() {
                _errorMessage = 'Invalid data format received';
              });
            }
          } else {
            final message = jsonData['message'] ?? 'Unknown error';
            print('║ API returned success=false');
            print('║ Message: $message');
            setState(() {
              _errorMessage = 'API Error: $message';
            });
          }
        } catch (e) {
          print('║ JSON Parsing Error: $e');
          setState(() {
            _errorMessage = 'JSON Parsing Error: $e';
          });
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
            int currentRetry = _retryCount;
            await _fetchAppointments();
            if (currentRetry == _retryCount) {
              _retryCount = 0;
            }
            return;
          } else {
            print('❌ Token refresh failed');
            _retryCount = 0;
            setState(() {
              _errorMessage = 'Session expired. Please try again.';
            });
          }
        } else {
          _retryCount = 0;
          setState(() {
            _errorMessage = 'Unable to authenticate. Please try again later.';
          });
        }
      } else if (response.statusCode == 204) {
        print('║ Status: 204 No Content');
        setState(() {
          _errorMessage = 'No content received (204) - No appointments found';
        });
      } else {
        print('║ Error Response: $responseBody');
        setState(() {
          _errorMessage = 'HTTP Error ${response.statusCode}: $responseBody';
        });
      }

      print('║ ');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );

      client.close();
    } on SocketException catch (e) {
      print('Socket Exception: $e');
      setState(() {
        _errorMessage = 'No internet connection. Please check your network.';
        _isConnected = false;
      });
    } on TimeoutException catch (e) {
      print('Timeout Exception: $e');
      setState(() {
        _errorMessage = 'Connection timeout. Please try again.';
      });
    } catch (e) {
      print('Unexpected Error: $e');
      setState(() {
        _errorMessage = 'Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
      client.close();
    }
  }

  @override
  void dispose() {
    _uhidController.dispose();
    _fromDateController.dispose();
    _toDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OutPatient Appointments Test'),
        backgroundColor: const Color(0xFF673AB7),
        foregroundColor: Colors.white,
      ),
      body: !_isConnected
          ? _buildNoInternetUI()
          : Column(
              children: [
                // Input Form
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _uhidController,
                        decoration: const InputDecoration(
                          labelText: 'UHID',
                          border: OutlineInputBorder(),
                          hintText: 'Enter UHID (e.g., 547666)',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _fromDateController,
                              decoration: const InputDecoration(
                                labelText: 'From Date',
                                border: OutlineInputBorder(),
                                hintText: 'YYYY-MM-DD',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _toDateController,
                              decoration: const InputDecoration(
                                labelText: 'To Date',
                                border: OutlineInputBorder(),
                                hintText: 'YYYY-MM-DD',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _fetchAppointments,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF673AB7),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : const Text('Fetch Appointments'),
                        ),
                      ),
                    ],
                  ),
                ),

                // Results Section
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_errorMessage.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: Colors.red.shade700,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage,
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        if (_hasData && _appointments.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            'Appointments Found: ${_appointments.length}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ..._appointments.asMap().entries.map((entry) {
                            final index = entry.key;
                            final appointment = entry.value;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF673AB7,
                                          ).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${index + 1}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF673AB7),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              appointment['patientName'] ??
                                                  'Unknown',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            Text(
                                              'UHID: ${appointment['uhid'] ?? 'N/A'}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 24),
                                  _buildInfoRow(
                                    'Age',
                                    appointment['age'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Gender',
                                    appointment['gender'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Mobile',
                                    appointment['mobileNo'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Date',
                                    appointment['appointmentDate'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Time',
                                    appointment['approxOPTime'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Mode',
                                    appointment['bookingMode'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Status',
                                    appointment['app_Status'] ?? 'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Purpose',
                                    appointment['purposeofVisit'] == 'C'
                                        ? 'Consultation'
                                        : 'Follow-up',
                                  ),
                                  _buildInfoRow(
                                    'Appointment ID',
                                    appointment['opAppointmentID']
                                            ?.toString() ??
                                        'N/A',
                                  ),
                                  _buildInfoRow(
                                    'Physician Visit ID',
                                    appointment['physicianVisitID']
                                            ?.toString() ??
                                        'N/A',
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],

                        if (_hasData &&
                            _appointments.isEmpty &&
                            _errorMessage.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    size: 48,
                                    color: Colors.grey,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No appointments found',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        if (_apiResponse.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade900,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Raw API Response:',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SelectableText(
                                  _apiResponse,
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontSize: 10,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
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
                color: const Color(0xFFED6C02).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 32,
                color: Color(0xFFED6C02),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "No Internet",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Check your connection",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                setState(() {
                  _isConnected = true;
                });
                await _refreshAccessToken();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF673AB7),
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
