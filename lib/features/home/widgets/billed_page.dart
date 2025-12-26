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

class BilledPage extends StatefulWidget {
  final int reporttype;
  const BilledPage({super.key, this.reporttype = 0});

  @override
  State<BilledPage> createState() => _BilledPageState();
}

class _BilledPageState extends State<BilledPage> {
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

  // Scroll controllers for synchronized scrolling
  final ScrollController _monthScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();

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
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    // "Adyar": "200300",
    // "Medavakkam": "500500",
    // "Siruseri": "900900",
  };

  // Filter dialog variables
  final String _tempSelectedLocation = "Pallikaranai";
  final String _tempSelectedYear = "2025-2026";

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

  // Add this to track if the widget is mounted
  bool _isMounted = false;

  @override
  void initState() {
    super.initState();
    _isMounted = true;
    _currentBottomNavIndex = widget.reporttype;
    years = List.generate(12, (i) => '${2025 - i}-${2026 - i}');
    selectedYear = years[selectedIndex];

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    _setupScrollSync();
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
          errorMessage = ''; // Clear error message
          isLoading = true; // Show loading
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

  void _setupScrollSync() {
    _monthScrollController.addListener(() {
      if (_monthScrollController.hasClients &&
          _dataScrollController.hasClients &&
          _monthScrollController.offset != _dataScrollController.offset) {
        _dataScrollController.jumpTo(_monthScrollController.offset);
      }
    });

    _dataScrollController.addListener(() {
      if (_dataScrollController.hasClients &&
          _monthScrollController.hasClients &&
          _dataScrollController.offset != _monthScrollController.offset) {
        _monthScrollController.jumpTo(_dataScrollController.offset);
      }
    });
  }

  @override
  void dispose() {
    _isMounted = false;
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _monthScrollController.dispose();
    _dataScrollController.dispose();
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
      });
    }

    // Don't try to fetch data if there's no internet connection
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
      // CORRECTED: Use the first part of the year (2025 from "2025-2026")
      final year = selectedYear.split('-')[1];
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      // Get the correct API endpoint based on bottom nav index
      final endpoint = _apiEndpoints[_currentBottomNavIndex];

      // DEBUG: Print the full URL being called
      final fullUrl =
          '$endpoint?repYear=$year&repMonth=0&locationid=$locationCode';
      print('FULL URL BEING CALLED: $fullUrl');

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

      print("iiiiiiiiiiiiiiiiiiiddddddddddddddddddddd${userData["LoginId"]}");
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

      print('Fetching data from: $endpoint');
      print('Query params: $queryParams');

      final apiResponse = await ApiService().get(
        endpoint,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
        print('API Response received: ${apiResponse.responce}');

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
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            financialData = [];
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'No data available for the selected period.';
          });
        }
      } else if (apiResponse.statusCode == 500) {
        // Handle server error (500)
        if (_isMounted) {
          _safeSetState(() {
            financialData = [];
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'Server error. Please try again later.';
            _apiMessageShown = false;
          });
        }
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
            if (_isMounted) {
              _safeSetState(() {
                financialData = [];
                isLoading = false;
                _appTokenExpired = true;
                _sessionExpired = false;
                errorMessage =
                    'Application token expired. Please update the app.';
                _apiMessageShown = false;
              });
            }
          } else {
            // User token expiration
            if (_isMounted) {
              _safeSetState(() {
                financialData = [];
                isLoading = false;
                _sessionExpired = true;
                _appTokenExpired = false;
                errorMessage =
                    'Your session has ended. Please sign in again to continue using the app.';
                _apiMessageShown = false;
                _countdown = 10;
              });
            }

            // Start countdown timer for session expiry
            _countdownTimer?.cancel();
            _countdownTimer = Timer.periodic(const Duration(seconds: 1), (
              timer,
            ) {
              if (_countdown > 1) {
                if (_isMounted) {
                  _safeSetState(() {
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
          if (_isMounted) {
            _safeSetState(() {
              financialData = [];
              isLoading = false;
              _sessionExpired = false;
              _appTokenExpired = false;
              errorMessage =
                  'Error: ${apiResponse.statusCode}. Please try again.';
            });
          }
        }
      }
    } on SocketException catch (_) {
      if (_isMounted) {
        _safeSetState(() {
          _isConnected = false;
          isLoading = false;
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

    print('=== START API RESPONSE PARSING ===');
    print('API Response type: ${apiData.runtimeType}');

    try {
      if (apiData is List && apiData.isNotEmpty) {
        final List<FinancialData> monthlyData = [];
        FinancialData? totalRow;
        FinancialData? averageRow;
        FinancialData? projectionRow;

        for (var item in apiData) {
          if (item is Map<String, dynamic>) {
            print('\n=== PROCESSING ITEM ===');
            print('ReportMonth: ${item['ReportMonth']}');
            print('ReportPeriod: ${item['ReportPeriod']}');

            final reportMonth = item['ReportMonth']?.toString() ?? '';
            final reportPeriod = item['ReportPeriod']?.toString() ?? '';

            // DEBUG: Print key financial fields
            print('Billed: ${item['Billed']}');
            print('Sales: ${item['Sales']}');
            print('Collection: ${item['Collection']}');

            // Parse amounts - use the exact field names from API
            double credit = _parseAmount(item['Billed'] ?? 0);
            double cash = _parseAmount(item['Sales'] ?? 0);
            double total = _parseAmount(item['Collection'] ?? 0);

            print(
              'Parsed values - Credit: $credit, Cash: $cash, Total: $total',
            );

            String period = 'UNKNOWN';

            // FIXED: Handle projection specifically by checking ReportPeriod
            if (reportPeriod.toUpperCase() == 'PROJECTION') {
              period = 'PROJECTION';
              print('✅ Identified as PROJECTION row');
            } else if (reportPeriod.toUpperCase() == 'TOTAL' ||
                reportPeriod.toUpperCase() == 'GRAND TOTAL') {
              period = 'TOTAL';
              print('Identified as TOTAL row');
            } else if (reportPeriod.toUpperCase() == 'AVERAGE') {
              period = 'AVERAGE';
              print('Identified as AVERAGE row');
            } else if (reportMonth.isNotEmpty && reportMonth != 'null') {
              try {
                final dateTime = DateTime.parse(reportMonth);
                period = _getMonthName(dateTime.month);
                print('Identified as monthly data: $period');
              } catch (e) {
                print('Error parsing date: $e');
                period = _getMonthFromReportPeriod(reportPeriod);
              }
            } else if (reportPeriod.isNotEmpty) {
              period = _getMonthFromReportPeriod(reportPeriod);
            }

            print('Final period determination: $period');

            // FIXED: For projection rows, use current date or a specific date
            final DateTime dateTime;
            if (period == 'PROJECTION') {
              // Use a future date or current date for projection
              dateTime = DateTime.now().add(
                Duration(days: 365),
              ); // Future date for projection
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
              monthlyData.add(financialDataItem);
              print('Added to monthly data');
            } else {
              if (period == 'TOTAL') {
                totalRow = financialDataItem;
                print('Stored as TOTAL row');
              } else if (period == 'AVERAGE') {
                averageRow = financialDataItem;
                print('Stored as AVERAGE row');
              } else if (period == 'PROJECTION') {
                projectionRow = financialDataItem;
                print('✅ Stored as PROJECTION row');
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

        print('\n=== FINAL PARSED DATA SUMMARY ===');
        print('Total items: ${allData.length}');
        print('Monthly items: ${monthlyData.length}');
        print(
          'Projection row: ${projectionRow != null ? "EXISTS" : "MISSING"}',
        );

        if (projectionRow != null) {
          print('✅ Projection Data:');
          print('   Credit: ${projectionRow.credit}');
          print('   Cash: ${projectionRow.cash}');
          print('   Total: ${projectionRow.total}');
          print(
            '   Raw Values - Credit: ${projectionRow.rawCredit}, Cash: ${projectionRow.rawCash}, Total: ${projectionRow.rawTotal}',
          );
        }

        // Debug: Print all final data
        for (var data in allData) {
          print(
            '${data.period}: Credit=${data.credit}, Cash=${data.cash}, Total=${data.total}',
          );
        }
      } else {
        print('❌ API data is empty or not a list');
      }
    } catch (e) {
      _handleError("Error parsing API response: $e");
    }

    print('=== END API RESPONSE PARSING ===');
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
        if (amount == 'null') return 0.0;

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
                              color: Colors.grey.shade700, // Grey color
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
                              color: Colors.grey.shade700, // Grey color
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

  void _onBottomNavItemTapped(int index) {
    if (_currentBottomNavIndex != index) {
      _safeSetState(() {
        _currentBottomNavIndex = index;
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
              onPressed: _fetchFinancialData,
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
                      selectedYear,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _headerTextColor,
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
                            Text(
                              selectedLocation,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: _headerTextColor,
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
                      Expanded(
                        child: ListView.builder(
                          itemCount: financialData.length,
                          itemBuilder: (context, index) {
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
                            final backgroundColor = isEvenRow
                                ? _rowEven
                                : _rowOdd;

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
                                  bottom: BorderSide(
                                    color: _borderColor,
                                    width: 0.5,
                                  ),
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
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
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
        // Header Card (Matching DialysisPage style)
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
                    selectedYear,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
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
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selectedLocation,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final monthColumnWidth = constraints.maxWidth * 0.3;
        final dataColumnWidth = (constraints.maxWidth - monthColumnWidth) / 3;

        return Row(
          children: [
            Container(
              width: monthColumnWidth,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: _borderColor, width: 1),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: _tableHeaderBg,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                      ),
                    ),
                    alignment: Alignment.center,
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
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _monthScrollController,
                      child: Column(
                        children: financialData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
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
                          final backgroundColor = isEvenRow
                              ? _rowEven
                              : _rowOdd;

                          return Container(
                            height: 46,
                            alignment: Alignment.center,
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
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: isMonthCell
                                  ? GestureDetector(
                                      onTap: () => _onMonthCellClicked(
                                        data.dateTime.month.toString().padLeft(
                                          2,
                                          '0',
                                        ),
                                        data.dateTime.year.toString(),
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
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
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: _tableHeaderBg,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildVerticalHeaderCell('CREDIT', dataColumnWidth),
                        _buildVerticalHeaderCell('CASH', dataColumnWidth),
                        _buildVerticalHeaderCell('TOTAL', dataColumnWidth),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      child: Column(
                        children: financialData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummaryRow = [
                            'TOTAL',
                            'AVERAGE',
                            'PROJECTION',
                          ].contains(data.period);
                          final bool isEvenRow = index % 2 == 0;
                          final backgroundColor = isEvenRow
                              ? _rowEven
                              : _rowOdd;

                          return Container(
                            height: 46,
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
                                _buildVerticalDataCell(
                                  data.credit,
                                  dataColumnWidth,
                                  isSummaryRow,
                                ),
                                _buildVerticalDataCell(
                                  data.cash,
                                  dataColumnWidth,
                                  isSummaryRow,
                                ),
                                _buildVerticalDataCell(
                                  data.total,
                                  dataColumnWidth,
                                  isSummaryRow,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildVerticalHeaderCell(String text, double width) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          fontSize: 11,
          color: _textPrimary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildVerticalDataCell(String text, double width, bool isSummary) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
          color: isSummary ? _summaryText : _textPrimary,
          fontSize: 10,
          letterSpacing: 0.1,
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
}
