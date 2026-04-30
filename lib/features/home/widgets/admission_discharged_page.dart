// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;

class AdmissionsDischargePage extends StatefulWidget {
  const AdmissionsDischargePage({super.key});
  @override
  State<AdmissionsDischargePage> createState() =>
      _AdmissionsDischargePageState();
}

class _AdmissionsDischargePageState extends State<AdmissionsDischargePage>
    with TickerProviderStateMixin {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedMonth = "";
  String selectedMonthName = "";
  String selectedYear = "2025";
  List<AdmissionDischargeData> admissionData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  bool _apiMessageShown = false;

  // Scroll controllers
  final ScrollController _headerHorizontalScrollController = ScrollController();
  final ScrollController _dataHorizontalScrollController = ScrollController();
  final ScrollController _monthVerticalScrollController = ScrollController();
  final ScrollController _dataVerticalScrollController = ScrollController();

  // Timer for session expiry
  int _countdown = 5;
  Timer? _countdownTimer;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Location mapping
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
     "Mambakkam": "600600"
  };

  // Month mapping
  final Map<String, String> monthNames = {
    "01": "Jan",
    "02": "Feb",
    "03": "Mar",
    "04": "Apr",
    "05": "May",
    "06": "Jun",
    "07": "Jul",
    "08": "Aug",
    "09": "Sep",
    "10": "Oct",
    "11": "Nov",
    "12": "Dec",
  };

  // Month list for dropdown
  final List<Map<String, String>> months = [
    {"name": "January", "shortName": "Jan", "number": "01"},
    {"name": "February", "shortName": "Feb", "number": "02"},
    {"name": "March", "shortName": "Mar", "number": "03"},
    {"name": "April", "shortName": "Apr", "number": "04"},
    {"name": "May", "shortName": "May", "number": "05"},
    {"name": "June", "shortName": "Jun", "number": "06"},
    {"name": "July", "shortName": "Jul", "number": "07"},
    {"name": "August", "shortName": "Aug", "number": "08"},
    {"name": "September", "shortName": "Sep", "number": "09"},
    {"name": "October", "shortName": "Oct", "number": "10"},
    {"name": "November", "shortName": "Nov", "number": "11"},
    {"name": "December", "shortName": "Dec", "number": "12"},
  ];

  // Enhanced Color Scheme - Consistent deep purple theme
  final Color _primaryColor = Colors.deepPurple;
  final Color _accentColor = Colors.deepPurpleAccent;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Colors.black87;
  final Color _textSecondary = Colors.grey.shade700;
  final Color _textTertiary = Colors.grey.shade600;
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _headerTextColor = Colors.white;
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Colors.grey.shade50;
  final Color _summaryBackground = Colors.deepPurple.withOpacity(0.06);
  final Color _summaryText = Colors.deepPurple.shade800;
  final Color _clickableDay = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _monthCellBg = Colors.deepPurple.withOpacity(0.08);

  bool _isMounted = false;

  // Graph related variables
  late TabController _tabController;
  int _currentTabIndex = 0;
  List<ChartDayData> _chartData = [];
  List<ChartDayData> _recentChartData = []; // For last 10 days in normal view
  double _maxChartValue = 100;
  bool _showFullScreenGraph = false;
  late AnimationController _fullScreenAnimationController;
  late Animation<double> _fullScreenAnimation;
  bool _isLoadingGraph = false;
  GlobalKey _chartKey = GlobalKey();

  // Animation controllers
  late AnimationController _fadeInController;
  late Animation<double> _fadeInAnimation;
  late AnimationController _graphAnimationController;
  late Animation<double> _graphAnimation;

  // Tab animation controller
  late AnimationController _tabAnimationController;
  late Animation<double> _tabAnimation;

  // Swipe detection for tabs
  late double _startDragX;
  bool _isSwiping = false;

  // Graph colors - Only deep purple variations
  final List<Color> _graphColors = [
    Colors.deepPurple,
    Colors.deepPurple.shade700,
    Colors.deepPurple.shade600,
    Colors.deepPurple.shade500,
    Colors.deepPurple.shade400,
  ];

  String _getMonthName(String monthNumber) {
    try {
      final month = months.firstWhere(
        (m) => m["number"] == monthNumber,
        orElse: () => {"name": "Unknown", "number": monthNumber},
      );
      return month["name"]!;
    } catch (e) {
      return "Unknown";
    }
  }

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Generate years dynamically - from current year down to 2014
    _generateYears();

    // Set current month and year as default
    final now = DateTime.now();
    selectedMonth = now.month.toString().padLeft(2, '0');
    selectedMonthName = _getMonthName(selectedMonth);
    selectedYear = now.year.toString();

    // Initialize tab controller
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (_isMounted) {
        setState(() {
          _currentTabIndex = _tabController.index;
          // Force chart to rebuild when tab changes
          _chartKey = GlobalKey();
        });
        // Add a small delay to ensure chart rebuilds
        Future.delayed(const Duration(milliseconds: 50), () {
          if (_isMounted) {
            setState(() {});
          }
        });
      }
    });

    // Initialize animation controllers
    _fadeInController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeInAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeInController, curve: Curves.easeIn));

    _graphAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _graphAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _graphAnimationController,
        curve: Curves.easeInOutCubic,
      ),
    );

    _tabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _tabAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _tabAnimationController, curve: Curves.easeInOut),
    );

    _fullScreenAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fullScreenAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _fullScreenAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Setup scroll synchronization
    _setupScrollSync();

    _fetchAdmissionsData();
  }

  // Generate years dynamically
  void _generateYears() {
    final currentYear = DateTime.now().year;
    const startYear = 2014;
    final numberOfYears = currentYear - startYear + 1;

    years = List.generate(numberOfYears, (i) => '${currentYear - i}');

    // Update selected index if needed
    if (selectedIndex >= years.length) {
      selectedIndex = 0;
    }
  }

  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  // Setup scroll synchronization
  void _setupScrollSync() {
    // Sync month column vertical scrolling with data vertical scrolling
    _monthVerticalScrollController.addListener(() {
      if (_monthVerticalScrollController.hasClients &&
          _dataVerticalScrollController.hasClients) {
        final monthOffset = _monthVerticalScrollController.offset;
        final dataOffset = _dataVerticalScrollController.offset;

        if ((monthOffset - dataOffset).abs() > 1.0) {
          _dataVerticalScrollController.jumpTo(monthOffset);
        }
      }
    });

    _dataVerticalScrollController.addListener(() {
      if (_dataVerticalScrollController.hasClients &&
          _monthVerticalScrollController.hasClients) {
        final dataOffset = _dataVerticalScrollController.offset;
        final monthOffset = _monthVerticalScrollController.offset;

        if ((dataOffset - monthOffset).abs() > 1.0) {
          _monthVerticalScrollController.jumpTo(dataOffset);
        }
      }
    });
  }

  // -------------------- Connectivity Methods --------------------
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      _handleError("Couldn't check connectivity status: $e");
    }
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    try {
      final previouslyConnected = _isConnected;

      // Check if any of the connectivity results indicate a connection
      final isConnected =
          results.isNotEmpty &&
          results.any((result) => result != ConnectivityResult.none);

      if (_isMounted) {
        _safeSetState(() {
          _isConnected = isConnected;
        });
      }

      // If we just regained connectivity, fetch data immediately
      if (!previouslyConnected && _isConnected && _isMounted) {
        _safeSetState(() {
          errorMessage = '';
          isLoading = true;
        });
        await _fetchAdmissionsData();
      }
      // If we lost connectivity, show error message
      else if (previouslyConnected && !_isConnected && _isMounted) {
        _safeSetState(() {
          errorMessage = 'No internet connection.';
          isLoading = false;
        });
      }
    } catch (e) {
      _handleError("Error updating connection status: $e");
    }
  }

  @override
  void dispose() {
    _isMounted = false;
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _headerHorizontalScrollController.dispose();
    _dataHorizontalScrollController.dispose();
    _monthVerticalScrollController.dispose();
    _dataVerticalScrollController.dispose();
    _tabController.dispose();
    _fadeInController.dispose();
    _graphAnimationController.dispose();
    _tabAnimationController.dispose();
    _fullScreenAnimationController.dispose();
    super.dispose();
  }

  Future<void> _fetchAdmissionsData() async {
    // First, check the current connectivity status
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (_isMounted) {
      _safeSetState(() {
        _isConnected = currentlyConnected;
        _isLoadingGraph = true;
        _chartKey = GlobalKey(); // Reset chart key to force rebuild
      });
    }

    // Don't try to fetch data if there's no internet connection
    if (!_isConnected && _isMounted) {
      _safeSetState(() {
        isLoading = false;
        _isLoadingGraph = false;
        errorMessage = 'No internet connection.';
      });
      return;
    }

    _safeSetState(() {
      isLoading = true;
      errorMessage = '';
      _sessionExpired = false;
      _appTokenExpired = false;
      _isLoadingGraph = true;
    });

    try {
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      String userId =
          userData['LoginId']?.toString() ??
          (prefs.getInt('firstId')?.toString() ?? '');

      String authToken = userData['UserAuthToken']?.toString() ?? '';

      // Create query parameters correctly
      Map<String, String> queryParams = {
        "ReportMonth": selectedMonth,
        "ReportYear": selectedYear,
        "loginid": userId,
        "locationid": locationCode,
      };

      // Remove null values
      queryParams.removeWhere(
        (key, value) => value.toString().isEmpty,
      );

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

      print("Fetching data with params: $queryParams");

      final apiResponse = await ApiService().get(
        ApiEndpoints.admissionAndDischarge,
        queryParams: queryParams,
        headers: headers,
      );

      if (!_isMounted) return;

      print("API Response Status: ${apiResponse.statusCode}");
      print("API Response Body: ${apiResponse.responce}");

      // Handle 206 Partial Content status
      if (apiResponse.statusCode == 200 || apiResponse.statusCode == 206) {
        final List<AdmissionDischargeData> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        if (_isMounted) {
          _safeSetState(() {
            admissionData = parsedData;
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            _apiMessageShown = false;
          });

          // Prepare chart data after parsing admission data
          _prepareChartData();
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        final responseBody = apiResponse.responce?.toString() ?? '';
        var errorMessageText = responseBody.toLowerCase();

        if (errorMessageText.contains('invalid application token') ||
            errorMessageText.contains('app token') ||
            errorMessageText.contains('application token')) {
          if (_isMounted) {
            _safeSetState(() {
              admissionData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _appTokenExpired = true;
              _sessionExpired = false;
              errorMessage =
                  'Application token expired. Please update the app.';
              _apiMessageShown = false;
            });
          }
        } else {
          if (_isMounted) {
            _safeSetState(() {
              admissionData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _sessionExpired = true;
              _appTokenExpired = false;
              errorMessage = 'Your session has expired. Please sign in again.';
              _apiMessageShown = false;
              _countdown = 10;
            });
          }

          _countdownTimer?.cancel();
          _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
            if (_countdown > 1) {
              if (_isMounted) {
                _safeSetState(() {
                  _countdown--;
                });
              }
            } else {
              timer.cancel();
              if (_isMounted) {
                _navigateToLogin();
              }
            }
          });
        }
      } else if (apiResponse.statusCode == 404) {
        // Handle 404 specifically
        if (_isMounted) {
          _safeSetState(() {
            admissionData = [];
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage =
                'Resource not found (404). Please check your API endpoint.';
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            admissionData = [];
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'No data available for the selected period.';
          });
        }
      } else if (apiResponse.statusCode == 500) {
        if (_isMounted) {
          _safeSetState(() {
            admissionData = [];
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'Server error. Please try again later.';
            _apiMessageShown = false;
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            admissionData = [];
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage =
                'Error: ${apiResponse.statusCode}. ${apiResponse.responce?.toString() ?? "Please try again."}';
          });
        }
      }
    } on SocketException catch (_) {
      if (_isMounted) {
        _safeSetState(() {
          _isConnected = false;
          isLoading = false;
          _isLoadingGraph = false;
          errorMessage = 'No internet connection.';
        });
      }
    } catch (e) {
      _handleError("An error occurred while fetching data: ${e.toString()}");
    }
  }

  void _handleError(String error) {
    if (_isMounted) {
      _safeSetState(() {
        isLoading = false;
        _isLoadingGraph = false;
        _sessionExpired = false;
        _appTokenExpired = false;
        errorMessage = error;
      });
    }
  }

  void _navigateToLogin() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (_isMounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      _handleError("Error during logout: $e");
    }
  }

  List<AdmissionDischargeData> _parseApiResponse(dynamic apiData) {
    final List<AdmissionDischargeData> allData = [];

    try {
      if (apiData == null) {
        return allData;
      }

      print("API Data Type: ${apiData.runtimeType}");
      print("API Data: $apiData");

      // Handle string response
      if (apiData is String) {
        try {
          // Clean the string if needed
          final cleanedData = apiData.replaceAll('\r\n', '').trim();

          // Check if it's empty or just whitespace
          if (cleanedData.isEmpty) {
            print("Empty API response");
            return allData;
          }

          // Try to parse as JSON
          apiData = jsonDecode(cleanedData);
          print("Parsed JSON: $apiData");
        } catch (e) {
          print("Error decoding JSON: $e");
          print("Raw response: $apiData");

          // Try alternative parsing if it's a CSV or other format
          return _parseAlternativeFormat(apiData);
        }
      }

      // Handle different API response structures
      if (apiData is Map) {
        // Check for common response formats
        if (apiData.containsKey('data')) {
          // If API returns {data: [...]}
          apiData = apiData['data'];
        } else if (apiData.containsKey('Data')) {
          apiData = apiData['Data'];
        } else if (apiData.containsKey('Result')) {
          apiData = apiData['Result'];
        } else if (apiData.containsKey('result')) {
          apiData = apiData['result'];
        }

        // If it's still a Map but contains admission data fields
        if (apiData is Map &&
            (apiData.containsKey('TitLe') ||
                apiData.containsKey('title') ||
                apiData.containsKey('Title'))) {
          // Handle single object response
          String? title =
              apiData['TitLe']?.toString() ??
              apiData['title']?.toString() ??
              apiData['Title']?.toString() ??
              apiData['Date']?.toString();

          if (title != null) {
            final dcCount = _parseInt(apiData['DCCount'] ?? 0);
            final opCount = _parseInt(apiData['OPCount'] ?? 0);
            final ipaCount = _parseInt(apiData['IPACount'] ?? 0);
            final ipdCount = _parseInt(apiData['IPDCount'] ?? 0);
            final mhcCount = _parseInt(apiData['MHCCount'] ?? 0);

            allData.add(
              AdmissionDischargeData(
                title: title,
                dcCount: dcCount,
                opCount: opCount,
                ipaCount: ipaCount,
                ipdCount: ipdCount,
                mhcCount: mhcCount,
                isSummary: _isSummaryRow(title),
              ),
            );
          }
          return allData;
        }
      }

      if (apiData is List) {
        print("Processing list with ${apiData.length} items");

        for (var item in apiData) {
          if (item is Map) {
            final Map<String, dynamic> itemMap = {};
            item.forEach((key, value) {
              itemMap[key.toString()] = value;
            });

            String? title;
            // Try different possible title keys
            for (var key in [
              'TitLe',
              'title',
              'Title',
              'Date',
              'date',
              'DAY',
              'Day',
              'DayName',
              'DayName1',
            ]) {
              if (itemMap.containsKey(key) && itemMap[key] != null) {
                title = itemMap[key]?.toString();
                if (title != null && title.isNotEmpty) {
                  break;
                }
              }
            }

            if (title != null && title.isNotEmpty) {
              final dcCount = _parseInt(
                itemMap['DCCount'] ??
                    itemMap['dcCount'] ??
                    itemMap['DcCount'] ??
                    itemMap['DC_Count'] ??
                    0,
              );

              final opCount = _parseInt(
                itemMap['OPCount'] ??
                    itemMap['opCount'] ??
                    itemMap['OpCount'] ??
                    itemMap['OP_Count'] ??
                    0,
              );

              final ipaCount = _parseInt(
                itemMap['IPACount'] ??
                    itemMap['ipaCount'] ??
                    itemMap['IpaCount'] ??
                    itemMap['IPA_Count'] ??
                    0,
              );

              final ipdCount = _parseInt(
                itemMap['IPDCount'] ??
                    itemMap['ipdCount'] ??
                    itemMap['IpdCount'] ??
                    itemMap['IPD_Count'] ??
                    0,
              );

              final mhcCount = _parseInt(
                itemMap['MHCCount'] ??
                    itemMap['mhcCount'] ??
                    itemMap['MhcCount'] ??
                    itemMap['MHC_Count'] ??
                    0,
              );

              allData.add(
                AdmissionDischargeData(
                  title: title,
                  dcCount: dcCount,
                  opCount: opCount,
                  ipaCount: ipaCount,
                  ipdCount: ipdCount,
                  mhcCount: mhcCount,
                  isSummary: _isSummaryRow(title),
                ),
              );
            }
          } else if (item is String) {
            // Try to parse string items
            print("String item found: $item");
          }
        }
      }
    } catch (e) {
      print("Error parsing API response: $e");
      print("Stack trace: ${e.toString()}");
      _handleError("Error parsing data: ${e.toString()}");
    }

    print("Total parsed data items: ${allData.length}");

    // If no data was parsed but we have a response, create a dummy entry
    if (allData.isEmpty) {
      print("No data parsed from API response");
      allData.add(
        AdmissionDischargeData(
          title: 'No data available',
          dcCount: 0,
          opCount: 0,
          ipaCount: 0,
          ipdCount: 0,
          mhcCount: 0,
          isSummary: false,
        ),
      );
    }

    return allData;
  }

  // Alternative parsing for CSV or other formats
  List<AdmissionDischargeData> _parseAlternativeFormat(String rawData) {
    final List<AdmissionDischargeData> allData = [];

    try {
      // Split by lines
      final lines = rawData.split('\n');

      for (var line in lines) {
        if (line.trim().isEmpty) continue;

        // Try to parse as CSV or similar format
        final parts = line.split(',');
        if (parts.length >= 6) {
          // Assuming format: Title, DC, OP, IPA, IPD, MHC
          try {
            final title = parts[0].trim();
            final dcCount = _parseInt(parts[1]);
            final opCount = _parseInt(parts[2]);
            final ipaCount = _parseInt(parts[3]);
            final ipdCount = _parseInt(parts[4]);
            final mhcCount = _parseInt(parts[5]);

            if (title.isNotEmpty) {
              allData.add(
                AdmissionDischargeData(
                  title: title,
                  dcCount: dcCount,
                  opCount: opCount,
                  ipaCount: ipaCount,
                  ipdCount: ipdCount,
                  mhcCount: mhcCount,
                  isSummary: _isSummaryRow(title),
                ),
              );
            }
          } catch (e) {
            print("Error parsing line: $line");
          }
        }
      }
    } catch (e) {
      print("Error in alternative parsing: $e");
    }

    return allData;
  }

  bool _isSummaryRow(String title) {
    final upperTitle = title.toUpperCase().trim();
    return upperTitle.contains('TOTAL') ||
        upperTitle.contains('AVERAGE') ||
        upperTitle.contains('PROJECTION') ||
        upperTitle.contains('GRAND') ||
        upperTitle.contains('SUMMARY') ||
        upperTitle == 'TOTAL' ||
        upperTitle == 'GRAND TOTAL';
  }

  int _parseInt(dynamic value) {
    try {
      if (value == null) return 0;
      if (value is String) {
        final cleaned = value.replaceAll(',', '').replaceAll('"', '').trim();
        if (cleaned.isEmpty) return 0;
        final parsed = int.tryParse(cleaned) ?? 0;
        return parsed;
      } else if (value is int) {
        return value;
      } else if (value is double) {
        return value.round();
      } else if (value is bool) {
        return value ? 1 : 0;
      }
      return 0;
    } catch (e) {
      print("Error parsing int from: $value");
      return 0;
    }
  }

  void _prepareChartData() {
    try {
      final List<ChartDayData> chartData = [];
      final List<ChartDayData> recentChartData = [];

      // Filter out summary rows
      final dailyData = admissionData.where((data) => !data.isSummary).toList();

      for (var data in dailyData) {
        // Extract day number from title (e.g., "01 Nov 2025" -> "1")
        String dayStr = data.title.split(' ')[0];
        int day = int.tryParse(dayStr) ?? 0;

        if (day > 0) {
          final chartDayData = ChartDayData(
            day: day,
            dc: data.dcCount,
            op: data.opCount,
            ipa: data.ipaCount,
            ipd: data.ipdCount,
            mhc: data.mhcCount,
          );
          chartData.add(chartDayData);

          // Add to recent data if it's within the last 10 days
          // For the purpose of this example, we'll take the last 10 entries
          // You might want to adjust this based on your actual data
          if (day > chartData.length - 10) {
            recentChartData.add(chartDayData);
          }
        }
      }

      // Sort by day
      chartData.sort((a, b) => a.day.compareTo(b.day));

      // Get last 10 days for normal view
      final last10Days = chartData.length >= 10
          ? chartData.sublist(chartData.length - 10)
          : chartData;

      // Calculate max value for Y axis
      double maxValue = 0;
      for (var data in last10Days) {
        final values = [data.dc, data.op, data.ipa, data.ipd, data.mhc];
        final currentMax = values.reduce((a, b) => a > b ? a : b);
        if (currentMax > maxValue) {
          maxValue = currentMax.toDouble();
        }
      }

      // Round up to nearest 10, with minimum of 50
      _maxChartValue = math.max(50, (maxValue / 10).ceil() * 10.0);

      if (_isMounted) {
        _safeSetState(() {
          _chartData = chartData;
          _recentChartData = last10Days;
          _chartKey = GlobalKey(); // Reset chart key to force rebuild
        });

        // Start animations
        _fadeInController.reset();
        _fadeInController.forward();
        _graphAnimationController.reset();
        _graphAnimationController.forward();
        _tabAnimationController.forward();
      }
    } catch (e) {
      print("Error preparing chart data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _chartData = [];
          _recentChartData = [];
          _maxChartValue = 100;
        });
      }
    }
  }

  List<CartesianSeries> _getSelectedChartSeries(List<ChartDayData> data) {
    final List<CartesianSeries> series = [];

    if (data.isEmpty) return series;

    // Use deep purple for all series
    final Color selectedColor = _primaryColor;

    // Check if we have any non-zero data for the current tab
    bool hasNonZeroData = data.any(
      (item) => _getSeriesValue(item, _currentTabIndex) > 0,
    );

    // Always add a line series, even for zero values
    if (hasNonZeroData) {
      // First add area series for visual effect
      series.add(
        AreaSeries<ChartDayData, int>(
          name: '${_getSeriesName(_currentTabIndex)} Area',
          dataSource: data,
          xValueMapper: (ChartDayData data, _) => data.day,
          yValueMapper: (ChartDayData data, _) {
            final value = _getSeriesValue(data, _currentTabIndex);
            return value.toDouble();
          },
          color: selectedColor.withOpacity(0.15),
          borderColor: Colors.transparent,
          borderWidth: 0,
          animationDuration: 1500,
          gradient: LinearGradient(
            colors: [
              selectedColor.withOpacity(0.2),
              selectedColor.withOpacity(0.05),
            ],
            stops: const [0.0, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          // IMPORTANT: Use drop mode to ensure proper rendering
          emptyPointSettings: EmptyPointSettings(mode: EmptyPointMode.drop),
        ),
      );
    }

    // Always add line series
    series.add(
      LineSeries<ChartDayData, int>(
        name: _getSeriesName(_currentTabIndex),
        dataSource: data,
        xValueMapper: (ChartDayData data, _) => data.day,
        yValueMapper: (ChartDayData data, _) {
          final value = _getSeriesValue(data, _currentTabIndex);
          return value.toDouble();
        },
        color: selectedColor,
        width: 3,
        animationDuration: 1500,
        // IMPORTANT: Use drop mode instead of zero or gap
        emptyPointSettings: EmptyPointSettings(
          mode: EmptyPointMode.drop, // Changed to drop mode
          color: selectedColor.withOpacity(0.3),
        ),
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: selectedColor,
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: data.length <= 31,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 8,
            fontWeight: FontWeight.w600,
            color: selectedColor,
          ),
          margin: const EdgeInsets.only(top: 2),
          builder:
              (
                dynamic data,
                dynamic point,
                dynamic series,
                int pointIndex,
                int seriesIndex,
              ) {
                final value = _getSeriesValue(
                  data as ChartDayData,
                  _currentTabIndex,
                );
                if (value == 0) {
                  return Container(); // Don't show labels for zero values
                }

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: selectedColor.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    value.toString(),
                    style: GoogleFonts.poppins(
                      fontSize: 7,
                      fontWeight: FontWeight.w600,
                      color: selectedColor,
                    ),
                  ),
                );
              },
        ),
      ),
    );

    return series;
  }

  String _getSeriesName(int index) {
    switch (index) {
      case 0:
        return 'DC';
      case 1:
        return 'OP';
      case 2:
        return 'IP-A';
      case 3:
        return 'IP-D';
      case 4:
        return 'MHC';
      default:
        return 'DC';
    }
  }

  int _getSeriesValue(ChartDayData data, int index) {
    switch (index) {
      case 0:
        return data.dc;
      case 1:
        return data.op;
      case 2:
        return data.ipa;
      case 3:
        return data.ipd;
      case 4:
        return data.mhc;
      default:
        return data.dc;
    }
  }

  double _calculateYAxisMax(List<ChartDayData> data) {
    if (data.isEmpty) return 100;

    double maxValue = 0;
    for (var item in data) {
      final value = _getSeriesValue(item, _currentTabIndex);
      if (value > maxValue) {
        maxValue = value.toDouble();
      }
    }

    // Round up to nearest 10, with minimum of 50
    return math.max(50, (maxValue / 10).ceil() * 10.0);
  }

  Widget _buildGraphSection() {
    if (_isLoadingGraph) {
      return _buildSectionLoader('Loading graph data...');
    }

    if (_chartData.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _backgroundColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 15,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: _borderColor, width: 1),
        ),
        child: Center(
          child: Text(
            'No graph data available',
            style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: _backgroundColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 15,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: Column(
                children: [
                  // Custom Tab Bar with larger buttons and animation
                  Container(
                    decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildTabButton(0, 'DC'),
                          _buildTabButton(1, 'OP'),
                          _buildTabButton(2, 'IP-A'),
                          _buildTabButton(3, 'IP-D'),
                          _buildTabButton(4, 'MHC'),
                        ],
                      ),
                    ),
                  ),

                  // Graph with full screen button
                  GestureDetector(
                    onHorizontalDragStart: (details) {
                      _startDragX = details.localPosition.dx;
                      _isSwiping = true;
                    },
                    onHorizontalDragUpdate: (details) {
                      if (_isSwiping) {
                        final delta = details.localPosition.dx - _startDragX;
                        if (delta.abs() > 50) {
                          if (delta > 0 && _currentTabIndex > 0) {
                            _tabController.animateTo(_currentTabIndex - 1);
                            _isSwiping = false;
                          } else if (delta < 0 && _currentTabIndex < 4) {
                            _tabController.animateTo(_currentTabIndex + 1);
                            _isSwiping = false;
                          }
                        }
                      }
                    },
                    onHorizontalDragEnd: (_) {
                      _isSwiping = false;
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                             
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _primaryColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _primaryColor.withOpacity(0.2),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      'Last 10 Days',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () {
                                      // Set landscape orientation for full screen
                                      SystemChrome.setPreferredOrientations([
                                        DeviceOrientation.landscapeLeft,
                                        DeviceOrientation.landscapeRight,
                                      ]).then((_) {
                                        setState(() {
                                          _showFullScreenGraph = true;
                                        });
                                        _fullScreenAnimationController
                                            .forward();
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(30),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: _primaryColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(30),
                                        border: Border.all(
                                          color: _primaryColor.withOpacity(0.2),
                                        ),
                                      ),
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CustomPaint(
                                          painter: _FullScreenIconPainter(
                                            color: _primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          AnimatedBuilder(
                            animation: _graphAnimationController,
                            builder: (context, child) {
                              return Opacity(
                                opacity: _graphAnimation.value.clamp(0.0, 1.0),
                                child: SizedBox(
                                  height: 250,
                                  child: SfCartesianChart(
                                    key: _chartKey, // Use key to force rebuild
                                    plotAreaBorderWidth: 0,
                                    margin: const EdgeInsets.only(
                                      top: 10,
                                      bottom: 30,
                                      right: 20,
                                      left: 20,
                                    ),
                                    primaryXAxis: NumericAxis(
                                      minimum: _recentChartData.isNotEmpty
                                          ? _recentChartData.first.day
                                                .toDouble()
                                          : 1,
                                      maximum: _recentChartData.isNotEmpty
                                          ? _recentChartData.last.day.toDouble()
                                          : 10,
                                      interval: 1,
                                      majorGridLines: const MajorGridLines(
                                        width: 0,
                                      ),
                                      axisLine: AxisLine(
                                        width: 1,
                                        color: _borderColor.withOpacity(0.5),
                                      ),
                                      majorTickLines: const MajorTickLines(
                                        size: 0,
                                      ),
                                      labelStyle: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _textSecondary,
                                      ),
                                    ),
                                    primaryYAxis: NumericAxis(
                                      minimum: 0,
                                      maximum: _calculateYAxisMax(
                                        _recentChartData,
                                      ),
                                      interval:
                                          _calculateYAxisMax(_recentChartData) >
                                              200
                                          ? 50
                                          : 20,
                                      majorGridLines: MajorGridLines(
                                        color: _borderColor.withOpacity(0.3),
                                        width: 1,
                                        dashArray: [3, 3],
                                      ),
                                      axisLine: AxisLine(
                                        width: 1,
                                        color: _borderColor.withOpacity(0.5),
                                      ),
                                      majorTickLines: const MajorTickLines(
                                        size: 0,
                                      ),
                                      labelStyle: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _textSecondary,
                                      ),
                                      labelFormat: '{value}',
                                    ),
                                    series: _getSelectedChartSeries(
                                      _recentChartData,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabButton(int index, String label) {
    final bool isSelected = _currentTabIndex == index;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: AnimatedBuilder(
          animation: _tabAnimationController,
          builder: (context, child) {
            return Transform.scale(
              scale: isSelected ? 1.0 + (_tabAnimation.value * 0.1) : 1.0,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    _tabController.animateTo(index);
                    _tabAnimationController.reset();
                    _tabAnimationController.forward();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 44,
                    decoration: BoxDecoration(
                      color: isSelected ? _primaryColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? _primaryColor : _borderColor,
                        width: isSelected ? 2 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: _primaryColor.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : [],
                    ),
                    child: Center(
                      child: Text(
                        label,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected ? Colors.white : _textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFullScreenGraph() {
    if (_chartData.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Text(
            'No data available',
            style: GoogleFonts.poppins(fontSize: 16, color: _textPrimary),
          ),
        ),
      );
    }

    return WillPopScope(
      onWillPop: () async {
        // Reset to portrait when going back
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
        ]).then((_) {
          _fullScreenAnimationController.reverse();
          Future.delayed(const Duration(milliseconds: 300), () {
            setState(() {
              _showFullScreenGraph = false;
              // Force chart rebuild when coming back from full screen
              _chartKey = GlobalKey();
            });
          });
        });
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: AnimatedBuilder(
          animation: _fullScreenAnimationController,
          builder: (context, child) {
            return Opacity(
              opacity: _fullScreenAnimation.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.8 + (_fullScreenAnimation.value * 0.2),
                child: Column(
                  children: [
                    // Reduced height AppBar
                    Container(
                      height: 60,
                      color: Colors.white,
                      child: AppBar(
                        backgroundColor: Colors.white,
                        elevation: 1,
                        toolbarHeight: 40,
                        leading: IconButton(
                          icon: Icon(
                            Icons.close,
                            color: _primaryColor,
                            size: 20,
                          ),
                          onPressed: () {
                            // Reset to portrait when closing
                            SystemChrome.setPreferredOrientations([
                              DeviceOrientation.portraitUp,
                            ]).then((_) {
                              _fullScreenAnimationController.reverse();
                              Future.delayed(
                                const Duration(milliseconds: 300),
                                () {
                                  setState(() {
                                    _showFullScreenGraph = false;
                                    // Force chart rebuild when coming back from full screen
                                    _chartKey = GlobalKey();
                                  });
                                },
                              );
                            });
                          },
                        ),
                        title: Text(
                          'FINANCIAL YEAR - ${monthNames[selectedMonth] ?? "Month"} $selectedYear',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                          ),
                        ),
                        centerTitle: true,
                      ),
                    ),

                    // Custom Tab Bar for full screen
                    Container(
                      padding: const EdgeInsets.all(12),
                      color: _surfaceColor,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildFullScreenTabButton(0, 'DC'),
                          _buildFullScreenTabButton(1, 'OP'),
                          _buildFullScreenTabButton(2, 'IP-A'),
                          _buildFullScreenTabButton(3, 'IP-D'),
                          _buildFullScreenTabButton(4, 'MHC'),
                        ],
                      ),
                    ),

                    // Swipe area for full screen
                    Expanded(
                      child: GestureDetector(
                        onHorizontalDragStart: (details) {
                          _startDragX = details.localPosition.dx;
                          _isSwiping = true;
                        },
                        onHorizontalDragUpdate: (details) {
                          if (_isSwiping) {
                            final delta =
                                details.localPosition.dx - _startDragX;
                            if (delta.abs() > 50) {
                              if (delta > 0 && _currentTabIndex > 0) {
                                _tabController.animateTo(_currentTabIndex - 1);
                                _isSwiping = false;
                              } else if (delta < 0 && _currentTabIndex < 4) {
                                _tabController.animateTo(_currentTabIndex + 1);
                                _isSwiping = false;
                              }
                            }
                          }
                        },
                        onHorizontalDragEnd: (_) {
                          _isSwiping = false;
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Column(
                            children: [
                             
                              Expanded(
                                child: SfCartesianChart(
                                  key: GlobalKey(), // Use key to force rebuild
                                  plotAreaBorderWidth: 0,
                                  margin: const EdgeInsets.only(
                                    top: 10,
                                    bottom: 20,
                                    right: 20,
                                    left: 20,
                                  ),
                                  primaryXAxis: NumericAxis(
                                    minimum: 1,
                                    maximum: _chartData.isNotEmpty
                                        ? _chartData.last.day.toDouble()
                                        : 31,
                                    interval: 1,
                                    majorGridLines: const MajorGridLines(
                                      width: 0,
                                    ),
                                    axisLine: AxisLine(
                                      width: 1,
                                      color: _borderColor.withOpacity(0.5),
                                    ),
                                    majorTickLines: const MajorTickLines(
                                      size: 0,
                                    ),
                                    labelStyle: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  primaryYAxis: NumericAxis(
                                    minimum: 0,
                                    maximum: _calculateYAxisMax(_chartData),
                                    interval:
                                        _calculateYAxisMax(_chartData) > 200
                                        ? 50
                                        : 20,
                                    majorGridLines: MajorGridLines(
                                      color: _borderColor.withOpacity(0.3),
                                      width: 1,
                                      dashArray: [3, 3],
                                    ),
                                    axisLine: AxisLine(
                                      width: 1,
                                      color: _borderColor.withOpacity(0.5),
                                    ),
                                    majorTickLines: const MajorTickLines(
                                      size: 0,
                                    ),
                                    labelStyle: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  series: _getSelectedChartSeries(_chartData),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFullScreenTabButton(int index, String label) {
    final bool isSelected = _currentTabIndex == index;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              _tabController.animateTo(index);
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 48,
              decoration: BoxDecoration(
                color: isSelected ? _primaryColor : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? _primaryColor : _borderColor,
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _primaryColor.withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [],
              ),
              child: Center(
                child: Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected ? Colors.white : _textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLoader(String message) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 15,
            spreadRadius: 1,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _primaryColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: GoogleFonts.poppins(fontSize: 12, color: _textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  void _onCellClicked(String title, AdmissionDischargeData data) {
    try {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Details for $title'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('📍 Location: $selectedLocation'),
              Text('📅 Month: $title'),
              const SizedBox(height: 10),
              Text('🏥 DC Count: ${data.dcCount}'),
              Text('🏥 OP Count: ${data.opCount}'),
              Text('🏥 IPA Count: ${data.ipaCount}'),
              Text('🏥 IPD Count: ${data.ipdCount}'),
              Text('🏥 MHC Count: ${data.mhcCount}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _handleError("Error handling cell click: $e");
    }
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    String tempSelectedMonth = selectedMonth;

    // Create a list of dropdown keys to manage multiple dropdowns
    List<GlobalKey<ImprovedDropdownState>> dropdownKeys = [
      GlobalKey<ImprovedDropdownState>(),
      GlobalKey<ImprovedDropdownState>(),
      GlobalKey<ImprovedDropdownState>(),
    ];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding: EdgeInsets.symmetric(
              horizontal: MediaQuery.of(context).size.width * 0.05,
              vertical: MediaQuery.of(context).size.height * 0.05,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.65,
                minHeight: 400,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Filter Header with Icon
                      Row(
                        children: [
                          Icon(
                            Icons.filter_alt,
                            color: _primaryColor,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Filter Options',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Month Selection
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Month',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[0],
                            selectedValue: months.firstWhere(
                              (m) => m["number"] == tempSelectedMonth,
                              orElse: () => months.last,
                            )["name"]!,
                            items: months.map((m) => m["name"]!).toList(),
                            onChanged: (value) {
                              final month = months.firstWhere(
                                (m) => m["name"] == value,
                                orElse: () => months.last,
                              );
                              setState(
                                () => tempSelectedMonth = month["number"]!,
                              );
                            },
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Year Selection
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Year',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[1],
                            selectedValue: tempSelectedYear,
                            items: years,
                            onChanged: (value) =>
                                setState(() => tempSelectedYear = value),
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Location Selection
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Location',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[2],
                            selectedValue: tempSelectedLocation,
                            items: locationCodes.keys.toList(),
                            onChanged: (value) =>
                                setState(() => tempSelectedLocation = value),
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _primaryColor,
                                side: BorderSide(
                                  color: _primaryColor.withOpacity(0.5),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              child: Text(
                                'Close',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                _safeSetState(() {
                                  selectedLocation = tempSelectedLocation;
                                  selectedYear = tempSelectedYear;
                                  selectedMonth = tempSelectedMonth;
                                  selectedMonthName = _getMonthName(
                                    selectedMonth,
                                  );
                                  _isLoadingGraph = true;
                                  _chartKey = GlobalKey(); // Reset chart key
                                });
                                Navigator.of(context).pop();
                                _fetchAdmissionsData();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primaryColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                elevation: 3,
                              ),
                              child: Text(
                                'Apply',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppTokenExpiredUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 80, color: Colors.red.shade400),
            const SizedBox(height: 20),
            Text(
              'App Update Required',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showFullScreenGraph) {
      return _buildFullScreenGraph();
    }

    return WillPopScope(
      onWillPop: () async {
        if (_sessionExpired || _appTokenExpired) {
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: _surfaceColor,
        appBar: AppBar(
          backgroundColor: _backgroundColor,
          foregroundColor: _textPrimary,
          centerTitle: true,
          elevation: 0,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Admissions & Discharge',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
          ),
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.arrow_back, color: _primaryColor, size: 18),
            ),
            onPressed: _sessionExpired || _appTokenExpired
                ? null
                : () => Navigator.of(context).pop(),
          ),
          actions: [
            // Rotation Button
            Container(
              margin: const EdgeInsets.only(right: 4),
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isHorizontalView
                        ? Icons.screen_rotation
                        : Icons.screen_rotation,
                    color: _primaryColor,
                    size: 18,
                  ),
                ),
                onPressed: _sessionExpired || _appTokenExpired
                    ? null
                    : () => _safeSetState(
                        () => isHorizontalView = !isHorizontalView,
                      ),
              ),
            ),
            // Filter Button (same style as rotation button)
            Container(
              margin: const EdgeInsets.only(right: 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _sessionExpired || _appTokenExpired
                      ? null
                      : () => _showFilterDialog(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 18,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: 500.ms,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.1),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: _appTokenExpired
              ? _buildAppTokenExpiredUI()
              : _sessionExpired
              ? _buildSessionExpiredUI()
              : !_isConnected
              ? _buildNoInternetUI()
              : isLoading
              ? _buildLoadingState()
              : errorMessage.isNotEmpty
              ? _buildErrorState()
              : admissionData.isEmpty
              ? _buildEmptyState()
              : isHorizontalView
              ? _buildHorizontalView()
              : _buildModernVerticalView(),
        ),
      ),
    );
  }

  Widget _buildHorizontalView() {
    return Container(
      color: _backgroundColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _headerBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      '${monthNames[selectedMonth] ?? "Dec"} - $selectedYear',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _headerTextColor,
                      ),
                    ),
                  ),
                  // Clickable Location Button in horizontal view
                  GestureDetector(
                    onTap: () => _showFilterDialog(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              selectedLocation,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _headerTextColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 18,
                            color: _headerTextColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _backgroundColor,
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AdmissionsDischargeTable(
                  key: ValueKey(
                    "horizontal_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                  ),
                  admissionData: admissionData,
                  selectedYear: selectedYear,
                  selectedLocation: selectedLocation,
                  currentMonthName: monthNames[selectedMonth] ?? "Dec",
                  isHorizontalView: true,
                  screenSize: MediaQuery.of(context).size,
                  onCellClicked: _onCellClicked,
                  primaryColor: _primaryColor,
                  textPrimary: _textPrimary,
                  textSecondary: _textSecondary,
                  textTertiary: _textTertiary,
                  tableHeaderBackground: _tableHeaderBg,
                  rowBackgroundEven: _rowEven,
                  rowBackgroundOdd: _rowOdd,
                  summaryBackgroundColor: _summaryBackground,
                  borderColor: _borderColor,
                  clickableDayColor: _clickableDay,
                  summaryTextColor: _summaryText,
                  monthCellBg: _monthCellBg,
                  headerHorizontalScrollController:
                      _headerHorizontalScrollController,
                  dataHorizontalScrollController:
                      _dataHorizontalScrollController,
                  monthVerticalScrollController: _monthVerticalScrollController,
                  dataVerticalScrollController: _dataVerticalScrollController,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernVerticalView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          // Header Card with animation
          Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _headerBackground,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: _primaryColor.withOpacity(0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '${monthNames[selectedMonth] ?? "Dec"} - $selectedYear',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    // Clickable Location Button
                    GestureDetector(
                      onTap: () => _showFilterDialog(context),
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.35,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                selectedLocation,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_drop_down,
                              size: 16,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
              .animate(delay: 100.ms)
              .fadeIn(duration: 300.ms)
              .slideY(begin: 0.1, duration: 300.ms),

          // Graph Section with animation
          _buildGraphSection()
              .animate(delay: 200.ms)
              .fadeIn(duration: 400.ms)
              .slideY(begin: 0.1, duration: 400.ms),

          // Table Section - Full height without internal scrolling
          Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IntrinsicHeight(
                  child: AdmissionsDischargeTable(
                    key: ValueKey(
                      "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                    ),
                    admissionData: admissionData,
                    selectedYear: selectedYear,
                    selectedLocation: selectedLocation,
                    currentMonthName: monthNames[selectedMonth] ?? "Dec",
                    isHorizontalView: false,
                    screenSize: MediaQuery.of(context).size,
                    onCellClicked: _onCellClicked,
                    primaryColor: _primaryColor,
                    textPrimary: _textPrimary,
                    textSecondary: _textSecondary,
                    textTertiary: _textTertiary,
                    tableHeaderBackground: _tableHeaderBg,
                    rowBackgroundEven: _rowEven,
                    rowBackgroundOdd: _rowOdd,
                    summaryBackgroundColor: _summaryBackground,
                    borderColor: _borderColor,
                    clickableDayColor: _clickableDay,
                    summaryTextColor: _summaryText,
                    monthCellBg: _monthCellBg,
                    headerHorizontalScrollController:
                        _headerHorizontalScrollController,
                    dataHorizontalScrollController:
                        _dataHorizontalScrollController,
                    monthVerticalScrollController:
                        _monthVerticalScrollController,
                    dataVerticalScrollController: _dataVerticalScrollController,
                  ),
                ),
              )
              .animate(delay: 300.ms)
              .fadeIn(duration: 500.ms)
              .slideY(begin: 0.1, duration: 500.ms),
          const SizedBox(height: 20), // Extra padding at bottom
        ],
      ),
    );
  }

  Widget _buildSessionExpiredUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.login, size: 80, color: _primaryColor),
            const SizedBox(height: 20),
            Text(
              "Session Expired",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                "Your session has ended. Please sign in again to continue using the app.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _navigateToLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                "Sign In",
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "Redirecting in $_countdown seconds...",
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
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
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off, size: 80, color: Colors.grey.shade500),
            const SizedBox(height: 20),
            Text(
              "No Internet Connection",
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                "Please check your connection and try again",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchAdmissionsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                "Retry",
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: _primaryColor,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Loading...',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
  
    return Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.red.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.7,
              ),
              child: Text(
                errorMessage,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.red),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchAdmissionsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text('Retry', style: GoogleFonts.poppins(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No admissions data available',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              'for ${monthNames[selectedMonth]} $selectedYear',
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchAdmissionsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
              ),
              child: Text('Refresh', style: GoogleFonts.poppins(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

class AdmissionsDischargeTable extends StatefulWidget {
  final List<AdmissionDischargeData> admissionData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, AdmissionDischargeData) onCellClicked;

  // Scroll controllers
  final ScrollController headerHorizontalScrollController;
  final ScrollController dataHorizontalScrollController;
  final ScrollController monthVerticalScrollController;
  final ScrollController dataVerticalScrollController;

  final Color primaryColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color tableHeaderBackground;
  final Color rowBackgroundEven;
  final Color rowBackgroundOdd;
  final Color summaryBackgroundColor;
  final Color borderColor;
  final Color clickableDayColor;
  final Color summaryTextColor;
  final Color monthCellBg;

  const AdmissionsDischargeTable({
    super.key,
    required this.admissionData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.screenSize,
    required this.onCellClicked,
    required this.headerHorizontalScrollController,
    required this.dataHorizontalScrollController,
    required this.monthVerticalScrollController,
    required this.dataVerticalScrollController,
    this.primaryColor = Colors.deepPurple,
    this.textPrimary = Colors.black87,
    this.textSecondary = Colors.grey,
    this.textTertiary = Colors.grey,
    this.tableHeaderBackground = Colors.grey,
    this.rowBackgroundEven = Colors.white,
    this.rowBackgroundOdd = Colors.grey,
    this.summaryBackgroundColor = Colors.deepPurple,
    this.borderColor = Colors.grey,
    this.clickableDayColor = Colors.deepPurple,
    this.summaryTextColor = Colors.deepPurple,
    this.monthCellBg = Colors.deepPurple,
  });

  @override
  State<AdmissionsDischargeTable> createState() =>
      _AdmissionsDischargeTableState();
}

class _AdmissionsDischargeTableState extends State<AdmissionsDischargeTable> {
  // Helper method to format month title (remove year if present)
  String _formatMonthTitle(String originalTitle) {
    // If title contains year like "01 Nov 2025", remove the year
    final yearPattern = RegExp(r'\s+\d{4}$');
    if (yearPattern.hasMatch(originalTitle)) {
      return originalTitle.replaceAll(yearPattern, '').trim();
    }
    return originalTitle;
  }

  @override
  Widget build(BuildContext context) {
    return widget.isHorizontalView
        ? _buildHorizontalTable()
        : _buildVerticalTable();
  }

  Widget _buildHorizontalTable() {
    final double dayColumnWidth = _calculateMaxDayWidth() + 25;
    final double countColumnWidth = _calculateMaxCountWidth() + 25;

    // Calculate total width - use 95% of screen width to ensure it occupies full screen
    final double availableWidth = widget.screenSize.width * 0.95;
    final double calculatedTotalWidth =
        dayColumnWidth + (countColumnWidth * 2.1);

    // Scale factor to fill the available width
    final double scaleFactor = availableWidth / calculatedTotalWidth;

    // Apply scaling to make table occupy more width
    final double scaledDayColumnWidth = dayColumnWidth * scaleFactor;
    final double scaledCountColumnWidth = countColumnWidth * scaleFactor;

    final double totalWidth =
        scaledDayColumnWidth + (scaledCountColumnWidth * 5);

    return RotatedBox(
      quarterTurns: 1,
      child: SizedBox(
        width: widget.screenSize.height,
        height: widget.screenSize.width,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: totalWidth,
            child: Column(
              children: [
                _buildHorizontalHeader(
                  scaledDayColumnWidth,
                  scaledCountColumnWidth,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    physics: const BouncingScrollPhysics(),
                    child: SizedBox(
                      width: totalWidth,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Fixed Day Column
                          SizedBox(
                            width: scaledDayColumnWidth,
                            child: _buildHorizontalDayColumn(
                              scaledDayColumnWidth,
                            ),
                          ),
                          // Scrollable Data Columns
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: scaledCountColumnWidth * 5,
                                child: _buildHorizontalDataColumn(
                                  scaledCountColumnWidth,
                                ),
                              ),
                            ),
                          ),
                        ],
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
  }

  Widget _buildHorizontalHeader(
    double dayColumnWidth,
    double countColumnWidth,
  ) {
    return Container(
      child: Row(
        children: [
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: Text(
              'MONTH',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: widget.textPrimary,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _buildHorizontalCountHeader('DC', countColumnWidth),
          _buildHorizontalCountHeader('OP', countColumnWidth),
          _buildHorizontalCountHeader('IP-A', countColumnWidth),
          _buildHorizontalCountHeader('IP-D', countColumnWidth),
          Container(
            width: countColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: Text(
              'MHC',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: widget.textPrimary,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalCountHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(color: widget.tableHeaderBackground),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: widget.textPrimary,
          fontSize: 12,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildHorizontalDayColumn(double dayColumnWidth) {
    return SingleChildScrollView(
      child: Column(
        children: widget.admissionData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final bool isEvenRow = index % 2 == 0;
          final Color rowColor = isEvenRow
              ? widget.rowBackgroundEven
              : widget.rowBackgroundOdd;
          final isSummary = data.isSummary;

          return Container(
            height: 50,
            width: dayColumnWidth,
            color: isSummary ? widget.summaryBackgroundColor : rowColor,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: GestureDetector(
                  onTap: () => widget.onCellClicked(data.title, data),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isSummary
                          ? widget.summaryBackgroundColor
                          : widget.monthCellBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: widget.primaryColor.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _formatMonthTitle(data.title), // Use formatted title
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: isSummary
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSummary
                            ? widget.summaryTextColor
                            : widget.clickableDayColor,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHorizontalDataColumn(double countColumnWidth) {
    return SingleChildScrollView(
      child: Column(
        children: widget.admissionData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final bool isEvenRow = index % 2 == 0;
          final Color rowColor = isEvenRow
              ? widget.rowBackgroundEven
              : widget.rowBackgroundOdd;
          final isSummary = data.isSummary;

          return Container(
            height: 50,
            color: isSummary ? widget.summaryBackgroundColor : rowColor,
            child: Row(
              children: [
                _buildCountDataCell(
                  data.dcCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.opCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.ipaCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.ipdCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.mhcCount.toString(),
                  countColumnWidth,
                  true,
                  isSummary,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCountDataCell(
    String value,
    double width,
    bool isLastCell,
    bool isSummary,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          right: isLastCell
              ? BorderSide.none
              : BorderSide(color: widget.borderColor, width: 1),
        ),
      ),
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
          color: isSummary ? widget.summaryTextColor : widget.textPrimary,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildVerticalTable() {
    final double dayColumnWidth = _calculateMaxDayWidth() + 25;
    final double countColumnWidth = _calculateMaxCountWidth() + 20;

    // Calculate required height based on number of rows
    final int rowCount = widget.admissionData.length;
    final double rowHeight = 46; // Height of each row
    final double headerHeight = 52; // Height of header
    final double totalHeight = headerHeight + (rowCount * rowHeight);

    return SizedBox(
      height: totalHeight, // Full height based on content
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed Month Column
          Container(
            width: dayColumnWidth,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: widget.borderColor, width: 1),
              ),
            ),
            child: Column(
              children: [
                // Month Header
                Container(
                  width: dayColumnWidth,
                  height: headerHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: widget.tableHeaderBackground,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      'MONTH',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: widget.textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                // Month Data Rows
                Column(
                  children: widget.admissionData.asMap().entries.map((entry) {
                    final index = entry.key;
                    final data = entry.value;
                    final bool isEvenRow = index % 2 == 0;
                    final Color backgroundColor = isEvenRow
                        ? widget.rowBackgroundEven
                        : widget.rowBackgroundOdd;
                    final isSummary = data.isSummary;

                    return Container(
                      height: rowHeight,
                      width: dayColumnWidth,
                      color: isSummary
                          ? widget.summaryBackgroundColor
                          : backgroundColor,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: GestureDetector(
                            onTap: () => widget.onCellClicked(data.title, data),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                color: isSummary
                                    ? widget.summaryBackgroundColor
                                    : widget.monthCellBg,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: widget.primaryColor.withOpacity(0.2),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                _formatMonthTitle(data.title),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: isSummary
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSummary
                                      ? widget.summaryTextColor
                                      : widget.clickableDayColor,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          // Scrollable Data Columns
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: SizedBox(
                width: countColumnWidth * 5,
                child: Column(
                  children: [
                    // Header
                    Container(
                      height: headerHeight,
                      decoration: BoxDecoration(
                        color: widget.tableHeaderBackground,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(12),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildCountHeaderCell('DC', countColumnWidth),
                          _buildCountHeaderCell('OP', countColumnWidth),
                          _buildCountHeaderCell('IP-A', countColumnWidth),
                          _buildCountHeaderCell('IP-D', countColumnWidth),
                          _buildCountHeaderCell('MHC', countColumnWidth),
                        ],
                      ),
                    ),
                    // Data Rows
                    Column(
                      children: widget.admissionData.asMap().entries.map((
                        entry,
                      ) {
                        final index = entry.key;
                        final data = entry.value;
                        final bool isEvenRow = index % 2 == 0;
                        final Color backgroundColor = isEvenRow
                            ? widget.rowBackgroundEven
                            : widget.rowBackgroundOdd;
                        final isSummary = data.isSummary;

                        return Container(
                          height: rowHeight,
                          color: isSummary
                              ? widget.summaryBackgroundColor
                              : backgroundColor,
                          child: Row(
                            children: [
                              _buildCountDataCell(
                                data.dcCount.toString(),
                                countColumnWidth,
                                false,
                                isSummary,
                              ),
                              _buildCountDataCell(
                                data.opCount.toString(),
                                countColumnWidth,
                                false,
                                isSummary,
                              ),
                              _buildCountDataCell(
                                data.ipaCount.toString(),
                                countColumnWidth,
                                false,
                                isSummary,
                              ),
                              _buildCountDataCell(
                                data.ipdCount.toString(),
                                countColumnWidth,
                                false,
                                isSummary,
                              ),
                              _buildCountDataCell(
                                data.mhcCount.toString(),
                                countColumnWidth,
                                true,
                                isSummary,
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountHeaderCell(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: widget.textPrimary,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  double _calculateMaxDayWidth() {
    double maxWidth = widget.isHorizontalView ? 120.0 : 100.0;
    final textStyle = GoogleFonts.poppins(
      fontSize: widget.isHorizontalView ? 11 : 10,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);

    for (var data in widget.admissionData) {
      final formattedTitle = _formatMonthTitle(data.title);
      textPainter.text = TextSpan(text: formattedTitle, style: textStyle);
      textPainter.layout();
      maxWidth = math.max(maxWidth, textPainter.width + 20);
    }

    return maxWidth;
  }

  double _calculateMaxCountWidth() {
    double maxWidth = widget.isHorizontalView ? 90.0 : 80.0;
    final textStyle = GoogleFonts.poppins(
      fontSize: widget.isHorizontalView ? 11 : 10,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);

    for (var data in widget.admissionData) {
      final counts = [
        data.dcCount.toString(),
        data.opCount.toString(),
        data.ipaCount.toString(),
        data.ipdCount.toString(),
        data.mhcCount.toString(),
      ];

      for (var count in counts) {
        textPainter.text = TextSpan(text: count, style: textStyle);
        textPainter.layout();
        maxWidth = math.max(maxWidth, textPainter.width + 16);
      }
    }

    return maxWidth;
  }
}

class AdmissionDischargeData {
  final String title;
  final int dcCount;
  final int opCount;
  final int ipaCount;
  final int ipdCount;
  final int mhcCount;
  final bool isSummary;

  const AdmissionDischargeData({
    required this.title,
    required this.dcCount,
    required this.opCount,
    required this.ipaCount,
    required this.ipdCount,
    required this.mhcCount,
    this.isSummary = false,
  });

  @override
  String toString() {
    return 'AdmissionDischargeData{title: $title, dcCount: $dcCount, opCount: $opCount, ipaCount: $ipaCount, ipdCount: $ipdCount, mhcCount: $mhcCount, isSummary: $isSummary}';
  }
}

class ChartDayData {
  final int day;
  final int dc;
  final int op;
  final int ipa;
  final int ipd;
  final int mhc;

  const ChartDayData({
    required this.day,
    required this.dc,
    required this.op,
    required this.ipa,
    required this.ipd,
    required this.mhc,
  });
}

// Custom fullscreen icon painter
class _FullScreenIconPainter extends CustomPainter {
  final Color color;

  _FullScreenIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final double padding = 2;
    final double cornerLength = 4;

    // Draw outer square
    canvas.drawRect(
      Rect.fromPoints(
        Offset(padding, padding),
        Offset(size.width - padding, size.height - padding),
      ),
      paint,
    );

    // Draw corners
    // Top-left corner
    canvas.drawLine(
      Offset(padding, padding),
      Offset(padding + cornerLength, padding),
      paint,
    );
    canvas.drawLine(
      Offset(padding, padding),
      Offset(padding, padding + cornerLength),
      paint,
    );

    // Top-right corner
    canvas.drawLine(
      Offset(size.width - padding - cornerLength, padding),
      Offset(size.width - padding, padding),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - padding, padding),
      Offset(size.width - padding, padding + cornerLength),
      paint,
    );

    // Bottom-left corner
    canvas.drawLine(
      Offset(padding, size.height - padding - cornerLength),
      Offset(padding, size.height - padding),
      paint,
    );
    canvas.drawLine(
      Offset(padding, size.height - padding),
      Offset(padding + cornerLength, size.height - padding),
      paint,
    );

    // Bottom-right corner
    canvas.drawLine(
      Offset(size.width - padding - cornerLength, size.height - padding),
      Offset(size.width - padding, size.height - padding),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - padding, size.height - padding - cornerLength),
      Offset(size.width - padding, size.height - padding),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ====================== IMPROVED DROPDOWN WIDGET ======================
class ImprovedDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final Function(String) onChanged;
  final List<GlobalKey<ImprovedDropdownState>> otherDropdownKeys;

  const ImprovedDropdown({
    super.key,
    required this.selectedValue,
    required this.items,
    required this.onChanged,
    required this.otherDropdownKeys,
  });

  @override
  ImprovedDropdownState createState() => ImprovedDropdownState();
}

class ImprovedDropdownState extends State<ImprovedDropdown> {
  bool _isExpanded = false;
  OverlayEntry? _overlayEntry;
  final GlobalKey _buttonKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Add this dropdown to the list of other dropdowns
    widget.otherDropdownKeys.add(GlobalKey<ImprovedDropdownState>());
  }

  @override
  void dispose() {
    _removeOverlay();
    _scrollController.dispose();
    widget.otherDropdownKeys.removeWhere((key) => key == widget.key);
    super.dispose();
  }

  void _toggleDropdown() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _showOverlay();
        // Close all other dropdowns
        for (var key in widget.otherDropdownKeys) {
          if (key.currentState != null && key != widget.key) {
            key.currentState!._closeDropdown();
          }
        }
      } else {
        _removeOverlay();
      }
    });
  }

  void _closeDropdown() {
    if (_isExpanded) {
      setState(() {
        _isExpanded = false;
        _removeOverlay();
      });
    }
  }

  void _showOverlay() {
    final renderBox =
        _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    _overlayEntry = OverlayEntry(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _closeDropdown,
        child: Stack(
          children: [
            Positioned(
              left: offset.dx,
              top: offset.dy + size.height + 4,
              width: size.width,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    interactive: true,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: widget.items.map((item) {
                          final isSelected = item == widget.selectedValue;
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                widget.onChanged(item);
                                _closeDropdown();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.deepPurple.withOpacity(0.1)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item,
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: isSelected
                                              ? Colors.deepPurple
                                              : Colors.black87,
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check,
                                        size: 16,
                                        color: Colors.deepPurple,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggleDropdown,
      child: Container(
        key: _buttonKey,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isExpanded ? Colors.deepPurple : Colors.grey.shade300,
            width: _isExpanded ? 1.5 : 1,
          ),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.selectedValue ?? 'Select...',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: widget.selectedValue != null
                      ? Colors.black
                      : Colors.grey.shade600,
                ),
              ),
            ),
            AnimatedRotation(
              duration: const Duration(milliseconds: 200),
              turns: _isExpanded ? 0.5 : 0,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _isExpanded ? Colors.deepPurple : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
