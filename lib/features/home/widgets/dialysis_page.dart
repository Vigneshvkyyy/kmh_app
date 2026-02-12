import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/home/widgets/dialysis_next_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:flutter/services.dart';

class DialysisPage extends StatefulWidget {
  const DialysisPage({super.key});

  @override
  State<DialysisPage> createState() => _DialysisPageState();
}

class _DialysisPageState extends State<DialysisPage>
    with TickerProviderStateMixin {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  List<FinancialData> financialData = [];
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

  // Enhanced Color Scheme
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

  // Graph related variables
  late TabController _tabController;
  int _currentTabIndex = 0;
  List<DialysisChartData> _chartData = [];
  double _maxChartValue = 100;
  bool _showFullScreenGraph = false;
  late AnimationController _fullScreenAnimationController;
  late Animation<double> _fullScreenAnimation;
  bool _isLoadingGraph = false;
  GlobalKey _chartKey = GlobalKey();

  // AVG values for each tab
  double _cashAvgAmount = 0;
  double _creditAvgAmount = 0;
  double _totalAvgAmount = 0;

  // Animation controllers
  late AnimationController _fadeInController;
  late Animation<double> _fadeInAnimation;
  late AnimationController _graphAnimationController;
  late Animation<double> _graphAnimation;
  late AnimationController _tabAnimationController;
  late Animation<double> _tabAnimation;

  // Swipe detection
  late double _startDragX;
  bool _isSwiping = false;

  // Location mapping
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Siruseri": "900900",
  };

  // Graph colors
  final Color _graphLineColor1 = Colors.deepPurple;
  final Color _graphLineColor2 = Colors.deepPurpleAccent;
  final Color _avgLineColor = Colors.deepPurpleAccent;

  bool _isMounted = false;

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Generate years dynamically - from current year down to 2014
    _generateYears();

    // Set current year as default
    final now = DateTime.now();
    selectedYear = now.year.toString();

    // Find the index of current year in years list
    final currentYearIndex = years.indexOf(selectedYear);
    if (currentYearIndex != -1) {
      selectedIndex = currentYearIndex;
    } else {
      // If current year not in list, use first available year
      selectedIndex = 0;
      selectedYear = years[0];
    }

    // Initialize tab controller for 3 tabs: CASH, CREDIT, TOTAL
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_isMounted) {
        setState(() {
          _currentTabIndex = _tabController.index;
          _chartKey = GlobalKey();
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

    _fetchFinancialData();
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
    // Sync header and data horizontal scrolling
    _headerHorizontalScrollController.addListener(() {
      if (_headerHorizontalScrollController.hasClients &&
          _dataHorizontalScrollController.hasClients) {
        final headerOffset = _headerHorizontalScrollController.offset;
        final dataOffset = _dataHorizontalScrollController.offset;

        if ((headerOffset - dataOffset).abs() > 1.0) {
          _dataHorizontalScrollController.jumpTo(headerOffset);
        }
      }
    });

    _dataHorizontalScrollController.addListener(() {
      if (_dataHorizontalScrollController.hasClients &&
          _headerHorizontalScrollController.hasClients) {
        final dataOffset = _dataHorizontalScrollController.offset;
        final headerOffset = _headerHorizontalScrollController.offset;

        if ((dataOffset - headerOffset).abs() > 1.0) {
          _headerHorizontalScrollController.jumpTo(dataOffset);
        }
      }
    });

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

  // -------------------- Enhanced Connectivity Methods --------------------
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
          _isLoadingGraph = true;
        });
        await _fetchFinancialData();
      }
      // If we lost connectivity, show error message
      else if (previouslyConnected && !_isConnected && _isMounted) {
        _safeSetState(() {
          errorMessage = 'No internet connection.';
          isLoading = false;
          _isLoadingGraph = false;
        });
      }
    } catch (e) {
      _handleError("Error updating connection status: $e");
    }
  }

  Future<void> _fetchFinancialData() async {
    // First, check the current connectivity status
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (_isMounted) {
      _safeSetState(() {
        _isConnected = currentlyConnected;
        _isLoadingGraph = true;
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
    });

    try {
      final year = selectedYear;
      final locationCode = locationCodes[selectedLocation] ?? "300300";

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
        "yy": year,
        "locationid": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.dailysisMonthWise,
            queryParams: queryParams,
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final List<FinancialData> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        if (_isMounted) {
          _safeSetState(() {
            financialData = parsedData;
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            _apiMessageShown = false;
          });
        }

        _prepareChartData();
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
      setState(() {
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
      if (apiData is List && apiData.isNotEmpty) {
        final List<FinancialData> monthlyData = [];
        final List<FinancialData> summaryData = [];

        for (var item in apiData) {
          if (item is Map<String, dynamic>) {
            final reportPeriod = item['ReportPeriod']?.toString() ?? '';
            final cashAmount = _parseAmount(item['CashAmount'] ?? 0);
            final creditAmount = _parseAmount(item['CreditAmount'] ?? 0);
            final totalAmount = _parseAmount(item['TotalAmount'] ?? 0);
            final cashCount = _parseInt(item['CashCnt'] ?? 0);
            final creditCount = _parseInt(item['CreditCnt'] ?? 0);
            final totalCount = _parseInt(item['Total'] ?? 0);

            String period = 'UNKNOWN';

            if (reportPeriod.isNotEmpty) {
              period = _getMonthFromReportPeriod(reportPeriod);
            }

            // Skip if period is still unknown and values are 0
            if (period == 'UNKNOWN' &&
                creditAmount == 0 &&
                cashAmount == 0 &&
                totalAmount == 0) {
              continue;
            }

            final financialDataItem = FinancialData(
              period: period,
              creditAmount: _formatNumber(creditAmount),
              cashAmount: _formatNumber(cashAmount),
              totalAmount: _formatNumber(totalAmount),
              rawCreditAmount: creditAmount,
              rawCashAmount: cashAmount,
              rawTotalAmount: totalAmount,
              cashCount: cashCount,
              creditCount: creditCount,
              totalCount: totalCount,
              isSummary: _isSummaryPeriod(period),
            );

            if (!_isSummaryPeriod(period)) {
              monthlyData.add(financialDataItem);
            } else {
              summaryData.add(financialDataItem);
            }
          }
        }

        // Combine months with summary rows
        allData.addAll(monthlyData);
        allData.addAll(summaryData);
      }
    } catch (e) {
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

    // First check for exact matches in monthMap keys
    for (var entry in monthMap.entries) {
      if (reportPeriod.toLowerCase().contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }

    // Check for summary rows
    final cleanedPeriod = reportPeriod.toUpperCase().trim();
    if (_isSummaryPeriod(cleanedPeriod)) {
      return cleanedPeriod;
    }

    // Try to extract from common patterns
    if (cleanedPeriod.contains('TOTAL')) return 'TOTAL';
    if (cleanedPeriod.contains('AVERAGE')) return 'AVERAGE';
    if (cleanedPeriod.contains('PROJECTION')) return 'PROJECTION';
    if (cleanedPeriod.contains('GRAND')) return 'GRAND TOTAL';

    return 'TOTAL'; // Default to TOTAL if unknown but has data
  }

  double _parseAmount(dynamic amount) {
    try {
      if (amount == null) return 0.0;

      if (amount is String) {
        final cleaned = amount.replaceAll(RegExp(r'[^\d.]'), '');
        final parsed = double.tryParse(cleaned) ?? 0.0;
        return parsed;
      } else if (amount is int) {
        return amount.toDouble();
      } else if (amount is double) {
        return amount;
      }
      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  int _parseInt(dynamic value) {
    try {
      if (value is String) {
        return int.tryParse(value.replaceAll(',', '')) ?? 0;
      } else if (value is int) {
        return value;
      } else if (value is double) {
        return value.round();
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  String _formatNumber(double amount) {
    try {
      if (amount == 0) return '0';

      return amount
          .toStringAsFixed(0)
          .replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (Match m) => '${m[1]},',
          );
    } catch (e) {
      return '0';
    }
  }

  // Format amount for data labels
  String _formatAmountForDataLabel(double amount) {
    try {
      if (amount == 0) return '₹0';

      if (amount >= 100000) {
        // For lakhs
        double lakhs = amount / 100000;
        return '₹${lakhs.toStringAsFixed(2)}L';
      } else if (amount >= 1000) {
        // For thousands
        double thousands = amount / 1000;
        return '₹${thousands.toStringAsFixed(2)}K';
      } else {
        return '₹${amount.toStringAsFixed(0)}';
      }
    } catch (e) {
      return '₹0';
    }
  }

  // Prepare chart data from financial data
  void _prepareChartData() {
    try {
      final List<DialysisChartData> chartData = [];

      // Filter out summary rows and get only monthly data
      final monthlyData = financialData
          .where((data) => !data.isSummary)
          .toList();

      // Get AVG data
      FinancialData? avgData;
      try {
        avgData = financialData.firstWhere(
          (data) => data.period.toUpperCase() == 'AVERAGE',
        );
      } catch (e) {
        avgData = null;
      }

      // Calculate AVG values for each tab
      if (avgData != null) {
        _cashAvgAmount = avgData.rawCashAmount;
        _creditAvgAmount = avgData.rawCreditAmount;
        _totalAvgAmount = avgData.rawTotalAmount;
      }

      // Create chart data for each month
      for (var data in monthlyData) {
        // Map month abbreviation to number for sorting
        int monthNumber = _getMonthNumber(data.period);

        final chartMonthData = DialysisChartData(
          month: data.period,
          monthNumber: monthNumber,
          cashCount: data.cashCount,
          cashAmount: data.rawCashAmount,
          creditCount: data.creditCount,
          creditAmount: data.rawCreditAmount,
          totalCount: data.totalCount,
          totalAmount: data.rawTotalAmount,
        );
        chartData.add(chartMonthData);
      }

      // Sort by month number
      chartData.sort((a, b) => a.monthNumber.compareTo(b.monthNumber));

      // Calculate max values for Y-axis
      double maxCount = 0;
      double maxAmount = 0;

      for (var data in chartData) {
        final counts = [data.cashCount, data.creditCount, data.totalCount];
        final currentMaxCount = counts.reduce((a, b) => a > b ? a : b);
        if (currentMaxCount > maxCount) {
          maxCount = currentMaxCount.toDouble();
        }

        final amounts = [data.cashAmount, data.creditAmount, data.totalAmount];
        final currentMaxAmount = amounts.reduce((a, b) => a > b ? a : b);
        if (currentMaxAmount > maxAmount) {
          maxAmount = currentMaxAmount;
        }
      }

      // Also consider AVG values for max
      double currentAvgAmount = _getCurrentTabAvgAmount();
      maxAmount = math.max(maxAmount, currentAvgAmount);

      _maxChartValue = math.max(maxCount, maxAmount * 0.001);

      if (_isMounted) {
        _safeSetState(() {
          _chartData = chartData;
          _chartKey = GlobalKey();
        });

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
          _maxChartValue = 100;
        });
      }
    }
  }

  // Get month number from abbreviation
  int _getMonthNumber(String monthAbbr) {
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
    return monthMap[monthAbbr.toUpperCase()] ?? 0;
  }

  // Get current tab AVG amount
  double _getCurrentTabAvgAmount() {
    switch (_currentTabIndex) {
      case 0:
        return _cashAvgAmount;
      case 1:
        return _creditAvgAmount;
      case 2:
        return _totalAvgAmount;
      default:
        return 0;
    }
  }

  // Get series name for current tab
  String _getSeriesName(int index) {
    switch (index) {
      case 0:
        return 'CASH';
      case 1:
        return 'CREDIT';
      case 2:
        return 'TOTAL';
      default:
        return 'CASH';
    }
  }

  // Get count value for current tab
  int _getSeriesCountValue(DialysisChartData data, int index) {
    switch (index) {
      case 0:
        return data.cashCount;
      case 1:
        return data.creditCount;
      case 2:
        return data.totalCount;
      default:
        return data.cashCount;
    }
  }

  // Get amount value for current tab
  double _getSeriesAmountValue(DialysisChartData data, int index) {
    switch (index) {
      case 0:
        return data.cashAmount;
      case 1:
        return data.creditAmount;
      case 2:
        return data.totalAmount;
      default:
        return data.cashAmount;
    }
  }

  // Get chart series for current tab
  List<CartesianSeries> _getSelectedChartSeries(List<DialysisChartData> data) {
    final List<CartesianSeries> series = [];

    if (data.isEmpty) return series;

    // Add column series for counts
    series.add(
      ColumnSeries<DialysisChartData, String>(
        name: 'Count',
        dataSource: data,
        xValueMapper: (DialysisChartData data, _) => data.month,
        yValueMapper: (DialysisChartData data, _) {
          return _getSeriesCountValue(data, _currentTabIndex);
        },
        color: _graphLineColor1.withOpacity(0.7),
        width: 0.6,
        spacing: 0.2,
        animationDuration: 1500,
        dataLabelSettings: DataLabelSettings(
          isVisible: data.length <= 12,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 8,
            fontWeight: FontWeight.w600,
            color: _graphLineColor1,
          ),
          builder:
              (
                dynamic data,
                dynamic point,
                dynamic series,
                int pointIndex,
                int seriesIndex,
              ) {
                final value = _getSeriesCountValue(
                  data as DialysisChartData,
                  _currentTabIndex,
                );
                if (value == 0) return Container();

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: _graphLineColor1.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    value.toString(),
                    style: GoogleFonts.poppins(
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      color: _graphLineColor1,
                    ),
                  ),
                );
              },
        ),
      ),
    );

    // Add line series for amounts
    series.add(
      LineSeries<DialysisChartData, String>(
        name: 'Amount',
        dataSource: data,
        xValueMapper: (DialysisChartData data, _) => data.month,
        yValueMapper: (DialysisChartData data, _) {
          final amount = _getSeriesAmountValue(data, _currentTabIndex);
          return amount / 1000; // Convert to thousands for display
        },
        color: _graphLineColor2,
        width: 3,
        animationDuration: 1500,
        markerSettings: MarkerSettings(
          isVisible: data.length <= 12,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _graphLineColor2,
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
            color: _graphLineColor2,
          ),
          builder:
              (
                dynamic data,
                dynamic point,
                dynamic series,
                int pointIndex,
                int seriesIndex,
              ) {
                final amount = _getSeriesAmountValue(
                  data as DialysisChartData,
                  _currentTabIndex,
                );
                if (amount == 0) return Container();

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: _graphLineColor2.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    _formatAmountForDataLabel(amount),
                    style: GoogleFonts.poppins(
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      color: _graphLineColor2,
                    ),
                  ),
                );
              },
        ),
      ),
    );

    // Add AVG line for the current tab
    final currentAvgAmount = _getCurrentTabAvgAmount();
    if (currentAvgAmount > 0) {
      // Create AVG data points for each month
      final List<DialysisChartData> avgChartData = [];
      for (var monthData in data) {
        avgChartData.add(
          DialysisChartData(
            month: monthData.month,
            monthNumber: monthData.monthNumber,
            cashCount: 0,
            cashAmount: currentAvgAmount,
            creditCount: 0,
            creditAmount: currentAvgAmount,
            totalCount: 0,
            totalAmount: currentAvgAmount,
          ),
        );
      }

      series.add(
        LineSeries<DialysisChartData, String>(
          name: 'AVG Amount',
          dataSource: avgChartData,
          xValueMapper: (DialysisChartData data, _) => data.month,
          yValueMapper: (DialysisChartData data, _) => currentAvgAmount / 1000,
          color: _avgLineColor,
          width: 2,
          dashArray: [5, 5],
          animationDuration: 1500,
        ),
      );
    }

    return series;
  }

  // Calculate Y-axis maximum value
  double _calculateYAxisMax(List<DialysisChartData> data) {
    if (data.isEmpty) return 100;

    double maxCount = 0;
    double maxAmount = 0;

    for (var item in data) {
      final count = _getSeriesCountValue(item, _currentTabIndex);
      if (count > maxCount) {
        maxCount = count.toDouble();
      }

      final amount = _getSeriesAmountValue(item, _currentTabIndex);
      final amountInK = amount / 1000;
      if (amountInK > maxAmount) {
        maxAmount = amountInK;
      }
    }

    // Also consider AVG values
    final currentAvgAmount = _getCurrentTabAvgAmount() / 1000;
    maxAmount = math.max(maxAmount, currentAvgAmount);

    final maxValue = math.max(maxCount, maxAmount);

    // Round up to nearest nice interval
    if (maxValue < 10) return 10;
    if (maxValue < 50) return math.max(10, (maxValue / 5).ceil() * 5.0);
    if (maxValue < 100) return math.max(50, (maxValue / 10).ceil() * 10.0);
    if (maxValue < 500) return math.max(100, (maxValue / 50).ceil() * 50.0);
    if (maxValue < 1000) return math.max(500, (maxValue / 100).ceil() * 100.0);

    // For larger values, round to nearest 500 or 1000
    return math.max(1000, (maxValue / 500).ceil() * 500.0);
  }

  // Calculate Y-axis interval
  double _calculateYAxisInterval(double maxValue) {
    // Calculate nice intervals based on the max value
    if (maxValue <= 10) return 2;
    if (maxValue <= 20) return 5;
    if (maxValue <= 50) return 10;
    if (maxValue <= 100) return 20;
    if (maxValue <= 200) return 50;
    if (maxValue <= 500) return 100;
    if (maxValue <= 1000) return 200;
    if (maxValue <= 2000) return 500;
    if (maxValue <= 5000) return 1000;
    if (maxValue <= 10000) return 2000;
    return 5000;
  }

  // Build graph section widget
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
                mainAxisSize: MainAxisSize.min,
                children: [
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
                          _buildTabButton(0, 'CASH'),
                          _buildTabButton(1, 'CREDIT'),
                          _buildTabButton(2, 'TOTAL'),
                        ],
                      ),
                    ),
                  ),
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: _graphLineColor1,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Count',
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: _primaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _accentColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _accentColor.withOpacity(0.2),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 10,
                                          height: 2,
                                          color: _graphLineColor2,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Amount',
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: _accentColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_getCurrentTabAvgAmount() > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _avgLineColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: _avgLineColor.withOpacity(
                                              0.2,
                                            ),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 2,
                                              color: _avgLineColor,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'AVG ${_formatAmountForDataLabel(_getCurrentTabAvgAmount())}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: _avgLineColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              InkWell(
                                onTap: () {
                                  SystemChrome.setPreferredOrientations([
                                    DeviceOrientation.landscapeLeft,
                                    DeviceOrientation.landscapeRight,
                                  ]).then((_) {
                                    setState(() {
                                      _showFullScreenGraph = true;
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
                                  child: Icon(
                                    Icons.fullscreen,
                                    size: 20,
                                    color: _primaryColor,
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
                                      labelPlacement: LabelPlacement.onTicks,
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
                                      maximum: _calculateYAxisMax(_chartData),
                                      interval: _calculateYAxisInterval(
                                        _calculateYAxisMax(_chartData),
                                      ),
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
                                    series: _getSelectedChartSeries(_chartData),
                                    legend: Legend(isVisible: false),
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
                          fontSize: 11,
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
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
        ]).then((_) {
          _fullScreenAnimationController.reverse();
          Future.delayed(const Duration(milliseconds: 300), () {
            setState(() {
              _showFullScreenGraph = false;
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
                                  });
                                },
                              );
                            });
                          },
                        ),
                        title: Text(
                          'FINANCIAL YEAR - $selectedYear',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _textPrimary,
                          ),
                        ),
                        centerTitle: true,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      color: _surfaceColor,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildFullScreenTabButton(0, 'CASH'),
                          _buildFullScreenTabButton(1, 'CREDIT'),
                          _buildFullScreenTabButton(2, 'TOTAL'),
                        ],
                      ),
                    ),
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
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _graphLineColor1.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _graphLineColor1.withOpacity(
                                          0.3,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: _graphLineColor1,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Count',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _graphLineColor1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _graphLineColor2.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _graphLineColor2.withOpacity(
                                          0.3,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 12,
                                          height: 2,
                                          color: _graphLineColor2,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Amount',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _graphLineColor2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_getCurrentTabAvgAmount() > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 16),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _avgLineColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: _avgLineColor.withOpacity(
                                              0.3,
                                            ),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 12,
                                              height: 2,
                                              color: _avgLineColor,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'AVG ${_formatAmountForDataLabel(_getCurrentTabAvgAmount())}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: _avgLineColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Expanded(
                                child: SfCartesianChart(
                                  key: GlobalKey(),
                                  plotAreaBorderWidth: 0,
                                  margin: const EdgeInsets.only(
                                    top: 10,
                                    bottom: 20,
                                    right: 20,
                                    left: 20,
                                  ),
                                  primaryXAxis: CategoryAxis(
                                    labelPlacement: LabelPlacement.onTicks,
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
                                    interval: _calculateYAxisInterval(
                                      _calculateYAxisMax(_chartData),
                                    ),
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
                                  legend: Legend(isVisible: false),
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
                    fontSize: 12,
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

  void _onMonthCellClicked(String month, FinancialData data) {
    try {
      if (!data.isSummary) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DialysisNextPage(
              selectedMonth: month,
              selectedYear: selectedYear,
              selectedLocation: selectedLocation,
            ),
          ),
        );
      }
    } catch (e) {
      _handleError("Error navigating to details: $e");
    }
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
                maxHeight: MediaQuery.of(context).size.height * 0.55,
                minHeight: 350,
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
            'Dialysis Report',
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
      ),
    );
  }

  // ENHANCED: App Token Expired UI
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
            'No dialysis data available',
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

  Widget _buildHorizontalView() {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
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
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _backgroundColor,
                  border: Border.all(color: _borderColor),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: RotatedBox(
                  quarterTurns: 1,
                  child: _buildHorizontalTable(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalTable() {
    final double monthColumnWidth = 100.0;
    final double cntColumnWidth = 70.0;
    final double amtColumnWidth = 110.0;
    final double totalDataColumnWidth = (cntColumnWidth + amtColumnWidth) * 3;
    final double totalWidth = monthColumnWidth + totalDataColumnWidth;

    return Column(
      children: [
        // FIXED: Non-scrolling header row
        Container(
          height: 50,
          width: totalWidth,
          decoration: BoxDecoration(
            color: _tableHeaderBg,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(8),
              topRight: Radius.circular(8),
            ),
          ),
          child: Row(
            children: [
              // Month Header
              Container(
                width: monthColumnWidth,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: _borderColor, width: 1),
                  ),
                ),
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
              // Data Headers
              Expanded(
                child: _buildHorizontalDataHeaders(
                  cntColumnWidth,
                  amtColumnWidth,
                ),
              ),
            ],
          ),
        ),
        // FIXED: Scrollable data content with proper constraints
        Expanded(
          child: SizedBox(
            width: totalWidth,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SizedBox(
                width: totalWidth,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed Month Column
                    SizedBox(
                      width: monthColumnWidth,
                      child: Column(
                        children: financialData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummaryRow = data.isSummary;
                          final bool isEvenRow = index % 2 == 0;
                          final backgroundColor = isEvenRow
                              ? _rowEven
                              : _rowOdd;

                          return Container(
                            height: 44,
                            width: monthColumnWidth,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSummaryRow
                                  ? _summaryBackground
                                  : backgroundColor,
                              border: Border(
                                bottom: BorderSide(
                                  color: _borderColor,
                                  width: 0.5,
                                ),
                              ),
                            ),
                            child: Center(
                              child: !data.isSummary
                                  ? GestureDetector(
                                      onTap: () => _onMonthCellClicked(
                                        data.period,
                                        data,
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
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
                                          textAlign: TextAlign.center,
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
                                        color: _summaryText,
                                      ),
                                    ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    // Scrollable Data Columns
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: totalDataColumnWidth,
                          child: Column(
                            children: financialData.asMap().entries.map((
                              entry,
                            ) {
                              final index = entry.key;
                              final data = entry.value;
                              final isSummaryRow = data.isSummary;
                              final bool isEvenRow = index % 2 == 0;
                              final backgroundColor = isEvenRow
                                  ? _rowEven
                                  : _rowOdd;

                              return Container(
                                height: 44,
                                decoration: BoxDecoration(
                                  color: isSummaryRow
                                      ? _summaryBackground
                                      : backgroundColor,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: _borderColor,
                                      width: 0.5,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    // CASH Data
                                    Container(
                                      width: (cntColumnWidth + amtColumnWidth),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          SizedBox(
                                            width: cntColumnWidth,
                                            child: Text(
                                              data.cashCount.toString(),
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: isSummaryRow
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSummaryRow
                                                    ? _summaryText
                                                    : _textPrimary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: amtColumnWidth,
                                            child: Text(
                                              data.cashAmount,
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: isSummaryRow
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSummaryRow
                                                    ? _summaryText
                                                    : _textPrimary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // CREDIT Data
                                    Container(
                                      width: (cntColumnWidth + amtColumnWidth),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          SizedBox(
                                            width: cntColumnWidth,
                                            child: Text(
                                              data.creditCount.toString(),
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: isSummaryRow
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSummaryRow
                                                    ? _summaryText
                                                    : _textPrimary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: amtColumnWidth,
                                            child: Text(
                                              data.creditAmount,
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: isSummaryRow
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSummaryRow
                                                    ? _summaryText
                                                    : _textPrimary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // TOTAL Data
                                    Container(
                                      width: (cntColumnWidth + amtColumnWidth),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          SizedBox(
                                            width: cntColumnWidth,
                                            child: Text(
                                              data.totalCount.toString(),
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: isSummaryRow
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSummaryRow
                                                    ? _summaryText
                                                    : _textPrimary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: amtColumnWidth,
                                            child: Text(
                                              data.totalAmount,
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.poppins(
                                                fontWeight: isSummaryRow
                                                    ? FontWeight.w700
                                                    : FontWeight.w600,
                                                color: isSummaryRow
                                                    ? _summaryText
                                                    : _textPrimary,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalDataHeaders(double cntWidth, double amtWidth) {
    final double sectionWidth = (cntWidth + amtWidth);

    return Row(
      children: [
        // CASH Header
        Container(
          width: sectionWidth,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'CASH',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: _textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  SizedBox(
                    width: cntWidth,
                    child: Text(
                      'CNT',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 9,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: amtWidth,
                    child: Text(
                      'AMT',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 9,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // CREDIT Header
        Container(
          width: sectionWidth,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'CREDIT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: _textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  SizedBox(
                    width: cntWidth,
                    child: Text(
                      'CNT',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 9,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: amtWidth,
                    child: Text(
                      'AMT',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 9,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // TOTAL Header
        Container(
          width: sectionWidth,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'TOTAL',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: _textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  SizedBox(
                    width: cntWidth,
                    child: Text(
                      'CNT',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 9,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: amtWidth,
                    child: Text(
                      'AMT',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 9,
                        color: _textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModernVerticalView() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Card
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

          // Table Section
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
                child: _buildModernVerticalTable(),
              )
              .animate(delay: 300.ms)
              .fadeIn(duration: 500.ms)
              .slideY(begin: 0.1, duration: 500.ms),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildModernVerticalTable() {
    final double monthColumnWidth = 80.0;
    final double cntColumnWidth = 55.0;
    final double amtColumnWidth = 85.0;
    final double totalDataWidth = (cntColumnWidth + amtColumnWidth) * 3;
    final double totalWidth = monthColumnWidth + totalDataWidth;

    return SizedBox(
      height: 400,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed Month Column
          Container(
            width: monthColumnWidth,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: _borderColor, width: 1)),
            ),
            child: _buildVerticalMonthColumn(monthColumnWidth),
          ),
          // Scrollable Data Columns
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: SizedBox(
                width: totalWidth - monthColumnWidth,
                child: Column(
                  children: [
                    // Header
                    Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: _tableHeaderBg,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(12),
                        ),
                      ),
                      child: _buildVerticalDataHeaders(
                        cntColumnWidth,
                        amtColumnWidth,
                      ),
                    ),
                    // Data Rows
                    Expanded(
                      child: _buildVerticalDataRows(
                        cntColumnWidth,
                        amtColumnWidth,
                      ),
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

  Widget _buildVerticalMonthColumn(double monthColumnWidth) {
    return SizedBox(
      width: monthColumnWidth,
      child: Column(
        children: [
          // Month Header
          Container(
            width: monthColumnWidth,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: _tableHeaderBg,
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
                  color: _textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          // Month Data Rows
          Expanded(
            child: SingleChildScrollView(
              controller: _monthVerticalScrollController,
              child: Column(
                children: financialData.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  final isSummary = data.isSummary;
                  final bool isEvenRow = index % 2 == 0;
                  final Color backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                  return Container(
                    height: 46,
                    width: monthColumnWidth,
                    color: isSummary ? _summaryBackground : backgroundColor,
                    child: Center(
                      child: !isSummary
                          ? GestureDetector(
                              onTap: () =>
                                  _onMonthCellClicked(data.period, data),
                              child: Container(
                                width: double.infinity,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _monthCellBg,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: _primaryColor.withOpacity(0.2),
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
                                  ),
                                ),
                              ),
                            )
                          : Text(
                              data.period,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                color: _summaryText,
                                fontSize: 10,
                              ),
                            ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalDataHeaders(double cntWidth, double amtWidth) {
    final double sectionWidth = cntWidth + amtWidth;

    return Container(
      width: sectionWidth * 3,
      child: Row(
        children: [
          // CASH Header
          Container(
            width: sectionWidth,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            child: Column(
              children: [
                Text(
                  'CASH',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    SizedBox(
                      width: cntWidth - 2,
                      child: Text(
                        'CNT',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 8,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: amtWidth - 2,
                      child: Text(
                        'AMT',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 8,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // CREDIT Header
          Container(
            width: sectionWidth,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            child: Column(
              children: [
                Text(
                  'CREDIT',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    SizedBox(
                      width: cntWidth - 2,
                      child: Text(
                        'CNT',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 8,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: amtWidth - 2,
                      child: Text(
                        'AMT',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 8,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // TOTAL Header
          Container(
            width: sectionWidth,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            child: Column(
              children: [
                Text(
                  'TOTAL',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    SizedBox(
                      width: cntWidth - 2,
                      child: Text(
                        'CNT',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 8,
                          color: _textSecondary,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: amtWidth - 2,
                      child: Text(
                        'AMT',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 8,
                          color: _textSecondary,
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
    );
  }

  Widget _buildVerticalDataRows(double cntWidth, double amtWidth) {
    final double sectionWidth = cntWidth + amtWidth;
    final int itemCount = financialData.length;

    return SizedBox(
      height: itemCount * 46.0,
      child: SingleChildScrollView(
        controller: _dataVerticalScrollController,
        child: Container(
          width: sectionWidth * 3,
          child: Column(
            children: financialData.asMap().entries.map((entry) {
              final index = entry.key;
              final data = entry.value;
              final isSummary = data.isSummary;
              final bool isEvenRow = index % 2 == 0;
              final Color backgroundColor = isEvenRow ? _rowEven : _rowOdd;

              return Container(
                height: 46,
                color: isSummary ? _summaryBackground : backgroundColor,
                child: Row(
                  children: [
                    // CASH CNT
                    SizedBox(
                      width: cntWidth - 2,
                      child: Text(
                        data.cashCount.toString(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    // CASH AMT
                    SizedBox(
                      width: amtWidth - 2,
                      child: Text(
                        data.cashAmount,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    // CREDIT CNT
                    SizedBox(
                      width: cntWidth - 2,
                      child: Text(
                        data.creditCount.toString(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    // CREDIT AMT
                    SizedBox(
                      width: amtWidth - 2,
                      child: Text(
                        data.creditAmount,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    // TOTAL CNT
                    SizedBox(
                      width: cntWidth - 2,
                      child: Text(
                        data.totalCount.toString(),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    // TOTAL AMT
                    SizedBox(
                      width: amtWidth - 2,
                      child: Text(
                        data.totalAmount,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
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

// ====================== DATA MODELS ======================
class FinancialData {
  final String period;
  final String creditAmount;
  final String cashAmount;
  final String totalAmount;
  final double rawCreditAmount;
  final double rawCashAmount;
  final double rawTotalAmount;
  final int cashCount;
  final int creditCount;
  final int totalCount;
  final bool isSummary;

  const FinancialData({
    required this.period,
    required this.creditAmount,
    required this.cashAmount,
    required this.totalAmount,
    this.rawCreditAmount = 0,
    this.rawCashAmount = 0,
    this.rawTotalAmount = 0,
    this.cashCount = 0,
    this.creditCount = 0,
    this.totalCount = 0,
    this.isSummary = false,
  });
}

class DialysisChartData {
  final String month;
  final int monthNumber;
  final int cashCount;
  final double cashAmount;
  final int creditCount;
  final double creditAmount;
  final int totalCount;
  final double totalAmount;

  const DialysisChartData({
    required this.month,
    required this.monthNumber,
    required this.cashCount,
    required this.cashAmount,
    required this.creditCount,
    required this.creditAmount,
    required this.totalCount,
    required this.totalAmount,
  });
}
