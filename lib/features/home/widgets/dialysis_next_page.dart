// ignore_for_file: deprecated_member_use, unnecessary_null_comparison, use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';

class DialysisNextPage extends StatefulWidget {
  final String selectedMonth;
  final String selectedYear;
  final String selectedLocation;

  const DialysisNextPage({
    super.key,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
  });

  @override
  State<DialysisNextPage> createState() => _DialysisNextPageState();
}

class _DialysisNextPageState extends State<DialysisNextPage> {
  List<DailyFinancialData> dailyData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedMonth = "January";
  String selectedYear = "2025";
  late List<String> months;
  late List<String> years;
  late List<String> locations;
  int selectedIndex = 0;

  // Error handling states
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  Timer? _countdownTimer;
  int _countdown = 10;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Scroll controllers for synchronized scrolling
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataHorizontalScrollController = ScrollController();
  final ScrollController _dataVerticalScrollController = ScrollController();

  // Location to endpoint mapping - FIXED: Only Pallikaranai
  final Map<String, String> locationEndpoints = {"Pallikaranai": "300300"};

  // Enhanced Color Scheme - Professional & Readable
  final Color _primaryColor = Colors.deepPurple;
  final Color _dateColumnTextColor = Colors.grey.shade700;
  final Color _dataTextColor = Colors.black87;
  final Color _summaryTextColor = Colors.deepPurple;
  final Color _rowBackgroundEven = Colors.white;
  final Color _rowBackgroundOdd = Colors.grey.shade50;
  final Color _summaryBackgroundColor = Colors.deepPurple.withOpacity(0.08);
  final Color _borderColor = Colors.grey.shade300;
  final Color _tableHeaderBackground = Colors.grey.shade100;

  // Column widths - Adjusted to prevent overflow
  final double _dateColumnWidth = 100.0;
  final double _cntColumnWidth = 70.0;
  final double _amtColumnWidth = 110.0;

  // Add this to track if the widget is mounted
  bool _isMounted = false;

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Initialize with values passed from previous page
    selectedMonth = widget.selectedMonth;
    selectedLocation = widget.selectedLocation;
    selectedYear = widget.selectedYear;

    // Generate months, years, and locations
    months = _getUniqueMonths();
    years = _getUniqueYears();
    locations = _getLocations();

