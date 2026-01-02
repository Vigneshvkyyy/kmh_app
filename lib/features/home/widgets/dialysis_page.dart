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
import 'package:kmh_my_app/features/home/widgets/dialysis_next_page.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';

class DialysisPage extends StatefulWidget {
  const DialysisPage({super.key});

  @override
  State<DialysisPage> createState() => _DialysisPageState();
}

class _DialysisPageState extends State<DialysisPage> {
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

  // Location mapping
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    // "Adyar": "200300",
    // "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  // Enhanced Color Scheme - Professional & Minimal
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
    const startYear = 2014; // You can adjust this if needed
    final numberOfYears = currentYear - startYear + 1;

    years = List.generate(numberOfYears, (i) => '${currentYear - i}');

    // Update selected index if needed
    if (selectedIndex >= years.length) {
      selectedIndex = 0;
    }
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

  // FIXED: Proper scroll synchronization with separate controllers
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
    super.dispose();
  }

  // FIXED: Proper error handling for userId parsing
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

      final apiResponse = await ApiService().get(
        ApiEndpoints.dailysisMonthWise,
        queryParams: queryParams,
        headers: headers,
      );

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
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
              'No financial data available',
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
    final double monthColumnWidth = 80.0;
    final double cntColumnWidth = 55.0;
    final double amtColumnWidth = 85.0;
    final double totalDataWidth = (cntColumnWidth + amtColumnWidth) * 3;
    final double totalWidth = monthColumnWidth + totalDataWidth;

    return Row(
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
                  _buildVerticalDataRows(cntColumnWidth, amtColumnWidth),
                ],
              ),
            ),
          ),
        ),
      ],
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
                    width: cntWidth,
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
