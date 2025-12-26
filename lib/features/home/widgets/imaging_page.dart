// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps, unnecessary_null_comparison

import 'dart:async';
import 'dart:convert';
import 'dart:io';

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

class ImagingPage extends StatefulWidget {
  const ImagingPage({super.key});

  @override
  State<ImagingPage> createState() => _ImagingPageState();
}

class _ImagingPageState extends State<ImagingPage> {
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

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    // "Medavakkam": "500500",
  };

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

  // Updated Color Scheme from DialysisPage - Professional & Minimal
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
  final Color _clickableCellColor = Colors.deepPurple.withOpacity(
    0.08,
  ); // Changed from yellow to deep purple

  String get currentMonth {
    return DateFormat('MM').format(DateTime.now());
  }

  String get currentMonthName {
    return _getMonthAbbreviation(DateFormat('MMMM').format(DateTime.now()));
  }

  // Helper method to get month abbreviation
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

  // Add this to track if the widget is mounted
  bool _isMounted = false;

  // --------------------
  // Helper to detect day rows like "1", "2" ... "31"
  bool _isDayRow(String repDate) {
    return RegExp(r'^\d{1,2}$').hasMatch(repDate);
  }

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    try {
      // Generate years from current year down to 2014
      final currentYear = DateTime.now().year;
      years = List.generate(12, (i) => '${currentYear - i}');

      selectedYear = DateFormat('yyyy').format(DateTime.now());
      selectedMonth = currentMonth;
      selectedMonthName = currentMonthName;

      // Initialize temp variables
      _tempSelectedLocation = selectedLocation;
      _tempSelectedYear = selectedYear;
      _tempSelectedMonth = selectedMonth;
      _tempSelectedMonthName = selectedMonthName;

      // Initialize connectivity check
      _initConnectivity();

      // Listen to connectivity changes
      _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
        _updateConnectionStatus,
      );

      _setupScrollSync();
      _fetchImagingData();
    } catch (e) {
      _handleError('Initialization error: $e');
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
        setState(() {
          _isConnected = isConnected;
        });
      }

      // If we just regained connectivity, fetch data immediately
      if (!previouslyConnected && _isConnected && _isMounted) {
        setState(() {
          errorMessage = ''; // Clear error message
          isLoading = true; // Show loading
        });
        await _fetchImagingData();
      }
      // If we lost connectivity, show error message
      else if (previouslyConnected && !_isConnected && _isMounted) {
        setState(() {
          errorMessage = 'No internet connection.';
          isLoading = false;
        });
      }
    } catch (e) {
      _handleError("Error updating connection status: $e");
    }
  }

  void _setupScrollSync() {
    // Sync vertical scrolling between date and data columns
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

    // Sync horizontal scrolling between header and data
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
    super.dispose();
  }

  // Safe setState method to prevent calling setState after dispose
  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  void _handleError(String error) {
    if (_isMounted) {
      setState(() {
        isLoading = false;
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

  // Safe method to get user ID from shared preferences
  Future<int> _getUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // First try to get from firstId
      final firstId = prefs.getInt('firstId') ?? 0;
      if (firstId != 0) {
        return firstId;
      }

      // Then try from loginData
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

  // Safe method to get auth token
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

  // Real API method for Imaging Statistics
  Future<void> _fetchImagingData() async {
    // First, check the current connectivity status
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    // Update our connection state with mounted check
    if (_isMounted) {
      setState(() {
        _isConnected = currentlyConnected;
      });
    }

    // Don't try to fetch data if there's no internet connection
    if (!_isConnected && _isMounted) {
      setState(() {
        isLoading = false;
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

      print("Fetching imaging data with params: $queryParams");

      final apiResponse = await ApiService()
          .get(ApiEndpoints.imaging, queryParams: queryParams, headers: headers)
          .timeout(const Duration(seconds: 30));

      print("API Response Status: ${apiResponse.statusCode}");

      if (apiResponse.statusCode == 200) {
        final List<dynamic> responseData = apiResponse.responce is List
            ? apiResponse.responce
            : [];

        print("Parsed response length: ${responseData.length}");

        final List<ImagingData> parsedData = _parseApiResponse(responseData);

        _safeSetState(() {
          imagingData = parsedData;
          isLoading = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          _apiMessageShown = false;
        });

        print("Final imaging data length: ${imagingData.length}");
      } else if (apiResponse.statusCode == 204) {
        _safeSetState(() {
          imagingData = [];
          isLoading = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          errorMessage = 'No data available for the selected period.';
        });
      } else if (apiResponse.statusCode == 500) {
        // Handle server error (500)
        _safeSetState(() {
          imagingData = [];
          isLoading = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          errorMessage = 'Server error. Please try again later.';
          _apiMessageShown = false;
        });
      } else {
        // For 401/403 status codes, check the error message to distinguish between token types
        final isSessionExpiry =
            apiResponse.statusCode == 401 || apiResponse.statusCode == 403;

        if (isSessionExpiry) {
          final responseBody = apiResponse.responce?.toString() ?? '';
          var errorMessageText = responseBody.toLowerCase();

          // Check if it's app token expiration
          if (errorMessageText.contains('invalid application token') ||
              errorMessageText.contains('app token') ||
              errorMessageText.contains('application token')) {
            _safeSetState(() {
              imagingData = [];
              isLoading = false;
              _appTokenExpired = true;
              _sessionExpired = false;
              errorMessage =
                  'Application token expired. Please update the app.';
              _apiMessageShown = false;
            });
          } else {
            // User token expiration
            _safeSetState(() {
              imagingData = [];
              isLoading = false;
              _sessionExpired = true;
              _appTokenExpired = false;
              errorMessage =
                  'Your session has ended. Please sign in again to continue using the app.';
              _apiMessageShown = false;
              _countdown = 10;
            });

            // Start countdown timer for session expiry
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
                  // Navigate to login page
                  _navigateToLogin();
                }
              }
            });
          }
        } else {
          // For other errors (400, 404, etc.)
          _safeSetState(() {
            imagingData = [];
            isLoading = false;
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
        errorMessage = 'Request timeout. Please check your connection.';
        imagingData = [];
      });
    } on SocketException catch (_) {
      _safeSetState(() {
        _isConnected = false;
        isLoading = false;
        errorMessage = 'No internet connection.';
      });
    } catch (e) {
      print('API Error: $e');
      _safeSetState(() {
        isLoading = false;
        errorMessage = 'Failed to load data. Please try again.';
        imagingData = [];
      });
    }
  }

  List<ImagingData> _parseApiResponse(List<dynamic> apiData) {
    final List<ImagingData> data = [];
    print("Parsing API data, items count: ${apiData.length}");

    try {
      for (var item in apiData) {
        try {
          // Parse the date - handle both "RepDate" format and extract day
          String repDate = '';

          if (item['RepDate'] != null) {
            final String fullDate = item['RepDate'].toString();
            // Extract just the day part from "2025-11-01"
            if (fullDate.contains('-')) {
              final parts = fullDate.split('-');
              if (parts.length >= 3) {
                repDate = parts[2]; // Get the day part
                // Remove any time part if present
                if (repDate.contains(' ')) {
                  repDate = repDate.split(' ')[0];
                }
                // Remove leading zeros
                repDate = int.tryParse(repDate)?.toString() ?? repDate;
              }
            } else {
              repDate = fullDate;
            }
          }

          // Skip if we couldn't parse a valid day (1-31)
          if (repDate.isEmpty ||
              !RegExp(r'^\d{1,2}$').hasMatch(repDate) ||
              int.tryParse(repDate) == null ||
              int.parse(repDate) < 1 ||
              int.parse(repDate) > 31) {
            print("Skipping item with invalid date: ${item['RepDate']}");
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

          print("Added data for date: $repDate");
        } catch (e) {
          print('Error parsing item: $e, item: $item');
          continue;
        }
      }

      // Sort by date (numerically)
      data.sort((a, b) {
        final aDate = int.tryParse(a.repDate) ?? 0;
        final bDate = int.tryParse(b.repDate) ?? 0;
        return aDate.compareTo(bDate);
      });

      // Add summary rows if we have data
      if (data.isNotEmpty) {
        data.addAll(_calculateSummaryRows(data));
      }

      print("Final parsed data count: ${data.length}");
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
        if (data.isSummary) continue; // Skip existing summary rows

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
        // Total row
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
        // Average row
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

      // Convert to string and split into integer and decimal parts
      String amountStr = amount.toStringAsFixed(0);

      // Handle negative numbers
      bool isNegative = false;
      if (amountStr.startsWith('-')) {
        isNegative = true;
        amountStr = amountStr.substring(1);
      }

      // Indian numbering system: 4,65,837 format
      String result = '';
      int len = amountStr.length;

      // Process last 3 digits
      if (len > 3) {
        result = ',${amountStr.substring(len - 3)}';
        len = len - 3;
      } else {
        result = amountStr;
        len = 0;
      }

      // Process remaining digits in pairs of 2
      while (len > 0) {
        if (len > 2) {
          result = ',${amountStr.substring(len - 2, len)}$result';
          len = len - 2;
        } else {
          result = amountStr.substring(0, len) + result;
          len = 0;
        }
      }

      // Add negative sign if needed
      if (isNegative) {
        result = '-$result';
      }

      return result;
    } catch (e) {
      return '-';
    }
  }

  void _showFilterDialog(BuildContext context) {
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;
    _tempSelectedMonth = selectedMonth;
    _tempSelectedMonthName = selectedMonthName;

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

                      // Location Selection
                    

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

  // Helper method to get month abbreviation from month number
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

  // Handle modality cell tap with proper arguments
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildReLoginImage(),
            const SizedBox(height: 12),
            Text(
              "Your session has ended. Please sign in again to continue using the app.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 20),
            RichText(
              text: TextSpan(
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
                children: [
                  const TextSpan(
                    text: "Automatically redirecting to login page in ",
                  ),
                  TextSpan(
                    text: "$_countdown seconds..",
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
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
            _buildNoInternetImage(),
            const SizedBox(height: 12),
            Text(
              "No internet connection",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Please check your connection and try again",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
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
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 2,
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
                const CircularProgressIndicator(
                  color: Colors.deepPurple,
                  strokeWidth: 3,
                ),
                const SizedBox(height: 16),
                Text(
                  'Loading..',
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
              'No imaging data available for selected period',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchImagingData,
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

  Widget _buildHorizontalView() {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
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
                  // Clickable Location Button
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

            // Note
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

            // Table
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
    final double totalWidth = dateColumnWidth + (modalityColumnWidth * 6);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Date Column
        Container(
          width: dateColumnWidth,
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: _borderColor, width: 1)),
          ),
          child: _buildHorizontalDateColumn(dateColumnWidth),
        ),
        // Scrollable Modality Columns
        Expanded(
          child: Column(
            children: [
              // Fixed Header Row with horizontal scrolling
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
                    width: totalWidth - dateColumnWidth,
                    child: _buildHorizontalModalityHeaders(modalityColumnWidth),
                  ),
                ),
              ),
              // Scrollable Data Rows
              Expanded(
                child: SingleChildScrollView(
                  controller: _dataScrollController,
                  child: SingleChildScrollView(
                    controller: _horizontalDataScrollController,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: totalWidth - dateColumnWidth,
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
        // Date Header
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
        // Date Data Rows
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

                // Determine text color: day rows -> black, summary rows -> primary color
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
        // CT Header
        _buildHorizontalModalityHeader('CT', modalityColumnWidth),
        // USG Header
        _buildHorizontalModalityHeader('USG', modalityColumnWidth),
        // MRI Header
        _buildHorizontalModalityHeader('MRI', modalityColumnWidth),
        // X-Ray Header
        _buildHorizontalModalityHeader('X-RAY', modalityColumnWidth),
        // Others Header
        _buildHorizontalModalityHeader('OTHERS', modalityColumnWidth),
        // Total Header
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

        // determine text color for this row's cells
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
              // CT Data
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
              // USG Data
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
              // MRI Data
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
              // X-Ray Data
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
              // Others Data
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
              // Total Data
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
            // CNT column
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
            // AMT column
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
    return Column(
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
              Text(
                '$selectedMonthName - $selectedYear',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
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
        ),
        const SizedBox(height: 8),
        // Note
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
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            decoration: BoxDecoration(
              color: _backgroundColor,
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
          ),
        ),
      ],
    );
  }

  // Image methods
  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg"),
    );
  }

  Widget _buildNoInternetImage() {
    return Center(
      child: SizedBox(
        child: Image.asset(
          "assets/images/no-internet.jpg",
          height: 200,
          width: 200,
          fit: BoxFit.contain,
        ),
      ),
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

  // local helper: detect day rows like "1", "2", ...
  bool _isDayRow(String repDate) {
    return RegExp(r'^\d{1,2}$').hasMatch(repDate);
  }

  @override
  Widget build(BuildContext context) {
    final double dateColumnWidth = 80.0;
    final double modalityColumnWidth = 140.0;
    final double totalWidth = dateColumnWidth + (modalityColumnWidth * 6);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Date Column
        Container(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: borderColor, width: 1)),
          ),
          child: _buildDateColumn(dateColumnWidth),
        ),
        // Scrollable Modality Columns
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: totalWidth - dateColumnWidth,
              child: Column(
                children: [
                  // Header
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
                  // Data Rows
                  _buildModalityDataRows(modalityColumnWidth, context),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDateColumn(double dateColumnWidth) {
    return SizedBox(
      width: dateColumnWidth,
      child: Column(
        children: [
          // Date Header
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
          // Date Data Rows
          Expanded(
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
    return Expanded(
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
          // CNT column - clickable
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
          // AMT column - not clickable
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

// ====================== ANIMATED FANCY DROPDOWN ======================
class AnimatedFancyDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final Function(String) onChanged;
  final String? errorText;
  final bool isExpanded;
  final VoidCallback onExpand;
  final List<GlobalKey<_AnimatedFancyDropdownState>> otherDropdownKeys;
  final double maxDropdownHeight;

  const AnimatedFancyDropdown({
    super.key,
    required this.selectedValue,
    required this.items,
    required this.onChanged,
    required this.isExpanded,
    required this.onExpand,
    this.errorText,
    this.otherDropdownKeys = const [],
    this.maxDropdownHeight = 150,
  });

  @override
  State<AnimatedFancyDropdown> createState() => _AnimatedFancyDropdownState();
}

class _AnimatedFancyDropdownState extends State<AnimatedFancyDropdown>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _expandAnimation;
  late Animation<double> _opacityAnimation;

  String? _selected;
  bool _isExpanded = false;
  OverlayEntry? _overlayEntry;
  final LayerLink _layerLink = LayerLink();

  @override
  void initState() {
    super.initState();
    _selected = widget.selectedValue;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );

    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.3, 1.0, curve: Curves.easeIn),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedFancyDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedValue != oldWidget.selectedValue) {
      _selected = widget.selectedValue;
    }
  }

  void _handleTap() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _showOverlay();
        _controller.forward();
        widget.onExpand();
        for (var key in widget.otherDropdownKeys) {
          key.currentState?.collapse();
        }
      } else {
        _removeOverlay();
        _controller.reverse();
      }
    });
  }

  void _showOverlay() {
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    _overlayEntry = OverlayEntry(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => collapse(),
        child: Container(
          color: Colors.transparent,
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: CompositedTransformFollower(
                  link: _layerLink,
                  showWhenUnlinked: false,
                  offset: Offset(0, size.height + 3),
                  child: Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(12),
                    child: _buildDropdownItems(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    overlay.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void collapse() {
    if (_isExpanded) {
      setState(() {
        _isExpanded = false;
        _removeOverlay();
        _controller.reverse();
      });
    }
  }

  void _select(String val) {
    setState(() {
      _selected = val;
      _isExpanded = false;
      _removeOverlay();
      _controller.reverse();
    });
    widget.onChanged(val);
  }

  @override
  void dispose() {
    _removeOverlay();
    _controller.dispose();
    super.dispose();
  }

  Widget _buildDropdownItems() {
    final itemHeight = 32.0;
    final maxVisibleItems = (widget.maxDropdownHeight / itemHeight).floor();
    final visibleItems = widget.items.length > maxVisibleItems
        ? maxVisibleItems
        : widget.items.length;
    final dropdownHeight = visibleItems * itemHeight;

    return GestureDetector(
      onTap: () {},
      child: SizeTransition(
        sizeFactor: _expandAnimation,
        axisAlignment: -1.0,
        child: FadeTransition(
          opacity: _opacityAnimation,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.7,
            height: dropdownHeight,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: true),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: widget.items.map((item) {
                    final isSelected = item == _selected;
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _select(item),
                        child: Container(
                          height: itemHeight,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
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
                                  size: 14,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = _selected != null && _selected!.isNotEmpty;

    return CompositedTransformTarget(
      link: _layerLink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: _handleTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isExpanded ? Colors.deepPurple : Colors.grey.shade300,
                  width: _isExpanded ? 1.2 : 1,
                ),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selected ?? 'Select...',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: hasValue ? Colors.black : Colors.grey,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 250),
                    turns: _isExpanded ? 0.5 : 0,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: _isExpanded ? Colors.deepPurple : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.errorText != null) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                widget.errorText!,
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.red),
              ),
            ),
          ],
        ],
      ),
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
    Key? key,
    required this.selectedValue,
    required this.items,
    required this.onChanged,
    required this.otherDropdownKeys,
  }) : super(key: key);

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
