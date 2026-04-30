// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps, unnecessary_null_comparison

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
import 'package:kmh_my_app/features/home/widgets/billed_next_page.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'dart:math' as math;
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;

class BilledPage extends StatefulWidget {
  final int reporttype;
  const BilledPage({super.key, this.reporttype = 0});

  @override
  State<BilledPage> createState() => _BilledPageState();
}

class _BilledPageState extends State<BilledPage> with TickerProviderStateMixin {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025-2026";
  List<FinancialData> financialData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  bool _apiMessageShown = false;

  // Bottom navigation state management
  int _currentBottomNavIndex = 0;
  final List<String> _dataTypes = ['Billed', 'Billed (Discharged)', 'Receipts'];

  // API Endpoint mapping for bottom navigation
  final List<String> _apiEndpoints = [
    ApiEndpoints.billed,
    ApiEndpoints.billedDischarged,
    ApiEndpoints.receipts,
  ];

  // Location mapping
  final Map<String, String> locationCodes = {"Pallikaranai": "300300"};

  // Timer for session expiry
  int _countdown = 5;
  Timer? _countdownTimer;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Enhanced Color Scheme - Professional & Minimal (Matching DialysisPage)
  final Color _primaryColor = Colors.deepPurple;
  final Color _accentColor = Colors.deepPurpleAccent;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Color(0xFF374151);
  final Color _textSecondary = Color(0xFF6B7280);
  final Color _textTertiary = Color(0xFF9CA3AF);
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _headerTextColor = Colors.white;
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Colors.grey.shade50;
  final Color _summaryBackground = Colors.deepPurple.withOpacity(0.06);
  final Color _summaryText = Colors.deepPurple.shade800;
  final Color _clickableMonth = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _monthCellBg = Colors.deepPurple.withOpacity(0.08);

  // Add this to track if the widget is mounted
  bool _isMounted = false;

  // Graph related variables
  late TabController _tabController;
  int _currentTabIndex = 0;
  final List<ChartMonthData> _chartData = [];
  List<ChartMonthData> _fullChartData = []; // Store all months data
  List<ChartMonthData> _displayChartData =
      []; // Display data (4 months in normal view)
  double _maxChartValue = 100;
  double _minChartValue = 0;
  bool _showFullScreenGraph = false;
  late AnimationController _fullScreenAnimationController;
  late Animation<double> _fullScreenAnimation;
  bool _isLoadingGraph = false;
  GlobalKey _chartKey = GlobalKey();

  // Store Y-axis ranges for each tab
  final Map<int, Map<String, double>> _tabYAxisRanges = {
    0: {'min': 0, 'max': 10}, // TOTAL tab
    1: {'min': 0, 'max': 10}, // CREDIT tab
    2: {'min': 0, 'max': 10}, // CASH tab
  };

  // Animation controllers
  late AnimationController _fadeInController;
  late Animation<double> _fadeInAnimation;
  late AnimationController _graphAnimationController;
  late Animation<double> _graphAnimation;

  // Swipe detection for tabs
  late double _startDragX;
  bool _isSwiping = false;

  // Graph colors
  final List<Color> _graphColors = [
    Colors.deepPurple,
    Colors.deepPurple.shade700,
    Colors.deepPurple.shade600,
    Colors.deepPurple.shade500,
    Colors.deepPurple.shade400,
  ];

  @override
  void initState() {
    super.initState();
    _isMounted = true;
    _currentBottomNavIndex = widget.reporttype;

  // Updated years list with 2026-2027 at top
    years = [
      '2026-2027', // Now first/default
      '2025-2026',
      '2024-2025',
      '2023-2024',
      '2022-2023',
      '2021-2022',
      '2020-2021',
      '2019-2020',
      '2018-2019',
      '2017-2018',
      '2016-2017',
      '2015-2016',
    ];
    selectedYear = years[0]; // This makes 2026-2027 default
    selectedIndex = 0; // Ensure index matches
    selectedYear = years[selectedIndex];

    // Initialize tab controller with TOTAL first
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_isMounted) {
        setState(() {
          _currentTabIndex = _tabController.index;
          _chartKey = GlobalKey();
          // Update current min/max values for the active tab
          _updateCurrentYAxisRange();
        });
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

    _fetchFinancialData();
  }