    // Initialize connectivity
    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Setup scroll synchronization
    _setupScrollSync();
    _fetchDailyData();
  }

  // Safe state update method
  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  // -------------------- Dropdown Fix Methods --------------------
  List<String> _getUniqueMonths() {
    return [
      "JAN",
      "FEB",
      "MAR",
      "APR",
      "MAY",
      "JUN",
      "JUL",
      "AUG",
      "SEP",
      "OCT",
      "NOV",
      "DEC",
    ];
  }

  List<String> _getUniqueYears() {
    // Generate years from 2025 down to 2014
    final List<String> years = [];
    for (int year = 2025; year >= 2014; year--) {
      years.add(year.toString());
    }
    return years.toSet().toList();
  }

  List<String> _getLocations() {
    return ["Pallikaranai"];
  }

  // -------------------- Connectivity Methods --------------------
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      print("Couldn't check connectivity status: $e");
    }
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    final previouslyConnected = _isConnected;
    final isConnected =
        results.isNotEmpty &&
        results.any((result) => result != ConnectivityResult.none);

    if (_isMounted) {
      _safeSetState(() {
        _isConnected = isConnected;
      });
    }

    if (!previouslyConnected && _isConnected && _isMounted) {
      _safeSetState(() {
        errorMessage = '';
        isLoading = true;
      });
      _fetchDailyData();
    } else if (previouslyConnected && !_isConnected && _isMounted) {
      _safeSetState(() {
        errorMessage = 'No internet connection.';
        isLoading = false;
      });
    }
  }

  void _setupScrollSync() {
    _dateScrollController.addListener(() {
      if (_dateScrollController.hasClients &&
          _dataVerticalScrollController.hasClients) {
        final dateOffset = _dateScrollController.offset;
        final dataOffset = _dataVerticalScrollController.offset;
        if ((dateOffset - dataOffset).abs() > 1.0) {
          _dataVerticalScrollController.jumpTo(dateOffset);
        }
      }
    });

    _dataVerticalScrollController.addListener(() {
      if (_dataVerticalScrollController.hasClients &&
          _dateScrollController.hasClients) {
        final dataOffset = _dataVerticalScrollController.offset;
        final dateOffset = _dateScrollController.offset;
        if ((dataOffset - dateOffset).abs() > 1.0) {
          _dateScrollController.jumpTo(dataOffset);
        }
      }
    });
  }

  @override
  void dispose() {
    _isMounted = false;
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _dateScrollController.dispose();
    _dataHorizontalScrollController.dispose();
    _dataVerticalScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchDailyData() async {
    // Check connectivity first
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (_isMounted) {
      _safeSetState(() {
        _isConnected = currentlyConnected;
      });
    }

    if (!_isConnected && _isMounted) {
      _safeSetState(() {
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
      // Extract year from selectedYear
      final year = selectedYear;

      // Convert month name to number with better handling
      final monthNumber = _getMonthNumber(selectedMonth);

      // Get endpoint based on selected location
      final endpoint = locationEndpoints[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      // Safe type conversion for userId
      String userId;
      dynamic firstId = prefs.get('firstId');
      if (firstId != null) {
        if (firstId is String) {
          userId = firstId;
        } else if (firstId is int) {
          userId = firstId.toString();
        } else {
          userId = firstId.toString();
        }
      } else {
        userId = userData.isNotEmpty ? safeString(userData['LoginId']) : '';
      }

      String authToken = userData.isNotEmpty
          ? safeString(userData['UserAuthToken'])
          : '';

      Map<String, String> queryParams = {
        "mm": monthNumber,
        "yy": year,
        "locationid": endpoint,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      print('API Parameters:');
      print('Month: $selectedMonth -> $monthNumber');
      print('Year: $year');
      print('Location: $selectedLocation -> $endpoint');

      final apiResponse = await ApiService().get(
        ApiEndpoints.dailysisDayWise,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
        // Parse the JSON response with enhanced type safety
        final List<DailyFinancialData> parsedData = _parseDailyApiResponse(
          apiResponse.responce,
        );

        if (_isMounted) {
          _safeSetState(() {
            dailyData = parsedData;
            isLoading = false;
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            dailyData = [];
            isLoading = false;
            errorMessage = 'No data available for the selected period.';
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        _handleAuthError(apiResponse.responce?.toString() ?? '');
      } else {
        throw Exception('Failed to load daily data: ${apiResponse.statusCode}');
      }
    } catch (e) {
      _handleApiError(e);
    }
  }

  void _handleAuthError(String errorMessage) {
    final errorLower = errorMessage.toLowerCase();

    if (errorLower.contains('invalid application token') ||
        errorLower.contains('app token') ||
        errorLower.contains('application token')) {
      if (_isMounted) {
        _safeSetState(() {
          _appTokenExpired = true;
          isLoading = false;
          errorMessage = 'Application token expired. Please update the app.';
        });
      }
    } else {
      if (_isMounted) {
        _safeSetState(() {
          _sessionExpired = true;
          isLoading = false;
          errorMessage = 'Your session has ended. Please sign in again.';
          _countdown = 10;
        });
      }
      _startLogoutCountdown();
    }
  }

  void _handleApiError(dynamic e) {
    if (e.toString().toLowerCase().contains('socket') ||
        e.toString().toLowerCase().contains('connection')) {
      if (_isMounted) {
        _safeSetState(() {
          _isConnected = false;
          isLoading = false;
          errorMessage = 'No internet connection.';
        });
      }
    } else {
      if (_isMounted) {
        _safeSetState(() {
          errorMessage = 'Error loading daily data: ${e.toString()}';
          isLoading = false;
          dailyData = [];
        });
      }
    }
  }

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
        if (_isMounted) {
          _navigateToLogin();
        }
      }
    });
  }

  void _navigateToLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => LoginPage()),
      (route) => false,
    );
  }

  // Safe type conversion utilities
  String safeString(dynamic value) {
    if (value == null) return '';
    if (value is String) return value;
    if (value is int) return value.toString();
    if (value is double) return value.toString();
    if (value is bool) return value.toString();
    return value.toString();
  }

  String _getMonthNumber(String monthName) {
    final months = {
      'JAN': '01',
      'FEB': '02',
      'MAR': '03',
      'APR': '04',
      'MAY': '05',
      'JUN': '06',
      'JUL': '07',
      'AUG': '08',
      'SEP': '09',
      'OCT': '10',
      'NOV': '11',
      'DEC': '12',
      'January': '01',
      'February': '02',
      'March': '03',
      'April': '04',
      'May': '05',
      'June': '06',
      'July': '07',
      'August': '08',
      'September': '09',
      'October': '10',
      'November': '11',
      'December': '12',
    };

    String cleanMonthName = monthName.trim().toUpperCase();
    return months[cleanMonthName] ?? '01';
  }

  List<DailyFinancialData> _parseDailyApiResponse(dynamic apiData) {
    final List<DailyFinancialData> data = [];

    try {
      if (apiData is List) {
        for (var item in apiData) {
          // Convert item to Map<String, dynamic> if needed
          Map<String, dynamic> safeItem = {};
          if (item is Map<String, dynamic>) {
            safeItem = item;
          } else if (item is Map<dynamic, dynamic>) {
            safeItem = item.cast<String, dynamic>();
          } else {
            continue; // Skip invalid items
          }

          String reportPeriod = safeString(safeItem['ReportPeriod']);

          // Fix date format - remove extra year if present
          if (reportPeriod.contains('2025') && reportPeriod.length > 10) {
            final parts = reportPeriod.split(' ');
            if (parts.length >= 2) {
              reportPeriod = '${parts[0]} ${parts[1]}';
            }
          }

          final cashAmount = _parseAmount(safeItem['CashAmount']);
          final creditAmount = _parseAmount(safeItem['CreditAmount']);
          final totalAmount = _parseAmount(safeItem['TotalAmount']);
          final cashCount = _parseInt(safeItem['CashCnt']);
          final creditCount = _parseInt(safeItem['CreditCnt']);
          final totalCount = _parseInt(safeItem['Total']);

          // Determine if this is a summary row
          final isSummary =
              reportPeriod.contains('Total') ||
              reportPeriod.contains('Average') ||
              reportPeriod.contains('Projection') ||
              reportPeriod.contains('Grand Total');

          data.add(
            DailyFinancialData(
              date: reportPeriod.isEmpty ? "Unknown" : reportPeriod,
              creditAmount: _formatIndianCurrency(creditAmount),
              cashAmount: _formatIndianCurrency(cashAmount),
              totalAmount: _formatIndianCurrency(totalAmount),
              rawCreditAmount: creditAmount,
              rawCashAmount: cashAmount,
              rawTotalAmount: totalAmount,
              cashCount: cashCount,
              creditCount: creditCount,
              totalCount: totalCount,
              isSummary: isSummary,
            ),
          );
        }
      }
    } catch (e) {
      print("Error parsing API response: $e");
    }

    return data;
  }

  // Helper method to parse amount (handles both string and number formats)
  double _parseAmount(dynamic amount) {
    if (amount == null) return 0.0;
    if (amount is double) return amount;
    if (amount is int) return amount.toDouble();
    if (amount is String) {
      // Remove commas and convert to double
      return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    }
    return 0.0;
  }

  // Helper method to parse integer values
  int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.round();
    if (value is String) {
      return int.tryParse(value.replaceAll(',', '')) ?? 0;
    }
    return 0;
  }

  // Format currency with Indian numbering system - replace 0 with '-'
  String _formatIndianCurrency(double amount) {
    if (amount == 0) {
      return '-';
    }

    // Handle negative numbers
    bool isNegative = false;
    if (amount < 0) {
      isNegative = true;
      amount = amount.abs();
    }

    // Convert to string without decimals
    String amountStr = amount.toStringAsFixed(0);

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

    return '₹$result';
  }

  // Format count - replace 0 with '-'
  String _formatCount(int count) {
    return count == 0 ? '-' : count.toString();
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    String tempSelectedMonth = selectedMonth;

    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey =
        GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> monthDropdownKey = GlobalKey();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.45,
                minHeight: 240,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Location Dropdown
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Location',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: locationDropdownKey,
                            selectedValue: tempSelectedLocation,
                            items: locations,
                            onChanged: (value) =>
                                setState(() => tempSelectedLocation = value),
                            isExpanded: false,
                            onExpand: () {
                              yearDropdownKey.currentState?.collapse();
                              monthDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [
                              yearDropdownKey,
                              monthDropdownKey,
                            ],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Year Dropdown
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Year',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: yearDropdownKey,
                            selectedValue: tempSelectedYear,
                            items: years,
                            onChanged: (value) =>
                                setState(() => tempSelectedYear = value),
                            isExpanded: false,
                            onExpand: () {
                              locationDropdownKey.currentState?.collapse();
                              monthDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [
                              locationDropdownKey,
                              monthDropdownKey,
                            ],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Month Dropdown
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Month',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: monthDropdownKey,
                            selectedValue: tempSelectedMonth,
                            items: months,
                            onChanged: (value) =>
                                setState(() => tempSelectedMonth = value),
                            isExpanded: false,
                            onExpand: () {
                              locationDropdownKey.currentState?.collapse();
                              yearDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [
                              locationDropdownKey,
                              yearDropdownKey,
                            ],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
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
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: Text(
                              'Close',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              _safeSetState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedYear = tempSelectedYear;
                                selectedMonth = tempSelectedMonth;
                              });
                              Navigator.of(context).pop();
                              _fetchDailyData();
                            },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 3,
                              shadowColor: _primaryColor.withOpacity(0.2),
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: _primaryColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Text(
                                  'Apply',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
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
          );
        },
      ),
    );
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
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          centerTitle: true,
          elevation: 4,
          shadowColor: _primaryColor.withOpacity(0.1),
          title: Text(
            'Dialysis - Daily View',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _primaryColor,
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
                        ? Icons.screen_rotation_outlined
                        : Icons.screen_rotation_outlined,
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
              : dailyData.isEmpty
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
              onPressed: _fetchDailyData,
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
              onPressed: _fetchDailyData,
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
              'No data available',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalView() {
    return RotatedBox(
      quarterTurns: 1,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_primaryColor, _primaryColor.withOpacity(0.8)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$selectedMonth - $selectedYear',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      selectedLocation,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: _borderColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      // Fixed header with proper width constraints
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _tableHeaderBackground,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: _dateColumnWidth,
                              child: Center(
                                child: Text(
                                  'DATE',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // CASH Section
                            SizedBox(
                              width: (_cntColumnWidth + _amtColumnWidth),
                              child: Center(
                                child: Text(
                                  'CASH',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // CREDIT Section
                            SizedBox(
                              width: (_cntColumnWidth + _amtColumnWidth),
                              child: Center(
                                child: Text(
                                  'CREDIT',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // TOTAL Section
                            SizedBox(
                              width: (_cntColumnWidth + _amtColumnWidth),
                              child: Center(
                                child: Text(
                                  'TOTAL',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _tableHeaderBackground,
                          border: Border(
                            bottom: BorderSide(color: _borderColor, width: 1),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: _dateColumnWidth,
                            ), // Spacer for DATE column
                            // CASH sub-headers
                            SizedBox(
                              width: (_cntColumnWidth + _amtColumnWidth),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: _cntColumnWidth,
                                    child: Center(
                                      child: Text(
                                        'CNT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: _amtColumnWidth,
                                    child: Center(
                                      child: Text(
                                        'AMT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // CREDIT sub-headers
                            SizedBox(
                              width: (_cntColumnWidth + _amtColumnWidth),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: _cntColumnWidth,
                                    child: Center(
                                      child: Text(
                                        'CNT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: _amtColumnWidth,
                                    child: Center(
                                      child: Text(
                                        'AMT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // TOTAL sub-headers
                            SizedBox(
                              width: (_cntColumnWidth + _amtColumnWidth),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: _cntColumnWidth,
                                    child: Center(
                                      child: Text(
                                        'CNT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: _amtColumnWidth,
                                    child: Center(
                                      child: Text(
                                        'AMT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: dailyData.length,
                          itemBuilder: (context, index) {
                            final data = dailyData[index];
                            final isSummary = data.isSummary;
                            final bool isEvenRow = index % 2 == 0;
                            final backgroundColor = isEvenRow
                                ? _rowBackgroundEven
                                : _rowBackgroundOdd;

                            return Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSummary
                                    ? _summaryBackgroundColor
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
                                  SizedBox(
                                    width: _dateColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data.date,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: isSummary
                                              ? _summaryTextColor
                                              : _dateColumnTextColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                  // CASH data
                                  SizedBox(
                                    width: (_cntColumnWidth + _amtColumnWidth),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        SizedBox(
                                          width: _cntColumnWidth,
                                          child: Center(
                                            child: Text(
                                              _formatCount(data.cashCount),
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? _summaryTextColor
                                                    : _dataTextColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: _amtColumnWidth,
                                          child: Center(
                                            child: Text(
                                              data.cashAmount,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? _summaryTextColor
                                                    : _dataTextColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // CREDIT data
                                  SizedBox(
                                    width: (_cntColumnWidth + _amtColumnWidth),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        SizedBox(
                                          width: _cntColumnWidth,
                                          child: Center(
                                            child: Text(
                                              _formatCount(data.creditCount),
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? _summaryTextColor
                                                    : _dataTextColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: _amtColumnWidth,
                                          child: Center(
                                            child: Text(
                                              data.creditAmount,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? _summaryTextColor
                                                    : _dataTextColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // TOTAL data
                                  SizedBox(
                                    width: (_cntColumnWidth + _amtColumnWidth),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        SizedBox(
                                          width: _cntColumnWidth,
                                          child: Center(
                                            child: Text(
                                              _formatCount(data.totalCount),
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? _summaryTextColor
                                                    : _dataTextColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: _amtColumnWidth,
                                          child: Center(
                                            child: Text(
                                              data.totalAmount,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? _summaryTextColor
                                                    : _dataTextColor,
                                              ),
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
    );
  }

  Widget _buildModernVerticalView() {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_primaryColor, _primaryColor.withOpacity(0.8)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: _primaryColor.withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$selectedMonth - $selectedYear',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  selectedLocation,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
            child: _buildModernVerticalTable(),
          ),
        ),
      ],
    );
  }

  Widget _buildModernVerticalTable() {
    // Calculate total width to prevent overflow
    final double totalDataWidth = (_cntColumnWidth + _amtColumnWidth) * 3;
    final double totalWidth = _dateColumnWidth + totalDataWidth;

    // Get screen width to check for overflow
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool needsHorizontalScroll = totalWidth > screenWidth;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Date Column
        Container(
          width: _dateColumnWidth,
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: _borderColor, width: 1)),
          ),
          child: _buildVerticalDateColumn(),
        ),
        // Scrollable Data Columns
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: needsHorizontalScroll
                  ? totalWidth - _dateColumnWidth
                  : screenWidth - _dateColumnWidth - 32,
              child: Column(
                children: [
                  // Header
                  Container(
                    height: 60,
                    decoration: BoxDecoration(
                      color: _tableHeaderBackground,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        // CASH Header
                        Container(
                          width: _cntColumnWidth + _amtColumnWidth,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'CASH',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: _cntColumnWidth,
                                    child: Text(
                                      'CNT',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: _amtColumnWidth,
                                    child: Text(
                                      'AMT',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        color: Colors.black,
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
                          width: _cntColumnWidth + _amtColumnWidth,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'CREDIT',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: _cntColumnWidth,
                                    child: Text(
                                      'CNT',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: _amtColumnWidth,
                                    child: Text(
                                      'AMT',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        color: Colors.black,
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
                          width: _cntColumnWidth + _amtColumnWidth,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'TOTAL',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  color: Colors.black,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: _cntColumnWidth,
                                    child: Text(
                                      'CNT',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: _amtColumnWidth,
                                    child: Text(
                                      'AMT',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10,
                                        color: Colors.black,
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
                  // Data Rows
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataVerticalScrollController,
                      child: SizedBox(
                        width: _cntColumnWidth * 3 + _amtColumnWidth * 3,
                        child: _buildVerticalDataRows(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalDateColumn() {
    return Column(
      children: [
        // Date Header
        Container(
          width: _dateColumnWidth,
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: _tableHeaderBackground,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(16)),
          ),
          child: Center(
            child: Text(
              'DATE',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w900,
                fontSize: 12,
                color: Colors.black,
              ),
            ),
          ),
        ),
        // Date Data Rows
        Expanded(
          child: SingleChildScrollView(
            controller: _dateScrollController,
            child: Column(
              children: dailyData.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final isSummary = data.isSummary;
                final bool isEvenRow = index % 2 == 0;
                final backgroundColor = isEvenRow
                    ? _rowBackgroundEven
                    : _rowBackgroundOdd;

                return Container(
                  height: 45,
                  width: _dateColumnWidth,
                  color: isSummary ? _summaryBackgroundColor : backgroundColor,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        data.date,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: isSummary
                              ? _summaryTextColor
                              : _dateColumnTextColor,
                          fontSize: isSummary ? 11 : 10,
                          letterSpacing: 0.3,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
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

  Widget _buildVerticalDataRows() {
    return Column(
      children: dailyData.asMap().entries.map((entry) {
        final index = entry.key;
        final data = entry.value;
        final isSummary = data.isSummary;
        final bool isEvenRow = index % 2 == 0;
        final Color backgroundColor = isEvenRow
            ? _rowBackgroundEven
            : _rowBackgroundOdd;

        return Container(
          height: 45,
          color: isSummary ? _summaryBackgroundColor : backgroundColor,
          child: Row(
            children: [
              // CASH CNT
              SizedBox(
                width: _cntColumnWidth,
                child: Text(
                  _formatCount(data.cashCount),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? _summaryTextColor : _dataTextColor,
                    fontSize: 10,
                  ),
                ),
              ),
              // CASH AMT
              SizedBox(
                width: _amtColumnWidth,
                child: Text(
                  data.cashAmount,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? _summaryTextColor : _dataTextColor,
                    fontSize: 10,
                  ),
                ),
              ),
              // CREDIT CNT
              SizedBox(
                width: _cntColumnWidth,
                child: Text(
                  _formatCount(data.creditCount),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? _summaryTextColor : _dataTextColor,
                    fontSize: 10,
                  ),
                ),
              ),
              // CREDIT AMT
              SizedBox(
                width: _amtColumnWidth,
                child: Text(
                  data.creditAmount,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? _summaryTextColor : _dataTextColor,
                    fontSize: 10,
                  ),
                ),
              ),
              // TOTAL CNT
              SizedBox(
                width: _cntColumnWidth,
                child: Text(
                  _formatCount(data.totalCount),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? _summaryTextColor : _dataTextColor,
                    fontSize: 10,
                  ),
                ),
              ),
              // TOTAL AMT
              SizedBox(
                width: _amtColumnWidth,
                child: Text(
                  data.totalAmount,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? _summaryTextColor : _dataTextColor,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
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

class DailyFinancialData {
  final String date;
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

  const DailyFinancialData({
    required this.date,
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
