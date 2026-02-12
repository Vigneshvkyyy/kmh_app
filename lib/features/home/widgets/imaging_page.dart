// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps, unnecessary_null_comparison

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/home/widgets/imaging_next_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:flutter/services.dart';

class ImagingPage extends StatefulWidget {
  const ImagingPage({super.key});

  @override
  State<ImagingPage> createState() => _ImagingPageState();
}

class _ImagingPageState extends State<ImagingPage>
    with TickerProviderStateMixin {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  String selectedMonth = "";
  String selectedMonthName = "";
  List<ImagingData> imagingData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  bool _apiMessageShown = false;

  // Scroll controllers for synchronized scrolling
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();
  final ScrollController _horizontalHeaderScrollController = ScrollController();
  final ScrollController _horizontalDataScrollController = ScrollController();

  // Temporary variables for filter dialog
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025";
  String _tempSelectedMonth = "";
  String _tempSelectedMonthName = "";

  // Timer for session expiry
  int _countdown = 5;
  Timer? _countdownTimer;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Graph related variables
  late TabController _tabController;
  int _currentTabIndex = 0;
  List<ImagingChartData> _chartData = [];
  List<ImagingChartData> _recentChartData = [];
  List<ImagingChartData> _avgChartData = [];
  List<ImagingChartData> _totChartData = [];
  double _maxChartValue = 100;
  bool _showFullScreenGraph = false;
  late AnimationController _fullScreenAnimationController;
  late Animation<double> _fullScreenAnimation;
  bool _isLoadingGraph = false;
  GlobalKey _chartKey = GlobalKey();

  // AVG values for each modality (to show as dotted lines in respective tabs)
  double _ctAvgAmount = 0;
  double _usgAvgAmount = 0;
  double _mriAvgAmount = 0;
  double _xrayAvgAmount = 0;
  double _othersAvgAmount = 0;
  double _totAvgAmount = 0;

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

  final Map<String, String> branchLocationMap = {"Pallikaranai": "300300"};

  final List<Map<String, String>> months = [
    {"name": "January", "abbr": "Jan", "number": "01"},
    {"name": "February", "abbr": "Feb", "number": "02"},
    {"name": "March", "abbr": "Mar", "number": "03"},
    {"name": "April", "abbr": "Apr", "number": "04"},
    {"name": "May", "abbr": "May", "number": "05"},
    {"name": "June", "abbr": "Jun", "number": "06"},
    {"name": "July", "abbr": "Jul", "number": "07"},
    {"name": "August", "abbr": "Aug", "number": "08"},
    {"name": "September", "abbr": "Sep", "number": "09"},
    {"name": "October", "abbr": "Oct", "number": "10"},
    {"name": "November", "abbr": "Nov", "number": "11"},
    {"name": "December", "abbr": "Dec", "number": "12"},
  ];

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
  final Color _clickableMonth = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _monthCellBg = Colors.deepPurple.withOpacity(0.08);
  final Color _clickableCellColor = Colors.deepPurple.withOpacity(0.08);

  // Graph colors
  final Color _graphLineColor1 = Colors.deepPurple;
  final Color _graphLineColor2 = Colors.deepPurpleAccent;
  final Color _avgLineColor = Colors.deepPurpleAccent;

  String get currentMonth {
    return DateFormat('MM').format(DateTime.now());
  }

  String get currentMonthName {
    return _getMonthAbbreviation(DateFormat('MMMM').format(DateTime.now()));
  }

  String _getMonthAbbreviation(String fullMonthName) {
    try {
      final month = months.firstWhere(
        (m) => m["name"] == fullMonthName,
        orElse: () => {"abbr": fullMonthName.substring(0, 3)},
      );
      return month["abbr"] ?? fullMonthName.substring(0, 3);
    } catch (e) {
      return fullMonthName.substring(0, 3);
    }
  }

  bool _isMounted = false;

  bool _isDayRow(String repDate) {
    return RegExp(r'^\d{1,2}$').hasMatch(repDate);
  }

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    try {
      final currentYear = DateTime.now().year;
      years = List.generate(12, (i) => '${currentYear - i}');

      selectedYear = DateFormat('yyyy').format(DateTime.now());
      selectedMonth = currentMonth;
      selectedMonthName = currentMonthName;

      _tempSelectedLocation = selectedLocation;
      _tempSelectedYear = selectedYear;
      _tempSelectedMonth = selectedMonth;
      _tempSelectedMonthName = selectedMonthName;

      // Now we have 6 tabs: CT, USG, MRI, X-Ray, Others, TOT
      _tabController = TabController(length: 6, vsync: this);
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

      _fadeInController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 800),
      );
      _fadeInAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _fadeInController, curve: Curves.easeIn),
      );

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
        CurvedAnimation(
          parent: _tabAnimationController,
          curve: Curves.easeInOut,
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

      _initConnectivity();
      _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
        _updateConnectionStatus,
      );

      _setupScrollSync();
      _fetchImagingData();
    } catch (e) {
      _handleError('Initialization error: $e');
    }
  }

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
      final isConnected =
          results.isNotEmpty &&
          results.any((result) => result != ConnectivityResult.none);

      if (_isMounted) {
        setState(() {
          _isConnected = isConnected;
        });
      }

      if (!previouslyConnected && _isConnected && _isMounted) {
        setState(() {
          errorMessage = '';
          isLoading = true;
          _isLoadingGraph = true;
        });
        await _fetchImagingData();
      } else if (previouslyConnected && !_isConnected && _isMounted) {
        setState(() {
          errorMessage = 'No internet connection.';
          isLoading = false;
          _isLoadingGraph = false;
        });
      }
    } catch (e) {
      _handleError("Error updating connection status: $e");
    }
  }

  void _setupScrollSync() {
    _dateScrollController.addListener(() {
      if (_dateScrollController.hasClients &&
          _dataScrollController.hasClients &&
          _dateScrollController.offset != _dataScrollController.offset) {
        _dataScrollController.jumpTo(_dateScrollController.offset);
      }
    });

    _dataScrollController.addListener(() {
      if (_dataScrollController.hasClients &&
          _dateScrollController.hasClients &&
          _dataScrollController.offset != _dateScrollController.offset) {
        _dateScrollController.jumpTo(_dataScrollController.offset);
      }
    });

    _horizontalHeaderScrollController.addListener(() {
      if (_horizontalHeaderScrollController.hasClients &&
          _horizontalDataScrollController.hasClients &&
          _horizontalHeaderScrollController.offset !=
              _horizontalDataScrollController.offset) {
        _horizontalDataScrollController.jumpTo(
          _horizontalHeaderScrollController.offset,
        );
      }
    });

    _horizontalDataScrollController.addListener(() {
      if (_horizontalDataScrollController.hasClients &&
          _horizontalHeaderScrollController.hasClients &&
          _horizontalDataScrollController.offset !=
              _horizontalHeaderScrollController.offset) {
        _horizontalHeaderScrollController.jumpTo(
          _horizontalDataScrollController.offset,
        );
      }
    });
  }

  @override
  void dispose() {
    _isMounted = false;
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _dateScrollController.dispose();
    _dataScrollController.dispose();
    _horizontalHeaderScrollController.dispose();
    _horizontalDataScrollController.dispose();
    _tabController.dispose();
    _fadeInController.dispose();
    _graphAnimationController.dispose();
    _tabAnimationController.dispose();
    _fullScreenAnimationController.dispose();
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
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

  Future<int> _getUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final firstId = prefs.getInt('firstId') ?? 0;
      if (firstId != 0) {
        return firstId;
      }

      final String userJsonData = prefs.getString('loginData') ?? "{}";
      final Map<String, dynamic> userData = jsonDecode(userJsonData);

      if (userData.isNotEmpty && userData.containsKey('LoginId')) {
        final loginId = userData['LoginId'];
        if (loginId is int) return loginId;
        if (loginId is String) return int.tryParse(loginId) ?? 0;
      }

      return 0;
    } catch (e) {
      print('Error getting user ID: $e');
      return 0;
    }
  }

  Future<String> _getAuthToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String userJsonData = prefs.getString('loginData') ?? "{}";
      final Map<String, dynamic> userData = jsonDecode(userJsonData);

      if (userData.isNotEmpty && userData.containsKey('UserAuthToken')) {
        return userData['UserAuthToken']?.toString() ?? '';
      }

      return '';
    } catch (e) {
      print('Error getting auth token: $e');
      return '';
    }
  }

  Future<void> _fetchImagingData() async {
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (_isMounted) {
      setState(() {
        _isConnected = currentlyConnected;
        _isLoadingGraph = true;
        _chartKey = GlobalKey();
      });
    }

    if (!_isConnected && _isMounted) {
      setState(() {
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
      final year = selectedYear;
      final month = selectedMonth;
      final locationCode = branchLocationMap[selectedLocation] ?? "300300";

      if (month.isEmpty) {
        throw Exception('Please select a month');
      }

      final userId = await _getUserId();
      final authToken = await _getAuthToken();

      final Map<String, String> queryParams = {
        "mm": month,
        "yy": year,
        "locationid": locationCode,
      };

      final Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService()
          .get(ApiEndpoints.imaging, queryParams: queryParams, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (apiResponse.statusCode == 200) {
        final List<dynamic> responseData = apiResponse.responce is List
            ? apiResponse.responce
            : [];
        final List<ImagingData> parsedData = _parseApiResponse(responseData);

        _safeSetState(() {
          imagingData = parsedData;
          isLoading = false;
          _isLoadingGraph = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          _apiMessageShown = false;
        });

        _prepareChartData();
      } else if (apiResponse.statusCode == 204) {
        _safeSetState(() {
          imagingData = [];
          isLoading = false;
          _isLoadingGraph = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          errorMessage = 'No data available for the selected period.';
        });
      } else if (apiResponse.statusCode == 500) {
        _safeSetState(() {
          imagingData = [];
          isLoading = false;
          _isLoadingGraph = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          errorMessage = 'Server error. Please try again later.';
          _apiMessageShown = false;
        });
      } else {
        final isSessionExpiry =
            apiResponse.statusCode == 401 || apiResponse.statusCode == 403;

        if (isSessionExpiry) {
          final responseBody = apiResponse.responce?.toString() ?? '';
          var errorMessageText = responseBody.toLowerCase();

          if (errorMessageText.contains('invalid application token') ||
              errorMessageText.contains('app token') ||
              errorMessageText.contains('application token')) {
            _safeSetState(() {
              imagingData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _appTokenExpired = true;
              _sessionExpired = false;
              errorMessage =
                  'Application token expired. Please update the app.';
              _apiMessageShown = false;
            });
          } else {
            _safeSetState(() {
              imagingData = [];
              isLoading = false;
              _isLoadingGraph = false;
              _sessionExpired = true;
              _appTokenExpired = false;
              errorMessage =
                  'Your session has ended. Please sign in again to continue using the app.';
              _apiMessageShown = false;
              _countdown = 10;
            });

            _countdownTimer?.cancel();
            _countdownTimer = Timer.periodic(const Duration(seconds: 1), (
              timer,
            ) {
              if (_countdown > 1) {
                if (_isMounted) {
                  setState(() {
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
        } else {
          _safeSetState(() {
            imagingData = [];
            isLoading = false;
            _isLoadingGraph = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage =
                'Error: ${apiResponse.statusCode}. Please try again.';
          });
        }
      }
    } on TimeoutException catch (_) {
      _safeSetState(() {
        isLoading = false;
        _isLoadingGraph = false;
        errorMessage = 'Request timeout. Please check your connection.';
        imagingData = [];
      });
    } on SocketException catch (_) {
      _safeSetState(() {
        _isConnected = false;
        isLoading = false;
        _isLoadingGraph = false;
        errorMessage = 'No internet connection.';
      });
    } catch (e) {
      print('API Error: $e');
      _safeSetState(() {
        isLoading = false;
        _isLoadingGraph = false;
        errorMessage = 'Failed to load data. Please try again.';
        imagingData = [];
      });
    }
  }

  List<ImagingData> _parseApiResponse(List<dynamic> apiData) {
    final List<ImagingData> data = [];

    try {
      for (var item in apiData) {
        try {
          String repDate = '';

          if (item['RepDate'] != null) {
            final String fullDate = item['RepDate'].toString();
            if (fullDate.contains('-')) {
              final parts = fullDate.split('-');
              if (parts.length >= 3) {
                repDate = parts[2];
                if (repDate.contains(' ')) {
                  repDate = repDate.split(' ')[0];
                }
                repDate = int.tryParse(repDate)?.toString() ?? repDate;
              }
            } else {
              repDate = fullDate;
            }
          }

          if (repDate.isEmpty ||
              !RegExp(r'^\d{1,2}$').hasMatch(repDate) ||
              int.tryParse(repDate) == null ||
              int.parse(repDate) < 1 ||
              int.parse(repDate) > 31) {
            continue;
          }

          data.add(
            ImagingData(
              repDate: repDate,
              ctCount: _safeParseCount(item['CTCount']),
              ctAmount: _formatIndianCurrency(_parseAmount(item['CTAmount'])),
              usgCount: _safeParseCount(item['USGCount']),
              usgAmount: _formatIndianCurrency(_parseAmount(item['USGAmount'])),
              mriCount: _safeParseCount(item['MRICount']),
              mriAmount: _formatIndianCurrency(_parseAmount(item['MRIAmount'])),
              xrayCount: _safeParseCount(item['XRayCount']),
              xrayAmount: _formatIndianCurrency(
                _parseAmount(item['XRayAmount']),
              ),
              othersCount: _safeParseCount(item['ImageCount']),
              othersAmount: _formatIndianCurrency(
                _parseAmount(item['ImageAmount']),
              ),
              totalCount: _safeParseCount(item['TotalCount']),
              totalAmount: _formatIndianCurrency(
                _parseAmount(item['TotalAmount']),
              ),
              isSummary: false,
            ),
          );
        } catch (e) {
          continue;
        }
      }

      data.sort((a, b) {
        final aDate = int.tryParse(a.repDate) ?? 0;
        final bDate = int.tryParse(b.repDate) ?? 0;
        return aDate.compareTo(bDate);
      });

      if (data.isNotEmpty) {
        data.addAll(_calculateSummaryRows(data));
      }

      return data;
    } catch (e) {
      print('Error in parseApiResponse: $e');
      return [];
    }
  }

  String _safeParseCount(dynamic count) {
    try {
      if (count == null) return '0';
      if (count is int) return count.toString();
      if (count is String) {
        return int.tryParse(count)?.toString() ?? '0';
      }
      if (count is double) return count.toInt().toString();
      return '0';
    } catch (e) {
      return '0';
    }
  }

  List<ImagingData> _calculateSummaryRows(List<ImagingData> dailyData) {
    try {
      int totalCtCount = 0;
      double totalCtAmount = 0;
      int totalUsgCount = 0;
      double totalUsgAmount = 0;
      int totalMriCount = 0;
      double totalMriAmount = 0;
      int totalXrayCount = 0;
      double totalXrayAmount = 0;
      int totalOthersCount = 0;
      double totalOthersAmount = 0;
      int totalAllCount = 0;
      double totalAllAmount = 0;

      for (var data in dailyData) {
        if (data.isSummary) continue;

        totalCtCount += int.tryParse(data.ctCount) ?? 0;
        totalCtAmount += _parseAmountFromFormatted(data.ctAmount);
        totalUsgCount += int.tryParse(data.usgCount) ?? 0;
        totalUsgAmount += _parseAmountFromFormatted(data.usgAmount);
        totalMriCount += int.tryParse(data.mriCount) ?? 0;
        totalMriAmount += _parseAmountFromFormatted(data.mriAmount);
        totalXrayCount += int.tryParse(data.xrayCount) ?? 0;
        totalXrayAmount += _parseAmountFromFormatted(data.xrayAmount);
        totalOthersCount += int.tryParse(data.othersCount) ?? 0;
        totalOthersAmount += _parseAmountFromFormatted(data.othersAmount);
        totalAllCount += int.tryParse(data.totalCount) ?? 0;
        totalAllAmount += _parseAmountFromFormatted(data.totalAmount);
      }

      final int daysCount = dailyData.where((d) => !d.isSummary).length;

      return [
        ImagingData(
          repDate: "TOT",
          ctCount: totalCtCount.toString(),
          ctAmount: _formatIndianCurrency(totalCtAmount),
          usgCount: totalUsgCount.toString(),
          usgAmount: _formatIndianCurrency(totalUsgAmount),
          mriCount: totalMriCount.toString(),
          mriAmount: _formatIndianCurrency(totalMriAmount),
          xrayCount: totalXrayCount.toString(),
          xrayAmount: _formatIndianCurrency(totalXrayAmount),
          othersCount: totalOthersCount.toString(),
          othersAmount: _formatIndianCurrency(totalOthersAmount),
          totalCount: totalAllCount.toString(),
          totalAmount: _formatIndianCurrency(totalAllAmount),
          isSummary: true,
        ),
        ImagingData(
          repDate: "AVG",
          ctCount: daysCount > 0 ? (totalCtCount ~/ daysCount).toString() : "0",
          ctAmount: _formatIndianCurrency(
            daysCount > 0 ? totalCtAmount / daysCount : 0,
          ),
          usgCount: daysCount > 0
              ? (totalUsgCount ~/ daysCount).toString()
              : "0",
          usgAmount: _formatIndianCurrency(
            daysCount > 0 ? totalUsgAmount / daysCount : 0,
          ),
          mriCount: daysCount > 0
              ? (totalMriCount ~/ daysCount).toString()
              : "0",
          mriAmount: _formatIndianCurrency(
            daysCount > 0 ? totalMriAmount / daysCount : 0,
          ),
          xrayCount: daysCount > 0
              ? (totalXrayCount ~/ daysCount).toString()
              : "0",
          xrayAmount: _formatIndianCurrency(
            daysCount > 0 ? totalXrayAmount / daysCount : 0,
          ),
          othersCount: daysCount > 0
              ? (totalOthersCount ~/ daysCount).toString()
              : "0",
          othersAmount: _formatIndianCurrency(
            daysCount > 0 ? totalOthersAmount / daysCount : 0,
          ),
          totalCount: daysCount > 0
              ? (totalAllCount ~/ daysCount).toString()
              : "0",
          totalAmount: _formatIndianCurrency(
            daysCount > 0 ? totalAllAmount / daysCount : 0,
          ),
          isSummary: true,
        ),
      ];
    } catch (e) {
      print('Error calculating summary rows: $e');
      return [];
    }
  }

  double _parseAmount(dynamic amount) {
    try {
      if (amount == null) return 0.0;
      if (amount is String) {
        return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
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

  double _parseAmountFromFormatted(String formattedAmount) {
    try {
      if (formattedAmount == '-' || formattedAmount.isEmpty) return 0.0;
      final cleanAmount = formattedAmount
          .replaceAll('₹', '')
          .replaceAll(',', '');
      return double.tryParse(cleanAmount) ?? 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  String _formatIndianCurrency(double amount) {
    try {
      if (amount == 0) return '-';

      String amountStr = amount.toStringAsFixed(0);

      bool isNegative = false;
      if (amountStr.startsWith('-')) {
        isNegative = true;
        amountStr = amountStr.substring(1);
      }

      String result = '';
      int len = amountStr.length;

      if (len > 3) {
        result = ',${amountStr.substring(len - 3)}';
        len = len - 3;
      } else {
        result = amountStr;
        len = 0;
      }

      while (len > 0) {
        if (len > 2) {
          result = ',${amountStr.substring(len - 2, len)}$result';
          len = len - 2;
        } else {
          result = amountStr.substring(0, len) + result;
          len = 0;
        }
      }

      if (isNegative) {
        result = '-$result';
      }

      return result;
    } catch (e) {
      return '-';
    }
  }

  // New Indian format for chart axis
  String _formatIndianCurrencyForChart(double amount) {
    try {
      if (amount == 0) return '0';

      // If amount is in thousands, divide by 1000
      if (amount >= 100000) {
        // For lakhs (1,00,000 = 1L)
        double lakhs = amount / 100000;
        if (lakhs >= 1) {
          return '${lakhs.toStringAsFixed(lakhs % 1 == 0 ? 0 : 1)}L';
        } else {
          // For thousands if less than 1 lakh
          double thousands = amount / 1000;
          return '${thousands.toStringAsFixed(thousands % 1 == 0 ? 0 : 1)}K';
        }
      } else if (amount >= 1000) {
        // For thousands
        double thousands = amount / 1000;
        return '${thousands.toStringAsFixed(thousands % 1 == 0 ? 0 : 1)}K';
      } else {
        // For less than 1000
        return amount.toStringAsFixed(0);
      }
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

  void _prepareChartData() {
    try {
      final List<ImagingChartData> chartData = [];
      final List<ImagingChartData> recentChartData = [];
      final List<ImagingChartData> avgChartData = [];

      final dailyData = imagingData.where((data) => !data.isSummary).toList();
      final avgData = imagingData.firstWhere(
        (data) => data.repDate == "AVG",
        orElse: () => ImagingData(
          repDate: "AVG",
          ctCount: "0",
          ctAmount: "-",
          usgCount: "0",
          usgAmount: "-",
          mriCount: "0",
          mriAmount: "-",
          xrayCount: "0",
          xrayAmount: "-",
          othersCount: "0",
          othersAmount: "-",
          totalCount: "0",
          totalAmount: "-",
          isSummary: true,
        ),
      );

      // Calculate AVG values for each modality
      if (avgData.repDate == "AVG") {
        _ctAvgAmount = _parseAmountFromFormatted(avgData.ctAmount);
        _usgAvgAmount = _parseAmountFromFormatted(avgData.usgAmount);
        _mriAvgAmount = _parseAmountFromFormatted(avgData.mriAmount);
        _xrayAvgAmount = _parseAmountFromFormatted(avgData.xrayAmount);
        _othersAvgAmount = _parseAmountFromFormatted(avgData.othersAmount);
        _totAvgAmount = _parseAmountFromFormatted(avgData.totalAmount);
      }

      for (var data in dailyData) {
        int day = int.tryParse(data.repDate) ?? 0;

        if (day > 0) {
          final chartDayData = ImagingChartData(
            day: day,
            ctCount: int.tryParse(data.ctCount) ?? 0,
            ctAmount: _parseAmountFromFormatted(data.ctAmount),
            usgCount: int.tryParse(data.usgCount) ?? 0,
            usgAmount: _parseAmountFromFormatted(data.usgAmount),
            mriCount: int.tryParse(data.mriCount) ?? 0,
            mriAmount: _parseAmountFromFormatted(data.mriAmount),
            xrayCount: int.tryParse(data.xrayCount) ?? 0,
            xrayAmount: _parseAmountFromFormatted(data.xrayAmount),
            othersCount: int.tryParse(data.othersCount) ?? 0,
            othersAmount: _parseAmountFromFormatted(data.othersAmount),
            totalCount: int.tryParse(data.totalCount) ?? 0,
            totalAmount: _parseAmountFromFormatted(data.totalAmount),
          );
          chartData.add(chartDayData);
        }
      }

      chartData.sort((a, b) => a.day.compareTo(b.day));

      final last10Days = chartData.length >= 10
          ? chartData.sublist(chartData.length - 10)
          : chartData;

      // Create AVG chart data (dotted line at average level) for each tab
      if (_currentTabIndex >= 0 && _currentTabIndex <= 5) {
        double avgAmount = 0;
        switch (_currentTabIndex) {
          case 0: // CT
            avgAmount = _ctAvgAmount;
            break;
          case 1: // USG
            avgAmount = _usgAvgAmount;
            break;
          case 2: // MRI
            avgAmount = _mriAvgAmount;
            break;
          case 3: // X-Ray
            avgAmount = _xrayAvgAmount;
            break;
          case 4: // Others
            avgAmount = _othersAvgAmount;
            break;
          case 5: // TOT
            avgAmount = _totAvgAmount;
            break;
        }

        if (avgAmount > 0) {
          for (var dayData in last10Days) {
            avgChartData.add(
              ImagingChartData(
                day: dayData.day,
                ctCount: 0,
                ctAmount: avgAmount,
                usgCount: 0,
                usgAmount: avgAmount,
                mriCount: 0,
                mriAmount: avgAmount,
                xrayCount: 0,
                xrayAmount: avgAmount,
                othersCount: 0,
                othersAmount: avgAmount,
                totalCount: 0,
                totalAmount: avgAmount,
              ),
            );
          }
        }
      }

      double maxCount = 0;
      double maxAmount = 0;
      for (var data in last10Days) {
        final counts = [
          data.ctCount,
          data.usgCount,
          data.mriCount,
          data.xrayCount,
          data.othersCount,
          data.totalCount,
        ];
        final currentMaxCount = counts.reduce((a, b) => a > b ? a : b);
        if (currentMaxCount > maxCount) {
          maxCount = currentMaxCount.toDouble();
        }

        final amounts = [
          data.ctAmount,
          data.usgAmount,
          data.mriAmount,
          data.xrayAmount,
          data.othersAmount,
          data.totalAmount,
        ];
        final currentMaxAmount = amounts.reduce((a, b) => a > b ? a : b);
        if (currentMaxAmount > maxAmount) {
          maxAmount = currentMaxAmount;
        }
      }

      // Also consider AVG values for max
      double currentAvgAmount = 0;
      switch (_currentTabIndex) {
        case 0:
          currentAvgAmount = _ctAvgAmount;
          break;
        case 1:
          currentAvgAmount = _usgAvgAmount;
          break;
        case 2:
          currentAvgAmount = _mriAvgAmount;
          break;
        case 3:
          currentAvgAmount = _xrayAvgAmount;
          break;
        case 4:
          currentAvgAmount = _othersAvgAmount;
          break;
        case 5:
          currentAvgAmount = _totAvgAmount;
          break;
      }
      maxAmount = math.max(maxAmount, currentAvgAmount);

      _maxChartValue = math.max(maxCount, maxAmount * 0.001);

      if (_isMounted) {
        _safeSetState(() {
          _chartData = chartData;
          _recentChartData = last10Days;
          _avgChartData = avgChartData;
          _totChartData = []; // Remove TOT chart data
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
          _recentChartData = [];
          _avgChartData = [];
          _totChartData = [];
          _maxChartValue = 100;
        });
      }
    }
  }

  List<CartesianSeries> _getSelectedChartSeries(List<ImagingChartData> data) {
    final List<CartesianSeries> series = [];

    if (data.isEmpty) return series;

    // Add column series for counts
    series.add(
      ColumnSeries<ImagingChartData, int>(
        name: 'Count',
        dataSource: data,
        xValueMapper: (ImagingChartData data, _) => data.day,
        yValueMapper: (ImagingChartData data, _) {
          return _getSeriesCountValue(data, _currentTabIndex);
        },
        color: _graphLineColor1.withOpacity(0.7),
        width: 0.6,
        spacing: 0.2,
        animationDuration: 1500,
        dataLabelSettings: DataLabelSettings(
          isVisible: data.length <= 15,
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
                  data as ImagingChartData,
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
      LineSeries<ImagingChartData, int>(
        name: 'Amount',
        dataSource: data,
        xValueMapper: (ImagingChartData data, _) => data.day,
        yValueMapper: (ImagingChartData data, _) {
          final amount = _getSeriesAmountValue(data, _currentTabIndex);
          return amount / 1000; // Convert to thousands for display
        },
        color: _graphLineColor2,
        width: 3,
        animationDuration: 1500,
        markerSettings: MarkerSettings(
          isVisible: data.length <= 15,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _graphLineColor2,
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: data.length <= 10,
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
                  data as ImagingChartData,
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
    if (_avgChartData.isNotEmpty && _getCurrentTabAvgAmount() > 0) {
      series.add(
        LineSeries<ImagingChartData, int>(
          name: 'AVG Amount',
          dataSource: _avgChartData,
          xValueMapper: (ImagingChartData data, _) => data.day,
          yValueMapper: (ImagingChartData data, _) =>
              _getCurrentTabAvgAmount() / 1000,
          color: _avgLineColor,
          width: 2,
          dashArray: [5, 5],
          animationDuration: 1500,
        ),
      );
    }

    return series;
  }

  double _getCurrentTabAvgAmount() {
    switch (_currentTabIndex) {
      case 0:
        return _ctAvgAmount;
      case 1:
        return _usgAvgAmount;
      case 2:
        return _mriAvgAmount;
      case 3:
        return _xrayAvgAmount;
      case 4:
        return _othersAvgAmount;
      case 5:
        return _totAvgAmount;
      default:
        return 0;
    }
  }

  String _getSeriesName(int index) {
    switch (index) {
      case 0:
        return 'CT';
      case 1:
        return 'USG';
      case 2:
        return 'MRI';
      case 3:
        return 'X-Ray';
      case 4:
        return 'Others';
      case 5:
        return 'TOT';
      default:
        return 'CT';
    }
  }

  int _getSeriesCountValue(ImagingChartData data, int index) {
    switch (index) {
      case 0:
        return data.ctCount;
      case 1:
        return data.usgCount;
      case 2:
        return data.mriCount;
      case 3:
        return data.xrayCount;
      case 4:
        return data.othersCount;
      case 5:
        return data.totalCount;
      default:
        return data.ctCount;
    }
  }

  double _getSeriesAmountValue(ImagingChartData data, int index) {
    switch (index) {
      case 0:
        return data.ctAmount;
      case 1:
        return data.usgAmount;
      case 2:
        return data.mriAmount;
      case 3:
        return data.xrayAmount;
      case 4:
        return data.othersAmount;
      case 5:
        return data.totalAmount;
      default:
        return data.ctAmount;
    }
  }

  double _calculateYAxisMax(List<ImagingChartData> data) {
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

    // Round up to nearest nice interval for Indian format
    if (maxValue < 10) return 10;
    if (maxValue < 50) return math.max(10, (maxValue / 5).ceil() * 5.0);
    if (maxValue < 100) return math.max(50, (maxValue / 10).ceil() * 10.0);
    if (maxValue < 500) return math.max(100, (maxValue / 50).ceil() * 50.0);
    if (maxValue < 1000) return math.max(500, (maxValue / 100).ceil() * 100.0);

    // For larger values, round to nearest 500 or 1000
    return math.max(1000, (maxValue / 500).ceil() * 500.0);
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
                          _buildTabButton(0, 'CT'),
                          _buildTabButton(1, 'USG'),
                          _buildTabButton(2, 'MRI'),
                          _buildTabButton(3, 'X-Ray'),
                          _buildTabButton(4, 'Others'),
                          _buildTabButton(5, 'TOT'),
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
                          } else if (delta < 0 && _currentTabIndex < 5) {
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
                                  if (_avgChartData.isNotEmpty &&
                                      _getCurrentTabAvgAmount() > 0)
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
                              Row(
                                children: [
                                  // Container(
                                  //   padding: const EdgeInsets.symmetric(
                                  //     horizontal: 8,
                                  //     vertical: 4,
                                  //   ),
                                  //   decoration: BoxDecoration(
                                  //     color: _primaryColor.withOpacity(0.1),
                                  //     borderRadius: BorderRadius.circular(12),
                                  //     border: Border.all(
                                  //       color: _primaryColor.withOpacity(0.2),
                                  //       width: 1,
                                  //     ),
                                  //   ),
                                  //   child: Text(
                                  //     'Last 10 Days',
                                  //     style: GoogleFonts.poppins(
                                  //       fontSize: 10,
                                  //       fontWeight: FontWeight.w600,
                                  //       color: _primaryColor,
                                  //     ),
                                  //   ),
                                  // ),
                                  // const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () {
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
                                      child: Icon(
                                        Icons.fullscreen,
                                        size: 20,
                                        color: _primaryColor,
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
                                    key: _chartKey,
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
                                      interval: _calculateYAxisInterval(
                                        _calculateYAxisMax(_recentChartData),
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
                                    series: _getSelectedChartSeries(
                                      _recentChartData,
                                    ),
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
                          'FINANCIAL YEAR - ${selectedMonthName} $selectedYear',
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
                          _buildFullScreenTabButton(0, 'CT'),
                          _buildFullScreenTabButton(1, 'USG'),
                          _buildFullScreenTabButton(2, 'MRI'),
                          _buildFullScreenTabButton(3, 'X-Ray'),
                          _buildFullScreenTabButton(4, 'Others'),
                          _buildFullScreenTabButton(5, 'TOT'),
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
                              } else if (delta < 0 && _currentTabIndex < 5) {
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
                                  if (_avgChartData.isNotEmpty &&
                                      _getCurrentTabAvgAmount() > 0)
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

  void _showFilterDialog(BuildContext context) {
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;
    _tempSelectedMonth = selectedMonth;
    _tempSelectedMonthName = selectedMonthName;

    List<GlobalKey<ImprovedDropdownState>> dropdownKeys = [
      GlobalKey<ImprovedDropdownState>(),
      GlobalKey<ImprovedDropdownState>(),
      GlobalKey<ImprovedDropdownState>(),
    ];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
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
                            key: dropdownKeys[2],
                            selectedValue: _tempSelectedMonth.isEmpty
                                ? null
                                : _getMonthAbbreviationFromNumber(
                                    _tempSelectedMonth,
                                  ),
                            items: months
                                .map((month) => month["abbr"]!)
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                final selectedMonthData = months.firstWhere(
                                  (month) => month["abbr"] == value,
                                  orElse: () => {"abbr": "", "number": ""},
                                );
                                setDialogState(() {
                                  _tempSelectedMonth =
                                      selectedMonthData["number"]!;
                                  _tempSelectedMonthName =
                                      selectedMonthData["abbr"]!;
                                });
                              }
                            },
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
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
                            selectedValue: _tempSelectedYear,
                            items: years,
                            onChanged: (value) =>
                                setDialogState(() => _tempSelectedYear = value),
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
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
                            key: dropdownKeys[0],
                            selectedValue: _tempSelectedLocation,
                            items: branchLocationMap.keys.toList(),
                            onChanged: (value) => setDialogState(
                              () => _tempSelectedLocation = value,
                            ),
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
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
                                if (_tempSelectedMonth.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Please select a month'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                  return;
                                }

                                _safeSetState(() {
                                  selectedLocation = _tempSelectedLocation;
                                  selectedYear = _tempSelectedYear;
                                  selectedMonth = _tempSelectedMonth;
                                  selectedMonthName = _tempSelectedMonthName;
                                  _isLoadingGraph = true;
                                  _chartKey = GlobalKey();
                                });

                                Navigator.of(context).pop();
                                _fetchImagingData();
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

  String _getMonthAbbreviationFromNumber(String monthNumber) {
    try {
      final month = months.firstWhere(
        (m) => m["number"] == monthNumber,
        orElse: () => {"abbr": monthNumber},
      );
      return month["abbr"] ?? monthNumber;
    } catch (e) {
      return monthNumber;
    }
  }

  void _onModalityTap(String modality, String date, BuildContext context) {
    print('Tapped on $modality for date $date');

    try {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ImagingListScreen(
            selectedDay: date,
            selectedLocation: selectedLocation,
            selectedCategory: modality,
            selectedYear: selectedYear,
            selectedMonth: selectedMonth,
            monthName: selectedMonthName,
          ),
        ),
      );
    } catch (e) {
      print('Error navigating to details: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening details: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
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
            'Imaging Statistics',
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
            Container(
              margin: const EdgeInsets.only(right: 8),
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
              : imagingData.isEmpty
              ? _buildEmptyState()
              : isHorizontalView
              ? _buildHorizontalView()
              : _buildModernVerticalView(),
        ),
      ),
    );
  }

  Widget _buildAppTokenExpiredUI() {
    return TokenExpiredScreen(
      message:
          'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
      title: 'App Update Required',
    );
  }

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
                    onPressed: _fetchImagingData,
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
              onPressed: _fetchImagingData,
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
            'No imaging data available',
            style: GoogleFonts.poppins(color: _textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            'for ${_getMonthAbbreviationFromNumber(selectedMonth)} $selectedYear',
            style: GoogleFonts.poppins(color: _textTertiary, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _fetchImagingData,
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
                  Text(
                    '$selectedMonthName - $selectedYear',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _headerTextColor,
                    ),
                  ),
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
                          Text(
                            selectedLocation,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 18,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                '*MHC investigations excluded',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.red.shade900,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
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
    final double dateColumnWidth = 90.0;
    final double modalityColumnWidth = 160.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: dateColumnWidth,
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: _borderColor, width: 1)),
          ),
          child: _buildHorizontalDateColumn(dateColumnWidth),
        ),
        Expanded(
          child: Column(
            children: [
              Container(
                height: 60,
                decoration: BoxDecoration(
                  color: _tableHeaderBg,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(8),
                  ),
                ),
                child: SingleChildScrollView(
                  controller: _horizontalHeaderScrollController,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: modalityColumnWidth * 6,
                    child: _buildHorizontalModalityHeaders(modalityColumnWidth),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _dataScrollController,
                  child: SingleChildScrollView(
                    controller: _horizontalDataScrollController,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: modalityColumnWidth * 6,
                      child: _buildHorizontalModalityContent(
                        modalityColumnWidth,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalDateColumn(double dateColumnWidth) {
    return Column(
      children: [
        Container(
          height: 60,
          width: dateColumnWidth,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: _tableHeaderBg,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(8)),
          ),
          child: Center(
            child: Text(
              'DATE',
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
          child: SingleChildScrollView(
            controller: _dateScrollController,
            child: Column(
              children: imagingData.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final isSummaryRow = data.isSummary;
                final bool isEvenRow = index % 2 == 0;
                final backgroundColor = isEvenRow ? _rowEven : _rowOdd;
                final textColor = isSummaryRow
                    ? _summaryText
                    : (_isDayRow(data.repDate) ? _textPrimary : _textPrimary);

                return Container(
                  height: 50,
                  width: dateColumnWidth,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSummaryRow ? _summaryBackground : backgroundColor,
                    border: Border(
                      bottom: BorderSide(color: _borderColor, width: 0.5),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      data.repDate,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        color: textColor,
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
    );
  }

  Widget _buildHorizontalModalityHeaders(double modalityColumnWidth) {
    return Row(
      children: [
        _buildHorizontalModalityHeader('CT', modalityColumnWidth),
        _buildHorizontalModalityHeader('USG', modalityColumnWidth),
        _buildHorizontalModalityHeader('MRI', modalityColumnWidth),
        _buildHorizontalModalityHeader('X-RAY', modalityColumnWidth),
        _buildHorizontalModalityHeader('OTHERS', modalityColumnWidth),
        Container(
          width: modalityColumnWidth,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'TOTAL',
                textAlign: TextAlign.center,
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
                  Text(
                    'CNT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 9,
                      color: _textSecondary,
                    ),
                  ),
                  Text(
                    'AMT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 9,
                      color: _textSecondary,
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

  Widget _buildHorizontalModalityHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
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
              Text(
                'CNT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 9,
                  color: _textSecondary,
                ),
              ),
              Text(
                'AMT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 9,
                  color: _textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalModalityContent(double modalityColumnWidth) {
    return Column(
      children: imagingData.asMap().entries.map((entry) {
        final index = entry.key;
        final data = entry.value;
        final isSummaryRow = data.isSummary;
        final bool isEvenRow = index % 2 == 0;
        final backgroundColor = isEvenRow ? _rowEven : _rowOdd;
        final bool isClickable =
            !isSummaryRow && data.repDate != "TOT" && data.repDate != "AVG";
        final cellTextColor = isSummaryRow
            ? _summaryText
            : (_isDayRow(data.repDate) ? _textPrimary : _textPrimary);

        return Container(
          height: 50,
          decoration: BoxDecoration(
            color: isSummaryRow ? _summaryBackground : backgroundColor,
            border: Border(bottom: BorderSide(color: _borderColor, width: 0.5)),
          ),
          child: Row(
            children: [
              _buildHorizontalModalityCell(
                data.ctCount,
                data.ctAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('CT', data.repDate, context)
                    : null,
                cellTextColor,
              ),
              _buildHorizontalModalityCell(
                data.usgCount,
                data.usgAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('USG', data.repDate, context)
                    : null,
                cellTextColor,
              ),
              _buildHorizontalModalityCell(
                data.mriCount,
                data.mriAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('MRI', data.repDate, context)
                    : null,
                cellTextColor,
              ),
              _buildHorizontalModalityCell(
                data.xrayCount,
                data.xrayAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('X-Ray', data.repDate, context)
                    : null,
                cellTextColor,
              ),
              _buildHorizontalModalityCell(
                data.othersCount,
                data.othersAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('OTHERS', data.repDate, context)
                    : null,
                cellTextColor,
              ),
              _buildHorizontalModalityCell(
                data.totalCount,
                data.totalAmount,
                modalityColumnWidth,
                isSummaryRow,
                null,
                cellTextColor,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHorizontalModalityCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    VoidCallback? onTap,
    Color textColor,
  ) {
    final isClickable = onTap != null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            GestureDetector(
              onTap: onTap,
              child: Container(
                width: width * 0.4,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isClickable ? _clickableCellColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  count,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                    color: isSummary ? _summaryText : textColor,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
            Container(
              width: width * 0.6,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                amount,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                  color: isSummary ? _summaryText : textColor,
                  fontSize: 10,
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
                    Text(
                      '$selectedMonthName - $selectedYear',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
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
          _buildGraphSection()
              .animate(delay: 200.ms)
              .fadeIn(duration: 400.ms)
              .slideY(begin: 0.1, duration: 400.ms),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
            child: Text(
              '*MHC investigations excluded',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.red.shade900,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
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
                child: ImagingStyleTable(
                  imagingData: imagingData,
                  selectedYear: selectedYear,
                  selectedLocation: selectedLocation,
                  currentMonthName: selectedMonthName,
                  isHorizontalView: false,
                  dateScrollController: _dateScrollController,
                  dataScrollController: _dataScrollController,
                  onModalityTap: _onModalityTap,
                  primaryColor: _primaryColor,
                  borderColor: _borderColor,
                  rowBackgroundEven: _rowEven,
                  rowBackgroundOdd: _rowOdd,
                  summaryBackgroundColor: _summaryBackground,
                  tableHeaderBackground: _tableHeaderBg,
                  clickableCellColor: _clickableCellColor,
                  summaryText: _summaryText,
                  textPrimary: _textPrimary,
                  textSecondary: _textSecondary,
                ),
              )
              .animate(delay: 300.ms)
              .fadeIn(duration: 500.ms)
              .slideY(begin: 0.1, duration: 500.ms),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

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

class ImagingStyleTable extends StatelessWidget {
  final List<ImagingData> imagingData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final ScrollController dateScrollController;
  final ScrollController dataScrollController;
  final Function(String, String, BuildContext)? onModalityTap;
  final Color primaryColor;
  final Color borderColor;
  final Color rowBackgroundEven;
  final Color rowBackgroundOdd;
  final Color summaryBackgroundColor;
  final Color tableHeaderBackground;
  final Color clickableCellColor;
  final Color summaryText;
  final Color textPrimary;
  final Color textSecondary;

  const ImagingStyleTable({
    super.key,
    required this.imagingData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.dateScrollController,
    required this.dataScrollController,
    this.onModalityTap,
    this.primaryColor = Colors.deepPurple,
    this.borderColor = Colors.grey,
    this.rowBackgroundEven = Colors.white,
    this.rowBackgroundOdd = Colors.grey,
    this.summaryBackgroundColor = Colors.blue,
    this.tableHeaderBackground = Colors.grey,
    this.clickableCellColor = Colors.deepPurple,
    this.summaryText = Colors.deepPurple,
    this.textPrimary = Colors.black87,
    this.textSecondary = Colors.grey,
  });

  bool _isDayRow(String repDate) {
    return RegExp(r'^\d{1,2}$').hasMatch(repDate);
  }

  @override
  Widget build(BuildContext context) {
    final double dateColumnWidth = 80.0;
    final double modalityColumnWidth = 140.0;
    final double tableHeight = imagingData.length * 46.0 + 52.0;

    return SizedBox(
      height: tableHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: borderColor, width: 1)),
            ),
            child: _buildDateColumn(dateColumnWidth),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: SizedBox(
                width: modalityColumnWidth * 6,
                child: Column(
                  children: [
                    Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: tableHeaderBackground,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(12),
                        ),
                      ),
                      child: _buildModalityHeaders(modalityColumnWidth),
                    ),
                    _buildModalityDataRows(modalityColumnWidth, context),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateColumn(double dateColumnWidth) {
    return SizedBox(
      width: dateColumnWidth,
      child: Column(
        children: [
          Container(
            width: dateColumnWidth,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
              ),
            ),
            child: Center(
              child: Text(
                'Date',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          SizedBox(
            height: imagingData.length * 46.0,
            child: SingleChildScrollView(
              controller: dateScrollController,
              child: Column(
                children: imagingData.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  final isSummary = data.isSummary;
                  final bool isEvenRow = index % 2 == 0;
                  final Color backgroundColor = isEvenRow
                      ? rowBackgroundEven
                      : rowBackgroundOdd;
                  final Color textColor = isSummary
                      ? summaryText
                      : (_isDayRow(data.repDate) ? textPrimary : textPrimary);

                  return Container(
                    height: 46,
                    width: dateColumnWidth,
                    color: isSummary ? summaryBackgroundColor : backgroundColor,
                    child: Center(
                      child: Text(
                        data.repDate,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                          color: textColor,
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

  Widget _buildModalityHeaders(double modalityColumnWidth) {
    return Row(
      children: [
        _buildModalityHeader('CT', modalityColumnWidth),
        _buildModalityHeader('USG', modalityColumnWidth),
        _buildModalityHeader('MRI', modalityColumnWidth),
        _buildModalityHeader('X-Ray', modalityColumnWidth),
        _buildModalityHeader('OTHERS', modalityColumnWidth),
        Container(
          width: modalityColumnWidth,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'TOT',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text(
                    'CNT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 9,
                      color: textSecondary,
                    ),
                  ),
                  Text(
                    'AMT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 9,
                      color: textSecondary,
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

  Widget _buildModalityHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              fontSize: 11,
              color: textPrimary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Text(
                'CNT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 9,
                  color: textSecondary,
                ),
              ),
              Text(
                'AMT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 9,
                  color: textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModalityDataRows(
    double modalityColumnWidth,
    BuildContext context,
  ) {
    return SizedBox(
      height: imagingData.length * 46.0,
      child: SingleChildScrollView(
        controller: dataScrollController,
        child: Column(
          children: imagingData.asMap().entries.map((entry) {
            final index = entry.key;
            final data = entry.value;
            final isSummary = data.isSummary;
            final bool isEvenRow = index % 2 == 0;
            final Color backgroundColor = isEvenRow
                ? rowBackgroundEven
                : rowBackgroundOdd;
            final bool isClickable =
                !isSummary && data.repDate != "TOT" && data.repDate != "AVG";
            final Color cellTextColor = isSummary
                ? summaryText
                : (_isDayRow(data.repDate) ? textPrimary : textPrimary);

            return Container(
              height: 46,
              color: isSummary ? summaryBackgroundColor : backgroundColor,
              child: Row(
                children: [
                  _buildModalityDataCell(
                    data.ctCount,
                    data.ctAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () => onModalityTap?.call('CT', data.repDate, context)
                        : null,
                    cellTextColor,
                  ),
                  _buildModalityDataCell(
                    data.usgCount,
                    data.usgAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () =>
                              onModalityTap?.call('USG', data.repDate, context)
                        : null,
                    cellTextColor,
                  ),
                  _buildModalityDataCell(
                    data.mriCount,
                    data.mriAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () =>
                              onModalityTap?.call('MRI', data.repDate, context)
                        : null,
                    cellTextColor,
                  ),
                  _buildModalityDataCell(
                    data.xrayCount,
                    data.xrayAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () => onModalityTap?.call(
                            'X-Ray',
                            data.repDate,
                            context,
                          )
                        : null,
                    cellTextColor,
                  ),
                  _buildModalityDataCell(
                    data.othersCount,
                    data.othersAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () => onModalityTap?.call(
                            'OTHERS',
                            data.repDate,
                            context,
                          )
                        : null,
                    cellTextColor,
                  ),
                  _buildModalityDataCell(
                    data.totalCount,
                    data.totalAmount,
                    modalityColumnWidth,
                    isSummary,
                    null,
                    cellTextColor,
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildModalityDataCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    VoidCallback? onTap,
    Color textColor,
  ) {
    final isClickable = onTap != null;

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: borderColor, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: width * 0.4,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: isClickable ? clickableCellColor : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                count,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 10,
                  color: isSummary ? summaryText : textColor,
                ),
              ),
            ),
          ),
          Container(
            width: width * 0.6,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              amount,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                fontSize: 10,
                color: isSummary ? summaryText : textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ImagingData {
  final String repDate;
  final String ctCount;
  final String ctAmount;
  final String usgCount;
  final String usgAmount;
  final String mriCount;
  final String mriAmount;
  final String xrayCount;
  final String xrayAmount;
  final String othersCount;
  final String othersAmount;
  final String totalCount;
  final String totalAmount;
  final bool isSummary;

  const ImagingData({
    required this.repDate,
    required this.ctCount,
    required this.ctAmount,
    required this.usgCount,
    required this.usgAmount,
    required this.mriCount,
    required this.mriAmount,
    required this.xrayCount,
    required this.xrayAmount,
    required this.othersCount,
    required this.othersAmount,
    required this.totalCount,
    required this.totalAmount,
    this.isSummary = false,
  });
}

class ImagingChartData {
  final int day;
  final int ctCount;
  final double ctAmount;
  final int usgCount;
  final double usgAmount;
  final int mriCount;
  final double mriAmount;
  final int xrayCount;
  final double xrayAmount;
  final int othersCount;
  final double othersAmount;
  final int totalCount;
  final double totalAmount;

  const ImagingChartData({
    required this.day,
    required this.ctCount,
    required this.ctAmount,
    required this.usgCount,
    required this.usgAmount,
    required this.mriCount,
    required this.mriAmount,
    required this.xrayCount,
    required this.xrayAmount,
    required this.othersCount,
    required this.othersAmount,
    required this.totalCount,
    required this.totalAmount,
  });
}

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
