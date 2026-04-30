// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/opdp/opdp_patientList.dart';
import 'package:kmh_my_app/features/schedule/sample.dart' hide AnimatedBuilder;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;


class DoctorAppointmentPage extends StatefulWidget {
  final Map<dynamic, dynamic> doctor;
  final String loginId;
  final Map<String, dynamic> loginDatas;

  const DoctorAppointmentPage({
    super.key,
    required this.doctor,
    required this.loginId,
    required this.loginDatas,
  });

  @override
  State<DoctorAppointmentPage> createState() => _DoctorAppointmentPageState();
}

class _DoctorAppointmentPageState extends State<DoctorAppointmentPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late AnimationController _animationController;
  late AnimationController _fabAnimationController;
  late AnimationController _tabAnimationController;
  late AnimationController _tabSlideController;

  DateTime? _selectedFromDate;
  DateTime? _selectedToDate;
  bool _isRefreshing = false;

  // API Integration variables
  bool _isLoading = false;
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  String _apiResponse = '';
  String _fullApiResponse = '';
  bool _apiMessageShown = false;
  int _countdown = 5;
  Timer? _countdownTimer;
  bool _isFetching = false;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Data lists from API only
  List<Map<String, dynamic>> todayAppointments = [];
  List<Map<String, dynamic>> upcomingAppointments = [];
  List<Map<String, dynamic>> previousAppointments = [];

  // Patient lists from API only
  List<Map<String, dynamic>> onPausePatients = [];
  List<Map<String, dynamic>> ongoingPatients = [];
  List<Map<String, dynamic>> upcomingSlotPatients = [];

  // Modern, clean color palette - Deep Purple primary
  final Color primaryColor = const Color(0xFF673AB7); // Deep Purple
  final Color primaryDark = const Color(0xFF512DA8); // Darker Deep Purple
  final Color primaryLight = const Color(0xFF9575CD); // Light Deep Purple
  final Color accentGreen = const Color(0xFF059669); // Success green
  final Color accentOrange = const Color(0xFFD97706); // Warning orange
  final Color accentRed = const Color(0xFFDC2626); // Error red
  final Color neutralWhite = Colors.white;
  final Color neutralBackground = const Color(0xFFF8FAFC); // Soft background
  final Color neutralCard = Colors.white;
  final Color neutralBorder = const Color(0xFFE2E8F0); // Light border
  final Color textDark = const Color(0xFF1E293B); // Dark text
  final Color textMedium = const Color(0xFF64748B); // Medium text
  final Color textLight = const Color(0xFF94A3B8); // Light text
  final Color shadowColor = const Color(0x1A000000); // Subtle shadow
  final Color greyBackground = const Color(0xFFF1F5F9); // Grey background

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  DateTime? _selectedDate;
  String selectedBranchValue = 'Pallikaranai';

  // Get today's date but with year fixed to 2025
  DateTime get _todayDate {
    final now = DateTime.now();
    return DateTime(2025, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _tabSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _tabController.addListener(_handleTabSelection);
    _animationController.forward();
    _fabAnimationController.forward();
    _tabAnimationController.forward();
    _tabSlideController.forward();

    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Set selectedDate to today's date with year 2025
    _selectedDate = _todayDate;

    // Set default from and to dates for previous tab (6 days before today)
    _selectedFromDate = _todayDate.subtract(const Duration(days: 6));
    _selectedToDate = _todayDate.subtract(const Duration(days: 1));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isConnected) {
        _fetchAppointmentsData();
      } else {
        setState(() {
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
      }
    });
  }

  void _handleTabSelection() {
    _tabAnimationController.reset();
    _tabAnimationController.forward();
    _tabSlideController.reset();
    _tabSlideController.forward();

    // When tab changes, fetch data with appropriate date parameters
    if (_isConnected && mounted) {
      _fetchAppointmentsData();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    _animationController.dispose();
    _fabAnimationController.dispose();
    _tabAnimationController.dispose();
    _tabSlideController.dispose();
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      developer.log("Couldn't check connectivity status: $e");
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
        _isLoading = true;
      });
      await _fetchAppointmentsData();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _isLoading = false;
      });
    }
  }

  // Get date parameters based on selected tab
  Map<String, String> _getTabDateParams() {
    switch (_tabController.index) {
      case 0: // TODAY tab - today's date with year 2025
        return {
          'fromDate': _formatDate(_todayDate),
          'toDate': _formatDate(_todayDate),
        };

      case 1: // UPCOMING tab - tomorrow to 6 days from tomorrow
        final upcomingFromDate = _todayDate.add(const Duration(days: 1));
        final upcomingToDate = _todayDate.add(const Duration(days: 7));
        return {
          'fromDate': _formatDate(upcomingFromDate),
          'toDate': _formatDate(upcomingToDate),
        };

      case 2: // PREVIOUS tab - 6 days before today to yesterday
        if (_selectedFromDate != null && _selectedToDate != null) {
          return {
            'fromDate': _formatDate(_selectedFromDate!),
            'toDate': _formatDate(_selectedToDate!),
          };
        } else {
          // Default to 6 days before today to yesterday
          final previousFromDate = _todayDate.subtract(const Duration(days: 6));
          final previousToDate = _todayDate.subtract(const Duration(days: 1));
          return {
            'fromDate': _formatDate(previousFromDate),
            'toDate': _formatDate(previousToDate),
          };
        }

      default:
        return {
          'fromDate': _formatDate(_todayDate),
          'toDate': _formatDate(_todayDate),
        };
    }
  }

  Future<void> _fetchAppointmentsData() async {
    if (_isFetching) return;
    _isFetching = true;

    try {
      final connectivityResult = await _connectivity.checkConnectivity();
      final currentlyConnected =
          connectivityResult.isNotEmpty &&
          connectivityResult.any((result) => result != ConnectivityResult.none);

      if (mounted) {
        setState(() {
          _isConnected = currentlyConnected;
        });
      }

      if (!_isConnected && mounted) {
        setState(() {
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await prefs.setString('loginId', widget.loginId);
      await prefs.setInt('firstId', widget.loginDatas['LoginId']);
      await prefs.setString('loginData', jsonEncode(widget.loginDatas));

      if (mounted) {
        setState(() {
          _isLoading = true;
          _sessionExpired = false;
          _appTokenExpired = false;
        });
      }

      if (_selectedDate != null) {
        final locationId =
            branchLocationMap[selectedBranchValue.trim()] ?? "300300";

        // Get the DoctorId from the doctor map passed from first page
        String consultantId = widget.doctor['doctorId']?.toString() ?? '';

        // If doctorId is empty, try other possible field names
        if (consultantId.isEmpty) {
          consultantId = widget.doctor['DoctorId']?.toString() ?? '';
        }
        if (consultantId.isEmpty) {
          consultantId = widget.doctor['id']?.toString() ?? '';
        }

        // Get date parameters based on current tab
        final dateParams = _getTabDateParams();

        final queryParams = {
          "fdate": dateParams['fromDate']!,
          "tdate": dateParams['toDate']!,
          "locationid": locationId,
          "Consultantid": consultantId,
        };

        final apiUrl = Uri(
          scheme: "http",
          host: "111.93.118.27",
          port: 80,
          path: "KmhInternalsApi/aircare/v1/consultant/schedule/v2",
          queryParameters: queryParams,
        );

        developer.log('Fetching appointments for ConsultantId: $consultantId');
        developer.log('Tab: ${_tabController.index}');
        developer.log(
          'Date range: ${dateParams['fromDate']} to ${dateParams['toDate']}',
        );

        try {
          final AppAuthToken = AppConstants.appAuthToken;
          final AuthToken = widget.loginDatas['UserAuthToken'] ?? '';
          final registeredBy = widget.loginDatas['LoginId']?.toString() ?? '';

          final client = HttpClient();
          client.connectionTimeout = const Duration(seconds: 30);

          final request = await client.openUrl('GET', apiUrl);

          request.headers.add(
            'AppAuthToken',
            AppAuthToken,
            preserveHeaderCase: true,
          );
          request.headers.add('AuthToken', AuthToken, preserveHeaderCase: true);
          request.headers.add(
            'registeredBy',
            registeredBy,
            preserveHeaderCase: true,
          );

          final response = await request.close();

          if (response.statusCode == 200) {
            final responseBody = await response.transform(utf8.decoder).join();

            _fullApiResponse = responseBody;

            print('----------------------------------------');
            print('🔵 ========== FULL API RESPONSE ==========');
            print(_fullApiResponse);
            print('----------------------------------------');

            final jsonData = json.decode(responseBody);
            print('🔵 Parsed JSON data:');
            print(jsonData);

            if (mounted) {
              setState(() {
                // Clear appropriate lists based on current tab
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }

                // Clear other lists as needed
                onPausePatients.clear();
                ongoingPatients.clear();
                upcomingSlotPatients.clear();

                _sessionExpired = false;
                _appTokenExpired = false;

                if (jsonData is List) {
                  _parseAppointmentsList(jsonData);
                } else if (jsonData is Map) {
                  if (jsonData.containsKey('ConsultantId') ||
                      jsonData.containsKey('ScheduleId')) {
                    _parseSingleAppointment(jsonData);
                  } else if (jsonData.containsKey('data')) {
                    final dataList = jsonData['data'];
                    if (dataList is List) {
                      _parseAppointmentsList(dataList);
                    } else if (dataList is Map) {
                      _parseSingleAppointment(dataList);
                    }
                  } else if (jsonData['Message'] != null) {
                    _apiResponse = jsonData['Message'].toString();
                    developer.log('API Message: ${jsonData['Message']}');
                  }
                }

                _apiMessageShown = false;

                // Set appropriate message based on current tab
                if (_tabController.index == 0 && todayAppointments.isEmpty) {
                  _apiResponse =
                      'No appointments for ${_formatDate(_todayDate)}';
                } else if (_tabController.index == 1 &&
                    upcomingAppointments.isEmpty) {
                  final fromDate = _formatDate(
                    _todayDate.add(const Duration(days: 1)),
                  );
                  final toDate = _formatDate(
                    _todayDate.add(const Duration(days: 7)),
                  );
                  _apiResponse =
                      'No upcoming appointments from $fromDate to $toDate';
                } else if (_tabController.index == 2 &&
                    previousAppointments.isEmpty) {
                  if (_selectedFromDate != null && _selectedToDate != null) {
                    _apiResponse =
                        'No previous appointments for selected date range';
                  } else {
                    _apiResponse =
                        'Select date range and click Filter to view previous appointments';
                  }
                }
              });
            }
          } else if (response.statusCode == 204) {
            developer.log('API Response: 204 - No Content');
            if (mounted) {
              setState(() {
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }
                _sessionExpired = false;
                _appTokenExpired = false;

                if (_tabController.index == 2 &&
                    _selectedFromDate != null &&
                    _selectedToDate != null) {
                  _apiResponse =
                      'No appointments found for selected date range.';
                } else if (_tabController.index == 0) {
                  _apiResponse =
                      'No appointments for ${_formatDate(_todayDate)}';
                } else if (_tabController.index == 1) {
                  final fromDate = _formatDate(
                    _todayDate.add(const Duration(days: 1)),
                  );
                  final toDate = _formatDate(
                    _todayDate.add(const Duration(days: 7)),
                  );
                  _apiResponse =
                      'No upcoming appointments from $fromDate to $toDate';
                } else if (_tabController.index == 2) {
                  _apiResponse =
                      'Select date range and click Filter to view previous appointments';
                } else {
                  _apiResponse = 'No appointments available.';
                }
              });
            }
          } else if (response.statusCode == 400) {
            // Handle 400 error specifically
            final responseBody = await response.transform(utf8.decoder).join();
            developer.log('API Response: 400 - Bad Request');
            developer.log('Error Body: $responseBody');

            if (mounted) {
              setState(() {
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }
                _sessionExpired = false;
                _appTokenExpired = false;

                if (_tabController.index == 2) {
                  if (_selectedFromDate != null && _selectedToDate != null) {
                    _apiResponse =
                        'No appointments found for selected date range.';
                  } else {
                    _apiResponse =
                        'Select date range and click Filter to view previous appointments';
                  }
                } else {
                  _apiResponse =
                      'Unable to fetch appointments. Please try again.';
                }
              });
            }
          } else if (response.statusCode == 500) {
            developer.log('API Response: 500 - Server Error');
            if (mounted) {
              setState(() {
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }
                _sessionExpired = false;
                _appTokenExpired = false;
                _apiResponse = 'Server error. Please try again later.';
              });
            }
          } else {
            final responseBody = await response.transform(utf8.decoder).join();
            developer.log(
              'API Response Error - Status: ${response.statusCode}',
            );
            developer.log('Error Body: $responseBody');

            final isSessionExpiry =
                response.statusCode == 401 || response.statusCode == 403;

            if (isSessionExpiry) {
              final jsonData = json.decode(responseBody);
              final errorMessage =
                  jsonData['Message']?.toString().toLowerCase() ?? '';

              if (errorMessage.contains('invalid application token') ||
                  errorMessage.contains('app token') ||
                  errorMessage.contains('application token')) {
                if (mounted) {
                  setState(() {
                    if (_tabController.index == 0) {
                      todayAppointments.clear();
                    } else if (_tabController.index == 1) {
                      upcomingAppointments.clear();
                    } else if (_tabController.index == 2) {
                      previousAppointments.clear();
                    }
                    _appTokenExpired = true;
                    _sessionExpired = false;
                    _apiResponse =
                        'Application token expired. Please update the app.';
                  });
                }
              } else {
                if (mounted) {
                  setState(() {
                    if (_tabController.index == 0) {
                      todayAppointments.clear();
                    } else if (_tabController.index == 1) {
                      upcomingAppointments.clear();
                    } else if (_tabController.index == 2) {
                      previousAppointments.clear();
                    }
                    _sessionExpired = true;
                    _appTokenExpired = false;
                    _apiResponse =
                        'Your session has ended. Please sign in again.';
                    _countdown = 10;
                  });
                }

                _startCountdownTimer();
              }
            } else {
              if (mounted) {
                setState(() {
                  if (_tabController.index == 0) {
                    todayAppointments.clear();
                  } else if (_tabController.index == 1) {
                    upcomingAppointments.clear();
                  } else if (_tabController.index == 2) {
                    previousAppointments.clear();
                  }
                  _sessionExpired = false;
                  _appTokenExpired = false;
                  _apiResponse =
                      'Error: ${response.statusCode}. Please try again.';
                });
              }
            }
          }

          client.close();
        } on SocketException catch (e) {
          developer.log('SocketException: $e');
          if (mounted) {
            setState(() {
              _isConnected = false;
              _apiResponse = 'No internet connection.';
            });
          }
        } on HttpException catch (e) {
          developer.log('HttpException: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'Server error: ${e.message}';
            });
          }
        } on TimeoutException catch (e) {
          developer.log('TimeoutException: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'Connection timeout. Please try again.';
            });
          }
        } catch (e) {
          developer.log('Unexpected error: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'An error occurred: ${e.toString()}';
            });
          }
        }
      }
    } finally {
      _isFetching = false;
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Fixed method to handle Map<dynamic, dynamic>
  void _parseSingleAppointment(Map<dynamic, dynamic> appointmentData) {
    print('🔵 Parsing single appointment:');
    print(appointmentData);

    // Convert Map<dynamic, dynamic> to Map<String, dynamic>
    Map<String, dynamic> appointment = {};
    appointmentData.forEach((key, value) {
      if (key != null) {
        appointment[key.toString()] = value;
      }
    });

    _categorizeAppointment(appointment);
  }

  void _parseAppointmentsList(List<dynamic> appointmentsList) {
    print('🔵 Parsing ${appointmentsList.length} appointments from API');

    for (var item in appointmentsList) {
      Map<String, dynamic> appointment = {};

      // Fix: Properly extract data from the item which is already a Map
      if (item is Map) {
        // Convert all keys to String and keep values
        item.forEach((key, value) {
          if (key != null) {
            appointment[key.toString()] = value;
          }
        });
      }

      // If appointment is empty, try to parse differently
      if (appointment.isEmpty && item is Map) {
        appointment = Map<String, dynamic>.from(item);
      }

      _categorizeAppointment(appointment);
    }

    // Sort appointments
    todayAppointments.sort((a, b) {
      final aTime =
          a['AOPSlotTime']?.toString() ?? a['OPSlotTime']?.toString() ?? '';
      final bTime =
          b['AOPSlotTime']?.toString() ?? b['OPSlotTime']?.toString() ?? '';
      return aTime.compareTo(bTime);
    });

    upcomingAppointments.sort((a, b) {
      final aDate =
          a['ConsultationStartTime']?.toString() ??
          a['ScheduleDate']?.toString() ??
          a['AppointmentDate']?.toString() ??
          '';
      final bDate =
          b['ConsultationStartTime']?.toString() ??
          b['ScheduleDate']?.toString() ??
          b['AppointmentDate']?.toString() ??
          '';
      return aDate.compareTo(bDate);
    });

    previousAppointments.sort((a, b) {
      final aDate =
          a['ConsultationStartTime']?.toString() ??
          a['ScheduleDate']?.toString() ??
          a['AppointmentDate']?.toString() ??
          '';
      final bDate =
          b['ConsultationStartTime']?.toString() ??
          b['ScheduleDate']?.toString() ??
          b['AppointmentDate']?.toString() ??
          '';
      return bDate.compareTo(aDate);
    });

    print('📊 FINAL COUNTS:');
    print('📊 Today: ${todayAppointments.length}');
    print('📊 Upcoming: ${upcomingAppointments.length}');
    print('📊 Previous: ${previousAppointments.length}');
  }

  void _categorizeAppointment(Map<String, dynamic> appointment) {
    // Use today's date with year 2025 for comparison
    final todayDateTime = DateTime(
      _todayDate.year,
      _todayDate.month,
      _todayDate.day,
    );

    DateTime? appointmentDate;

    // Try to get date from ConsultationStartTime (primary source)
    if (appointment.containsKey('ConsultationStartTime') &&
        appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        print('🔍 Processing ConsultationStartTime: $dateStr');

        if (dateStr.contains('T')) {
          final datePart = dateStr.split('T')[0];
          final parts = datePart.split('-');
          if (parts.length == 3) {
            final year = int.parse(parts[0]);
            final month = int.parse(parts[1]);
            final day = int.parse(parts[2]);
            appointmentDate = DateTime(year, month, day);
            print(
              '✅ Parsed date from ConsultationStartTime: $year-$month-$day',
            );
          }
        }
      } catch (e) {
        print('❌ Error parsing ConsultationStartTime: $e');
      }
    }

    // If no date found, try AOPSlotTime or OPSlotTime
    if (appointmentDate == null) {
      String? slotTime =
          appointment['AOPSlotTime']?.toString() ??
          appointment['OPSlotTime']?.toString();

      if (slotTime != null && slotTime.isNotEmpty) {
        try {
          // Format like "09-Mar 10:30AM- 2:00PM"
          final parts = slotTime.split(' ');
          if (parts.isNotEmpty) {
            final datePart = parts[0]; // "09-Mar"
            final dateParts = datePart.split('-');
            if (dateParts.length == 2) {
              final day = int.parse(dateParts[0]);
              final monthStr = dateParts[1];

              // Convert month abbreviation to number
              int month = _getMonthNumber(monthStr);

              if (month > 0) {
                // Use year from today's date (2025)
                final year = _todayDate.year;
                appointmentDate = DateTime(year, month, day);
                print('✅ Parsed date from slot time: $year-$month-$day');
              }
            }
          }
        } catch (e) {
          print('❌ Error parsing slot time: $e');
        }
      }
    }

    if (appointmentDate != null) {
      print(
        '📅 Appointment date: ${appointmentDate.year}-${appointmentDate.month}-${appointmentDate.day}',
      );
      print(
        '📅 Today date: ${todayDateTime.year}-${todayDateTime.month}-${todayDateTime.day}',
      );

      if (appointmentDate.year == todayDateTime.year &&
          appointmentDate.month == todayDateTime.month &&
          appointmentDate.day == todayDateTime.day) {
        todayAppointments.add(appointment);
        print(
          '✅ Added to TODAY appointments: ${appointment['ConsultantName']}',
        );
      } else if (appointmentDate.isAfter(todayDateTime)) {
        upcomingAppointments.add(appointment);
        print(
          '✅ Added to UPCOMING appointments: ${appointment['ConsultantName']}',
        );
      } else {
        previousAppointments.add(appointment);
        print(
          '✅ Added to PREVIOUS appointments: ${appointment['ConsultantName']} (Date: ${appointmentDate.year}-${appointmentDate.month}-${appointmentDate.day})',
        );
      }
    } else {
      print(
        '⚠️ Could not parse date for appointment: ${appointment['ConsultantName']}',
      );
      // If we can't parse date, don't add to any list
    }
  }

  int _getMonthNumber(String monthAbbr) {
    switch (monthAbbr.toLowerCase()) {
      case 'jan':
        return 1;
      case 'feb':
        return 2;
      case 'mar':
        return 3;
      case 'apr':
        return 4;
      case 'may':
        return 5;
      case 'jun':
        return 6;
      case 'jul':
        return 7;
      case 'aug':
        return 8;
      case 'sep':
        return 9;
      case 'oct':
        return 10;
      case 'nov':
        return 11;
      case 'dec':
        return 12;
      default:
        return 0;
    }
  }

  String _getFormattedTimeRange(Map<String, dynamic> appointment) {
    String startTime = '';
    String endTime = '';

    if (appointment.containsKey('ConsultationStartTime') &&
        appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        if (dateStr.contains('T')) {
          final timePart = dateStr.split('T')[1];
          if (timePart.length >= 5) {
            // Convert 24-hour format to 12-hour format with AM/PM
            final hourMin = timePart.substring(0, 5).split(':');
            int hour = int.parse(hourMin[0]);
            final minute = hourMin[1];
            final period = hour >= 12 ? 'PM' : 'AM';
            if (hour > 12) hour -= 12;
            if (hour == 0) hour = 12;
            startTime = '$hour:$minute $period';
          }
        }
      } catch (e) {
        print('Error parsing start time: $e');
      }
    }

    if (appointment.containsKey('ConsultationEndTime') &&
        appointment['ConsultationEndTime'] != null) {
      try {
        final dateStr = appointment['ConsultationEndTime'].toString();
        if (dateStr.contains('T')) {
          final timePart = dateStr.split('T')[1];
          if (timePart.length >= 5) {
            // Convert 24-hour format to 12-hour format with AM/PM
            final hourMin = timePart.substring(0, 5).split(':');
            int hour = int.parse(hourMin[0]);
            final minute = hourMin[1];
            final period = hour >= 12 ? 'PM' : 'AM';
            if (hour > 12) hour -= 12;
            if (hour == 0) hour = 12;
            endTime = '$hour:$minute $period';
          }
        }
      } catch (e) {
        print('Error parsing end time: $e');
      }
    }

    if (startTime.isNotEmpty && endTime.isNotEmpty) {
      return '$startTime - $endTime';
    } else {
      return appointment['AOPSlotTime']?.toString() ??
          appointment['OPSlotTime']?.toString() ??
          'Time not available';
    }
  }

  String _getFormattedDate(String? dateTimeStr) {
    if (dateTimeStr == null || dateTimeStr.isEmpty) return '';

    try {
      if (dateTimeStr.contains('T')) {
        final datePart = dateTimeStr.split('T')[0];
        final parts = datePart.split('-');
        if (parts.length == 3) {
          return '${parts[2]}-${parts[1]}-${parts[0]}';
        }
      }
    } catch (e) {
      print('Error formatting date: $e');
    }
    return dateTimeStr;
  }

  String _getStatusCode(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('ongoing') ||
        statusLower.contains('in progress')) {
      return 'ongoing';
    } else if (statusLower.contains('pause') ||
        statusLower.contains('on hold')) {
      return 'on_pause';
    } else if (statusLower.contains('cancel')) {
      return 'cancelled';
    } else if (statusLower.contains('arrive')) {
      return 'not_arrived';
    } else if (statusLower.contains('complete') ||
        statusLower.contains('check-out')) {
      return 'completed';
    } else if (statusLower.contains('schedule')) {
      return 'scheduled';
    }
    return 'scheduled';
  }

  // Unified color - always use primary color for all statuses
  Color _getStatusColor(String statusCode) {
    return primaryColor; // Same primary color for all statuses
  }

  // Unified icon - use same icon style
  IconData _getStatusIcon(String statusCode) {
    return Icons.event_available_rounded; // Unified icon
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 1) {
        if (mounted) {
          setState(() {
            _countdown--;
          });
        }
      } else {
        timer.cancel();
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const LoginPage()),
            (route) => false,
          );
        }
      }
    });
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  Future<void> _refreshData() async {
    setState(() {
      _isRefreshing = true;
    });

    if (_isConnected) {
      await _fetchAppointmentsData();
    } else {
      await Future.delayed(const Duration(seconds: 1));
      setState(() {
        _isRefreshing = false;
      });
    }

    _animationController.reset();
    _animationController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isTablet = size.width > 600;

    return WillPopScope(
      onWillPop: () async {
        if (_sessionExpired || _appTokenExpired) {
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: neutralBackground,
        appBar: _buildAppBar(isTablet),
        body: _appTokenExpired
            ? TokenExpiredScreen(
                message:
                    'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
                title: '',
              )
            : _sessionExpired
            ? _buildSessionExpiredUI()
            : !_isConnected
            ? _buildNoInternetUI()
            : GestureDetector(
                onTap: () {
                  FocusScope.of(context).unfocus();
                },
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: _buildImprovedTabBar(),
                    ),
                    Expanded(
                      child: _isLoading
                          ? _buildShimmerLoading()
                          : FadeTransition(
                              opacity: _animationController,
                              child: SlideTransition(
                                position:
                                    Tween<Offset>(
                                      begin: const Offset(0.1, 0),
                                      end: Offset.zero,
                                    ).animate(
                                      CurvedAnimation(
                                        parent: _tabSlideController,
                                        curve: Curves.easeOutCubic,
                                      ),
                                    ),
                                child: TabBarView(
                                  controller: _tabController,
                                  children: [
                                    _buildTodayAppointments(),
                                    _buildUpcomingAppointments(),
                                    _buildPreviousAppointments(),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  // Improved Tab Bar with better UI design, animations, and no bottom line
  // Improved Tab Bar with better UI design, animations, and no bottom line
  Widget _buildImprovedTabBar() {
    return Container(
      height: 48, // Reduced from 56 to 48
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(14), // Slightly reduced radius
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Animated sliding background
          AnimatedBuilder(
            animation: _tabAnimationController,
            builder: (context, child) {
              final screenWidth = MediaQuery.of(context).size.width - 40;
              final tabWidth = screenWidth / 3;
              final leftPosition = _tabController.index * tabWidth;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                margin: EdgeInsets.only(left: leftPosition),
                width: tabWidth,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [primaryColor, primaryDark],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              );
            },
          ),

          // Tab buttons
          Row(
            children: List.generate(3, (index) {
              final isSelected = _tabController.index == index;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_tabController.index != index) {
                      _tabController.animateTo(index);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: Center(
                      // Added Center widget
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Content
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: isSelected ? 1.1 : 1.0,
                                duration: const Duration(milliseconds: 200),
                                child: Icon(
                                  index == 0
                                      ? Icons.today_rounded
                                      : index == 1
                                      ? Icons.upcoming_rounded
                                      : Icons.history_rounded,
                                  size: 16, // Reduced from 18
                                  color: isSelected ? neutralWhite : textMedium,
                                ),
                              ),
                              const SizedBox(width: 6), // Reduced from 8
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 200),
                                style: TextStyle(
                                  fontSize: 12, // Reduced from 14
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected ? neutralWhite : textMedium,
                                  letterSpacing: 0.3,
                                ),
                                child: Text(
                                  index == 0
                                      ? 'TODAY'
                                      : index == 1
                                      ? 'UPCOMING'
                                      : 'PREVIOUS',
                                ),
                              ),
                            ],
                          ),

                          // Ripple effect on tap
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    if (_tabController.index != index) {
                                      _tabController.animateTo(index);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  splashColor: isSelected
                                      ? neutralWhite.withOpacity(0.2)
                                      : primaryColor.withOpacity(0.1),
                                  highlightColor: Colors.transparent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      itemBuilder: (context, index) {
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 500 + (index * 100)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: neutralWhite,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 10,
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
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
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
                          const SizedBox(height: 8),
                          Container(
                            width: 100,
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
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    return AppBar(
      backgroundColor: neutralWhite,
      elevation: 0,
      leading: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 600),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Container(
              margin: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: neutralBackground,
              ),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: textDark,
                  size: 18,
                ),
                onPressed: () => Navigator.pop(context),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ),
          );
        },
      ),
      title: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 600),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - value)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.doctor['name']?.toString() ?? 'Doctor',
                    style: TextStyle(
                      color: textDark,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.doctor['specializations']?.toString() ??
                        'Specialist',
                    style: TextStyle(
                      color: textMedium,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        // Location chip
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primaryColor.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on_rounded, size: 14, color: primaryColor),
                const SizedBox(width: 4),
                Text(
                  selectedBranchValue,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTodayAppointments() {
    if (todayAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(child: _buildEmptyState(_apiResponse, Icons.today_rounded));
    }

    if (todayAppointments.isEmpty) {
      return Center(
        child: _buildEmptyState(
          "No appointments for ${_formatDate(_todayDate)}",
          Icons.today_rounded,
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: todayAppointments.length,
      itemBuilder: (context, index) {
        final appointment = todayAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 300 + (index * 50)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildTodayAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildTodayAppointmentCard(Map<String, dynamic> appointment) {
    final String timeRange = _getFormattedTimeRange(appointment);

    final String status =
        appointment['ConsultationStatus']?.toString() ?? 'Check-Out';
    final String statusCode = _getStatusCode(status);
    final Color statusColor = _getStatusColor(statusCode);

    final int patientCount = appointment['PatientCount'] != null
        ? (appointment['PatientCount'] is int
              ? appointment['PatientCount']
              : int.tryParse(appointment['PatientCount'].toString()) ?? 3)
        : 3;

    final String gender = appointment['Gender']?.toString() ?? 'M';
    final String languages =
        appointment['Languagesknown']?.toString() ?? 'Tamil, English';
    final double consultationFee = appointment['ConsultationFee'] != null
        ? (appointment['ConsultationFee'] is double
              ? appointment['ConsultationFee']
              : double.tryParse(appointment['ConsultationFee'].toString()) ??
                    550.0)
        : 550.0;

    final String scheduleDate = _getFormattedDate(
      appointment['ConsultationStartTime']?.toString(),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            // Status indicator bar - using primary color
            Container(
              height: 4,
              decoration: BoxDecoration(color: primaryColor),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Header with patient count
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.people_rounded,
                              size: 14,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$patientCount Patients',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: neutralBackground,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          scheduleDate,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: textMedium,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Time slot
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.access_time_rounded,
                          color: primaryColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Consultation Time',
                              style: TextStyle(
                                fontSize: 12,
                                color: textMedium,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              timeRange,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Action button - using primary color
                  InkWell(
                    onTap: patientCount > 0
                        ? () => _navigateToPatientList(
                            appointment,
                            widget.doctor['name']?.toString() ?? 'Doctor',
                            widget.doctor['specializations']?.toString() ?? '',
                            scheduleDate,
                            timeRange,
                          )
                        : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _getStatusIcon(statusCode),
                            color: neutralWhite,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            status.toUpperCase(),
                            style: TextStyle(
                              color: neutralWhite,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                          if (patientCount > 0) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: neutralWhite,
                              size: 16,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: neutralBackground,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: neutralBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: primaryColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingAppointments() {
    if (upcomingAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(
        child: _buildEmptyState(_apiResponse, Icons.upcoming_rounded),
      );
    }

    if (upcomingAppointments.isEmpty) {
      final fromDate = _formatDate(_todayDate.add(const Duration(days: 1)));
      final toDate = _formatDate(_todayDate.add(const Duration(days: 7)));
      return Center(
        child: _buildEmptyState(
          "No upcoming appointments from $fromDate to $toDate",
          Icons.upcoming_rounded,
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: upcomingAppointments.length,
      itemBuilder: (context, index) {
        final appointment = upcomingAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 300 + (index * 50)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildUpcomingAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildUpcomingAppointmentCard(Map<String, dynamic> appointment) {
    final String timeRange = _getFormattedTimeRange(appointment);

    String scheduleDate = _getFormattedDate(
      appointment['ConsultationStartTime']?.toString(),
    );

    final int patientCount = appointment['PatientCount'] != null
        ? (appointment['PatientCount'] is int
              ? appointment['PatientCount']
              : int.tryParse(appointment['PatientCount'].toString()) ?? 3)
        : 3;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 12,
                        color: primaryColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        scheduleDate,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: patientCount > 0
                        ? primaryColor.withOpacity(0.1)
                        : neutralBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.people_rounded,
                        size: 12,
                        color: patientCount > 0 ? primaryColor : textLight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$patientCount',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: patientCount > 0 ? primaryColor : textLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Time slot
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.access_time_rounded,
                    color: primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Consultation Time',
                        style: TextStyle(
                          fontSize: 12,
                          color: textMedium,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timeRange,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Action button
            if (patientCount > 0)
              InkWell(
                onTap: () => _navigateToPatientList(
                  appointment,
                  widget.doctor['name']?.toString() ?? 'Doctor',
                  widget.doctor['specializations']?.toString() ?? '',
                  scheduleDate,
                  timeRange,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'VIEW PATIENTS',
                        style: TextStyle(
                          color: neutralWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: neutralWhite,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviousAppointments() {
    if (previousAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(
        child: _buildEmptyState(_apiResponse, Icons.history_rounded),
      );
    }

    if (previousAppointments.isEmpty) {
      return Center(
        child: _buildEmptyState(
          _selectedFromDate != null && _selectedToDate != null
              ? "No previous appointments"
              : "Select date range",
          Icons.history_rounded,
        ),
      );
    }

    return Column(
      children: [
        // Date range filter
        Padding(
          padding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: neutralWhite,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _selectPreviousFromDate(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: neutralBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: neutralBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'From',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: textMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _selectedFromDate != null
                                        ? "${_selectedFromDate!.day.toString().padLeft(2, '0')}/${_selectedFromDate!.month.toString().padLeft(2, '0')}/${_selectedFromDate!.year}"
                                        : 'Select',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textDark,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => _selectPreviousToDate(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: neutralBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: neutralBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'To',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: textMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _selectedToDate != null
                                        ? "${_selectedToDate!.day.toString().padLeft(2, '0')}/${_selectedToDate!.month.toString().padLeft(2, '0')}/${_selectedToDate!.year}"
                                        : 'Select',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textDark,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          if (_selectedFromDate != null &&
                              _selectedToDate != null) {
                            _fetchPreviousAppointments();
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  'Please select both dates',
                                  style: TextStyle(fontSize: 13),
                                ),
                                backgroundColor: primaryColor,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: neutralWhite,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'APPLY FILTER',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _selectedFromDate = _todayDate.subtract(
                              const Duration(days: 6),
                            );
                            _selectedToDate = _todayDate.subtract(
                              const Duration(days: 1),
                            );
                            _fetchPreviousAppointments();
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: neutralBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'RESET',
                          style: TextStyle(
                            color: textMedium,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: previousAppointments.length,
            itemBuilder: (context, index) {
              final appointment = previousAppointments[index];
              return TweenAnimationBuilder<double>(
                duration: Duration(milliseconds: 300 + (index * 50)),
                curve: Curves.easeOutCubic,
                tween: Tween(begin: 0.0, end: 1.0),
                builder: (context, value, child) {
                  return Transform.translate(
                    offset: Offset(0, 20 * (1 - value)),
                    child: Opacity(opacity: value, child: child),
                  );
                },
                child: _buildPreviousAppointmentCard(appointment),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPreviousAppointmentCard(Map<String, dynamic> appointment) {
    String scheduleDate = _getFormattedDate(
      appointment['ConsultationStartTime']?.toString(),
    );

    final String timeRange = _getFormattedTimeRange(appointment);

    final String status =
        appointment['ConsultationStatus']?.toString() ?? 'Check-Out';
    final String statusCode = _getStatusCode(status);
    final Color statusColor = _getStatusColor(statusCode);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ),
                Text(
                  scheduleDate,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textMedium,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Time slot
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: neutralBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.access_time_rounded,
                    color: primaryColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    timeRange,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textDark,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Date picker methods
  Future<void> _selectPreviousFromDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedFromDate ?? _todayDate.subtract(const Duration(days: 6)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2026),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
              onPrimary: neutralWhite,
              surface: neutralWhite,
              onSurface: textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedFromDate = picked;
      });
    }
  }

  Future<void> _selectPreviousToDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedToDate ?? _todayDate.subtract(const Duration(days: 1)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2026),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
              onPrimary: neutralWhite,
              surface: neutralWhite,
              onSurface: textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedToDate = picked;
      });
    }
  }

  Future<void> _fetchPreviousAppointments() async {
    if (_selectedFromDate == null || _selectedToDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select both dates'),
          backgroundColor: primaryColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (_selectedFromDate!.isAfter(_selectedToDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('From date must be before To date'),
          backgroundColor: primaryColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    await _fetchAppointmentsData();
  }

  void _navigateToPatientList(
    Map<String, dynamic> appointment,
    String doctorName,
    String specialization,
    String date,
    String time,
  ) {
    // Extract physicianVisitId from appointment
    String physicianVisitId =
        appointment['PhysicianVisitId']?.toString() ??
        appointment['physicianVisitId']?.toString() ??
        appointment['VisitId']?.toString() ??
        appointment['visitId']?.toString() ??
        appointment['ScheduleId']?.toString() ??
        appointment['AppointmentId']?.toString() ??
        '';

    print(
      '📍 Navigating to PatientListPage with physicianVisitId: $physicianVisitId',
    );

    List<Map<String, dynamic>> samplePatients = [
      {
        'slNo': 1,
        'name': 'John Doe',
        'uhid': 'UHID001',
        'age': 45,
        'gender': 'M',
        'genderFull': 'Male',
        'mobile': '9876543210',
        'lastVisit': '12 Mar 2024',
        'slot': '10:30 AM',
        'bill': 'INV001',
        'mode': 'A',
        'modeFull': 'Appointment',
        'type': 'C',
        'typeFull': 'Consultation',
        'consultationFee': '₹500',
        'status': 'Checked In',
      },
      {
        'slNo': 2,
        'name': 'Jane Smith',
        'uhid': 'UHID002',
        'age': 32,
        'gender': 'F',
        'genderFull': 'Female',
        'mobile': '9876543211',
        'lastVisit': '15 Mar 2024',
        'slot': '11:00 AM',
        'bill': 'INV002',
        'mode': 'A',
        'modeFull': 'Appointment',
        'type': 'F',
        'typeFull': 'Follow-up',
        'consultationFee': '₹400',
        'status': 'Waiting',
      },
      {
        'slNo': 3,
        'name': 'Robert Johnson',
        'uhid': 'UHID003',
        'age': 58,
        'gender': 'M',
        'genderFull': 'Male',
        'mobile': '9876543212',
        'lastVisit': '10 Mar 2024',
        'slot': '11:30 AM',
        'bill': 'INV003',
        'mode': 'W',
        'modeFull': 'Walk-in',
        'type': 'C',
        'typeFull': 'Consultation',
        'consultationFee': '₹600',
        'status': 'In Consultation',
      },
    ];

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            PatientListPage(
              doctorName: doctorName,
              specialization: specialization,
              date: date,
              time: time,
              patients: samplePatients,
              appointmentId:
                  appointment['ScheduleId']?.toString() ??
                  appointment['AppointmentId']?.toString() ??
                  '',
              physicianVisitId: physicianVisitId,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOutCubic;
          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 40, color: primaryColor.withOpacity(0.5)),
        ),
        const SizedBox(height: 20),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: textMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildSessionExpiredUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_clock_rounded,
                size: 40,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Session Expired",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Please sign in again",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: textMedium),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: textDark,
                  ),
                  children: [
                    const TextSpan(text: "Redirecting in "),
                    TextSpan(
                      text: "$_countdown s",
                      style: TextStyle(color: primaryColor),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoInternetUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off_rounded,
                size: 40,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "No Internet Connection",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Please check your connection and try again",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: textMedium),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _fetchAppointmentsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: neutralWhite,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              child: const Text(
                "RETRY",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
