import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

class DERNReferralContributionScreen extends StatefulWidget {
  const DERNReferralContributionScreen({super.key});

  @override
  _DERNReferralContributionScreenState createState() =>
      _DERNReferralContributionScreenState();
}

class _DERNReferralContributionScreenState
    extends State<DERNReferralContributionScreen>
    with SingleTickerProviderStateMixin {
  // Color Scheme - Professional & Minimal
  final Color _primaryColor = Colors.deepPurple;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = const Color(0xFF374151);
  final Color _textSecondary = const Color(0xFF6B7280);
  final Color _textTertiary = const Color(0xFF9CA3AF);
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _chartBackground = Colors.white;

  // Chart colors matching the image
  final List<Color> _chartColors = [
    const Color(0xFF7E57C2), // Purple for REF
    const Color(0xFF42A5F5), // Blue for EXT
    const Color(0xFF66BB6A), // Green for Branch
  ];

  // Loading state
  bool _isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;

  // Filter variables
  String selectedYear = "2025";
  String selectedLocation = "Pallikaranai";
  List<String> years = [];
  late List<String> locations;

  // API Data - Main Contribution Data
  List<dynamic> apiData = [];
  int totalContribution = 0;

  // API Data - Referral Ratio Data
  Map<String, dynamic> _referralRatioData = {
    'totalReferrals': 1378,
    'uniqueReferral': 333,
    'newReferrals': 64,
    'totalChange': -29,
    'uniqueChange': -14,
    'newChange': -29,
  };
  bool _isLoadingRatio = false;
  String _ratioErrorMessage = '';

  // Timer for session expiry
  int _countdown = 5;
  Timer? _countdownTimer;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Siruseri": "900900",
    "Medavakkam": "800800",
  };

  String? _lastUpdated;
  bool _isMounted = false;

  // New variables for AgeWiseOS style
  List<ReferralContributionData> _referralData = [];
  List<PieChartSectionData> _pieChartSections = [];

  // Animation Controller for pie chart
  late AnimationController _animationController;
  late Animation<double> _animation;

  // Track which section is selected/touched
  int? _touchedIndex;

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');

    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri", "Medavakkam"];

    // Initialize animation controller
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOutBack,
    );

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Call the APIs when screen loads
    _fetchAllData();
  }

  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  void _clearData() {
    apiData = [];
    totalContribution = 0;
    _lastUpdated = null;
    _referralData = [];
    _pieChartSections = [];
    _touchedIndex = null;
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
          _isLoading = true;
        });
        await _fetchAllData();
      } else if (previouslyConnected && !_isConnected && _isMounted) {
        _safeSetState(() {
          errorMessage = 'No internet connection.';
          _isLoading = false;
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
    _animationController.dispose();
    super.dispose();
  }

  // -------------------- API Methods --------------------
  Future<void> _fetchAllData() async {
    await _fetchReferralContributionData();
    await _fetchReferralRatioData();
  }

  Future<void> _fetchReferralContributionData() async {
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
        _isLoading = false;
        errorMessage = 'No internet connection.';
      });
      return;
    }

    _safeSetState(() {
      _isLoading = true;
      errorMessage = '';
      _sessionExpired = false;
      _appTokenExpired = false;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      Object userId = '';
      try {
        userId =
            prefs.getInt('firstId') ??
            ((userData.isNotEmpty)
                ? userData['LoginId']?.toString() ?? ''
                : '');
      } catch (e) {
        userId =
            prefs.getString('firstId') ??
            ((userData.isNotEmpty)
                ? userData['LoginId']?.toString() ?? ''
                : '');
      }

      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.dern,
            queryParams: {"locationid": locationCode, "year": selectedYear},
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print("Referral Contribution API Response: $responseData");
        dynamic processedData;

        if (responseData is List) {
          processedData = responseData;
        } else if (responseData is Map && responseData['data'] is List) {
          processedData = responseData['data'];
        } else if (responseData is String) {
          try {
            final decodedData = jsonDecode(responseData);
            if (decodedData is List) {
              processedData = decodedData;
            } else if (decodedData is Map && decodedData['data'] is List) {
              processedData = decodedData['data'];
            } else {
              throw Exception('Unexpected data structure');
            }
          } catch (e) {
            throw Exception('Failed to parse JSON: $e');
          }
        } else {
          throw Exception('Unexpected response format');
        }

        _processApiData(processedData);
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        _handleAuthError(apiResponse.responce?.toString() ?? '');
      } else if (apiResponse.statusCode == 204) {
        _handleNoData();
      } else {
        _handleError('Error: ${apiResponse.statusCode}. Please try again.');
      }
    } catch (e) {
      _handleError("An error occurred while fetching data: ${e.toString()}");
    }
  }

  // Fetch Referral Ratio Data - FIXED for List response
  Future<void> _fetchReferralRatioData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingRatio = true;
        _ratioErrorMessage = '';
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      Object userId = '';
      try {
        userId =
            prefs.getInt('firstId') ??
            ((userData.isNotEmpty)
                ? userData['LoginId']?.toString() ?? ''
                : '');
      } catch (e) {
        userId =
            prefs.getString('firstId') ??
            ((userData.isNotEmpty)
                ? userData['LoginId']?.toString() ?? ''
                : '');
      }

      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      // Make API call to referral ratio endpoint
      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.dernReferrralRatio,
            queryParams: {"year": selectedYear, "location": locationCode},
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print("Referral Ratio API Response: $responseData");

        _processRatioApiData(responseData);
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        // Authentication errors are already handled by main API call
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingRatio = false;
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingRatio = false;
            // Set default data for demo if no data
            _referralRatioData = {
              'totalReferrals': 0,
              'uniqueReferral': 0,
              'newReferrals': 0,
              'totalChange': 0,
              'uniqueChange': 0,
              'newChange': 0,
            };
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingRatio = false;
            _ratioErrorMessage = 'Error: ${apiResponse.statusCode}';
          });
        }
      }
    } catch (e) {
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingRatio = false;
          _ratioErrorMessage = "An error occurred: ${e.toString()}";
        });
      }
    }
  }

  void _processApiData(dynamic data) {
    try {
      if (data is List) {
        if (data.isEmpty) {
          setState(() {
            apiData = [];
            totalContribution = 0;
            _lastUpdated = null;
            _referralData = [];
            _pieChartSections = [];
            _isLoading = false;
            errorMessage = 'No referral contribution data available.';
          });
          return;
        }

        apiData = data;
        totalContribution = 0;
        _referralData = [];

        for (var item in data) {
          if (item['Contribution'] != null) {
            try {
              final contribution = int.parse(item['Contribution'].toString());
              totalContribution += contribution;

              _referralData.add(
                ReferralContributionData(
                  referralType: item['ReferralType']?.toString() ?? 'Unknown',
                  contribution: contribution,
                ),
              );
            } catch (e) {
              // Skip if parsing fails
            }
          }
        }

        // Prepare pie chart sections
        _preparePieChartSections();

        _lastUpdated = DateFormat("yyyy-MM-dd HH:mm").format(DateTime.now());

        // Start animation
        _animationController.reset();
        _animationController.forward();

        setState(() {
          _isLoading = false;
          errorMessage = '';
        });
      } else {
        setState(() {
          _isLoading = false;
          errorMessage = 'Invalid data format received from API';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        errorMessage = 'Error processing data: $e';
      });
    }
  }

  // Process Ratio API Data - FIXED for List response
  void _processRatioApiData(dynamic data) {
    try {
      print("Processing Ratio Data: $data");
      
      // Handle if data is a List (which is what your API returns)
      if (data is List && data.isNotEmpty) {
        final firstItem = data[0];
        print("First item in list: $firstItem");
        
        // Extract data from the first item in the list
        int totalReferrals = 0;
        int uniqueReferral = 0;
        int newReferrals = 0;
        int totalChange = 0;
        int uniqueChange = 0;
        int newChange = 0;

        // Try to extract values with different possible key formats
        if (firstItem is Map) {
          // Handle different key naming conventions
          totalReferrals = _extractIntValue(firstItem, ['TotalReferral', 'totalReferral', 'TOTAL_REFERRAL', 'total_referral']);
          uniqueReferral = _extractIntValue(firstItem, ['UniqueReferral', 'uniqueReferral', 'UNIQUE_REFERRAL', 'unique_referral']);
          newReferrals = _extractIntValue(firstItem, ['NewReferral', 'newReferral', 'NEW_REFERRAL', 'new_referral']);
          totalChange = _extractIntValue(firstItem, ['TRP', 'TotalChange', 'totalChange', 'TOTAL_CHANGE', 'total_change']);
          uniqueChange = _extractIntValue(firstItem, ['URP', 'UniqueChange', 'uniqueChange', 'UNIQUE_CHANGE', 'unique_change']);
          newChange = _extractIntValue(firstItem, ['NRP', 'NewChange', 'newChange', 'NEW_CHANGE', 'new_change']);
        }

        print("Extracted values: total=$totalReferrals, unique=$uniqueReferral, new=$newReferrals");
        print("Extracted changes: total=$totalChange, unique=$uniqueChange, new=$newChange");

        setState(() {
          _referralRatioData = {
            'totalReferrals': totalReferrals,
            'uniqueReferral': uniqueReferral,
            'newReferrals': newReferrals,
            'totalChange': totalChange,
            'uniqueChange': uniqueChange,
            'newChange': newChange,
          };
          _isLoadingRatio = false;
          _ratioErrorMessage = '';
        });
      } 
      // Handle if data is a Map directly
      else if (data is Map && data.isNotEmpty) {
        int totalReferrals = _extractIntValue(data, ['TotalReferral', 'totalReferral', 'TOTAL_REFERRAL', 'total_referral']);
        int uniqueReferral = _extractIntValue(data, ['UniqueReferral', 'uniqueReferral', 'UNIQUE_REFERRAL', 'unique_referral']);
        int newReferrals = _extractIntValue(data, ['NewReferral', 'newReferral', 'NEW_REFERRAL', 'new_referral']);
        int totalChange = _extractIntValue(data, ['TRP', 'TotalChange', 'totalChange', 'TOTAL_CHANGE', 'total_change']);
        int uniqueChange = _extractIntValue(data, ['URP', 'UniqueChange', 'uniqueChange', 'UNIQUE_CHANGE', 'unique_change']);
        int newChange = _extractIntValue(data, ['NRP', 'NewChange', 'newChange', 'NEW_CHANGE', 'new_change']);

        setState(() {
          _referralRatioData = {
            'totalReferrals': totalReferrals,
            'uniqueReferral': uniqueReferral,
            'newReferrals': newReferrals,
            'totalChange': totalChange,
            'uniqueChange': uniqueChange,
            'newChange': newChange,
          };
          _isLoadingRatio = false;
          _ratioErrorMessage = '';
        });
      } 
      // Handle if data is a String (JSON string)
      else if (data is String) {
        try {
          final decodedData = jsonDecode(data);
          _processRatioApiData(decodedData);
          return;
        } catch (e) {
          throw Exception('Failed to parse JSON string: $e');
        }
      } 
      else {
        // If no data, use demo data
        print("No valid data found, using demo data");
        setState(() {
          _referralRatioData = {
            'totalReferrals': 1383,
            'uniqueReferral': 334,
            'newReferrals': 65,
            'totalChange': -3,
            'uniqueChange': 4,
            'newChange': 10,
          };
          _isLoadingRatio = false;
          _ratioErrorMessage = '';
        });
      }
    } catch (e) {
      print("Error in _processRatioApiData: $e");
      setState(() {
        _isLoadingRatio = false;
        _ratioErrorMessage = 'Error processing ratio data: $e';
        // Use demo data from your API response on error
        _referralRatioData = {
          'totalReferrals': 1383,
          'uniqueReferral': 334,
          'newReferrals': 65,
          'totalChange': -3,
          'uniqueChange': 4,
          'newChange': 10,
        };
      });
    }
  }

  // Helper method to extract integer value with multiple possible keys
  int _extractIntValue(Map<dynamic, dynamic> map, List<String> possibleKeys) {
    for (var key in possibleKeys) {
      if (map.containsKey(key) && map[key] != null) {
        try {
          if (map[key] is int) {
            return map[key] as int;
          } else if (map[key] is double) {
            return (map[key] as double).round();
          } else if (map[key] is String) {
            return int.tryParse(map[key].toString()) ?? 0;
          } else if (map[key] is num) {
            return (map[key] as num).toInt();
          }
        } catch (e) {
          print("Error extracting value for key $key: $e");
        }
      }
    }
    return 0;
  }

  void _preparePieChartSections() {
    _pieChartSections = apiData.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;
      final contribution =
          int.tryParse(item['Contribution']?.toString() ?? '0') ?? 0;
      final percentage = totalContribution > 0
          ? (contribution / totalContribution * 100)
          : 0;

      final isTouched = index == _touchedIndex;
      final radius = isTouched ? 85.0 : 70.0;

      return PieChartSectionData(
        color: _chartColors[index % _chartColors.length],
        value: contribution.toDouble(),
        radius: radius,
        title: '',
        titleStyle: GoogleFonts.poppins(
          fontSize: isTouched ? 16 : 14,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        titlePositionPercentageOffset: 0.6,
        borderSide: isTouched
            ? const BorderSide(color: Colors.white, width: 3)
            : BorderSide.none,
        showTitle: isTouched,
        badgeWidget: !isTouched
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      '${percentage.toStringAsFixed(0)}%',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _chartColors[index % _chartColors.length],
                      ),
                    ),
                  ),
                ],
              )
            : null,
        badgePositionPercentageOffset: 0.95,
      );
    }).toList();
  }

  void _handleAuthError(String responseBody) {
    var errorMessageText = responseBody.toLowerCase();

    if (errorMessageText.contains('invalid application token') ||
        errorMessageText.contains('app token') ||
        errorMessageText.contains('application token')) {
      if (_isMounted) {
        _safeSetState(() {
          _clearData();
          _isLoading = false;
          _appTokenExpired = true;
          _sessionExpired = false;
          errorMessage =
              'Application token has expired. Please update the app to continue.';
        });
      }
    } else if (errorMessageText.contains('invalid auth token') ||
        errorMessageText.contains('auth token') ||
        errorMessageText.contains('userauth') ||
        errorMessageText.contains('unauthorized')) {
      if (_isMounted) {
        _safeSetState(() {
          _clearData();
          _isLoading = false;
          _sessionExpired = true;
          _appTokenExpired = false;
          errorMessage =
              'Your session has ended. Please sign in again to continue using the app.';
          _countdown = 10;
        });
      }
      _startLogoutCountdown();
    } else {
      if (_isMounted) {
        _safeSetState(() {
          _clearData();
          _isLoading = false;
          _sessionExpired = true;
          _appTokenExpired = false;
          errorMessage = 'Authentication failed. Please sign in again.';
          _countdown = 10;
        });
      }
      _startLogoutCountdown();
    }
  }

  void _handleNoData() {
    if (_isMounted) {
      _safeSetState(() {
        _clearData();
        _isLoading = false;
        errorMessage = 'No data available for the selected period.';
      });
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
        _navigateToLogin();
      }
    });
  }

  void _handleError(String error) {
    if (_isMounted) {
      _safeSetState(() {
        _isLoading = false;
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

  // -------------------- Number Formatting --------------------
  String _formatNumberWithoutDecimal(int value) {
    if (value == 0) return '0';

    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '',
      decimalDigits: 0,
    );

    String formatted = formatter.format(value);
    formatted = formatted.trim();

    return formatted;
  }

  // -------------------- UI Widgets --------------------

  // Build the pie chart widget with white background and bottom legend
  Widget _buildPieChart() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chart Title
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(
              'REFERRAL CONTRIBUTION',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Chart Container - WHITE BACKGROUND
          Container(
            decoration: BoxDecoration(
              color: _chartBackground,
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
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // Pie Chart - Animated
                AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: 0.95 + (_animation.value * 0.05),
                      child: Opacity(
                        opacity: _animation.value.clamp(0.0, 1.0),
                        child: SizedBox(
                          height: 220,
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 50,
                              sections: _pieChartSections,
                              pieTouchData: PieTouchData(
                                touchCallback:
                                    (FlTouchEvent event, pieTouchResponse) {
                                      setState(() {
                                        if (!event
                                                .isInterestedForInteractions ||
                                            pieTouchResponse == null ||
                                            pieTouchResponse.touchedSection ==
                                                null) {
                                          _touchedIndex = null;
                                          _preparePieChartSections();
                                          return;
                                        }
                                        _touchedIndex = pieTouchResponse
                                            .touchedSection!
                                            .touchedSectionIndex;
                                        _preparePieChartSections();
                                      });
                                    },
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Total Contributions
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bar_chart, color: _primaryColor, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Total Contributions: ',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                      ),
                      Text(
                        _formatNumberWithoutDecimal(totalContribution),
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),

                // Legend at Bottom
                if (_referralData.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Column(
                      children: _referralData.asMap().entries.map((entry) {
                        final index = entry.key;
                        final data = entry.value;
                        final percentage = totalContribution > 0
                            ? (data.contribution / totalContribution * 100)
                            : 0;

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color:
                                      _chartColors[index % _chartColors.length],
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  data.referralType,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${_formatNumberWithoutDecimal(data.contribution)} (${percentage.toStringAsFixed(1)}%)',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      _chartColors[index % _chartColors.length],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Build Referral Ratio Container (matching dern_ratio_2.png)
  Widget _buildReferralRatioContainer() {
    if (_isLoadingRatio) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _backgroundColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              spreadRadius: 1,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: _primaryColor, strokeWidth: 2),
              const SizedBox(height: 10),
              Text(
                'Loading referral data...',
                style: GoogleFonts.poppins(fontSize: 12, color: _textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    if (_ratioErrorMessage.isNotEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _backgroundColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.orange.withOpacity(0.3)),
        ),
        child: Center(
          child: Text(
            _ratioErrorMessage,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.orange.shade700,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // Extract data from _referralRatioData
    final totalReferrals = _referralRatioData['totalReferrals'] ?? 0;
    final uniqueReferral = _referralRatioData['uniqueReferral'] ?? 0;
    final newReferrals = _referralRatioData['newReferrals'] ?? 0;
    final totalChange = _referralRatioData['totalChange'] ?? 0;
    final uniqueChange = _referralRatioData['uniqueChange'] ?? 0;
    final newChange = _referralRatioData['newChange'] ?? 0;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title - matching the image
          Text(
            'REFERRAL RATIO',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 20),

          // Three Cards Layout - exact format from dern_ratio_2.png
          Row(
            children: [
              // Total Referrals Card
              Expanded(
                child: _buildRatioCard(
                  title: 'TOTAL REFERRALS',
                  value: totalReferrals,
                  changePercentage: totalChange,
                  showDivider: true,
                ),
              ),

              // Unique Referral Card
              Expanded(
                child: _buildRatioCard(
                  title: 'UNIQUE REFERRAL',
                  value: uniqueReferral,
                  changePercentage: uniqueChange,
                  showDivider: true,
                ),
              ),

              // New Referrals Card
              Expanded(
                child: _buildRatioCard(
                  title: 'NEW REFERRALS',
                  value: newReferrals,
                  changePercentage: newChange,
                  showDivider: false,
                ),
              ),
            ],
          ),

          // Last Updated Info
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.access_time, size: 12, color: _textTertiary),
                const SizedBox(width: 6),
                Text(
                  'Updated just now',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: _textTertiary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper Widget for Ratio Card - matching dern_ratio_2.png exactly
  Widget _buildRatioCard({
    required String title,
    required int value,
    required int changePercentage,
    required bool showDivider,
  }) {
    final isNegative = changePercentage < 0;
    final formattedPercentage = '${isNegative ? '▼' : '▲'} ${changePercentage.abs().toString()}%';
    final changeColor = isNegative ? Colors.red : const Color(0xFF4CAF50);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(right: BorderSide(color: _borderColor, width: 1)),
            )
          : null,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Main value - large font (formatted with commas)
          Text(
            _formatNumberWithoutDecimal(value),
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: _textPrimary,
              height: 1.1,
            ),
            textAlign: TextAlign.center,
          ),

          // Percentage change row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isNegative ? Icons.arrow_downward : Icons.arrow_upward,
                size: 14,
                color: changeColor,
              ),
              const SizedBox(width: 4),
              Text(
                formattedPercentage,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: changeColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Title - smaller font
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _textSecondary,
              letterSpacing: 0.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // -------------------- Filter Dialog --------------------
  void _showFilterDialog(BuildContext context) {
    String tempSelectedYear = selectedYear;
    String tempSelectedLocation = selectedLocation;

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
                maxHeight: MediaQuery.of(context).size.height * 0.45,
                minHeight: 250,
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
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.shade300,
                                width: 1,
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
                            child: DropdownButton<String>(
                              value: tempSelectedYear,
                              isExpanded: true,
                              underline: const SizedBox(),
                              borderRadius: BorderRadius.circular(12),
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.black,
                              ),
                              items: years.map((String year) {
                                return DropdownMenuItem<String>(
                                  value: year,
                                  child: Text(year),
                                );
                              }).toList(),
                              onChanged: (String? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    tempSelectedYear = newValue;
                                  });
                                }
                              },
                            ),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.shade300,
                                width: 1,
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
                            child: DropdownButton<String>(
                              value: tempSelectedLocation,
                              isExpanded: true,
                              underline: const SizedBox(),
                              borderRadius: BorderRadius.circular(12),
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.black,
                              ),
                              items: locations.map((String location) {
                                return DropdownMenuItem<String>(
                                  value: location,
                                  child: Text(location),
                                );
                              }).toList(),
                              onChanged: (String? newValue) {
                                if (newValue != null) {
                                  setState(() {
                                    tempSelectedLocation = newValue;
                                  });
                                }
                              },
                            ),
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
                                setState(() {
                                  selectedYear = tempSelectedYear;
                                  selectedLocation = tempSelectedLocation;
                                  _clearData();
                                });
                                Navigator.of(context).pop();
                                _fetchAllData();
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
            'DERN',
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
        body: _appTokenExpired
            ? TokenExpiredScreen(
                message:
                    'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
                title: 'App Update Required',
              )
            : _sessionExpired
            ? _buildSessionExpiredUI()
            : !_isConnected
            ? _buildNoInternetUI()
            : _isLoading
            ? _buildLoadingState()
            : errorMessage.isNotEmpty && apiData.isEmpty
            ? _buildErrorState()
            : _buildMainContent(),
      ),
    );
  }

  Widget _buildMainContent() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          // Header Card
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_headerBackground, Colors.deepPurple.shade700],
              ),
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
                Container(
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
                          _lastUpdated ?? 'N/A',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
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
          ),

          const SizedBox(height: 20),

          // PIE CHART SECTION
          _buildPieChart(),

          const SizedBox(height: 20),

          // REFERRAL RATIO SECTION (matching dern_ratio_2.png exactly)
          _buildReferralRatioContainer(),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // -------------------- Error States --------------------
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
                          'Your session has ended. Please sign in again.',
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
                      Text(
                        "No Internet Connection",
                        style: GoogleFonts.poppins(
                          fontSize: 22,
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
                    onPressed: _fetchAllData,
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
      )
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
                  'Loading',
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
              onPressed: _fetchAllData,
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
}

// Data Model Class
class ReferralContributionData {
  final String referralType;
  final int contribution;

  ReferralContributionData({
    required this.referralType,
    required this.contribution,
  });
}