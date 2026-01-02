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

  // NEW: Separate controllers for horizontal view
  final ScrollController _horizontalDateScrollController = ScrollController();
  final ScrollController _horizontalDataScrollController = ScrollController();

  // Location to endpoint mapping - FIXED: Only Pallikaranai
  final Map<String, String> locationEndpoints = {"Pallikaranai": "300300"};

  // Enhanced Color Scheme - Professional & Readable (Same as first page)
  final Color _primaryColor = Colors.deepPurple;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Colors.black87;
  final Color _textSecondary = Colors.grey.shade700;
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _headerTextColor = Colors.white;
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Colors.grey.shade50;
  final Color _summaryBackground = Colors.deepPurple.withOpacity(0.06);
  final Color _summaryText = Colors.deepPurple.shade800;
  final Color _tableHeaderBg = Colors.grey.shade100;

  // Column widths - INCREASED to fit screen better
  final double _dateColumnWidth = 100.0; // Increased from 80
  final double _cntColumnWidth = 70.0; // Increased from 55
  final double _amtColumnWidth = 100.0; // Increased from 85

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
    years = _getUniqueYears(); // UPDATED: Now includes 2026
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
    // UPDATED: Generate years from 2026 down to 2014
    final List<String> years = [];
    final currentYear = DateTime.now().year;

    // Start from 2026 and go down to 2014
    for (int year = 2026; year >= 2014; year--) {
      years.add(year.toString());
    }

    // Also add current year if not already in the list
    if (!years.contains(currentYear.toString())) {
      years.insert(0, currentYear.toString());
    }

    return years.toSet().toList()..sort((a, b) => b.compareTo(a));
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

    // NEW: Sync horizontal view scrolling
    _horizontalDateScrollController.addListener(() {
      if (_horizontalDateScrollController.hasClients &&
          _horizontalDataScrollController.hasClients) {
        final dateOffset = _horizontalDateScrollController.offset;
        final dataOffset = _horizontalDataScrollController.offset;

        if ((dateOffset - dataOffset).abs() > 1.0) {
          _horizontalDataScrollController.jumpTo(dateOffset);
        }
      }
    });

    _horizontalDataScrollController.addListener(() {
      if (_horizontalDataScrollController.hasClients &&
          _horizontalDateScrollController.hasClients) {
        final dataOffset = _horizontalDataScrollController.offset;
        final dateOffset = _horizontalDateScrollController.offset;

        if ((dataOffset - dateOffset).abs() > 1.0) {
          _horizontalDateScrollController.jumpTo(dataOffset);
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
    // NEW: Dispose horizontal controllers
    _horizontalDateScrollController.dispose();
    _horizontalDataScrollController.dispose();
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

          // Fix date format - dynamically handle year based on selected year
          final selectedYearInt = int.tryParse(selectedYear) ?? 2025;
          if (reportPeriod.contains(selectedYearInt.toString()) &&
              reportPeriod.length > 10) {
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
              reportPeriod.contains('Grand Total') ||
              reportPeriod.contains('Total for') ||
              reportPeriod.contains('Monthly Total') ||
              reportPeriod.contains('Final Total');

          data.add(
            DailyFinancialData(
              date: reportPeriod.isEmpty ? "Unknown" : reportPeriod,
              creditAmount: _formatNumber(creditAmount),
              cashAmount: _formatNumber(cashAmount),
              totalAmount: _formatNumber(totalAmount),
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

  // Format numbers with commas (same as first page)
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

  // Format count - same as first page
  String _formatCount(int count) {
    return count == 0 ? '0' : count.toString();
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
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Location',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700, // Grey color
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[0],
                            selectedValue: tempSelectedLocation,
                            items: locations,
                            onChanged: (value) =>
                                setState(() => tempSelectedLocation = value),
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Year Selection - UPDATED: Now includes 2026
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Year',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700, // Grey color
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

                      // Month Selection
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Month',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700, // Grey color
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[2],
                            selectedValue: tempSelectedMonth,
                            items: months,
                            onChanged: (value) =>
                                setState(() => tempSelectedMonth = value),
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
                                });
                                Navigator.of(context).pop();
                                _fetchDailyData();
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
                      const SizedBox(height: 8), // Extra padding at bottom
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
            'Dialysis - Daily View',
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
              'No daily data available',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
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
                    '$selectedMonth - $selectedYear',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _headerTextColor,
                    ),
                  ),
                  // UPDATED: Clickable Location Button in horizontal view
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

  // FIXED: Horizontal table with non-scrolling header (like reference page)
  Widget _buildHorizontalTable() {
    final double totalDataColumnWidth = (_cntColumnWidth + _amtColumnWidth) * 3;
    final double totalWidth = _dateColumnWidth + totalDataColumnWidth;

    return Column(
      children: [
        // FIXED: Non-scrolling header row (like reference page)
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
              // Date Header
              Container(
                width: _dateColumnWidth,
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
              // Data Headers
              Expanded(
                child: _buildHorizontalDataHeaders(
                  _cntColumnWidth,
                  _amtColumnWidth,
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
                    // Fixed Date Column
                    SizedBox(
                      width: _dateColumnWidth,
                      child: Column(
                        children: dailyData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummaryRow = data.isSummary;
                          final bool isEvenRow = index % 2 == 0;
                          final backgroundColor = isEvenRow
                              ? _rowEven
                              : _rowOdd;

                          return Container(
                            height: 44,
                            width: _dateColumnWidth,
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
                              child: Text(
                                data.date,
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
                            children: dailyData.asMap().entries.map((entry) {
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
                                      width:
                                          (_cntColumnWidth + _amtColumnWidth),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          SizedBox(
                                            width: _cntColumnWidth,
                                            child: Text(
                                              _formatCount(data.cashCount),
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
                                            width: _amtColumnWidth,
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
                                      width:
                                          (_cntColumnWidth + _amtColumnWidth),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          SizedBox(
                                            width: _cntColumnWidth,
                                            child: Text(
                                              _formatCount(data.creditCount),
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
                                            width: _amtColumnWidth,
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
                                      width:
                                          (_cntColumnWidth + _amtColumnWidth),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          SizedBox(
                                            width: _cntColumnWidth,
                                            child: Text(
                                              _formatCount(data.totalCount),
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
                                            width: _amtColumnWidth,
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$selectedMonth - $selectedYear',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              // UPDATED: Clickable Location Button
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

        // Table Section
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
            child: _buildModernVerticalTable(),
          ),
        ),
      ],
    );
  }

  Widget _buildModernVerticalTable() {
    final double totalDataWidth = (_cntColumnWidth + _amtColumnWidth) * 3;
    final double totalWidth = _dateColumnWidth + totalDataWidth;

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
              width: totalWidth - _dateColumnWidth,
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
                      _cntColumnWidth,
                      _amtColumnWidth,
                    ),
                  ),
                  // Data Rows
                  _buildVerticalDataRows(_cntColumnWidth, _amtColumnWidth),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalDateColumn() {
    return SizedBox(
      width: _dateColumnWidth,
      child: Column(
        children: [
          // Date Header
          Container(
            width: _dateColumnWidth,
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
                children: dailyData.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  final isSummary = data.isSummary;
                  final bool isEvenRow = index % 2 == 0;
                  final Color backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                  return Container(
                    height: 46,
                    width: _dateColumnWidth,
                    color: isSummary ? _summaryBackground : backgroundColor,
                    child: Center(
                      child: Text(
                        data.date,
                        style: GoogleFonts.poppins(
                          fontWeight: isSummary
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSummary ? _summaryText : _textPrimary,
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

    return Row(
      children: [
        // CASH Header
        Container(
          width: sectionWidth,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            children: [
              Text(
                'CASH',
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
            children: [
              Text(
                'CREDIT',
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

  Widget _buildVerticalDataRows(double cntWidth, double amtWidth) {
    final double sectionWidth = cntWidth + amtWidth;

    return Expanded(
      child: SingleChildScrollView(
        controller: _dataVerticalScrollController,
        child: Column(
          children: dailyData.asMap().entries.map((entry) {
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
                    width: cntWidth,
                    child: Text(
                      _formatCount(data.cashCount),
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
                    width: amtWidth,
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
                    width: cntWidth,
                    child: Text(
                      _formatCount(data.creditCount),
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
                    width: amtWidth,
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
                    width: cntWidth,
                    child: Text(
                      _formatCount(data.totalCount),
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
                    width: amtWidth,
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
