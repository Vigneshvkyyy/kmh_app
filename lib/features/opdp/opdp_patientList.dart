// ignore_for_file: unused_field, unused_element, avoid_print

import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';

class PatientButtonConfig {
  final Map<String, dynamic>? mainButton;
  final List<Map<String, dynamic>> swipeActions;

  PatientButtonConfig({required this.mainButton, required this.swipeActions});
}

class PatientListPage extends StatefulWidget {
  final String doctorName;
  final String specialization;
  final String date;
  final String time;
  final List<Map<String, dynamic>> patients;
  final String appointmentId;
  final String physicianVisitId;

  const PatientListPage({
    super.key,
    required this.doctorName,
    required this.specialization,
    required this.date,
    required this.time,
    required this.patients,
    required this.appointmentId,
    required this.physicianVisitId,
  });

  @override
  State<PatientListPage> createState() => _PatientListPageState();
}

class _PatientListPageState extends State<PatientListPage>
    with TickerProviderStateMixin {
  late final ScrollController _scrollController;

  late AnimationController _animationController;
  late AnimationController _headerAnimationController;
  late Animation<double> _headerScaleAnimation;
  late Animation<Offset> _headerSlideAnimation;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String _selectedFilter = 'All';
  bool _showFilters = false;
  bool _isRefreshing = false;

  double _appBarOpacity = 1.0;
  double _appBarHeight = 90;
  bool _isScrolled = false;

  bool _isLoading = true;
  bool _isConnected = true;
  String _apiResponse = '';
  String _apiErrorDetails = '';
  bool _isFetching = false;

  // API Call tracking
  int _activeApiCalls = 0;

  final Map<String, Map<String, dynamic>> _patientVitalsMap = {};

  String? _currentAccessToken;
  String? _currentRefreshToken;
  int _retryCount = 0;
  static const int maxRetries = 2;

  final String _username = "vigneshR";
  final String _password = "123";
  final int _location = 300300;

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  List<Map<String, dynamic>> _apiPatients = [];

  // Assessment API response data
  String _assessmentResponse = '';
  Map<String, dynamic>? _assessmentData;
  bool _isAssessmentLoading = false;

  // Walk-In API response data
  String _walkInApiResponse = '';
  Map<String, dynamic>? _walkInApiData;
  bool _isWalkInApiLoading = false;
  String _walkInApiError = '';

  final Color primaryPurple = const Color(0xFF673AB7);
  final Color primaryDarkPurple = const Color(0xFF512DA8);
  final Color successGreen = const Color(0xFF2E7D32);
  final Color warningOrange = const Color(0xFFED6C02);
  final Color infoBlue = const Color(0xFF0288D1);
  final Color textPrimary = const Color(0xFF1E293B);
  final Color textSecondary = const Color(0xFF64748B);
  final Color textLight = const Color(0xFF94A3B8);
  final Color backgroundLight = const Color(0xFFF8FAFC);
  final Color cardBackground = Colors.white;
  final Color greyBorder = const Color(0xFFE2E8F0);
  final Color greyBackground = const Color(0xFFF1F5F9);
  final Color statusRed = const Color(0xFFD32F2F);
  final Color statusYellow = const Color(0xFFFBC02D);

  // ---------- Priority & Sorting ----------
  int _getStatusPriority(String status) {
    switch (status.toLowerCase().trim()) {
      case 'check-in':
      case 'checked-in':
        return 1;
      case 'pause':
      case 'paused':
        return 2;
      case 'visited':
      case 'arrived':
      case 'walk-in':
        return 3;
      case 'no show':
        return 4;
      case 'check-out':
      case 'checked-out':
      case 'not visited':
        return 5;
      default:
        return 5;
    }
  }

  List<Map<String, dynamic>> get _sortedPatients {
    final sorted = List<Map<String, dynamic>>.from(_apiPatients);
    sorted.sort((a, b) {
      final statusA = a['att_Status']?.toString() ?? 'Not Visited';
      final statusB = b['att_Status']?.toString() ?? 'Not Visited';
      final priorityA = _getStatusPriority(statusA);
      final priorityB = _getStatusPriority(statusB);
      if (priorityA != priorityB) return priorityA.compareTo(priorityB);
      final timeA = a['approxOPTime']?.toString() ?? '';
      final timeB = b['approxOPTime']?.toString() ?? '';
      return timeA.compareTo(timeB);
    });
    return sorted;
  }

  List<Map<String, dynamic>> get filteredPatients {
    List<Map<String, dynamic>> patients = _sortedPatients;

    if (patients.isEmpty) return [];
    if (_searchQuery.isEmpty && _selectedFilter == 'All') return patients;

    return patients.where((patient) {
      String name = patient['patientName']?.toString() ?? '';
      String uhid = patient['uhid']?.toString() ?? '';
      String mobile = patient['mobileNo']?.toString() ?? '';

      bool matchesSearch =
          _searchQuery.isEmpty ||
          name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          uhid.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          mobile.contains(_searchQuery);

      bool matchesFilter =
          _selectedFilter == 'All' ||
          (_selectedFilter == 'New' &&
              (patient['uhid'] == null ||
                  patient['uhid'].toString().isEmpty ||
                  patient['uhid'] == 0)) ||
          (_selectedFilter == 'Appointment' &&
              patient['bookingMode'] == 'Appointment') ||
          (_selectedFilter == 'Walk-in' &&
              patient['bookingMode'] == 'Walk-In') ||
          (_selectedFilter == 'Visited' &&
              patient['att_Status'] == 'Visited') ||
          (_selectedFilter == 'Consultation' &&
              patient['purposeofVisit'] == 'C') ||
          (_selectedFilter == 'Review' && patient['purposeofVisit'] == 'F');

      return matchesSearch && matchesFilter;
    }).toList();
  }

  int get totalPatients => _apiPatients.length;

  @override
  void initState() {
    super.initState();

    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _headerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _headerScaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(
        parent: _headerAnimationController,
        curve: Curves.easeOutBack,
      ),
    );

    _headerSlideAnimation =
        Tween<Offset>(begin: const Offset(0, -0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _headerAnimationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _animationController.forward();
    _headerAnimationController.forward();

    _searchController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(() {});

    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isConnected) {
        _initializeApp();
      } else {
        setState(() {
          _isLoading = false;
          _apiResponse = 'No internet connection.';
          _apiErrorDetails = 'Please check your network settings';
        });
      }
    });
  }

  // Initialize app - get token first, then fetch patients
  Future<void> _initializeApp() async {
    print('========================================');
    print('🚀 Initializing app...');
    print('📍 physicianVisitId: ${widget.physicianVisitId}');
    print('📍 appointmentId: ${widget.appointmentId}');
    print('✅ REAL API MODE ENABLED - API calls will update the database');
    print('========================================');

    bool tokenSuccess = await _loginAndGetToken();

    if (tokenSuccess) {
      print('✅ Token obtained successfully');
      await _fetchPatientsWithToken();
      print(
        '✅ Patients loaded. API will update database when buttons are clicked.',
      );
    } else {
      print('❌ Failed to get token');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _apiResponse = 'Authentication failed';
          _apiErrorDetails = 'Unable to obtain access token';
        });
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final scrollOffset = _scrollController.offset;
    final scrolled = scrollOffset > 20;
    if (scrolled != _isScrolled) {
      setState(() {
        _isScrolled = scrolled;
        _appBarHeight = scrolled ? 85 : 100;
        _appBarOpacity = scrolled ? 0.95 : 1.0;
      });
    }
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _animationController.dispose();
    _headerAnimationController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  // ====================== REAL API CALLS ======================
  Future<void> _callAppointmentPatientApi(
    Map<String, dynamic> patient,
    int customStatus,
  ) async {
    // Map status to readable name
    String statusName = '';
    switch (customStatus) {
      case -1:
        statusName = 'Not Visited';
        break;
      case 0:
        statusName = 'Arrived';
        break;
      case 1:
        statusName = 'Check-In';
        break;
      case 2:
        statusName = 'Check-Out';
        break;
      case 6:
        statusName = 'Pause';
        break;
      default:
        statusName = 'Unknown';
    }

    // Build request data
    final int opAppointmentID = patient['opAppointmentID'] ?? 0;
    final String billNumber = patient['billNumber']?.toString() ?? '0';
    final int physicianVisitId = int.tryParse(widget.physicianVisitId) ?? 0;
    final int createdBy = 2708;
    final String remarks = 'remarks';

    final Map<String, String> queryParams = {
      'OPAppointmentID': opAppointmentID.toString(),
      'Status': customStatus.toString(),
      'BillNumber': billNumber.isNotEmpty ? billNumber : '0',
      'PhysicianVisitId': physicianVisitId.toString(),
      'CreatedBy': createdBy.toString(),
      'Remarks': remarks,
    };

    final uri = Uri.parse(
      'https://drkmh.net/OneApi/api/v2/opdp/add/Assessment/AppointmentPatient/300300',
    ).replace(queryParameters: queryParams);

    // Check for token
    if (_currentAccessToken == null) {
      print('❌ Appointment API: No token available');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Authentication error. Please try again.'),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    // Check for valid opAppointmentID
    if (opAppointmentID == 0) {
      print('❌ Invalid opAppointmentID (0)');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Invalid appointment data. Please refresh and try again.',
            ),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    setState(() {
      _isAssessmentLoading = true;
      _activeApiCalls++;
    });

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.postUrl(uri);
      request.headers.set('Authorization', 'Bearer $_currentAccessToken');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');
      request.write('');

      print(
        '📡 Sending AppointmentPatient API request with Status=$customStatus ($statusName)...',
      );

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      print(
        '📥 AppointmentPatient API Response Status: ${response.statusCode}',
      );
      print('📥 Response Body: $responseBody');

      if (response.statusCode == 200 || response.statusCode == 201) {
        String successMessage = '';
        String apiMessage = '';
        try {
          final jsonData = json.decode(responseBody);
          if (jsonData['success'] == true) {
            apiMessage =
                jsonData['data']?['infoMessage'] ??
                jsonData['message'] ??
                'Patient $statusName information has been saved successfully';
            successMessage = '✅ API Success! $apiMessage';
            print(
              '✅ AppointmentPatient API: SUCCESS for ${patient['patientName']} - DATABASE UPDATED',
            );
          } else {
            apiMessage = jsonData['message'] ?? 'API returned success=false';
            successMessage = '⚠️ $apiMessage';
            print(
              '⚠️ API returned success=false for ${patient['patientName']}',
            );
          }
        } catch (e) {
          apiMessage =
              'Patient $statusName information has been saved successfully';
          successMessage = '✅ $apiMessage';
        }

        if (mounted) {
          setState(() {
            _assessmentResponse = responseBody;
            _isAssessmentLoading = false;
            _activeApiCalls--;
          });
        }

        // Update local UI state
        setState(() {
          patient['attendedStatus'] = customStatus;
          switch (customStatus) {
            case -1:
              patient['att_Status'] = 'Not Visited';
              break;
            case 0:
              patient['att_Status'] = 'Arrived';
              break;
            case 1:
              patient['att_Status'] = 'Check-In';
              break;
            case 2:
              patient['att_Status'] = 'Check-Out';
              break;
            case 6:
              patient['att_Status'] = 'Paused';
              break;
          }
          int index = _apiPatients.indexWhere(
            (p) => p['opAppointmentID'] == patient['opAppointmentID'],
          );
          if (index != -1) {
            _apiPatients[index]['attendedStatus'] = patient['attendedStatus'];
            _apiPatients[index]['att_Status'] = patient['att_Status'];
          }
        });

        // Show success snackbar with API message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(apiMessage),
              backgroundColor: successGreen,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else if (response.statusCode == 401) {
        print('⚠️ 401 Unauthorized - Token expired');
        bool refreshed = await _loginAndGetToken();
        if (refreshed && mounted) {
          print('🔄 Token refreshed, retrying...');
          await _callAppointmentPatientApi(patient, customStatus);
          client.close();
          return;
        } else {
          String errorMsg = 'Authentication failed. Please try again.';
          if (mounted) {
            setState(() {
              _assessmentResponse = errorMsg;
              _isAssessmentLoading = false;
              _activeApiCalls--;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(errorMsg),
                backgroundColor: Colors.red.shade400,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      } else {
        String errorMsg = '';
        try {
          final jsonData = json.decode(responseBody);
          errorMsg = jsonData['message'] ?? 'Server error occurred';
        } catch (e) {
          errorMsg = 'HTTP ${response.statusCode}: Server error occurred';
        }

        print('❌ AppointmentPatient API FAILED: ${response.statusCode}');
        if (mounted) {
          setState(() {
            _assessmentResponse = errorMsg;
            _isAssessmentLoading = false;
            _activeApiCalls--;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: Colors.red.shade400,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      String errorMsg = 'Network error: ${e.toString()}';
      print('❌ Network error: $e');
      if (mounted) {
        setState(() {
          _assessmentResponse = errorMsg;
          _isAssessmentLoading = false;
          _activeApiCalls--;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      client.close();
    }
  }

  Future<void> _callWalkInPatientApi(Map<String, dynamic> patient) async {
    // Build request details
    final String physicianVisitId = widget.physicianVisitId;
    String billNumber = patient['billNumber']?.toString() ?? '';
    if (billNumber.isEmpty || billNumber == 'null') {
      billNumber = '0';
    }
    const String checkIn = 'true';
    const String createdBy = '2708';

    final uri =
        Uri.parse(
          'https://drkmh.net/OneApi/api/v2/opdp/add/Assessment/WalkInPatient/300300',
        ).replace(
          queryParameters: {
            'PhysicianVisitId': physicianVisitId,
            'BillNumber': billNumber,
            'CheckIn': checkIn,
            'CreatedBy': createdBy,
          },
        );

    if (_currentAccessToken == null) {
      print('❌ Walk-In API: No token available');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Authentication error. Please try again.'),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    setState(() {
      _isWalkInApiLoading = true;
      _walkInApiError = '';
      _walkInApiResponse = '';
      _walkInApiData = null;
      _activeApiCalls++;
    });

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.postUrl(uri);
      request.headers.set('Authorization', 'Bearer $_currentAccessToken');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');
      request.write('');

      print('📡 Sending WalkInPatient API request...');

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      print('📥 Walk-In Patient API Response Status: ${response.statusCode}');
      print('📥 Response Body: $responseBody');

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        String apiMessage = '';
        try {
          final jsonData = json.decode(responseBody);
          if (jsonData['success'] == true) {
            apiMessage =
                jsonData['data']?['infoMessage'] ??
                jsonData['message'] ??
                'Walk-In patient check-in has been saved successfully';
            print(
              '✅ WalkInPatient API: SUCCESS for ${patient['patientName']} - DATABASE UPDATED',
            );

            // Update local UI state
            setState(() {
              patient['attendedStatus'] = 0;
              patient['att_Status'] = 'Arrived';
              int index = _apiPatients.indexWhere(
                (p) => p['opAppointmentID'] == patient['opAppointmentID'],
              );
              if (index != -1) {
                _apiPatients[index]['attendedStatus'] =
                    patient['attendedStatus'];
                _apiPatients[index]['att_Status'] = patient['att_Status'];
              }
            });
          } else {
            apiMessage = jsonData['message'] ?? 'API returned success=false';
            print(
              '⚠️ API returned success=false for ${patient['patientName']}',
            );
          }
        } catch (e) {
          apiMessage = 'Walk-In patient check-in has been saved successfully';
        }

        setState(() {
          _walkInApiResponse = responseBody;
          _isWalkInApiLoading = false;
          _activeApiCalls--;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(apiMessage),
              backgroundColor: successGreen,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else if (response.statusCode == 401) {
        print('⚠️ 401 Unauthorized - Token expired');
        bool refreshed = await _loginAndGetToken();
        if (refreshed && mounted) {
          print('🔄 Token refreshed, retrying...');
          await _callWalkInPatientApi(patient);
          return;
        } else {
          String errorMsg = 'Authentication failed. Please try again.';
          setState(() {
            _walkInApiError = errorMsg;
            _isWalkInApiLoading = false;
            _activeApiCalls--;
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(errorMsg),
                backgroundColor: Colors.red.shade400,
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      } else {
        String errorMsg = '';
        try {
          final jsonData = json.decode(responseBody);
          errorMsg = jsonData['message'] ?? 'Server error occurred';
        } catch (e) {
          errorMsg = 'HTTP ${response.statusCode}: Server error occurred';
        }

        setState(() {
          _walkInApiError = errorMsg;
          _walkInApiResponse = responseBody;
          _isWalkInApiLoading = false;
          _activeApiCalls--;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: Colors.red.shade400,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        print('❌ WalkInPatient API FAILED: ${response.statusCode}');
      }
    } catch (e) {
      String errorMsg = 'Network error: ${e.toString()}';
      setState(() {
        _walkInApiError = errorMsg;
        _isWalkInApiLoading = false;
        _activeApiCalls--;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      print('❌ Network error: $e');
    } finally {
      client.close();
    }
  }

  // ====================== API & Connectivity ======================
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      print('Connectivity error: $e');
    }
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    final previouslyConnected = _isConnected;
    final isConnected =
        results.isNotEmpty &&
        results.any((result) => result != ConnectivityResult.none);

    if (mounted) {
      setState(() {
        _isConnected = isConnected;
      });
    }

    if (!previouslyConnected && _isConnected && mounted) {
      setState(() {
        _apiResponse = '';
        _apiErrorDetails = '';
        _isLoading = true;
      });
      await _initializeApp();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _apiErrorDetails = 'Please check your network settings';
        _isLoading = false;
      });
    }
  }

  // ====================== Token Management ======================
  Future<bool> _loginAndGetToken() async {
    print('🔐 Attempting to login...');

    try {
      final url = Uri.parse('https://drkmh.net/OneApi/api/v2/auth/login');
      final client = HttpClient();
      client.badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
      client.connectionTimeout = const Duration(seconds: 30);

      try {
        final request = await client.postUrl(url);
        request.headers.set('Content-Type', 'application/json');
        request.headers.set('Accept', 'application/json');

        final Map<String, dynamic> loginBody = {
          "username": _username,
          "password": _password,
          "location": _location,
        };

        final String body = json.encode(loginBody);
        print('📤 Login Request: $body');
        request.write(body);

        final response = await request.close();
        final responseBody = await response.transform(utf8.decoder).join();

        print('📥 Login Status: ${response.statusCode}');
        print('📥 Login Response: $responseBody');

        if (response.statusCode == 200) {
          final jsonData = json.decode(responseBody);

          if (jsonData['success'] == true) {
            final data = jsonData['data'];
            if (data != null) {
              final accessToken = data['accessToken']?.toString();
              final refreshToken = data['refreshToken']?.toString();

              if (accessToken != null && accessToken.isNotEmpty) {
                setState(() {
                  _currentAccessToken = accessToken;
                  _currentRefreshToken = refreshToken;
                });
                print('✅ Token obtained: ${accessToken.substring(0, 30)}...');
                return true;
              }
            }
          } else {
            print('❌ Login failed: ${jsonData['message']}');
          }
        } else {
          print('❌ Login HTTP error: ${response.statusCode}');
        }
      } catch (e) {
        print('❌ Login error: $e');
      } finally {
        client.close();
      }
    } catch (e) {
      print('❌ Login exception: $e');
    }

    return false;
  }

  // ====================== Fetch Patients ======================
  Future<void> _fetchPatientsWithToken() async {
    if (_currentAccessToken == null) {
      print('❌ Fetch patients: No token available');
      return;
    }

    setState(() {
      _isLoading = true;
      _apiResponse = '';
      _apiErrorDetails = '';
    });

    final location = '300300';
    final physicianVisitId = widget.physicianVisitId;
    final showWalkIn = true;

    if (physicianVisitId.isEmpty) {
      if (mounted) {
        setState(() {
          _apiResponse = 'Invalid appointment data.';
          _apiErrorDetails = 'PhysicianVisitId is required';
          _apiPatients.clear();
          _isLoading = false;
        });
      }
      return;
    }

    print('📡 Fetching patients for physicianVisitId: $physicianVisitId');

    final url = Uri.parse(
      'https://drkmh.net/OneApi/api/v2/opdp/get/OpPatientListByVisitId/$location?PhysicianVisitId=$physicianVisitId&showWalkIn=$showWalkIn',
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

      print('📥 Patients Response Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final jsonData = json.decode(responseBody);
        print('📥 Patients Response Body: $responseBody');

        if (jsonData is Map && jsonData['success'] == true) {
          final data = jsonData['data'];
          if (data is List) {
            _parsePatientsList(data);
            print('✅ Patients loaded: ${_apiPatients.length}');
          } else {
            setState(() {
              _apiResponse = 'Invalid data format';
              _apiPatients.clear();
            });
          }
        } else {
          setState(() {
            _apiResponse = jsonData['message'] ?? 'Unknown error';
            _apiPatients.clear();
          });
        }
      } else if (response.statusCode == 401) {
        print('⚠️ 401 Unauthorized - Refreshing token...');
        bool refreshed = await _loginAndGetToken();
        if (refreshed) {
          await _fetchPatientsWithToken();
          return;
        } else {
          setState(() {
            _apiResponse = 'Authentication failed';
            _apiErrorDetails = 'Unable to refresh token';
            _apiPatients.clear();
            _isLoading = false;
          });
        }
      } else if (response.statusCode == 204) {
        setState(() {
          _apiPatients.clear();
          _apiResponse = 'No patients found.';
        });
      } else {
        setState(() {
          _apiPatients.clear();
          _apiResponse = 'Error: ${response.statusCode}';
          _apiErrorDetails = responseBody;
        });
      }
    } catch (e) {
      print('❌ Fetch patients error: $e');
      setState(() {
        _apiResponse = 'Error: $e';
        _apiPatients.clear();
      });
    } finally {
      client.close();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _parsePatientsList(List<dynamic> patientsList) {
    List<Map<String, dynamic>> transformedPatients = [];
    for (var item in patientsList) {
      if (item is Map) {
        String age = '';
        if (item['age1'] != null) {
          String age1 = item['age1'].toString();
          RegExp regExp = RegExp(r'(\d+)');
          Match? match = regExp.firstMatch(age1);
          if (match != null) {
            age = match.group(1) ?? '0';
          } else {
            age = '0';
          }
        }

        String slot = '';
        if (item['approxOPTime'] != null &&
            item['approxOPTime'].toString().isNotEmpty) {
          String approxTime = item['approxOPTime'].toString();
          try {
            List<String> parts = approxTime.split(' ');
            if (parts.length > 1) {
              slot = parts[1];
              if (slot.length >= 5) {
                slot = slot.substring(0, 5);
              }
            }
          } catch (e) {
            slot = '00:00';
          }
        } else if (item['opTimings'] != null &&
            item['opTimings'].toString().isNotEmpty) {
          slot = item['opTimings'].toString();
        }

        String patientName =
            item['patientName']?.toString() ?? 'Unknown Patient';
        String firstName = _extractFirstName(patientName);

        String uhid = '';
        if (item['uhid'] != null && item['uhid'] != 0) {
          uhid = item['uhid'].toString();
        }

        int attendedStatus = -1;
        if (item['attendedStatus'] != null) {
          if (item['attendedStatus'] is int) {
            attendedStatus = item['attendedStatus'];
          } else if (item['attendedStatus'] is String) {
            attendedStatus = int.tryParse(item['attendedStatus']) ?? -1;
          }
        }

        String billNumber = '0';
        if (item['billNumber'] != null) {
          billNumber = item['billNumber'].toString();
        }

        int opAppointmentID = 0;
        if (item['opAppointmentID'] != null) {
          opAppointmentID = item['opAppointmentID'] is int
              ? item['opAppointmentID']
              : int.tryParse(item['opAppointmentID'].toString()) ?? 0;
        }

        int isPreBooked = 0;
        if (item['isPreBooked'] != null) {
          isPreBooked = item['isPreBooked'] is int
              ? item['isPreBooked']
              : int.tryParse(item['isPreBooked'].toString()) ?? 0;
        }

        String bookingMode = item['bookingMode']?.toString() ?? 'Walk-In';
        String preBookedDisplay = '';
        if (isPreBooked == 1) {
          preBookedDisplay = 'Appointment';
        } else if (isPreBooked == 0) {
          preBookedDisplay = 'Walk-In';
        } else {
          preBookedDisplay = bookingMode;
        }

        Map<String, dynamic> mappedPatient = {
          'opAppointmentID': opAppointmentID,
          'opAssessmentID': item['opAssessmentID'] ?? 0,
          'opAssessmentStatus': item['opAssessmentStatus'] ?? 0,
          'physicianVisitId': item['physicianVisitId'] ?? 0,
          'scheduleId': item['scheduleId'] ?? 0,
          'patientId': item['patientId'] ?? 0,
          'admissionId': item['admissionId'] ?? 0,
          'patientName': patientName,
          'firstName': firstName,
          'uhid': uhid,
          'age': age,
          'age1': item['age1']?.toString() ?? '0 Years',
          'gender': item['gender']?.toString() ?? 'Male',
          'genderFull': item['gender']?.toString() ?? 'Male',
          'mobileNo': item['mobileNo']?.toString() ?? '',
          'address': item['address']?.toString() ?? '',
          'appointmentDate': item['appointmentDate']?.toString() ?? '',
          'approxOPTime': item['approxOPTime']?.toString() ?? '',
          'opTimings': item['opTimings']?.toString() ?? '',
          'slot': slot,
          'bookingMode': bookingMode,
          'isPreBooked': isPreBooked,
          'preBookedDisplay': preBookedDisplay,
          'app_Status': item['app_Status'],
          'att_Status': item['att_Status'],
          'attendedStatus': attendedStatus,
          'purposeofVisit': item['purposeofVisit'] ?? 'C',
          'name': patientName,
          'mobile': item['mobileNo']?.toString() ?? '',
          'lastVisit': item['lastVisitDate']?.toString() ?? 'N/A',
          'billNumber': billNumber,
          'bill': billNumber,
          'mode': item['bookingMode'] == 'Appointment' ? 'A' : 'W',
          'modeFull': item['bookingMode'] ?? 'Walk-In',
          'type': item['purposeofVisit'] ?? 'C',
          'typeFull': item['purposeofVisit'] == 'C'
              ? 'Consultation'
              : 'Follow-up',
          'consultationFee': '₹0',
          'slNo': item['rowNumber'] ?? 0,
          'status': item['att_Status'] ?? 'Waiting',
          'referedBy': item['referedBy'] ?? 'Self',
          'referenceNumber': item['refernceNumber'] ?? '',
          'createdUser': item['createdUser'] ?? '',
          'location': item['location'] ?? 300300,
          'billDate': item['billDate']?.toString() ?? '',
        };
        transformedPatients.add(mappedPatient);
      }
    }

    if (mounted) {
      setState(() {
        _apiPatients = transformedPatients;
        if (transformedPatients.isEmpty) {
          _apiResponse = 'No patients found.';
        } else {
          _apiResponse = '';
          _apiErrorDetails = '';
        }
      });
    }
  }

  String _extractFirstName(String fullName) {
    String name = fullName;
    List<String> titles = ['Mr.', 'Mrs.', 'Ms.', 'Dr.', 'M/s.', 'M/s'];
    for (String title in titles) {
      if (name.startsWith(title)) {
        name = name.substring(title.length).trim();
        break;
      }
    }
    List<String> nameParts = name.split(' ');
    if (nameParts.isNotEmpty && nameParts[0].isNotEmpty) {
      return nameParts[0];
    }
    return name.isNotEmpty ? name[0] : '?';
  }

  // ====================== Color Mapping ======================
  Color _getStatusColorByString(String status) {
    switch (status.toLowerCase().trim()) {
      case 'arrived':
      case 'walk-in':
        return infoBlue;
      case 'check-in':
      case 'checked-in':
        return successGreen;
      case 'check-out':
      case 'checked-out':
      case 'visited':
        return statusRed;
      case 'pause':
      case 'paused':
        return statusYellow;
      case 'not visited':
        return warningOrange;
      case 'no show':
        return Colors.red.shade400;
      default:
        return textSecondary;
    }
  }

  // ====================== Button Logic ======================
  String _getPatientId(Map<String, dynamic> patient) {
    return (patient['opAppointmentID']?.toString() ??
            patient['patientId']?.toString() ??
            patient['uhid']?.toString() ??
            '')
        .toString();
  }

  int _getBillSequence(Map<String, dynamic> patient) {
    String billNumber = patient['billNumber']?.toString() ?? '';
    String patientId = _getPatientId(patient);
    if (billNumber.isEmpty || billNumber == '0' || billNumber == 'null') {
      return 0;
    }
    int count = 0;
    for (var p in _sortedPatients) {
      if (p['billNumber']?.toString() == billNumber) {
        count++;
        if (_getPatientId(p) == patientId) break;
      }
    }
    return count;
  }

  PatientButtonConfig _getButtonConfig(Map<String, dynamic> patient) {
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? 'Not Visited';
    String billNumber = patient['billNumber']?.toString() ?? '';

    Map<String, dynamic>? mainButton;
    List<Map<String, dynamic>> swipeActions = [];

    if (attStatus.toLowerCase().trim() == 'no show') {
      mainButton = null;
      swipeActions = [
        {'label': 'Arrived', 'icon': Icons.login_rounded, 'color': infoBlue},
        {
          'label': 'Not Visited',
          'icon': Icons.person_off_rounded,
          'color': warningOrange,
        },
      ];
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    if (attendedStatus == 2 || attStatus.toLowerCase().trim() == 'check-out') {
      mainButton = null;
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    if (attStatus.toLowerCase().trim() == 'not visited') {
      mainButton = null;
      return PatientButtonConfig(
        mainButton: mainButton,
        swipeActions: swipeActions,
      );
    }

    switch (attendedStatus) {
      case -1:
        mainButton = {
          'label': 'Not Visited',
          'icon': Icons.person_off_rounded,
          'color': warningOrange,
          'isBadge': true,
        };
        break;
      case 0:
        mainButton = {
          'label': 'Arrived',
          'icon': Icons.login_rounded,
          'color': infoBlue,
        };
        swipeActions = [
          {
            'label': 'Check-In',
            'icon': Icons.assignment_turned_in_rounded,
            'color': successGreen,
          },
        ];
        break;
      case 1:
        mainButton = {
          'label': 'Check-In',
          'icon': Icons.assignment_turned_in_rounded,
          'color': successGreen,
        };
        swipeActions = [
          {
            'label': 'Pause',
            'icon': Icons.pause_circle_outline,
            'color': statusYellow,
          },
          {
            'label': 'Check-Out',
            'icon': Icons.logout_rounded,
            'color': statusRed,
            'showDialog': true,
          },
        ];
        break;
      case 6:
        mainButton = {
          'label': 'Pause',
          'icon': Icons.pause_circle_outline,
          'color': statusYellow,
        };
        swipeActions = [
          {
            'label': 'Check-In',
            'icon': Icons.assignment_turned_in_rounded,
            'color': successGreen,
          },
          {
            'label': 'Check-Out',
            'icon': Icons.logout_rounded,
            'color': statusRed,
            'showDialog': true,
          },
        ];
        break;
      default:
        mainButton = {
          'label': 'Arrived',
          'icon': Icons.login_rounded,
          'color': infoBlue,
        };
        swipeActions = [
          {
            'label': 'Check-In',
            'icon': Icons.assignment_turned_in_rounded,
            'color': successGreen,
          },
        ];
    }

    return PatientButtonConfig(
      mainButton: mainButton,
      swipeActions: swipeActions,
    );
  }

  bool _shouldHideBottomButtons(Map<String, dynamic> patient) {
    int attendedStatus = patient['attendedStatus'] ?? -1;
    String attStatus = patient['att_Status']?.toString() ?? '';
    String billNumber = patient['billNumber']?.toString() ?? '';

    if (attendedStatus == 2 || attStatus.toLowerCase().trim() == 'check-out')
      return true;
    if (attStatus.toLowerCase().trim() == 'not visited' &&
        (billNumber.isEmpty || billNumber == 'null'))
      return true;
    if (attStatus.toLowerCase().trim() == 'no show') return false;
    return false;
  }

  bool _shouldShowVitalsButton(Map<String, dynamic> patient) {
    int attendedStatus = patient['attendedStatus'] ?? -1;
    return attendedStatus != 2 && attendedStatus != -1;
  }

  // ====================== Patient Card ======================
  Widget _buildPatientCard(Map<String, dynamic> patient) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String firstName =
        patient['firstName']?.toString() ?? _extractFirstName(name);
    String uhid = patient['uhid']?.toString() ?? '';
    String age1 = patient['age1']?.toString() ?? '0 Years';
    String gender = patient['gender']?.toString() ?? 'Male';
    String genderShort = gender.isNotEmpty ? gender[0].toUpperCase() : ' ';
    String billNumber = patient['billNumber']?.toString() ?? '0';
    String bookingMode = patient['bookingMode']?.toString() ?? 'Walk-In';
    String preBookedDisplay =
        patient['preBookedDisplay']?.toString() ?? bookingMode;
    int isPreBooked = patient['isPreBooked'] ?? 0;
    String purposeofVisit = patient['purposeofVisit']?.toString() ?? 'C';
    String attStatusDisplay =
        patient['att_Status']?.toString() ?? 'Not Visited';

    bool isNewPatient = uhid.isEmpty || uhid == '0' || uhid == 'null';
    String opTimings = patient['opTimings']?.toString() ?? '';
    String displayTimeSlot = opTimings.isNotEmpty
        ? opTimings
        : (patient['slot']?.toString().isNotEmpty == true
                  ? patient['slot']?.toString()
                  : 'U/N') ??
              'U/N';

    int billSequence = _getBillSequence(patient);
    bool isNoShow = attStatusDisplay.toLowerCase().trim() == 'no show';
    final config = _getButtonConfig(patient);
    final hideBottomButtons = _shouldHideBottomButtons(patient);
    final showVitalsButton = _shouldShowVitalsButton(patient);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showPatientDetails(patient),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBackground,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isNewPatient ? primaryPurple.withOpacity(0.3) : greyBorder,
              width: isNewPatient ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildPatientAvatar(patient, firstName, isNewPatient),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isNewPatient)
                              Container(
                                margin: const EdgeInsets.only(left: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryPurple.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: primaryPurple.withOpacity(0.3),
                                    width: 0.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.fiber_new_rounded,
                                      size: 10,
                                      color: primaryPurple,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'NEW',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
                                        color: primaryPurple,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColorByString(
                                  attStatusDisplay,
                                ).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _getStatusColorByString(
                                    attStatusDisplay,
                                  ).withOpacity(0.5),
                                ),
                              ),
                              child: Text(
                                attStatusDisplay,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: _getStatusColorByString(
                                    attStatusDisplay,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: greyBackground,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isNewPatient ? 'UHID: Pending' : 'UHID: $uhid',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: isNewPatient
                                      ? warningOrange
                                      : textSecondary,
                                ),
                              ),
                            ),
                            _buildInfoChip(
                              Icons.cake_rounded,
                              "$genderShort /",
                              age1,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: greyBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 12,
                            color: textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              displayTimeSlot,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 16, color: greyBorder),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Icon(
                            Icons.receipt_rounded,
                            size: 12,
                            color: textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              billNumber != '0' &&
                                      billNumber != 'null' &&
                                      billNumber.isNotEmpty
                                  ? 'Bill: $billNumber'
                                  : 'No Bill',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: greyBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            "Mode: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: textLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              preBookedDisplay.isEmpty
                                  ? 'U/N'
                                  : preBookedDisplay,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isPreBooked == 1
                                    ? infoBlue
                                    : (isPreBooked == 0
                                          ? warningOrange
                                          : textSecondary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 16, color: greyBorder),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            "Type: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: textLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              purposeofVisit == 'C'
                                  ? 'Consultation'
                                  : 'Follow-up',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: purposeofVisit == 'C'
                                    ? primaryPurple
                                    : successGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (!hideBottomButtons || isNoShow) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (showVitalsButton)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _showVitalsDialog(patient),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: primaryPurple.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(25),
                              border: Border.all(
                                color: primaryPurple.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.monitor_heart,
                                  color: primaryPurple,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'VITALS',
                                  style: TextStyle(
                                    color: primaryPurple,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (showVitalsButton && config.swipeActions.isNotEmpty)
                      const SizedBox(width: 10),
                    if (config.swipeActions.isNotEmpty) ...[
                      ...config.swipeActions.map((action) {
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: GestureDetector(
                              onTap: () => _handleButtonAction(
                                patient,
                                action['label'],
                                showDialog: action['showDialog'] ?? false,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: (action['color'] as Color).withOpacity(
                                    0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(25),
                                  border: Border.all(
                                    color: (action['color'] as Color)
                                        .withOpacity(0.3),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      action['icon'],
                                      color: action['color'],
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      action['label'],
                                      style: TextStyle(
                                        color: action['color'],
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ] else if (config.mainButton != null) ...[
                      Expanded(
                        child: _buildMainActionButton(
                          patient,
                          config.mainButton!,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainActionButton(
    Map<String, dynamic> patient,
    Map<String, dynamic> buttonConfig,
  ) {
    final String label = buttonConfig['label'];
    final IconData icon = buttonConfig['icon'];
    final Color color = buttonConfig['color'];

    return GestureDetector(
      onTap: () => _handleButtonAction(patient, label),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ====================== Action Handling ======================
  void _handleButtonAction(
    Map<String, dynamic> patient,
    String actionLabel, {
    bool showDialog = false,
  }) {
    if (actionLabel == 'Check-Out') {
      _showCheckOutConfirmation(patient, "Check-Out");
      return;
    }
    if (actionLabel == 'Arrived' ||
        actionLabel == 'Not Visited' ||
        actionLabel == 'Check-In' ||
        actionLabel == 'Pause') {
      _showStatusConfirmationDialog(patient, actionLabel);
      return;
    }
    _updatePatientStatus(patient, actionLabel);
  }

  void _showStatusConfirmationDialog(
    Map<String, dynamic> patient,
    String actionLabel,
  ) {
    Color dialogColor;
    IconData dialogIcon;
    switch (actionLabel) {
      case 'Check-In':
        dialogColor = successGreen;
        dialogIcon = Icons.assignment_turned_in_rounded;
        break;
      case 'Pause':
        dialogColor = statusYellow;
        dialogIcon = Icons.pause_circle_outline;
        break;
      case 'Arrived':
        dialogColor = infoBlue;
        dialogIcon = Icons.login_rounded;
        break;
      case 'Not Visited':
        dialogColor = warningOrange;
        dialogIcon = Icons.person_off_rounded;
        break;
      default:
        dialogColor = primaryPurple;
        dialogIcon = Icons.info_outline;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: dialogColor.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: dialogColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(dialogIcon, color: dialogColor, size: 40),
                ),
                const SizedBox(height: 20),
                Text(
                  'Do you want to mark\n${patient['patientName'] ?? 'Patient'} as $actionLabel?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This will actually update the database',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: textSecondary),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(color: greyBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'No',
                          style: TextStyle(
                            color: textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Future.microtask(() {
                            if (mounted)
                              _updatePatientStatus(patient, actionLabel);
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          backgroundColor: dialogColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Yes',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  int _getStatusCodeForAction(String actionLabel) {
    switch (actionLabel) {
      case 'Arrived':
        return 0;
      case 'Not Visited':
        return -1;
      case 'Check-In':
        return 1;
      case 'Pause':
        return 6;
      case 'Check-Out':
        return 2;
      default:
        return 0;
    }
  }

  void _updatePatientStatus(Map<String, dynamic> patient, String actionLabel) {
    if (!mounted) return;

    // Map action to status code
    int statusCode = _getStatusCodeForAction(actionLabel);
    String statusName = '';
    switch (statusCode) {
      case -1:
        statusName = 'Not Visited';
        break;
      case 0:
        statusName = 'Arrived';
        break;
      case 1:
        statusName = 'Check-In';
        break;
      case 2:
        statusName = 'Check-Out';
        break;
      case 6:
        statusName = 'Pause';
        break;
      default:
        statusName = 'Unknown';
    }

    final int isPreBooked = patient['isPreBooked'] ?? 0;
    final String patientName = patient['patientName'] ?? 'Unknown';

    print('🖱️ BUTTON CLICKED: $actionLabel for $patientName');
    print('📋 Mode: ${isPreBooked == 1 ? 'Appointment' : 'Walk-In'} Patient');
    print('🎯 Status Code: $statusCode ($statusName)');
    print('🔧 REAL API MODE - Database will be updated');

    if (isPreBooked == 1) {
      _callAppointmentPatientApi(patient, statusCode);
    } else if (isPreBooked == 0) {
      _callWalkInPatientApi(patient);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${patient['patientName']} marked as $actionLabel - Updating database...',
          ),
          backgroundColor: primaryPurple,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showCheckOutConfirmation(
    Map<String, dynamic> patient,
    String actionLabel,
  ) {
    Map<String, bool> prescribedServices = {
      'None': false,
      'Pharmacy': false,
      'Imaging': false,
      'Lab': false,
      'IP': false,
    };

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              title: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: warningOrange,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Check-Out',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Do You Want to Reschedule?',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: greyBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prescribed:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...prescribedServices.keys.map((service) {
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(
                              service,
                              style: const TextStyle(fontSize: 14),
                            ),
                            value: prescribedServices[service],
                            onChanged: (value) {
                              setDialogState(() {
                                if (service == 'None' && value == true) {
                                  for (var key in prescribedServices.keys) {
                                    prescribedServices[key] = false;
                                  }
                                  prescribedServices['None'] = true;
                                } else if (service != 'None') {
                                  prescribedServices[service] = value ?? false;
                                  prescribedServices['None'] = false;
                                } else {
                                  prescribedServices[service] = value ?? false;
                                }
                              });
                            },
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: greyBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(color: textSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _callAppointmentPatientApi(patient, 2);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${patient['patientName']} marked as Check-Out',
                                  ),
                                  backgroundColor: primaryPurple,
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: successGreen,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('Yes'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade400,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('No'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ====================== Vitals Dialog & Submission ======================
  Future<Map<String, dynamic>?> _fetchVitalsForPatient(
    Map<String, dynamic> patient,
  ) async {
    final admissionId = patient['admissionId'] ?? 0;
    final opAssessmentID = 1;
    if (admissionId == 0) return null;
    if (_currentAccessToken == null) {
      bool tokenRefreshed = await _loginAndGetToken();
      if (!tokenRefreshed) return null;
    }
    final location = '300300';
    final url = Uri.parse(
      'https://drkmh.net/OneApi/api/v2/opdp/get/Vitals/$location?OPAssessmentID=$opAssessmentID&AdmissionID=$admissionId',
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
      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseBody = await response.transform(utf8.decoder).join();
        try {
          final jsonData = json.decode(responseBody);
          if (jsonData['success'] == true) {
            final data = jsonData['data'];
            Map<String, dynamic> vitalsData;
            if (data.containsKey('vitals') && data['vitals'] != null) {
              vitalsData = data['vitals'];
            } else {
              vitalsData = data;
            }
            return {
              'admissionId': data['admissionId'],
              'opdVitalsId': data['opdVitalsId'],
              'opdAssessmentId': data['opdAssessmentId'],
              'vitals': vitalsData,
              'rawData': data,
            };
          }
        } catch (e) {
          return null;
        }
      }
    } catch (e) {
      return null;
    } finally {
      client.close();
    }
    return null;
  }

  Future<void> _submitVitals(
    Map<String, dynamic> patient,
    Map<String, dynamic> vitalsData,
  ) async {
    final location = '300300';
    final url = Uri.parse(
      'https://drkmh.net/OneApi/api/v2/opdp/add/Vitals/$location?location=$location',
    );
    String? token = _currentAccessToken;
    if (token == null) {
      bool tokenRefreshed = await _loginAndGetToken();
      if (tokenRefreshed) token = _currentAccessToken;
    }
    if (token == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Authentication failed. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);
    try {
      final request = await client.postUrl(url);
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');
      final String body = json.encode(vitalsData);
      print('📤 Submitting Vitals for ${patient['patientName']}: $body');
      request.write(body);
      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();
      print('📥 Vitals Response Status: ${response.statusCode}');
      print('📥 Vitals Response Body: $responseBody');

      if (response.statusCode == 200 || response.statusCode == 201) {
        String apiMessage = '';
        try {
          final jsonData = json.decode(responseBody);
          if (jsonData['success'] == true) {
            apiMessage =
                jsonData['data']?['infoMessage'] ??
                jsonData['message'] ??
                'Vitals information has been saved successfully';
          } else {
            apiMessage = jsonData['message'] ?? 'Vitals saved successfully';
          }
        } catch (e) {
          apiMessage = 'Vitals information has been saved successfully';
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(apiMessage),
              backgroundColor: successGreen,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        String errorMsg = '';
        try {
          final jsonData = json.decode(responseBody);
          errorMsg = jsonData['message'] ?? 'Failed to save vitals';
        } catch (e) {
          errorMsg = 'Failed to save vitals';
        }

        print('❌ Vitals submission failed: ${response.statusCode}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: Colors.red.shade400,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Vitals submission error: $e');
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
      client.close();
    }
  }

  Future<void> _showVitalsDialog(Map<String, dynamic> patient) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Loading ...'),
              ],
            ),
          ),
        ),
      ),
    );

    Map<String, dynamic>? existingVitalsData = await _fetchVitalsForPatient(
      patient,
    );
    if (existingVitalsData != null && mounted) {
      setState(() {
        _patientVitalsMap[patient['admissionId'].toString()] =
            existingVitalsData;
      });
    }
    if (mounted) Navigator.pop(context);
    _showVitalsDialogWithData(patient, existingVitalsData);
  }

  void _showVitalsDialogWithData(
    Map<String, dynamic> patient,
    Map<String, dynamic>? existingVitalsData,
  ) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    String billNumber = patient['billNumber']?.toString() ?? 'N/A';
    int admissionId = patient['admissionId'] ?? 0;
    int opAssessmentID = patient['opAssessmentID'] ?? 0;

    TextEditingController temperatureController = TextEditingController();
    TextEditingController pulseRateController = TextEditingController();
    TextEditingController respiratoryRateController = TextEditingController();
    TextEditingController spo2Controller = TextEditingController();
    TextEditingController systolicController = TextEditingController();
    TextEditingController diastolicController = TextEditingController();
    TextEditingController painScoreController = TextEditingController();
    TextEditingController heightController = TextEditingController();
    TextEditingController weightController = TextEditingController();

    if (existingVitalsData != null && existingVitalsData['vitals'] != null) {
      final vitals = existingVitalsData['vitals'];
      temperatureController.text = (vitals['temperature'] ?? '').toString();
      pulseRateController.text = (vitals['pulseRate'] ?? '').toString();
      respiratoryRateController.text = (vitals['respRate'] ?? '').toString();
      spo2Controller.text = (vitals['spO2'] ?? '').toString();
      if (vitals['bloodPressure'] != null &&
          vitals['bloodPressure'].contains('/')) {
        final bpParts = vitals['bloodPressure'].split('/');
        if (bpParts.length == 2) {
          systolicController.text = bpParts[0];
          diastolicController.text = bpParts[1];
        }
      }
      painScoreController.text = (vitals['painScore'] ?? '').toString();
      heightController.text = (vitals['height'] ?? '').toString();
      weightController.text = (vitals['weight'] ?? '').toString();
    }

    ValueNotifier<String?> temperatureError = ValueNotifier(null);
    ValueNotifier<String?> pulseRateError = ValueNotifier(null);
    ValueNotifier<String?> respiratoryRateError = ValueNotifier(null);
    ValueNotifier<String?> spo2Error = ValueNotifier(null);
    ValueNotifier<String?> systolicError = ValueNotifier(null);
    ValueNotifier<String?> diastolicError = ValueNotifier(null);

    ValueNotifier<double> bmi = ValueNotifier(0.0);
    ValueNotifier<bool> isSubmitting = ValueNotifier(false);

    void calculateBMI() {
      double height = double.tryParse(heightController.text) ?? 0;
      double weight = double.tryParse(weightController.text) ?? 0;
      if (height > 0 && weight > 0) {
        double heightInMeters = height / 100;
        bmi.value = weight / (heightInMeters * heightInMeters);
      } else {
        bmi.value = 0;
      }
    }

    heightController.addListener(calculateBMI);
    weightController.addListener(calculateBMI);
    calculateBMI();

    void resetForm() {
      temperatureController.clear();
      pulseRateController.clear();
      respiratoryRateController.clear();
      spo2Controller.clear();
      systolicController.clear();
      diastolicController.clear();
      painScoreController.clear();
      heightController.clear();
      weightController.clear();
      temperatureError.value = null;
      pulseRateError.value = null;
      respiratoryRateError.value = null;
      spo2Error.value = null;
      systolicError.value = null;
      diastolicError.value = null;
      bmi.value = 0.0;
    }

    bool validateForm() {
      bool isValid = true;
      double? temp = double.tryParse(temperatureController.text);
      if (temp == null) {
        temperatureError.value = 'Temperature is required';
        isValid = false;
      } else if (temp < 95 || temp > 106) {
        temperatureError.value = 'Temperature should be between 95°F to 106°F';
        isValid = false;
      } else {
        temperatureError.value = null;
      }
      int? pulse = int.tryParse(pulseRateController.text);
      if (pulse == null) {
        pulseRateError.value = 'Pulse rate is required';
        isValid = false;
      } else if (pulse < 30 || pulse > 220) {
        pulseRateError.value = 'Pulse rate should be between 30 to 220 bpm';
        isValid = false;
      } else {
        pulseRateError.value = null;
      }
      int? respiratory = int.tryParse(respiratoryRateController.text);
      if (respiratory == null) {
        respiratoryRateError.value = 'Respiratory rate is required';
        isValid = false;
      } else if (respiratory < 8 || respiratory > 60) {
        respiratoryRateError.value =
            'Respiratory rate should be between 8 to 60 breaths/min';
        isValid = false;
      } else {
        respiratoryRateError.value = null;
      }
      int? spo2 = int.tryParse(spo2Controller.text);
      if (spo2 == null) {
        spo2Error.value = 'SPO2 is required';
        isValid = false;
      } else if (spo2 < 50 || spo2 > 100) {
        spo2Error.value = 'SPO2 should be between 50% to 100%';
        isValid = false;
      } else {
        spo2Error.value = null;
      }
      int? systolic = int.tryParse(systolicController.text);
      if (systolic == null) {
        systolicError.value = 'Systolic pressure is required';
        isValid = false;
      } else if (systolic < 70 || systolic > 250) {
        systolicError.value = 'Systolic should be between 70 and 250 mmHg';
        isValid = false;
      } else {
        systolicError.value = null;
      }
      int? diastolic = int.tryParse(diastolicController.text);
      if (diastolic == null) {
        diastolicError.value = 'Diastolic pressure is required';
        isValid = false;
      } else if (diastolic < 40 || diastolic > 150) {
        diastolicError.value = 'Diastolic should be between 40 and 150 mmHg';
        isValid = false;
      } else {
        diastolicError.value = null;
      }
      return isValid;
    }

    Map<String, dynamic> buildVitalsData() {
      int temperature = int.tryParse(temperatureController.text) ?? 0;
      int pulseRate = int.tryParse(pulseRateController.text) ?? 0;
      int respRate = int.tryParse(respiratoryRateController.text) ?? 0;
      int spO2 = int.tryParse(spo2Controller.text) ?? 0;
      int systolic = int.tryParse(systolicController.text) ?? 0;
      int diastolic = int.tryParse(diastolicController.text) ?? 0;
      int painScore = int.tryParse(painScoreController.text) ?? 0;
      int height = int.tryParse(heightController.text) ?? 0;
      int weight = int.tryParse(weightController.text) ?? 0;
      String bloodPressure = '$systolic/$diastolic';
      String createdOn = DateTime.now().toUtc().toIso8601String();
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

    FocusNode temperatureFocus = FocusNode();
    FocusNode pulseRateFocus = FocusNode();
    FocusNode respiratoryRateFocus = FocusNode();
    FocusNode spo2Focus = FocusNode();
    FocusNode systolicFocus = FocusNode();
    FocusNode diastolicFocus = FocusNode();
    FocusNode painScoreFocus = FocusNode();
    FocusNode heightFocus = FocusNode();
    FocusNode weightFocus = FocusNode();

    Future.delayed(Duration(milliseconds: 300), () {
      temperatureFocus.requestFocus();
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return ValueListenableBuilder(
              valueListenable: isSubmitting,
              builder: (context, submitting, child) {
                return Container(
                  height: MediaQuery.of(context).size.height * 0.85,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: primaryPurple.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: primaryPurple,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: primaryPurple
                                                    .withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'UHID: $uhid',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: primaryPurple,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: successGreen.withOpacity(
                                                  0.1,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'Bill: $billNumber',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: successGreen,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 20),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VITALS',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder(
                                valueListenable: temperatureError,
                                builder: (context, error, child) {
                                  return _buildCompactVitalInputField(
                                    'Temperature',
                                    '°F',
                                    true,
                                    Icons.thermostat_rounded,
                                    temperatureController,
                                    error,
                                    (value) {
                                      temperatureError.value = null;
                                    },
                                    temperatureFocus,
                                    onSubmitted: () {
                                      FocusScope.of(
                                        context,
                                      ).requestFocus(pulseRateFocus);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder(
                                valueListenable: pulseRateError,
                                builder: (context, error, child) {
                                  return _buildCompactVitalInputField(
                                    'Pulse Rate',
                                    '/min',
                                    true,
                                    Icons.favorite_rounded,
                                    pulseRateController,
                                    error,
                                    (value) {
                                      pulseRateError.value = null;
                                    },
                                    pulseRateFocus,
                                    onSubmitted: () {
                                      FocusScope.of(
                                        context,
                                      ).requestFocus(respiratoryRateFocus);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder(
                                valueListenable: respiratoryRateError,
                                builder: (context, error, child) {
                                  return _buildCompactVitalInputField(
                                    'Respiratory Rate',
                                    '/min',
                                    true,
                                    Icons.air_rounded,
                                    respiratoryRateController,
                                    error,
                                    (value) {
                                      respiratoryRateError.value = null;
                                    },
                                    respiratoryRateFocus,
                                    onSubmitted: () {
                                      FocusScope.of(
                                        context,
                                      ).requestFocus(spo2Focus);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder(
                                valueListenable: spo2Error,
                                builder: (context, error, child) {
                                  return _buildCompactVitalInputField(
                                    'SPO2',
                                    '%',
                                    true,
                                    Icons.bloodtype_rounded,
                                    spo2Controller,
                                    error,
                                    (value) {
                                      spo2Error.value = null;
                                    },
                                    spo2Focus,
                                    onSubmitted: () {
                                      FocusScope.of(
                                        context,
                                      ).requestFocus(systolicFocus);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder(
                                valueListenable: systolicError,
                                builder: (context, systolicErr, child) {
                                  return ValueListenableBuilder(
                                    valueListenable: diastolicError,
                                    builder: (context, diastolicErr, child) {
                                      return _buildCompactBloodPressureField(
                                        systolicController,
                                        diastolicController,
                                        systolicErr,
                                        diastolicErr,
                                        systolicFocus,
                                        diastolicFocus,
                                        onSystolicSubmitted: () {
                                          FocusScope.of(
                                            context,
                                          ).requestFocus(diastolicFocus);
                                        },
                                        onDiastolicSubmitted: () {
                                          FocusScope.of(
                                            context,
                                          ).requestFocus(painScoreFocus);
                                        },
                                      );
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              _buildCompactVitalInputField(
                                'Pain Score',
                                '/10',
                                false,
                                Icons.heart_broken_rounded,
                                painScoreController,
                                null,
                                (value) {},
                                painScoreFocus,
                                onSubmitted: () {
                                  FocusScope.of(
                                    context,
                                  ).requestFocus(heightFocus);
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildCompactVitalInputField(
                                      'Height',
                                      'cm',
                                      false,
                                      Icons.height_rounded,
                                      heightController,
                                      null,
                                      (value) {},
                                      heightFocus,
                                      onSubmitted: () {
                                        FocusScope.of(
                                          context,
                                        ).requestFocus(weightFocus);
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _buildCompactVitalInputField(
                                      'Weight',
                                      'kg',
                                      false,
                                      Icons.monitor_weight_rounded,
                                      weightController,
                                      null,
                                      (value) {},
                                      weightFocus,
                                      onSubmitted: () {
                                        weightFocus.unfocus();
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder(
                                valueListenable: bmi,
                                builder: (context, bmiValue, child) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: greyBackground,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'BMI',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: textSecondary,
                                          ),
                                        ),
                                        Text(
                                          bmiValue > 0
                                              ? '${bmiValue.toStringAsFixed(1)} kg/m²'
                                              : '-- kg/m²',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, -5),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: submitting
                                    ? null
                                    : () async {
                                        if (validateForm()) {
                                          isSubmitting.value = true;
                                          setModalState(() {});
                                          final vitalsData = buildVitalsData();
                                          await _submitVitals(
                                            patient,
                                            vitalsData,
                                          );
                                          isSubmitting.value = false;
                                          setModalState(() {});
                                          Navigator.pop(context);
                                        } else {
                                          setModalState(() {});
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  backgroundColor: primaryPurple,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: submitting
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
                                    : const Text('Submit'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: submitting
                                    ? null
                                    : () {
                                        resetForm();
                                        setModalState(() {});
                                      },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  side: BorderSide(color: greyBorder),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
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
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildCompactVitalInputField(
    String label,
    String unit,
    bool required,
    IconData icon,
    TextEditingController controller,
    String? errorText,
    Function(String) onChanged,
    FocusNode focusNode, {
    VoidCallback? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: primaryPurple),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
            if (required) ...[
              const SizedBox(width: 4),
              Text(
                '*',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.red.shade400,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: errorText != null ? Colors.red.shade300 : greyBorder,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: greyBackground,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    onChanged: onChanged,
                    onSubmitted: (_) => onSubmitted?.call(),
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: 'Enter value',
                      hintStyle: TextStyle(color: textLight, fontSize: 12),
                      border: InputBorder.none,
                      errorText: null,
                      contentPadding: EdgeInsets.zero,
                    ),
                    keyboardType: TextInputType.number,
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 12,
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
              style: TextStyle(fontSize: 10, color: Colors.red.shade600),
            ),
          ),
      ],
    );
  }

  Widget _buildCompactBloodPressureField(
    TextEditingController systolicController,
    TextEditingController diastolicController,
    String? systolicError,
    String? diastolicError,
    FocusNode systolicFocus,
    FocusNode diastolicFocus, {
    VoidCallback? onSystolicSubmitted,
    VoidCallback? onDiastolicSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.speed_rounded, size: 14, color: primaryPurple),
            const SizedBox(width: 6),
            const Text(
              'Blood Pressure',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            Text(
              '*',
              style: TextStyle(
                fontSize: 14,
                color: Colors.red.shade400,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: systolicError != null
                            ? Colors.red.shade300
                            : greyBorder,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: greyBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: TextField(
                        controller: systolicController,
                        focusNode: systolicFocus,
                        onSubmitted: (_) => onSystolicSubmitted?.call(),
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: 'Systolic',
                          hintStyle: TextStyle(color: textLight, fontSize: 12),
                          border: InputBorder.none,
                          errorText: null,
                          contentPadding: EdgeInsets.zero,
                        ),
                        keyboardType: TextInputType.number,
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  if (systolicError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        systolicError,
                        style: TextStyle(
                          fontSize: 9,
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
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '/',
                style: TextStyle(
                  fontSize: 20,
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
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: diastolicError != null
                            ? Colors.red.shade300
                            : greyBorder,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: greyBackground,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: TextField(
                        controller: diastolicController,
                        focusNode: diastolicFocus,
                        onSubmitted: (_) => onDiastolicSubmitted?.call(),
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          hintText: 'Diastolic',
                          hintStyle: TextStyle(color: textLight, fontSize: 12),
                          border: InputBorder.none,
                          errorText: null,
                          contentPadding: EdgeInsets.zero,
                        ),
                        keyboardType: TextInputType.number,
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  if (diastolicError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        diastolicError,
                        style: TextStyle(
                          fontSize: 9,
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
                  fontSize: 12,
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

  // ====================== Patient Details Sheet ======================
  void _showPatientDetails(Map<String, dynamic> patient) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Loading...'),
              ],
            ),
          ),
        ),
      ),
    );

    Map<String, dynamic>? vitalsData = await _fetchVitalsForPatient(patient);
    if (vitalsData != null && mounted) {
      setState(() {
        _patientVitalsMap[patient['admissionId'].toString()] = vitalsData;
      });
    }
    if (mounted) Navigator.pop(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildPatientDetailsSheet(patient, vitalsData),
    );
  }

  Widget _buildPatientDetailsSheet(
    Map<String, dynamic> patient,
    Map<String, dynamic>? vitalsData,
  ) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String firstName =
        patient['firstName']?.toString() ?? _extractFirstName(name);
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    String age1 = patient['age1']?.toString() ?? '0 Years';
    String gender = patient['gender']?.toString() ?? 'Male';
    String mobile = patient['mobileNo']?.toString() ?? 'N/A';
    String billNumber = patient['billNumber']?.toString() ?? '0';
    String referenceNumber = patient['referenceNumber']?.toString() ?? 'N/A';
    String referedBy = patient['referedBy']?.toString() ?? 'Self';
    String createdUser = patient['createdUser']?.toString() ?? 'N/A';
    String appointmentDate = patient['appointmentDate']?.toString() ?? 'N/A';
    String bookingMode = patient['bookingMode']?.toString() ?? 'Walk-In';
    String preBookedDisplay =
        patient['preBookedDisplay']?.toString() ?? bookingMode;
    int isPreBooked = patient['isPreBooked'] ?? 0;
    String AppointmentId = patient['opAppointmentID']?.toString() ?? 'Walk-In';
    String purposeofVisit = patient['purposeofVisit']?.toString() ?? 'C';
    String purposeFull = purposeofVisit == 'C' ? 'Consultation' : 'Follow-up';
    String opTimings = patient['opTimings']?.toString() ?? '';
    if (opTimings.isEmpty) opTimings = patient['slot']?.toString() ?? '00:00';
    String billDate = patient['billDate']?.toString() ?? '';
    String address = patient['address']?.toString() ?? '';
    if (address.isEmpty || address == 'null') address = '----';

    final showVitalsButton = _shouldShowVitalsButton(patient);

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildPatientHeaderWithClose(patient, firstName),
                    const SizedBox(height: 20),
                    _buildInfoSection('Personal Information', [
                      {'label': 'Age', 'value': age1},
                      {'label': 'Gender', 'value': gender},
                      {'label': 'Mobile', 'value': mobile},
                      {'label': 'Address', 'value': address},
                    ]),
                    const SizedBox(height: 16),
                    _buildInfoSection('Appointment Details', [
                      {'label': 'OPAppointmentID', 'value': AppointmentId},
                      {'label': 'Appointment Date', 'value': appointmentDate},
                      {
                        'label': 'Bill Date',
                        'value': billDate.isNotEmpty ? billDate : 'N/A',
                      },
                      {'label': 'Time Slot', 'value': opTimings},
                      {'label': 'Mode', 'value': preBookedDisplay},
                      {'label': 'isPreBooked', 'value': '$isPreBooked'},

                      {'label': 'Type', 'value': purposeFull},
                      {'label': 'Ref. No.', 'value': referenceNumber},
                      {'label': 'Referred By', 'value': referedBy},
                      {'label': 'Created By', 'value': createdUser},
                    ]),
                    const SizedBox(height: 16),
                    _buildActionButtons(patient, showVitalsButton),
                    if (vitalsData != null && vitalsData['vitals'] != null) ...[
                      const SizedBox(height: 16),
                      _buildVitalsSection(vitalsData['vitals']),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPatientHeaderWithClose(
    Map<String, dynamic> patient,
    String firstName,
  ) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    String billNumber = patient['billNumber']?.toString() ?? 'N/A';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryPurple, primaryDarkPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: Text(
              firstName.isNotEmpty ? firstName[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: primaryPurple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'UHID: $uhid',
                      style: TextStyle(
                        fontSize: 11,
                        color: primaryPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: successGreen.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Bill No: $billNumber',
                      style: TextStyle(
                        fontSize: 11,
                        color: successGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          icon: Icon(Icons.close_rounded, color: textSecondary, size: 20),
          onPressed: () => Navigator.pop(context),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  Widget _buildVitalsSection(Map<String, dynamic> vitals) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.monitor_heart, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              'Vitals Information',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: greyBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              _buildVitalsRow(
                'Temperature',
                '${vitals['temperature'] ?? '--'} °F',
              ),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow(
                'Pulse Rate',
                '${vitals['pulseRate'] ?? '--'} /min',
              ),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow(
                'Respiratory Rate',
                '${vitals['respRate'] ?? '--'} /min',
              ),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow('SPO2', '${vitals['spO2'] ?? '--'} %'),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow(
                'Blood Pressure',
                '${vitals['bloodPressure'] ?? '--'} mmHg',
              ),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow(
                'Pain Score',
                '${vitals['painScore'] ?? '--'} /10',
              ),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow('Height', '${vitals['height'] ?? '--'} cm'),
              const Divider(height: 12, color: Colors.grey),
              _buildVitalsRow('Weight', '${vitals['weight'] ?? '--'} kg'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVitalsRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: textSecondary)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: primaryPurple,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(String title, List<Map<String, String>> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: greyBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(
                        item['label']!,
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item['value']!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(
    Map<String, dynamic> patient,
    bool showVitalsButton,
  ) {
    return Row(
      children: [
        if (showVitalsButton)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => _showVitalsDialog(patient),
              icon: const Icon(Icons.monitor_heart, size: 18),
              label: const Text('Vitals'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(fontSize: 13),
              ),
            ),
          ),
      ],
    );
  }

  // ====================== Build & UI Helpers ======================
  Future<void> _refreshPatients() async {
    setState(() {
      _isRefreshing = true;
    });
    if (_isConnected) {
      await _initializeApp();
    } else {
      await Future.delayed(const Duration(seconds: 1));
    }
    setState(() {
      _isRefreshing = false;
    });
    _animationController.reset();
    _animationController.forward();
    _headerAnimationController.reset();
    _headerAnimationController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: backgroundLight,
      appBar: _buildAppBar(isTablet),
      body: !_isConnected
          ? _buildNoInternetUI()
          : SafeArea(
              child: NotificationListener<ScrollNotification>(
                onNotification: (scrollInfo) {
                  if (scrollInfo is ScrollUpdateNotification) _onScroll();
                  return false;
                },
                child: GestureDetector(
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: FadeTransition(
                    opacity: _animationController,
                    child: Column(
                      children: [
                        // Loading indicators
                        if (_isAssessmentLoading || _isWalkInApiLoading)
                          LinearProgressIndicator(color: primaryPurple),

                        // Main content
                        Expanded(
                          child: _isLoading
                              ? _buildShimmerLoading()
                              : _apiResponse.isNotEmpty && _apiPatients.isEmpty
                              ? _buildEmptyState(
                                  _apiResponse,
                                  Icons.info_outline_rounded,
                                )
                              : Scrollbar(
                                  controller: _scrollController,
                                  thumbVisibility: true,
                                  thickness: 6,
                                  radius: const Radius.circular(10),
                                  child: CustomScrollView(
                                    controller: _scrollController,
                                    physics: const BouncingScrollPhysics(
                                      parent: AlwaysScrollableScrollPhysics(),
                                    ),
                                    slivers: [
                                      SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          100,
                                        ),
                                        sliver: SliverList(
                                          delegate: SliverChildBuilderDelegate(
                                            (context, index) =>
                                                _buildPatientCard(
                                                  filteredPatients[index],
                                                ),
                                            childCount: filteredPatients.length,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      bottomSheet: _buildBottomSearchBar(size),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 80,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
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
              onPressed: () => _initializeApp(),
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

  Widget _buildBottomSearchBar(Size size) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom > 0
            ? 0
            : MediaQuery.of(context).padding.bottom,
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _searchFocusNode.hasFocus
                      ? primaryPurple.withOpacity(0.35)
                      : primaryPurple.withOpacity(0.15),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                  if (_searchFocusNode.hasFocus)
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.15),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.search_rounded,
                      color: _searchFocusNode.hasFocus
                          ? primaryPurple
                          : Colors.grey.shade600,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: textPrimary,
                        letterSpacing: 0.2,
                      ),
                      cursorColor: primaryPurple,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search patients, UHID, mobile...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: _searchController.text.isNotEmpty
                        ? GestureDetector(
                            key: const ValueKey('clear'),
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                              FocusScope.of(context).unfocus();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: primaryPurple.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: primaryPurple,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    String formattedDateTime = '';
    String slotTime = '';
    if (widget.date.isNotEmpty && widget.time.isNotEmpty) {
      try {
        DateTime parsedDate = DateFormat('dd-MM-yyyy').parse(widget.date);
        String formattedDate = DateFormat('dd-MMM').format(parsedDate);
        if (widget.time.contains('-')) {
          slotTime = widget.time;
        } else {
          slotTime = widget.time;
        }
        formattedDateTime = '$formattedDate | $slotTime';
      } catch (e) {
        formattedDateTime = '${widget.date} | ${widget.time}';
      }
    } else if (widget.date.isNotEmpty) {
      formattedDateTime = widget.date;
    } else if (widget.time.isNotEmpty) {
      formattedDateTime = widget.time;
    }

    return PreferredSize(
      preferredSize: Size.fromHeight(_appBarHeight),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        height: _appBarHeight,
        child: Material(
          elevation: _isScrolled ? 4 : 0,
          shadowColor: _isScrolled
              ? Colors.black.withOpacity(0.1)
              : Colors.transparent,
          child: Container(
            color: Colors.white,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: textPrimary,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              widget.doctorName,
                              style: TextStyle(
                                color: textPrimary,
                                fontSize: _isScrolled ? 15 : 17,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!_isScrolled) ...[
                            const SizedBox(height: 2),
                            Flexible(
                              child: Text(
                                widget.specialization,
                                style: TextStyle(
                                  color: textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Flexible(
                              child: Text(
                                formattedDateTime,
                                style: TextStyle(
                                  color: textLight,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: primaryPurple.withOpacity(0.2),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 14,
                            color: primaryPurple,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$totalPatients',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPatientAvatar(
    Map<String, dynamic> patient,
    String firstName,
    bool isNewPatient,
  ) {
    String initial = firstName.isNotEmpty ? firstName[0].toUpperCase() : '?';
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isNewPatient
              ? [warningOrange.withOpacity(0.2), primaryPurple.withOpacity(0.1)]
              : [
                  primaryPurple.withOpacity(0.2),
                  primaryDarkPurple.withOpacity(0.1),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: isNewPatient
            ? Border.all(color: warningOrange.withOpacity(0.3), width: 1)
            : null,
      ),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: isNewPatient ? warningOrange : primaryPurple,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(
    IconData icon,
    String text1,
    String text, {
    bool isHighlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: greyBackground,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 10,
            color: isHighlighted ? primaryPurple : textSecondary,
          ),
          const SizedBox(width: 2),
          Text(
            text1,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? primaryPurple : textSecondary,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            text,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? primaryPurple : textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 800),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.elasticOut,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade100,
                  ),
                  child: Icon(icon, size: 48, color: Colors.grey.shade400),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