  // Safe state update method
  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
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
        await _fetchFinancialData();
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
    _tabController.dispose();
    _fadeInController.dispose();
    _graphAnimationController.dispose();
    _fullScreenAnimationController.dispose();
    super.dispose();
  }

  Future<void> _fetchFinancialData() async {
    // First, check the current connectivity status
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    // Update our connection state with mounted check
    if (_isMounted) {
      _safeSetState(() {
        _isConnected = currentlyConnected;
        _isLoadingGraph = true;
        _chartKey = GlobalKey();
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
      // CORRECTED: Use the first part of the year (2025 from "2025-2026")
      final year = selectedYear.split('-')[1];
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      // Get the correct API endpoint based on bottom nav index
      final endpoint = _apiEndpoints[_currentBottomNavIndex];

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      // FIXED: Proper userId parsing with toString()
      int userId = prefs.getInt('firstId') ?? 0;
      if (userId == 0 && userData.isNotEmpty && userData['LoginId'] != null) {
        final loginId = userData['LoginId'];
        if (loginId is int) {
          userId = loginId;
        } else if (loginId is String) {
          userId = int.tryParse(loginId) ?? 0;
        }
      }

      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> queryParams = {
        "repYear": year,
        "repMonth": "0", // 0 for all months
        "locationid": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      print("Fetching data from endpoint: $endpoint");
      print("Query params: $queryParams");

      final apiResponse = await ApiService()
          .get(endpoint, queryParams: queryParams, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      print("API Response Status: ${apiResponse.statusCode}");
      print("API Response Body: ${apiResponse.responce}");

      if (apiResponse.statusCode == 200 || apiResponse.statusCode == 206) {
        final List<FinancialData> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        if (_isMounted) {
          _safeSetState(() {
            financialData = parsedData;
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            _apiMessageShown = false;
          });

          // Prepare chart data after parsing financial data
          _prepareChartData();
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        final responseBody = apiResponse.responce?.toString() ?? '';
        var errorMessageText = responseBody.toLowerCase();

        // ENHANCED: Unified Token Expiry Handling
        if (errorMessageText.contains('invalid application token') ||
            errorMessageText.contains('app token') ||
            errorMessageText.contains('application token') ||
            errorMessageText.contains('appauthtoken') ||
            errorMessageText.contains('app auth token')) {
          // APP TOKEN EXPIRED
          if (_isMounted) {
            _safeSetState(() {
              financialData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _appTokenExpired = true;
              _sessionExpired = false;
              errorMessage =
                  'Application token has expired. Please update the app to continue.';
              _apiMessageShown = false;
            });
          }
        } else if (errorMessageText.contains('invalid auth token') ||
            errorMessageText.contains('auth token') ||
            errorMessageText.contains('userauth') ||
            errorMessageText.contains('unauthorized') ||
            errorMessageText.contains('session') ||
            errorMessageText.contains('token expired')) {
          // USER AUTH TOKEN EXPIRED
          if (_isMounted) {
            _safeSetState(() {
              financialData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _sessionExpired = true;
              _appTokenExpired = false;
              errorMessage =
                  'Your session has ended. Please sign in again to continue using the app.';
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
        } else {
          // Generic 401/403 error
          if (_isMounted) {
            _safeSetState(() {
              financialData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _sessionExpired = true;
              _appTokenExpired = false;
              errorMessage = 'Authentication failed. Please sign in again.';
              _apiMessageShown = false;
              _countdown = 10;
            });
          }
          _startLogoutCountdown();
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            financialData = [];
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
            financialData = [];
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
            financialData = [];
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage =
                'Error: ${apiResponse.statusCode}. Please try again.';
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
          financialData = [];
        });
      }
    } catch (e) {
      _handleError("An error occurred while fetching data: ${e.toString()}");
    }
  }

  // ENHANCED: Start logout countdown for session expiry
  void _startLogoutCountdown() {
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
        _navigateToLogin();
      }
    });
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

  List<FinancialData> _parseApiResponse(dynamic apiData) {
    final List<FinancialData> allData = [];

    try {
      print("Parsing API response...");
      print("API Data Type: ${apiData.runtimeType}");

      if (apiData == null) {
        print("API data is null");
        return allData;
      }

      if (apiData is String) {
        try {
          apiData = jsonDecode(apiData);
          print("Parsed JSON from string");
        } catch (e) {
          print("Error decoding JSON string: $e");
          return allData;
        }
      }

      if (apiData is List && apiData.isNotEmpty) {
        print("Processing list with ${apiData.length} items");

        final List<FinancialData> monthlyData = [];
        FinancialData? totalRow;
        FinancialData? averageRow;
        FinancialData? projectionRow;

        for (var item in apiData) {
          if (item is Map<String, dynamic>) {
            print("Processing item: $item");

            final reportMonth = item['ReportMonth']?.toString() ?? '';
            final reportPeriod = item['ReportPeriod']?.toString() ?? '';

            // Parse amounts - use the exact field names from API
            double credit = _parseAmount(item['Billed'] ?? 0);
            double cash = _parseAmount(item['Sales'] ?? 0);
            double total = _parseAmount(item['Collection'] ?? 0);

            String period = 'UNKNOWN';

            // FIXED: Handle projection specifically by checking ReportPeriod
            if (reportPeriod.toUpperCase() == 'PROJECTION') {
              period = 'PROJECTION';
            } else if (reportPeriod.toUpperCase() == 'TOTAL' ||
                reportPeriod.toUpperCase() == 'GRAND TOTAL') {
              period = 'TOTAL';
            } else if (reportPeriod.toUpperCase() == 'AVERAGE') {
              period = 'AVERAGE';
            } else if (reportMonth.isNotEmpty && reportMonth != 'null') {
              try {
                final dateTime = DateTime.parse(reportMonth);
                period = _getMonthName(dateTime.month);
              } catch (e) {
                period = _getMonthFromReportPeriod(reportPeriod);
              }
            } else if (reportPeriod.isNotEmpty) {
              period = _getMonthFromReportPeriod(reportPeriod);
            }

            print("Period determined: $period");
            print("Credit: $credit, Cash: $cash, Total: $total");

            // FIXED: For projection rows, use a future date or current date for projection
            final DateTime dateTime;
            if (period == 'PROJECTION') {
              // Use a future date for projection
              dateTime = DateTime.now().add(const Duration(days: 365));
            } else if (reportMonth.isNotEmpty && reportMonth != 'null') {
              dateTime = DateTime.parse(reportMonth);
            } else {
              dateTime = DateTime.now();
            }

            final financialDataItem = FinancialData(
              period: period,
              credit: _formatNumber(credit),
              cash: _formatNumber(cash),
              total: _formatNumber(total),
              rawCredit: credit,
              rawCash: cash,
              rawTotal: total,
              dateTime: dateTime,
            );

            if (!_isSummaryPeriod(period)) {
              print("Adding monthly data for period: $period");
              monthlyData.add(financialDataItem);
            } else {
              print("Adding summary data for period: $period");
              if (period == 'TOTAL') {
                totalRow = financialDataItem;
              } else if (period == 'AVERAGE') {
                averageRow = financialDataItem;
              } else if (period == 'PROJECTION') {
                projectionRow = financialDataItem;
              }
            }
          }
        }

        // Sort monthly data by date
        monthlyData.sort((a, b) => a.dateTime.compareTo(b.dateTime));

        // FIXED: Add all monthly data first, then summary rows in correct order
        allData.addAll(monthlyData);

        // Add summary rows if they exist
        if (totalRow != null) allData.add(totalRow);
        if (averageRow != null) allData.add(averageRow);
        if (projectionRow != null) allData.add(projectionRow);

        print("Total parsed data items: ${allData.length}");
      } else {
        print("API data is not a list or is empty");
      }
    } catch (e) {
      print("Error parsing API response: $e");
      _handleError("Error parsing API response: $e");
    }

    return allData;
  }

  bool _isSummaryPeriod(String period) {
    return [
      'TOTAL',
      'AVERAGE',
      'PROJECTION',
      'GRAND TOTAL',
    ].contains(period.toUpperCase());
  }

  String _getMonthFromReportPeriod(String reportPeriod) {
    final monthMap = {
      'Jan': 'JAN',
      'Feb': 'FEB',
      'Mar': 'MAR',
      'Apr': 'APR',
      'May': 'MAY',
      'Jun': 'JUN',
      'Jul': 'JUL',
      'Aug': 'AUG',
      'Sep': 'SEP',
      'Oct': 'OCT',
      'Nov': 'NOV',
      'Dec': 'DEC',
    };

    for (var entry in monthMap.entries) {
      if (reportPeriod.contains(entry.key)) {
        return entry.value;
      }
    }

    // Try to extract month from various formats
    final cleanedPeriod = reportPeriod.toUpperCase().trim();
    for (var month in monthMap.values) {
      if (cleanedPeriod.contains(month)) {
        return month;
      }
    }

    // Check if it's a summary row
    if (_isSummaryPeriod(cleanedPeriod)) {
      return cleanedPeriod;
    }

    return 'UNKNOWN';
  }

  double _parseAmount(dynamic amount) {
    try {
      if (amount == null) return 0.0;

      if (amount is String) {
        // Handle null string
        if (amount == 'null' || amount == 'NULL') return 0.0;

        // Remove any commas and non-numeric characters except decimal point
        final cleaned = amount.replaceAll(RegExp(r'[^\d.]'), '');
        if (cleaned.isEmpty) return 0.0;

        final parsed = double.tryParse(cleaned) ?? 0.0;
        return parsed;
      } else if (amount is int) {
        return amount.toDouble();
      } else if (amount is double) {
        return amount;
      }
      return 0.0;
    } catch (e) {
      print("Error parsing amount: $amount, error: $e");
      return 0.0;
    }
  }

  String _formatNumber(double amount) {
    try {
      // Format with Indian numbering system (e.g., 4,65,837 instead of 465,837)
      if (amount == 0) return '0';

      String amountStr = amount.toStringAsFixed(0);
      String result = '';

      // Handle the last 3 digits
      int len = amountStr.length;
      if (len > 3) {
        result = amountStr.substring(len - 3);
        amountStr = amountStr.substring(0, len - 3);
      } else {
        return amountStr;
      }

      // Handle the remaining digits in pairs of 2
      while (amountStr.isNotEmpty) {
        if (amountStr.length > 2) {
          result = '${amountStr.substring(amountStr.length - 2)},$result';
          amountStr = amountStr.substring(0, amountStr.length - 2);
        } else {
          result = '$amountStr,$result';
          amountStr = '';
        }
      }

      return result;
    } catch (e) {
      return '0';
    }
  }

  String _getMonthName(int month) {
    final months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return months[month - 1];
  }

  // Prepare chart data from financial data
  void _prepareChartData() {
    try {
      print("Preparing chart data...");
      final List<ChartMonthData> chartData = [];

      // Filter out summary rows (TOTAL, AVERAGE, PROJECTION)
      final monthlyData = financialData
          .where(
            (data) =>
                !_isSummaryPeriod(data.period) && data.period != 'UNKNOWN',
          )
          .toList();

      print("Monthly data count for graph: ${monthlyData.length}");

      for (var data in monthlyData) {
        // Convert month name to number for sorting
        int monthNumber = _getMonthNumber(data.period);

        if (monthNumber > 0) {
          print(
            "Adding chart data for ${data.period}: Credit=${data.rawCredit}, Cash=${data.rawCash}, Total=${data.rawTotal}",
          );

          chartData.add(
            ChartMonthData(
              month: data.period,
              monthNumber: monthNumber,
              credit:
                  data.rawCredit /
                  10000000, // Convert to CR (1 CR = 10,000,000)
              cash: data.rawCash / 10000000, // Convert to CR
              total: data.rawTotal / 10000000, // Convert to CR
              rawCredit: data.rawCredit,
              rawCash: data.rawCash,
              rawTotal: data.rawTotal,
            ),
          );
        } else {
          print("Skipping data for ${data.period} - invalid month number");
        }
      }

      // Sort by month number
      chartData.sort((a, b) => a.monthNumber.compareTo(b.monthNumber));

      // Store all months data - FIXED: Reorder for financial year (APR to MAR)
      _fullChartData = _reorderForFinancialYear(chartData);

      // For normal view, show only last 4 months
      if (_fullChartData.length > 4) {
        _displayChartData = _fullChartData.sublist(_fullChartData.length - 4);
      } else {
        _displayChartData = List.from(_fullChartData);
      }

      // Calculate Y-axis range for ALL tabs
      _calculateYAxisRangesForAllTabs();

      print("Full chart data: ${_fullChartData.length} items");
      print(
        "Display chart data: ${_displayChartData.length} items (last 4 months)",
      );
      print("TOTAL tab Y-axis: ${_tabYAxisRanges[0]}");
      print("CREDIT tab Y-axis: ${_tabYAxisRanges[1]}");
      print("CASH tab Y-axis: ${_tabYAxisRanges[2]}");

      if (_isMounted) {
        _safeSetState(() {
          _chartKey = GlobalKey();
          _isLoadingGraph = false;
        });

        // Start animations
        _fadeInController.reset();
        _fadeInController.forward();
        _graphAnimationController.reset();
        _graphAnimationController.forward();

        print("Chart data set and animations started");
      }
    } catch (e) {
      print("Error preparing chart data: $e");
      print("Stack trace: ${e.toString()}");
      if (_isMounted) {
        _safeSetState(() {
          _fullChartData = [];
          _displayChartData = [];
          // Reset all tabs
          _tabYAxisRanges[0] = {'min': 0, 'max': 10};
          _tabYAxisRanges[1] = {'min': 0, 'max': 10};
          _tabYAxisRanges[2] = {'min': 0, 'max': 10};
          _isLoadingGraph = false;
        });
      }
    }
  }

  // FIXED: Reorder months for financial year (APR to MAR)
  List<ChartMonthData> _reorderForFinancialYear(List<ChartMonthData> data) {
    if (data.isEmpty) return data;

    // Find April index
    int aprilIndex = data.indexWhere((item) => item.monthNumber == 4);

    if (aprilIndex == -1) {
      // If no April found, return as is
      return data;
    }

    // Split the list: April onward and January to March
    List<ChartMonthData> aprToDec = data.sublist(aprilIndex);
    List<ChartMonthData> janToMar = data.sublist(0, aprilIndex);

    // Combine: April to December first, then January to March
    List<ChartMonthData> reorderedData = [...aprToDec, ...janToMar];

    print("Reordered financial year data:");
    for (var item in reorderedData) {
      print("${item.month} (${item.monthNumber})");
    }

    return reorderedData;
  }

  // Calculate Y-axis ranges for ALL tabs
  void _calculateYAxisRangesForAllTabs() {
    try {
      final displayData = _showFullScreenGraph
          ? _fullChartData
          : _displayChartData;

      if (displayData.isEmpty) {
        // Set default ranges for all tabs
        for (int tabIndex = 0; tabIndex < 3; tabIndex++) {
          _tabYAxisRanges[tabIndex] = {'min': 0, 'max': 10};
        }
        return;
      }

      // Calculate range for each tab
      for (int tabIndex = 0; tabIndex < 3; tabIndex++) {
        double minValue = double.infinity;
        double maxValue = 0;

        for (var data in displayData) {
          final value = _getSeriesValue(data, tabIndex);
          if (value < minValue) {
            minValue = value;
          }
          if (value > maxValue) {
            maxValue = value;
          }
        }

        print("Raw data range for tab $tabIndex: $minValue to $maxValue");

        // Adjust min value
        double adjustedMin;
        if (minValue <= 0) {
          adjustedMin = 0;
        } else {
          // Round down to nearest 0.5 or 1 CR
          if (minValue < 5) {
            adjustedMin = (minValue * 2).floor() / 2; // Round to nearest 0.5
          } else {
            adjustedMin = minValue
                .floorToDouble(); // Round down to nearest integer
          }

          // Add some padding at the bottom if needed
          if (adjustedMin > 0 && (maxValue - adjustedMin) < 2) {
            adjustedMin = math.max(0, adjustedMin - 1);
          }
        }

        // Adjust max value
        double adjustedMax;
        if (maxValue <= 0) {
          adjustedMax = 10;
        } else {
          // Round up to nearest 0.5 or 1 CR
          if (maxValue < 5) {
            adjustedMax = (maxValue * 2).ceil() / 2; // Round to nearest 0.5
          } else {
            adjustedMax = maxValue
                .ceilToDouble(); // Round up to nearest integer
          }

          // Add 15-20% padding at the top
          double padding = (adjustedMax - adjustedMin) * 0.15;
          if (padding < 1) padding = 1;
          adjustedMax += padding;
        }

        // Ensure minimum range
        if (adjustedMax - adjustedMin < 2) {
          adjustedMax = adjustedMin + 2;
        }

        // If all values are same (or very close), create a reasonable range
        if ((adjustedMax - adjustedMin) < 1) {
          if (adjustedMin > 5) {
            adjustedMin = adjustedMin - 2;
            adjustedMax = adjustedMax + 2;
          } else {
            adjustedMin = 0;
            adjustedMax = math.max(5, adjustedMax * 2);
          }
        }

        // Store the calculated range for this tab
        _tabYAxisRanges[tabIndex] = {'min': adjustedMin, 'max': adjustedMax};

        print("Tab $tabIndex Y-axis range: $adjustedMin to $adjustedMax");
      }

      // Update current min/max values for the active tab
      _updateCurrentYAxisRange();
    } catch (e) {
      print("Error calculating Y-axis ranges: $e");
      // Set default ranges for all tabs
      for (int tabIndex = 0; tabIndex < 3; tabIndex++) {
        _tabYAxisRanges[tabIndex] = {'min': 0, 'max': 10};
      }
    }
  }

  // Update current min/max values based on active tab
  void _updateCurrentYAxisRange() {
    final range = _tabYAxisRanges[_currentTabIndex];
    if (range != null) {
      _minChartValue = range['min'] ?? 0;
      _maxChartValue = range['max'] ?? 10;
      print(
        "Updated current Y-axis for tab $_currentTabIndex: $_minChartValue to $_maxChartValue",
      );
    }
  }

  // Calculate Y-axis interval based on range for current tab
  double _calculateInterval() {
    double range = _maxChartValue - _minChartValue;

    if (range <= 2) return 0.5;
    if (range <= 5) return 1;
    if (range <= 10) return 2;
    if (range <= 20) return 5;
    return 10;
  }

  int _getMonthNumber(String monthName) {
    final monthMap = {
      'JAN': 1,
      'FEB': 2,
      'MAR': 3,
      'APR': 4,
      'MAY': 5,
      'JUN': 6,
      'JUL': 7,
      'AUG': 8,
      'SEP': 9,
      'OCT': 10,
      'NOV': 11,
      'DEC': 12,
    };
    return monthMap[monthName] ?? 0;
  }

  String _getSeriesName(int index) {
    switch (index) {
      case 0:
        return 'TOTAL';
      case 1:
        return 'CREDIT';
      case 2:
        return 'CASH';
      default:
        return 'TOTAL';
    }
  }

  double _getSeriesValue(ChartMonthData data, int index) {
    switch (index) {
      case 0:
        return data.total;
      case 1:
        return data.credit;
      case 2:
        return data.cash;
      default:
        return data.total;
    }
  }

  List<CartesianSeries> _getSelectedChartSeries(List<ChartMonthData> data) {
    final List<CartesianSeries> series = [];

    if (data.isEmpty) {
      print("No data for chart series");
      return series;
    }

    print("Creating chart series for ${data.length} data points");

    // Use deep purple for all series
    final Color selectedColor = _primaryColor;

    // Check if we have any non-zero data for the current tab
    bool hasNonZeroData = data.any(
      (item) => _getSeriesValue(item, _currentTabIndex) > 0,
    );

    print("Has non-zero data for tab $_currentTabIndex: $hasNonZeroData");

    // Always add a line series, even for zero values
    if (hasNonZeroData) {
      // First add area series for visual effect
      series.add(
        AreaSeries<ChartMonthData, String>(
          name: '${_getSeriesName(_currentTabIndex)} Area',
          dataSource: data,
          xValueMapper: (ChartMonthData data, _) => data.month,
          yValueMapper: (ChartMonthData data, _) {
            final value = _getSeriesValue(data, _currentTabIndex);
            return value;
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
          emptyPointSettings: EmptyPointSettings(mode: EmptyPointMode.drop),
        ),
      );
    }

    // Always add line series
    series.add(
      LineSeries<ChartMonthData, String>(
        name: _getSeriesName(_currentTabIndex),
        dataSource: data,
        xValueMapper: (ChartMonthData data, _) => data.month,
        yValueMapper: (ChartMonthData data, _) {
          final value = _getSeriesValue(data, _currentTabIndex);
          return value;
        },
        color: selectedColor,
        width: 3,
        animationDuration: 1500,
        emptyPointSettings: EmptyPointSettings(
          mode: EmptyPointMode.drop,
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
          isVisible: data.length <= 12,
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
                final chartData = data as ChartMonthData;
                final value = _getSeriesValue(chartData, _currentTabIndex);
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
                    '${value.toStringAsFixed(1)} CR',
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

    print("Chart series created with ${series.length} series");
    return series;
  }

  Widget _buildGraphSection() {
    final displayData = _showFullScreenGraph
        ? _fullChartData
        : _displayChartData;

    print(
      "Building graph section. Current tab: $_currentTabIndex, Loading: $_isLoadingGraph, Display Data count: ${displayData.length}",
    );

    if (_isLoadingGraph) {
      print("Showing graph loader");
      return _buildSectionLoader('Loading graph data...');
    }

    if (displayData.isEmpty) {
      print("No chart data available");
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
              Icon(Icons.bar_chart, size: 48, color: _textSecondary),
              const SizedBox(height: 12),
              Text(
                'No graph data available',
                style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
              ),
              const SizedBox(height: 8),
              Text(
                'Try selecting a different year or location',
                style: GoogleFonts.poppins(fontSize: 12, color: _textTertiary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    print(
      "Building graph with ${displayData.length} data points for tab $_currentTabIndex",
    );
    print("Current Y-axis range: $_minChartValue to $_maxChartValue");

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
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tab Bar for selecting graph type - REORDERED with TOTAL first
                  Container(
                    decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(20),
                        topRight: Radius.circular(20),
                      ),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_primaryColor, Colors.deepPurple.shade600],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: _textSecondary,
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      unselectedLabelStyle: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      tabs: const [
                        Tab(text: 'TOTAL'),
                        Tab(text: 'CREDIT'),
                        Tab(text: 'CASH'),
                      ],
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
                          } else if (delta < 0 && _currentTabIndex < 2) {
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
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              InkWell(
                                onTap: () {
                                  // Set landscape orientation for full screen
                                  SystemChrome.setPreferredOrientations([
                                    DeviceOrientation.landscapeLeft,
                                    DeviceOrientation.landscapeRight,
                                  ]).then((_) {
                                    setState(() {
                                      _showFullScreenGraph = true;
                                      // Recalculate for full screen
                                      _calculateYAxisRangesForAllTabs();
                                    });
                                    _fullScreenAnimationController.forward();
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
                          const SizedBox(height: 16),
                          AnimatedBuilder(
                            animation: _graphAnimationController,
                            builder: (context, child) {
                              return Opacity(
                                opacity: _graphAnimation.value.clamp(0.0, 1.0),
                                child: SizedBox(
                                  height: 250,
                                  child: SfCartesianChart(
                                    key: _chartKey,
                                    plotAreaBorderWidth: 0,
                                    margin: const EdgeInsets.only(
                                      top: 10,
                                      bottom: 30,
                                      right: 20,
                                      left: 20,
                                    ),
                                    primaryXAxis: CategoryAxis(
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
                                      minimum: _minChartValue,
                                      maximum: _maxChartValue,
                                      interval: _calculateInterval(),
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
                                      labelFormat: '{value} CR',
                                    ),
                                    series: _getSelectedChartSeries(
                                      displayData,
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

  Widget _buildFullScreenGraph() {
    if (_fullChartData.isEmpty) {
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

    // Recalculate for full screen view if needed
    _calculateYAxisRangesForAllTabs();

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
              _chartKey = GlobalKey();
              // Recalculate for normal view
              _calculateYAxisRangesForAllTabs();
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
                    // FIXED: Centered AppBar with increased button width
                    Container(
                      height: 60,
                      color: Colors.white,
                      child: AppBar(
                        backgroundColor: Colors.white,
                        elevation: 1,
                        toolbarHeight: 40,
                        leading: SizedBox(
                          width: 50, // Increased width for the button
                          child: IconButton(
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
                                      _chartKey = GlobalKey();
                                      // Recalculate for normal view
                                      _calculateYAxisRangesForAllTabs();
                                    });
                                  },
                                );
                              });
                            },
                          ),
                        ),
                        title: SizedBox(
                          width: MediaQuery.of(context).size.width * 0.6,
                          child: Center(
                            child: Text(
                              '${_getSeriesName(_currentTabIndex)} DATA - $selectedYear (All Months)',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        centerTitle: true,
                        leadingWidth: 50, // Increased leading width
                      ),
                    ),

                    // Tab Bar for full screen
                    Container(
                      color: _surfaceColor,
                      child: TabBar(
                        controller: _tabController,
                        isScrollable: true,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [_primaryColor, Colors.deepPurple.shade600],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: _textSecondary,
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelStyle: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        tabs: const [
                          Tab(text: 'TOTAL'),
                          Tab(text: 'CREDIT'),
                          Tab(text: 'CASH'),
                        ],
                        onTap: (index) {
                          setState(() {
                            _currentTabIndex = index;
                            _updateCurrentYAxisRange();
                          });
                        },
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
                              } else if (delta < 0 && _currentTabIndex < 2) {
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
                          child: SfCartesianChart(
                            key: GlobalKey(),
                            plotAreaBorderWidth: 0,
                            margin: const EdgeInsets.only(
                              top: 10,
                              bottom: 20,
                              right: 10,
                              left: 10,
                            ),
                            primaryXAxis: CategoryAxis(
                              majorGridLines: const MajorGridLines(width: 0),
                              axisLine: AxisLine(
                                width: 1,
                                color: _borderColor.withOpacity(0.5),
                              ),
                              majorTickLines: const MajorTickLines(size: 0),
                              labelStyle: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                            primaryYAxis: NumericAxis(
                              minimum: _minChartValue,
                              maximum: _maxChartValue,
                              interval: _calculateInterval(),
                              majorGridLines: MajorGridLines(
                                color: _borderColor.withOpacity(0.3),
                                width: 1,
                                dashArray: [3, 3],
                              ),
                              axisLine: AxisLine(
                                width: 1,
                                color: _borderColor.withOpacity(0.5),
                              ),
                              majorTickLines: const MajorTickLines(size: 0),
                              labelStyle: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                              labelFormat: '{value} CR',
                            ),
                            series: _getSelectedChartSeries(_fullChartData),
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

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    int tempSelectedIndex = selectedIndex;

    // Create a list of dropdown keys to manage multiple dropdowns
    List<GlobalKey<ImprovedDropdownState>> dropdownKeys = [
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
                maxHeight: MediaQuery.of(context).size.height * 0.5,
                minHeight: 320,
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

                      // Year Selection
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Year',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: _textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[0],
                            selectedValue: tempSelectedYear,
                            items: years,
                            onChanged: (value) {
                              final newIndex = years.indexOf(value);
                              if (newIndex != -1) {
                                setState(() {
                                  tempSelectedYear = value;
                                  tempSelectedIndex = newIndex;
                                });
                              }
                            },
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
                              color: _textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[1],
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
                                  selectedIndex = tempSelectedIndex;
                                  _isLoadingGraph = true;
                                  _chartKey = GlobalKey();
                                });
                                Navigator.of(context).pop();
                                _fetchFinancialData();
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

  void _onBottomNavItemTapped(int index) {
    if (_currentBottomNavIndex != index) {
      _safeSetState(() {
        _currentBottomNavIndex = index;
        _isLoadingGraph = true;
        _chartKey = GlobalKey();
      });
      _fetchFinancialData();
    }
  }

  void _onMonthCellClicked(String month, String year) {
    try {
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      // Get the correct daily endpoint based on current data type
      String dailyEndpoint;
      switch (_dataTypes[_currentBottomNavIndex]) {
        case 'Billed (Discharged)':
          dailyEndpoint = 'billed/dayWise/discharged/repMonth/repYear';
          break;
        case 'Receipts':
          dailyEndpoint = 'receipts/dayWise/discharged/repMonth/repYear';
          break;
        case 'Billed':
        default:
          dailyEndpoint = 'billed/dayWise/repMonth/repYear';
          break;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => BilledNextPage(
            selectedMonth: month,
            selectedYear: year,
            selectedLocation: selectedLocation,
            apiEndpoint: dailyEndpoint,
            dataType: _dataTypes[_currentBottomNavIndex],
            locationCode: locationCode,
          ),
        ),
      );
    } catch (e) {
      _handleError("Error navigating to details: $e");
    }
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
          title: Text(
            _dataTypes[_currentBottomNavIndex],
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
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
            // Filter Button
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
              : errorMessage.isNotEmpty && financialData.isEmpty
              ? _buildErrorState()
              : financialData.isEmpty
              ? _buildEmptyState()
              : isHorizontalView
              ? _buildHorizontalView()
              : _buildModernVerticalView(),
        ),
        bottomNavigationBar: _buildBottomNavigationBar(),
      ),
    );
  }

  Widget _buildModernVerticalView() {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Header Card - Updated to match AdmissionsDischargePage style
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
                        selectedYear,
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

          // Graph Section
          _buildGraphSection()
              .animate(delay: 200.ms)
              .fadeIn(duration: 400.ms)
              .slideY(begin: 0.1, duration: 400.ms),

          // Table Section - No scrolling inside, full height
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
                child: Column(
                  children: [
                    // Table Header
                    Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: _tableHeaderBg,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(12),
                          topRight: Radius.circular(12),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Center(
                              child: Text(
                                'MONTH',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Center(
                              child: Text(
                                'CREDIT',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Center(
                              child: Text(
                                'CASH',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Center(
                              child: Text(
                                'TOTAL',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Table Rows - No ListView, just Column with all rows
                    ...List.generate(financialData.length, (index) {
                      final data = financialData[index];
                      final isSummaryRow = [
                        'TOTAL',
                        'AVERAGE',
                        'PROJECTION',
                      ].contains(data.period);
                      final isMonthCell =
                          !isSummaryRow &&
                          ![
                            'UNKNOWN',
                            'TOTAL',
                            'AVERAGE',
                            'PROJECTION',
                          ].contains(data.period);

                      final bool isEvenRow = index % 2 == 0;
                      final backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                      return Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: isSummaryRow
                              ? _summaryBackground
                              : backgroundColor,
                          border: Border(
                            bottom: BorderSide(color: _borderColor, width: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: isMonthCell
                                      ? GestureDetector(
                                          onTap: () => _onMonthCellClicked(
                                            data.dateTime.month
                                                .toString()
                                                .padLeft(2, '0'),
                                            data.dateTime.year.toString(),
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _monthCellBg,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: _primaryColor
                                                    .withOpacity(0.2),
                                                width: 1,
                                              ),
                                            ),
                                            child: Text(
                                              data.period,
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.w600,
                                                color: _clickableMonth,
                                                fontSize: 10,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Text(
                                          data.period,
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w700,
                                            color: isSummaryRow
                                                ? _summaryText
                                                : _textPrimary,
                                            fontSize: 10,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Center(
                                child: Text(
                                  data.credit,
                                  style: GoogleFonts.poppins(
                                    fontWeight: isSummaryRow
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSummaryRow
                                        ? _summaryText
                                        : _textPrimary,
                                    fontSize: 10,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Center(
                                child: Text(
                                  data.cash,
                                  style: GoogleFonts.poppins(
                                    fontWeight: isSummaryRow
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSummaryRow
                                        ? _summaryText
                                        : _textPrimary,
                                    fontSize: 10,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Center(
                                child: Text(
                                  data.total,
                                  style: GoogleFonts.poppins(
                                    fontWeight: isSummaryRow
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSummaryRow
                                        ? _summaryText
                                        : _textPrimary,
                                    fontSize: 10,
                                    letterSpacing: 0.1,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              )
              .animate(delay: 300.ms)
              .fadeIn(duration: 500.ms)
              .slideY(begin: 0.1, duration: 500.ms),

          // Add some bottom padding for better scrolling
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildHorizontalView() {
    return Container(
      color: _backgroundColor,
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Card for horizontal view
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
                            selectedYear,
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
                  )
                  .animate(delay: 100.ms)
                  .fadeIn(duration: 300.ms)
                  .slideY(begin: 0.1, duration: 300.ms),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _backgroundColor,
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: _tableHeaderBg,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 120,
                            child: Center(
                              child: Text(
                                'MONTH',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            child: Center(
                              child: Text(
                                'CREDIT',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            child: Center(
                              child: Text(
                                'CASH',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 140,
                            child: Center(
                              child: Text(
                                'TOTAL',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _textPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Use Column instead of ListView for table rows
                    ...List.generate(financialData.length, (index) {
                      final data = financialData[index];
                      final isSummaryRow = [
                        'TOTAL',
                        'AVERAGE',
                        'PROJECTION',
                      ].contains(data.period);
                      final isMonthCell =
                          !isSummaryRow &&
                          ![
                            'UNKNOWN',
                            'TOTAL',
                            'AVERAGE',
                            'PROJECTION',
                          ].contains(data.period);

                      final bool isEvenRow = index % 2 == 0;
                      final backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                      return Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSummaryRow
                              ? _summaryBackground
                              : backgroundColor,
                          border: Border(
                            bottom: BorderSide(color: _borderColor, width: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 120,
                              child: Center(
                                child: isMonthCell
                                    ? GestureDetector(
                                        onTap: () => _onMonthCellClicked(
                                          data.dateTime.month
                                              .toString()
                                              .padLeft(2, '0'),
                                          data.dateTime.year.toString(),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _monthCellBg,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            border: Border.all(
                                              color: _primaryColor.withOpacity(
                                                0.2,
                                              ),
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            data.period,
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 10,
                                              color: _clickableMonth,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Text(
                                        data.period,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 10,
                                          color: isSummaryRow
                                              ? _summaryText
                                              : _textPrimary,
                                        ),
                                      ),
                              ),
                            ),
                            SizedBox(
                              width: 140,
                              child: Center(
                                child: Text(
                                  data.credit,
                                  style: GoogleFonts.poppins(
                                    fontWeight: isSummaryRow
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    fontSize: 10,
                                    color: isSummaryRow
                                        ? _summaryText
                                        : _textPrimary,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140,
                              child: Center(
                                child: Text(
                                  data.cash,
                                  style: GoogleFonts.poppins(
                                    fontWeight: isSummaryRow
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    fontSize: 10,
                                    color: isSummaryRow
                                        ? _summaryText
                                        : _textPrimary,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140,
                              child: Center(
                                child: Text(
                                  data.total,
                                  style: GoogleFonts.poppins(
                                    fontWeight: isSummaryRow
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    fontSize: 10,
                                    color: isSummaryRow
                                        ? _summaryText
                                        : _textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              // Add bottom padding
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
          border: Border(top: BorderSide(color: _borderColor, width: 1)),
        ),
        child: Container(
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              _buildBottomNavItem(0, Icons.receipt, 'Billed'),
              _buildBottomNavItem(
                1,
                Icons.assignment_turned_in,
                'Billed (Discharged)',
              ),
              _buildBottomNavItem(2, Icons.payment, 'Receipts'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(int index, IconData icon, String label) {
    final isSelected = _currentBottomNavIndex == index;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _sessionExpired || _appTokenExpired
              ? null
              : () => _onBottomNavItemTapped(index),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? _primaryColor.withOpacity(0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: _primaryColor, width: 2)
                  : Border.all(color: _borderColor, width: 1),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: _primaryColor.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? _primaryColor : _textSecondary,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? _primaryColor : _textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ENHANCED: App Token Expired UI - Matching AdmissionsDischargePage Design
  Widget _buildAppTokenExpiredUI() {
    return TokenExpiredScreen(
      message:
          'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
      title: 'App Update Required',
    );
  }

  // ENHANCED: Session Expired UI with matching design
  Widget _buildSessionExpiredUI() {
    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: Scaffold(
        backgroundColor: _surfaceColor,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 50),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildReLoginImage(),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(24),
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.15),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                      border: Border.all(
                        color: Colors.red.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 28,
                              color: Colors.red.shade600,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              "Session Expired",
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Text(
                          errorMessage,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            color: _textSecondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.red.withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: RichText(
                            text: TextSpan(
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.red.shade700,
                              ),
                              children: [
                                const TextSpan(text: "Redirecting in "),
                                TextSpan(
                                  text: "$_countdown seconds...",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 25),
                        ElevatedButton(
                          onPressed: _navigateToLogin,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 3,
                            shadowColor: Colors.red.withOpacity(0.3),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.login, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                "Sign In Now",
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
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
    );
  }

  // ENHANCED: No Internet UI with matching design
  Widget _buildNoInternetUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildNoInternetImage(),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(24),
              margin: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.15),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 28,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        "No Internet Connection",
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Text(
                    "Please check your connection and try again",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      color: _textSecondary,
                    ),
                  ),
                  const SizedBox(height: 25),
                  ElevatedButton(
                    onPressed: _fetchFinancialData,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                      shadowColor: _primaryColor.withOpacity(0.3),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          "Retry Connection",
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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
                const CircularProgressIndicator(
                  color: Colors.deepPurple,
                  strokeWidth: 3,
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
            Text(
              errorMessage,
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.red),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchFinancialData,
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
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No financial data available',
            style: GoogleFonts.poppins(color: _textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            'for $selectedYear',
            style: GoogleFonts.poppins(color: _textTertiary, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _fetchFinancialData,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'Refresh Data',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Image methods
  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg", fit: BoxFit.contain),
    );
  }

  Widget _buildNoInternetImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/no-internet.jpg", fit: BoxFit.contain),
    );
  }
}

class FinancialData {
  final String period;
  final String credit;
  final String cash;
  final String total;
  final double rawCredit;
  final double rawCash;
  final double rawTotal;
  final DateTime dateTime;

  const FinancialData({
    required this.period,
    required this.credit,
    required this.cash,
    required this.total,
    required this.dateTime,
    this.rawCredit = 0,
    this.rawCash = 0,
    this.rawTotal = 0,
  });

  @override
  String toString() {
    return 'FinancialData{period: $period, credit: $credit, cash: $cash, total: $total, rawCredit: $rawCredit, rawCash: $rawCash, rawTotal: $rawTotal}';
  }
}

class ChartMonthData {
  final String month;
  final int monthNumber;
  final double credit; // in CR
  final double cash; // in CR
  final double total; // in CR
  final double rawCredit;
  final double rawCash;
  final double rawTotal;

  const ChartMonthData({
    required this.month,
    required this.monthNumber,
    required this.credit,
    required this.cash,
    required this.total,
    required this.rawCredit,
    required this.rawCash,
    required this.rawTotal,
  });

  @override
  String toString() {
    return 'ChartMonthData{month: $month, credit: $credit CR, cash: $cash CR, total: $total CR}';
  }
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

  bool get isExpanded => _isExpanded;

  @override
  void initState() {
    super.initState();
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
          if (key.currentState != null &&
              key.currentState!.isExpanded &&
              key != widget.key) {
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
