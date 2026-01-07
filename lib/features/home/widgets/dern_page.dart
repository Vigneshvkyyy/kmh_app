import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class DERNReferralContributionScreen extends StatefulWidget {
  const DERNReferralContributionScreen({super.key});

  @override
  _DERNReferralContributionScreenState createState() =>
      _DERNReferralContributionScreenState();
}

class _DERNReferralContributionScreenState
    extends State<DERNReferralContributionScreen>
    with TickerProviderStateMixin {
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

  // Chart colors for pie chart
  final List<Color> _chartColors = [
    const Color(0xFF7E57C2), // Purple for REF
    const Color(0xFF42A5F5), // Blue for EXT
    const Color(0xFF66BB6A), // Green for Branch
  ];

  // Line colors for referral graph
  final List<Color> _lineColors = [
    const Color(0xFF7E57C2), // Purple - REFERRALS
    const Color(0xFF42A5F5), // Blue - EXTERNALS
    const Color(0xFF66BB6A), // Green - NEW ENTRANTS
  ];

  // Visits line colors
  final List<Color> _visitsLineColors = [
    const Color(0xFF2196F3), // Blue - TOTALV (TotalVisits)
    const Color(0xFFFF9800), // Orange - UNIQUEV (UniqueVisits)
    const Color(0xFF9C27B0), // Purple - NEWV (NewVisits)
  ];

  // Loading states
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
    'totalReferrals': 0,
    'uniqueReferral': 0,
    'newReferrals': 0,
    'totalChange': 0,
    'uniqueChange': 0,
    'newChange': 0,
  };

  // API Data - Monthly Referral Graph Data
  List<MonthlyReferralData> _monthlyGraphData = [];
  double _maxReferralValue = 0;

  // Average data for referral graph
  MonthlyReferralData? _averageReferralData;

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

  // Variables for pie chart
  List<ReferralContributionData> _referralData = [];
  List<PieChartSectionData> _pieChartSections = [];

  // Animation Controllers
  late AnimationController _animationController;
  late Animation<double> _animation;
  late AnimationController _graphAnimationController;
  late Animation<double> _graphAnimation;
  late AnimationController _ratioAnimationController;
  late Animation<double> _ratioAnimation;
  late AnimationController _fadeInController;
  late Animation<double> _fadeInAnimation;

  // Track which section is selected/touched
  int? _touchedIndex;

  // Interactive states
  int? _hoveredLegendIndex;

  // Full screen graph view
  bool _showFullScreenReferralGraph = false;
  bool _showFullScreenVisitsGraph = false;
  late AnimationController _fullScreenAnimationController;
  late Animation<double> _fullScreenAnimation;

  // Visits Data
  Map<String, dynamic> _visitsRatioData = {
    'TotalVisits': 0, // Changed from 'totalVisits'
    'UniqueVisits': 0, // Changed from 'uniqueVisits'
    'NewVisits': 0, // Changed from 'newVisits'
    'TVP': 0, // Changed from 'totalChange'
    'UVP': 0, // Changed from 'uniqueChange'
    'NVP': 0, // Changed from 'newChange'
  };

  List<MonthlyVisitData> _monthlyVisitGraphData = [];
  double _maxVisitsValue = 0;

  // Average data for visits graph
  MonthlyVisitData? _averageVisitData;

  // Loading states for individual sections
  bool _isLoadingPieChart = true;
  bool _isLoadingReferralRatio = true;
  bool _isLoadingReferralGraph = true;
  bool _isLoadingVisitsRatio = true;
  bool _isLoadingVisitsGraph = true;

  // Number of months to show initially
  final int _initialVisibleMonths = 4;

  // Value animation for number counting
  late AnimationController _numberAnimationController;
  late Animation<double> _numberAnimation;

  // Animated values for stats
  late AnimationController _statsAnimationController;
  late Animation<double> _statsAnimation;

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');

    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri", "Medavakkam"];

    // Initialize animation controllers
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    );

    _graphAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _graphAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _graphAnimationController,
        curve: Curves.easeInOutCubic,
      ),
    );

    _ratioAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _ratioAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ratioAnimationController,
        curve: Curves.easeOutBack,
      ),
    );

    _fadeInController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeInAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeInController, curve: Curves.easeIn));

    // Full screen animation controller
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

    // Number animation controller
    _numberAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _numberAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _numberAnimationController,
        curve: Curves.easeOut,
      ),
    );

    // Stats animation controller
    _statsAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _statsAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _statsAnimationController,
        curve: Curves.easeOutCubic,
      ),
    );

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Fetch all data immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchAllDataSequentially();
    });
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
    _monthlyGraphData.clear();
    _maxReferralValue = 0;
    _averageReferralData = null;
    _hoveredLegendIndex = null;

    // Clear visits data
    _monthlyVisitGraphData.clear();
    _maxVisitsValue = 0;
    _averageVisitData = null;
    _visitsRatioData = {
      'TotalVisits': 0,
      'UniqueVisits': 0,
      'NewVisits': 0,
      'TVP': 0,
      'UVP': 0,
      'NVP': 0,
    };
  }

  Future<void> _fetchAllDataSequentially() async {
    try {
      // Show main loading
      if (_isMounted) {
        _safeSetState(() {
          _isLoading = true;
          errorMessage = '';
        });
      }

      // Fetch data in sequence for better UX
      // 1. First load Pie Chart data
      await _fetchReferralContributionData();

      // 2. Then load Referral Ratio data
      await _fetchReferralRatioData();

      // 3. Then load Referral Graph data
      await _fetchMonthlyReferralData();

      // 4. Then load Visits Ratio data
      await _fetchVisitsRatioData();

      // 5. Finally load Visits Graph data
      await _fetchMonthlyVisitsData();

      if (_isMounted) {
        _safeSetState(() {
          _isLoading = false;

          // Start animations
          _fadeInController.forward();
          _numberAnimationController.forward();
          _statsAnimationController.forward();
          _animationController.reset();
          _animationController.forward();
          _graphAnimationController.reset();
          _graphAnimationController.forward();
          _ratioAnimationController.reset();
          _ratioAnimationController.forward();
        });
      }
    } catch (e) {
      print("Error fetching data sequentially: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoading = false;
          errorMessage = "Failed to load data: ${e.toString()}";
        });
      }
    }
  }

  // Get the last N months data for display
  List<MonthlyReferralData> get _visibleMonthlyGraphData {
    if (_monthlyGraphData.isEmpty) return [];

    // Filter out 'Average' entry
    final actualMonths = _monthlyGraphData
        .where((data) => data.month != 'Average')
        .toList();

    if (actualMonths.isEmpty) return [];

    // Show last N months
    return actualMonths.length <= _initialVisibleMonths
        ? actualMonths
        : actualMonths.sublist(
            max(0, actualMonths.length - _initialVisibleMonths),
          );
  }

  List<MonthlyVisitData> get _visibleMonthlyVisitGraphData {
    if (_monthlyVisitGraphData.isEmpty) return [];

    // Filter out the 'Average' entry
    final actualMonths = _monthlyVisitGraphData
        .where((data) => data.month != 'Average')
        .toList();

    if (actualMonths.isEmpty) return [];

    // Show last N months
    return actualMonths.length <= _initialVisibleMonths
        ? actualMonths
        : actualMonths.sublist(
            max(0, actualMonths.length - _initialVisibleMonths),
          );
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
        await _fetchAllDataSequentially();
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
    _graphAnimationController.dispose();
    _ratioAnimationController.dispose();
    _fadeInController.dispose();
    _fullScreenAnimationController.dispose();
    _numberAnimationController.dispose();
    _statsAnimationController.dispose();
    super.dispose();
  }

  // -------------------- API Methods --------------------

  Future<void> _fetchReferralContributionData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingPieChart = true;
      });
    }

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
        _isLoadingPieChart = false;
        errorMessage = 'No internet connection.';
      });
      return;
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

        if (_isMounted) {
          _safeSetState(() {
            _isLoadingPieChart = false;
          });
        }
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

  Future<void> _fetchReferralRatioData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingReferralRatio = true;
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

        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralRatio = false;
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralRatio = false;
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
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralRatio = false;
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
            _isLoadingReferralRatio = false;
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
      }
    } catch (e) {
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingReferralRatio = false;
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
    }
  }

  Future<void> _fetchMonthlyReferralData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingReferralGraph = true;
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

      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.dernMonthlyReferral,
            queryParams: {"year": selectedYear, "location": locationCode},
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print("Monthly Referral API Response: $responseData");
        _processMonthlyApiData(responseData);

        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralGraph = false;
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralGraph = false;
            _monthlyGraphData = [];
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralGraph = false;
            _monthlyGraphData = [];
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingReferralGraph = false;
            _monthlyGraphData = [];
          });
        }
      }
    } catch (e) {
      print("Error fetching monthly data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingReferralGraph = false;
          _monthlyGraphData = [];
        });
      }
    }
  }

  Future<void> _fetchVisitsRatioData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingVisitsRatio = true;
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

      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.dernVisitRatio,
            queryParams: {"year": selectedYear, "location": locationCode},
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print("Visits Ratio API Response: $responseData");
        _processVisitsRatioApiData(responseData);

        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsRatio = false;
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsRatio = false;
            _visitsRatioData = {
              'TotalVisits': 0,
              'UniqueVisits': 0,
              'NewVisits': 0,
              'TVP': 0,
              'UVP': 0,
              'NVP': 0,
            };
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsRatio = false;
            _visitsRatioData = {
              'TotalVisits': 0,
              'UniqueVisits': 0,
              'NewVisits': 0,
              'TVP': 0,
              'UVP': 0,
              'NVP': 0,
            };
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsRatio = false;
            _visitsRatioData = {
              'TotalVisits': 0,
              'UniqueVisits': 0,
              'NewVisits': 0,
              'TVP': 0,
              'UVP': 0,
              'NVP': 0,
            };
          });
        }
      }
    } catch (e) {
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingVisitsRatio = false;
          _visitsRatioData = {
            'TotalVisits': 0,
            'UniqueVisits': 0,
            'NewVisits': 0,
            'TVP': 0,
            'UVP': 0,
            'NVP': 0,
          };
        });
      }
    }
  }

  Future<void> _fetchMonthlyVisitsData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingVisitsGraph = true;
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

      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.dernMonthlyVisits,
            queryParams: {"year": selectedYear, "location": locationCode},
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print("Monthly Visits API Response: $responseData");
        _processMonthlyVisitsApiData(responseData);

        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsGraph = false;
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsGraph = false;
            _monthlyVisitGraphData = [];
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsGraph = false;
            _monthlyVisitGraphData = [];
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisitsGraph = false;
            _monthlyVisitGraphData = [];
          });
        }
      }
    } catch (e) {
      print("Error fetching monthly visits data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingVisitsGraph = false;
          _monthlyVisitGraphData = [];
        });
      }
    }
  }

  void _processMonthlyApiData(dynamic responseData) {
    try {
      List<dynamic> dataList = [];

      // Handle different API response formats
      if (responseData is List) {
        dataList = responseData;
      } else if (responseData is Map) {
        // Check various possible keys
        if (responseData['data'] is List) {
          dataList = responseData['data'];
        } else if (responseData['monthlyData'] is List) {
          dataList = responseData['monthlyData'];
        } else if (responseData['referralData'] is List) {
          dataList = responseData['referralData'];
        } else {
          // Try to extract any list from the map
          for (var value in responseData.values) {
            if (value is List) {
              dataList = value;
              break;
            }
          }
        }
      } else if (responseData is String) {
        try {
          final decoded = jsonDecode(responseData);
          if (decoded is List) {
            dataList = decoded;
          } else if (decoded is Map) {
            if (decoded['data'] is List) {
              dataList = decoded['data'];
            } else if (decoded['monthlyData'] is List) {
              dataList = decoded['monthlyData'];
            } else if (decoded['referralData'] is List) {
              dataList = decoded['referralData'];
            } else {
              // Try to extract any list
              for (var value in decoded.values) {
                if (value is List) {
                  dataList = value;
                  break;
                }
              }
            }
          }
        } catch (e) {
          print("Error parsing JSON string: $e");
        }
      }

      print("Processed data list length: ${dataList.length}");

      final List<MonthlyReferralData> processedData = [];
      double maxVal = 0;
      MonthlyReferralData? averageData;

      // Track month-year pairs for sorting
      final Map<String, Map<String, dynamic>> monthYearMap = {};

      // Process each month from API dataList
      for (var item in dataList) {
        if (item is Map) {
          String monthYear = item['MonthYear']?.toString() ?? '';

          // Check if this is the average data
          if (monthYear.toLowerCase().contains('average') ||
              monthYear.toLowerCase().contains('avg')) {
            // Use correct key names from your JSON
            int referrals = _extractIntValue(item, ['Referral']);
            int externals = _extractIntValue(item, ['Extrenal']);
            int newEntrants = _extractIntValue(item, ['NewExtrenal']);

            averageData = MonthlyReferralData(
              month: 'Average',
              referrals: referrals,
              externals: externals,
              newEntrants: newEntrants,
            );
            print(
              "Found average data: Referrals=$referrals, Externals=$externals, NewEntrants=$newEntrants",
            );
            continue;
          }

          // Extract month and year from MonthYear format (e.g., "Apr 2025")
          String monthName = monthYear;
          String year = '';
          if (monthYear.contains(' ')) {
            final parts = monthYear.split(' ');
            monthName = parts[0];
            year = parts.length > 1 ? parts[1] : selectedYear;
          }
          if (monthName.length > 3) {
            monthName = monthName.substring(0, 3);
          }

          // Use correct key names from your JSON
          int referrals = _extractIntValue(item, ['Referral']);
          int externals = _extractIntValue(item, ['Extrenal']);
          int newEntrants = _extractIntValue(item, ['NewExtrenal']);

          // Store with month-year as key for sorting
          monthYearMap[monthYear] = {
            'monthName': monthName,
            'year': year,
            'referrals': referrals,
            'externals': externals,
            'newEntrants': newEntrants,
          };
        }
      }

      // Sort by date (chronological order)
      final sortedKeys = monthYearMap.keys.toList()
        ..sort((a, b) {
          // Parse month-year strings for comparison
          try {
            final dateA = DateFormat('MMM yyyy').parse(a);
            final dateB = DateFormat('MMM yyyy').parse(b);
            return dateA.compareTo(dateB);
          } catch (e) {
            // Fallback string comparison
            return a.compareTo(b);
          }
        });

      // Create sorted data list
      for (var key in sortedKeys) {
        final data = monthYearMap[key]!;
        final referralData = MonthlyReferralData(
          month: data['monthName']!,
          referrals: data['referrals']!,
          externals: data['externals']!,
          newEntrants: data['newEntrants']!,
        );

        processedData.add(referralData);

        maxVal = max(maxVal, data['referrals']!.toDouble());
        maxVal = max(maxVal, data['externals']!.toDouble());
        maxVal = max(maxVal, data['newEntrants']!.toDouble());
      }

      // If no average data found, calculate it
      if (averageData == null && processedData.isNotEmpty) {
        int totalReferrals = 0;
        int totalExternals = 0;
        int totalNewEntrants = 0;

        for (var data in processedData) {
          totalReferrals += data.referrals;
          totalExternals += data.externals;
          totalNewEntrants += data.newEntrants;
        }

        int count = processedData.length;
        averageData = MonthlyReferralData(
          month: 'Average',
          referrals: (totalReferrals / count).round(),
          externals: (totalExternals / count).round(),
          newEntrants: (totalNewEntrants / count).round(),
        );
      }

      if (_isMounted) {
        setState(() {
          _monthlyGraphData = processedData;
          _averageReferralData = averageData;

          // Set Y-axis based on max value
          _maxReferralValue = maxVal > 0 ? (maxVal / 20).ceil() * 20.0 : 80.0;
          _maxReferralValue = _maxReferralValue * 1.1;
        });

        print("Graph data loaded: ${_monthlyGraphData.length} months");
      }
    } catch (e) {
      print("Error processing monthly API data: $e");
      if (_isMounted) {
        setState(() {
          _monthlyGraphData = [];
        });
      }
    }
  }

  void _processVisitsRatioApiData(dynamic data) {
    try {
      if (data is List && data.isNotEmpty) {
        final firstItem = data[0];

        int totalVisits = 0;
        int uniqueVisits = 0;
        int newVisits = 0;
        int totalChange = 0; // TVP
        int uniqueChange = 0; // UVP
        int newChange = 0; // NVP

        if (firstItem is Map) {
          // Use correct key names from your JSON - matching the sample data
          totalVisits = _extractIntValue(firstItem, ['TotalVisits']);
          uniqueVisits = _extractIntValue(firstItem, ['UniqueVisits']);
          newVisits = _extractIntValue(firstItem, ['NewVisits']);
          totalChange = _extractIntValue(firstItem, ['TVP']);
          uniqueChange = _extractIntValue(firstItem, ['UVP']);
          newChange = _extractIntValue(firstItem, ['NVP']);
        }

        setState(() {
          _visitsRatioData = {
            'TotalVisits': totalVisits,
            'UniqueVisits': uniqueVisits,
            'NewVisits': newVisits,
            'TVP': totalChange,
            'UVP': uniqueChange,
            'NVP': newChange,
          };
        });
      } else if (data is Map && data.isNotEmpty) {
        // Use correct key names from your JSON - matching the sample data
        int totalVisits = _extractIntValue(data, ['TotalVisits']);
        int uniqueVisits = _extractIntValue(data, ['UniqueVisits']);
        int newVisits = _extractIntValue(data, ['NewVisits']);
        int totalChange = _extractIntValue(data, ['TVP']);
        int uniqueChange = _extractIntValue(data, ['UVP']);
        int newChange = _extractIntValue(data, ['NVP']);

        setState(() {
          _visitsRatioData = {
            'TotalVisits': totalVisits,
            'UniqueVisits': uniqueVisits,
            'NewVisits': newVisits,
            'TVP': totalChange,
            'UVP': uniqueChange,
            'NVP': newChange,
          };
        });
      } else if (data is String) {
        try {
          final decodedData = jsonDecode(data);
          _processVisitsRatioApiData(decodedData);
          return;
        } catch (e) {
          throw Exception('Failed to parse JSON string: $e');
        }
      } else {
        setState(() {
          _visitsRatioData = {
            'TotalVisits': 0,
            'UniqueVisits': 0,
            'NewVisits': 0,
            'TVP': 0,
            'UVP': 0,
            'NVP': 0,
          };
        });
      }
    } catch (e) {
      print("Error processing visits ratio data: $e");
      setState(() {
        _visitsRatioData = {
          'TotalVisits': 0,
          'UniqueVisits': 0,
          'NewVisits': 0,
          'TVP': 0,
          'UVP': 0,
          'NVP': 0,
        };
      });
    }
  }

  void _processMonthlyVisitsApiData(dynamic responseData) {
    try {
      List<dynamic> dataList = [];

      if (responseData is List) {
        dataList = responseData;
      } else if (responseData is Map && responseData['data'] is List) {
        dataList = responseData['data'];
      } else if (responseData is String) {
        try {
          final decoded = jsonDecode(responseData);
          if (decoded is List) {
            dataList = decoded;
          } else if (decoded is Map && decoded['data'] is List) {
            dataList = decoded['data'];
          }
        } catch (e) {
          print("Error parsing JSON: $e");
        }
      }

      final List<MonthlyVisitData> processedData = [];
      double maxVal = 0;
      MonthlyVisitData? averageData;

      // Track month-year pairs for sorting
      final Map<String, Map<String, dynamic>> monthYearMap = {};

      // Process each month from API
      for (var item in dataList) {
        if (item is Map) {
          String monthYear = item['MonthYear']?.toString() ?? '';

          // Check if this is the average data
          if (monthYear.toLowerCase().contains('average') ||
              monthYear.toLowerCase().contains('avg')) {
            // Use correct key names from your JSON
            int totalVisits = _extractIntValue(item, ['TotalVisits']);
            int uniqueVisits = _extractIntValue(item, ['UniqueVisits']);
            int newVisits = _extractIntValue(item, ['NewVisits']);

            averageData = MonthlyVisitData(
              month: 'Average',
              totalVisits: totalVisits,
              uniqueVisits: uniqueVisits,
              newVisits: newVisits,
            );
            continue;
          }

          // Extract month and year from MonthYear format
          String monthName = monthYear;
          String year = '';
          if (monthYear.contains(' ')) {
            final parts = monthYear.split(' ');
            monthName = parts[0];
            year = parts.length > 1 ? parts[1] : selectedYear;
          }
          if (monthName.length > 3) {
            monthName = monthName.substring(0, 3);
          }

          // Use correct key names from your JSON
          int totalVisits = _extractIntValue(item, ['TotalVisits']);
          int uniqueVisits = _extractIntValue(item, ['UniqueVisits']);
          int newVisits = _extractIntValue(item, ['NewVisits']);

          // Store with month-year as key for sorting
          monthYearMap[monthYear] = {
            'monthName': monthName,
            'year': year,
            'totalVisits': totalVisits,
            'uniqueVisits': uniqueVisits,
            'newVisits': newVisits,
          };
        }
      }

      // Sort by date (chronological order)
      final sortedKeys = monthYearMap.keys.toList()
        ..sort((a, b) {
          // Parse month-year strings for comparison
          try {
            final dateA = DateFormat('MMM yyyy').parse(a);
            final dateB = DateFormat('MMM yyyy').parse(b);
            return dateA.compareTo(dateB);
          } catch (e) {
            // Fallback string comparison
            return a.compareTo(b);
          }
        });

      // Create sorted data list
      for (var key in sortedKeys) {
        final data = monthYearMap[key]!;
        final visitData = MonthlyVisitData(
          month: data['monthName']!,
          totalVisits: data['totalVisits']!,
          uniqueVisits: data['uniqueVisits']!,
          newVisits: data['newVisits']!,
        );

        processedData.add(visitData);

        maxVal = max(maxVal, data['totalVisits']!.toDouble());
        maxVal = max(maxVal, data['uniqueVisits']!.toDouble());
        maxVal = max(maxVal, data['newVisits']!.toDouble());
      }

      // If no average data found in API, calculate it from the monthly data
      if (averageData == null && processedData.isNotEmpty) {
        int totalTotalVisits = 0;
        int totalUniqueVisits = 0;
        int totalNewVisits = 0;

        for (var data in processedData) {
          totalTotalVisits += data.totalVisits;
          totalUniqueVisits += data.uniqueVisits;
          totalNewVisits += data.newVisits;
        }

        int count = processedData.length;
        averageData = MonthlyVisitData(
          month: 'Average',
          totalVisits: (totalTotalVisits / count).round(),
          uniqueVisits: (totalUniqueVisits / count).round(),
          newVisits: (totalNewVisits / count).round(),
        );
      }

      if (_isMounted) {
        setState(() {
          _monthlyVisitGraphData = processedData;
          _averageVisitData = averageData;

          // Set Y-axis based on max value
          _maxVisitsValue = maxVal > 0 ? (maxVal / 20).ceil() * 20.0 : 80.0;
          _maxVisitsValue = _maxVisitsValue * 1.1;
        });
      }
    } catch (e) {
      print("Error processing monthly visits API data: $e");
      if (_isMounted) {
        setState(() {
          _monthlyVisitGraphData = [];
        });
      }
    }
  }

  void _processApiData(dynamic data) {
    try {
      if (data is List) {
        if (data.isEmpty) {
          _safeSetState(() {
            apiData = [];
            totalContribution = 0;
            _lastUpdated = DateFormat(
              "MMM dd, yyyy HH:mm",
            ).format(DateTime.now());
            _referralData = [];
            _pieChartSections = [];
          });
          return;
        }

        apiData = data;
        totalContribution = 0;
        _referralData = [];

        for (var item in data) {
          // Use correct key names
          dynamic contributionValue = item['Contribution'] ?? 0;

          if (contributionValue != null && contributionValue != 0) {
            try {
              final contribution = int.parse(contributionValue.toString());
              totalContribution += contribution;

              // Use correct key names
              String referralType =
                  item['ReferralType']?.toString() ??
                  item['Type']?.toString() ??
                  'Unknown';

              _referralData.add(
                ReferralContributionData(
                  referralType: referralType,
                  contribution: contribution,
                ),
              );
            } catch (e) {
              print("Error parsing contribution: $e");
            }
          }
        }

        _preparePieChartSections();
        _lastUpdated = DateFormat("MMM dd, yyyy HH:mm").format(DateTime.now());

        _safeSetState(() {
          errorMessage = _referralData.isEmpty
              ? 'No contribution data found'
              : '';
        });
      } else {
        _safeSetState(() {
          errorMessage =
              'Invalid data format received from API: ${data.runtimeType}';
        });
      }
    } catch (e) {
      _safeSetState(() {
        errorMessage = 'Error processing data: $e';
      });
    }
  }

  void _processRatioApiData(dynamic data) {
    try {
      if (data is List && data.isNotEmpty) {
        final firstItem = data[0];

        int totalReferrals = 0;
        int uniqueReferral = 0;
        int newReferrals = 0;
        int totalChange = 0;
        int uniqueChange = 0;
        int newChange = 0;

        if (firstItem is Map) {
          // Use correct key names from ratio API
          totalReferrals = _extractIntValue(firstItem, ['TotalReferral']);
          uniqueReferral = _extractIntValue(firstItem, ['UniqueReferral']);
          newReferrals = _extractIntValue(firstItem, ['NewReferral']);
          totalChange = _extractIntValue(firstItem, ['TRP']);
          uniqueChange = _extractIntValue(firstItem, ['URP']);
          newChange = _extractIntValue(firstItem, ['NRP']);
        }

        setState(() {
          _referralRatioData = {
            'totalReferrals': totalReferrals,
            'uniqueReferral': uniqueReferral,
            'newReferrals': newReferrals,
            'totalChange': totalChange,
            'uniqueChange': uniqueChange,
            'newChange': newChange,
          };
        });
      } else if (data is Map && data.isNotEmpty) {
        // Use correct key names from ratio API
        int totalReferrals = _extractIntValue(data, ['TotalReferral']);
        int uniqueReferral = _extractIntValue(data, ['UniqueReferral']);
        int newReferrals = _extractIntValue(data, ['NewReferral']);
        int totalChange = _extractIntValue(data, ['TRP']);
        int uniqueChange = _extractIntValue(data, ['URP']);
        int newChange = _extractIntValue(data, ['NRP']);

        setState(() {
          _referralRatioData = {
            'totalReferrals': totalReferrals,
            'uniqueReferral': uniqueReferral,
            'newReferrals': newReferrals,
            'totalChange': totalChange,
            'uniqueChange': uniqueChange,
            'newChange': newChange,
          };
        });
      } else if (data is String) {
        try {
          final decodedData = jsonDecode(data);
          _processRatioApiData(decodedData);
          return;
        } catch (e) {
          throw Exception('Failed to parse JSON string: $e');
        }
      } else {
        setState(() {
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
    } catch (e) {
      setState(() {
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
  }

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
    _pieChartSections = _referralData.asMap().entries.map((entry) {
      final index = entry.key;
      final data = entry.value;
      final percentage = totalContribution > 0
          ? (data.contribution / totalContribution * 100)
          : 0;

      final isTouched = index == _touchedIndex;
      final radius = isTouched ? 85.0 : 70.0;

      return PieChartSectionData(
        color: _chartColors[index % _chartColors.length],
        value: data.contribution.toDouble(),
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

  Widget _buildTopContainer() {
    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildUpdateInfo(),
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
                            children: [
                              Icon(
                                Icons.location_on,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                selectedLocation,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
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
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // 1. PIE CHART SECTION (First)
  Widget _buildPieChartSection() {
    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'REFERRAL CONTRIBUTION',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_isLoadingPieChart)
                    _buildSectionLoader('Loading contribution data...')
                  else if (errorMessage.isNotEmpty && apiData.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Center(
                        child: Text(
                          errorMessage,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: _textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    Column(
                      children: [
                        AnimatedBuilder(
                          animation: _animationController,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: 0.8 + (_animation.value * 0.2),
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
                                            (
                                              FlTouchEvent event,
                                              pieTouchResponse,
                                            ) {
                                              setState(() {
                                                if (!event
                                                        .isInterestedForInteractions ||
                                                    pieTouchResponse == null ||
                                                    pieTouchResponse
                                                            .touchedSection ==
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
                        const SizedBox(height: 20),
                        AnimatedBuilder(
                          animation: _ratioAnimationController,
                          builder: (context, child) {
                            return Transform.translate(
                              offset: Offset(
                                0,
                                30 * (1 - _ratioAnimation.value),
                              ),
                              child: Opacity(
                                opacity: _ratioAnimation.value.clamp(0.0, 1.0),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 20,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _primaryColor.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _primaryColor.withOpacity(0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.bar_chart,
                                        color: _primaryColor,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Total Contributions: ',
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: _textPrimary,
                                        ),
                                      ),
                                      AnimatedBuilder(
                                        animation: _numberAnimationController,
                                        builder: (context, child) {
                                          final animatedValue =
                                              (totalContribution *
                                                      _numberAnimation.value)
                                                  .round();
                                          return Text(
                                            _formatNumberWithoutDecimal(
                                              animatedValue,
                                            ),
                                            style: GoogleFonts.poppins(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: _primaryColor,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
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
                              children: _referralData.asMap().entries.map((
                                entry,
                              ) {
                                final index = entry.key;
                                final data = entry.value;
                                final percentage = totalContribution > 0
                                    ? (data.contribution /
                                          totalContribution *
                                          100)
                                    : 0;

                                return AnimatedBuilder(
                                  animation: _animationController,
                                  builder: (context, child) {
                                    return Opacity(
                                      opacity: _animation.value.clamp(0.0, 1.0),
                                      child: Transform.translate(
                                        offset: Offset(
                                          20 * (1 - _animation.value),
                                          0,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 12,
                                                height: 12,
                                                decoration: BoxDecoration(
                                                  color:
                                                      _chartColors[index %
                                                          _chartColors.length],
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
                                                      _chartColors[index %
                                                          _chartColors.length],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // 2. REFERRAL RATIO SECTION
  Widget _buildReferralRatioSection() {
    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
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
              child: _buildReferralRatioContent(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReferralRatioContent() {
    // Check loading state
    if (_isLoadingReferralRatio) {
      return _buildSectionLoader('Loading referral ratio data...');
    }

    final totalReferrals = _referralRatioData['totalReferrals'] ?? 0;
    final uniqueReferral = _referralRatioData['uniqueReferral'] ?? 0;
    final newReferrals = _referralRatioData['newReferrals'] ?? 0;
    final totalChange = _referralRatioData['totalChange'] ?? 0;
    final uniqueChange = _referralRatioData['uniqueChange'] ?? 0;
    final newChange = _referralRatioData['newChange'] ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'REFERRAL RATIO',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
                letterSpacing: 0.5,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.trending_up, size: 14, color: Colors.green),
                  const SizedBox(width: 6),
                  Text(
                    'Performance',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        AnimatedBuilder(
          animation: _ratioAnimationController,
          builder: (context, child) {
            return Transform.scale(
              scale: 0.9 + (_ratioAnimation.value * 0.1),
              child: Opacity(
                opacity: _ratioAnimation.value.clamp(0.0, 1.0),
                child: Row(
                  children: [
                    _buildAnimatedRatioCard(
                      title: 'TOTAL\nREFERRALS',
                      value: totalReferrals,
                      changePercentage: totalChange,
                      showDivider: true,
                      index: 0,
                    ),
                    _buildAnimatedRatioCard(
                      title: 'UNIQUE\nREFERRAL',
                      value: uniqueReferral,
                      changePercentage: uniqueChange,
                      showDivider: true,
                      index: 1,
                    ),
                    _buildAnimatedRatioCard(
                      title: 'NEW\nREFERRALS',
                      value: newReferrals,
                      changePercentage: newChange,
                      showDivider: false,
                      index: 2,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // 3. REFERRAL GRAPH SECTION
  Widget _buildReferralGraphSection() {
    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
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
              child: _buildDoctorsReferredGraph(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDoctorsReferredGraph() {
    // Check loading state
    if (_isLoadingReferralGraph) {
      return _buildSectionLoader('Loading referral graph data...');
    }

    final hasData = _monthlyGraphData.isNotEmpty;
    final visibleData = _visibleMonthlyGraphData;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DOCTORS REFERRED',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                    letterSpacing: 0.5,
                  ),
                ),
                if (visibleData.isNotEmpty)
                  Text(
                    'Showing last ${visibleData.length} months',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: _textTertiary,
                    ),
                  ),
              ],
            ),
            if (hasData)
              InkWell(
                onTap: () {
                  setState(() {
                    _showFullScreenReferralGraph = true;
                  });
                  _fullScreenAnimationController.forward();
                },
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CustomPaint(
                      painter: _FullScreenIconPainter(color: _primaryColor),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (!hasData)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Center(
              child: Text(
                'No monthly referral data available',
                style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
              ),
            ),
          )
        else
          AnimatedBuilder(
            animation: _graphAnimationController,
            builder: (context, child) {
              return Transform.scale(
                scale: 0.95 + (_graphAnimation.value * 0.05),
                child: Opacity(
                  opacity: _graphAnimation.value.clamp(0.0, 1.0),
                  child: SizedBox(
                    height: 320,
                    child: SfCartesianChart(
                      plotAreaBorderWidth: 0,
                      margin: const EdgeInsets.only(
                        top: 10,
                        bottom: 30,
                        right: 20,
                        left: 20,
                      ),
                      primaryXAxis: CategoryAxis(
                        majorGridLines: const MajorGridLines(width: 0),
                        labelPlacement: LabelPlacement.onTicks,
                        axisLine: AxisLine(
                          width: 1,
                          color: _borderColor.withOpacity(0.5),
                        ),
                        majorTickLines: const MajorTickLines(size: 0),
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      primaryYAxis: NumericAxis(
                        minimum: 0,
                        maximum: _maxReferralValue,
                        interval: _maxReferralValue / 4,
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
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                        labelFormat: '{value}',
                      ),
                      series: _getReferralChartSeries(),
                    ),
                  ),
                ),
              );
            },
          ),
        if (hasData && _averageReferralData != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              children: [
                // Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (index) {
                    final labels = ['REFERRALS', 'EXTERNALS', 'NEW ENTRANTS'];
                    final avgValues = [
                      _averageReferralData!.referrals,
                      _averageReferralData!.externals,
                      _averageReferralData!.newEntrants,
                    ];

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _hoveredLegendIndex = _hoveredLegendIndex == index
                              ? null
                              : index;
                        });
                      },
                      child: MouseRegion(
                        onEnter: (_) =>
                            setState(() => _hoveredLegendIndex = index),
                        onExit: (_) =>
                            setState(() => _hoveredLegendIndex = null),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            decoration: BoxDecoration(
                              color: _hoveredLegendIndex == index
                                  ? _lineColors[index].withOpacity(0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: _hoveredLegendIndex == index
                                  ? Border.all(
                                      color: _lineColors[index],
                                      width: 1,
                                    )
                                  : null,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: _lineColors[index],
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1,
                                    ),
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      labels[index],
                                      style: GoogleFonts.poppins(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w600,
                                        color: _lineColors[index],
                                      ),
                                    ),
                                    Text(
                                      'Avg: ${avgValues[index]}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                // Average indicator
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 2,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade600,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                      Text(
                        'Dashed lines show monthly averages',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 4. VISITS RATIO SECTION
  Widget _buildVisitsRatioSection() {
    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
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
              child: _buildTotalVisitsContent(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTotalVisitsContent() {
    // Check loading state
    if (_isLoadingVisitsRatio) {
      return _buildSectionLoader('Loading visits data...');
    }

    // CORRECTED: Using the exact keys from the JSON data
    final totalVisits = _visitsRatioData['TotalVisits'] ?? 0;
    final uniqueVisits = _visitsRatioData['UniqueVisits'] ?? 0;
    final newVisits = _visitsRatioData['NewVisits'] ?? 0;
    final totalChange = _visitsRatioData['TVP'] ?? 0; // TVP
    final uniqueChange = _visitsRatioData['UVP'] ?? 0; // UVP
    final newChange = _visitsRatioData['NVP'] ?? 0; // NVP

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'VISITS RATIO',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
                letterSpacing: 0.5,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF2196F3).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF2196F3).withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.trending_up,
                    size: 14,
                    color: const Color(0xFF2196F3),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Performance',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF2196F3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        AnimatedBuilder(
          animation: _ratioAnimationController,
          builder: (context, child) {
            return Transform.scale(
              scale: 0.9 + (_ratioAnimation.value * 0.1),
              child: Opacity(
                opacity: _ratioAnimation.value.clamp(0.0, 1.0),
                child: Row(
                  children: [
                    _buildAnimatedVisitsCard(
                      title: 'TOTAL\nVISITS',
                      value: totalVisits,
                      changePercentage: totalChange, // TVP
                      showDivider: true,
                      index: 0,
                    ),
                    _buildAnimatedVisitsCard(
                      title: 'UNIQUE\nVISITS',
                      value: uniqueVisits,
                      changePercentage: uniqueChange, // UVP
                      showDivider: true,
                      index: 1,
                    ),
                    _buildAnimatedVisitsCard(
                      title: 'NEW\nVISITS',
                      value: newVisits,
                      changePercentage: newChange, // NVP
                      showDivider: false,
                      index: 2,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // 5. VISITS GRAPH SECTION
  Widget _buildVisitsGraphSection() {
    return AnimatedBuilder(
      animation: _fadeInController,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _fadeInAnimation.value)),
            child: Container(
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
              child: _buildDoctorsVisitsGraph(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDoctorsVisitsGraph() {
    // Check loading state
    if (_isLoadingVisitsGraph) {
      return _buildSectionLoader('Loading visits graph data...');
    }

    final hasData = _monthlyVisitGraphData.isNotEmpty;
    final visibleData = _visibleMonthlyVisitGraphData;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DOCTOR VISITS',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                    letterSpacing: 0.5,
                  ),
                ),
                if (visibleData.isNotEmpty)
                  Text(
                    'Showing last ${visibleData.length} months',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: _textTertiary,
                    ),
                  ),
              ],
            ),
            if (hasData)
              InkWell(
                onTap: () {
                  setState(() {
                    _showFullScreenVisitsGraph = true;
                  });
                  _fullScreenAnimationController.forward();
                },
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2196F3).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: const Color(0xFF2196F3).withOpacity(0.2),
                    ),
                  ),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CustomPaint(
                      painter: _FullScreenIconPainter(
                        color: const Color(0xFF2196F3),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (!hasData)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Center(
              child: Text(
                'No visits data available',
                style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
              ),
            ),
          )
        else
          AnimatedBuilder(
            animation: _graphAnimationController,
            builder: (context, child) {
              return Transform.scale(
                scale: 0.95 + (_graphAnimation.value * 0.05),
                child: Opacity(
                  opacity: _graphAnimation.value.clamp(0.0, 1.0),
                  child: SizedBox(
                    height: 320,
                    child: SfCartesianChart(
                      plotAreaBorderWidth: 0,
                      margin: const EdgeInsets.only(
                        top: 10,
                        bottom: 30,
                        right: 20,
                        left: 20,
                      ),
                      primaryXAxis: CategoryAxis(
                        majorGridLines: const MajorGridLines(width: 0),
                        labelPlacement: LabelPlacement.onTicks,
                        axisLine: AxisLine(
                          width: 1,
                          color: _borderColor.withOpacity(0.5),
                        ),
                        majorTickLines: const MajorTickLines(size: 0),
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      primaryYAxis: NumericAxis(
                        minimum: 0,
                        maximum: _maxVisitsValue,
                        interval: _maxVisitsValue / 4,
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
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      series: _getVisitsChartSeries(),
                    ),
                  ),
                ),
              );
            },
          ),
        if (hasData && _averageVisitData != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              children: [
                // Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (index) {
                    final labels = ['TOTAL', 'UNIQUE', 'NEW'];
                    final avgValues = [
                      _averageVisitData!.totalVisits,
                      _averageVisitData!.uniqueVisits,
                      _averageVisitData!.newVisits,
                    ];

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: _visitsLineColors[index],
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                labels[index],
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _visitsLineColors[index],
                                ),
                              ),
                              Text(
                                'Avg: ${avgValues[index]}',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ),
                // Average indicator
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 2,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade600,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                      Text(
                        'Dashed lines show monthly averages',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFullScreenReferralGraph() {
    // Get all months data (excluding Average)
    final fullData = _monthlyGraphData
        .where((data) => data.month != 'Average')
        .toList();

    if (fullData.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black.withOpacity(0.9),
        body: Center(
          child: Text(
            'No data available',
            style: GoogleFonts.poppins(fontSize: 16, color: Colors.white),
          ),
        ),
      );
    }

    return WillPopScope(
      onWillPop: () async {
        _fullScreenAnimationController.reverse();
        await Future.delayed(const Duration(milliseconds: 300));
        setState(() {
          _showFullScreenReferralGraph = false;
        });
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black.withOpacity(0.9),
        body: AnimatedBuilder(
          animation: _fullScreenAnimationController,
          builder: (context, child) {
            return Opacity(
              opacity: _fullScreenAnimation.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.8 + (_fullScreenAnimation.value * 0.2),
                child: Column(
                  children: [
                    AppBar(
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      leading: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () {
                          _fullScreenAnimationController.reverse();
                          Future.delayed(const Duration(milliseconds: 300), () {
                            setState(() {
                              _showFullScreenReferralGraph = false;
                            });
                          });
                        },
                      ),
                      title: Text(
                        'DOCTORS REFERRED - FULL VIEW',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: SizedBox(
                            height: MediaQuery.of(context).size.width - 40,
                            child: SfCartesianChart(
                              plotAreaBorderWidth: 0,
                              margin: const EdgeInsets.only(
                                top: 20,
                                bottom: 30,
                                right: 20,
                                left: 10,
                              ),
                              primaryXAxis: CategoryAxis(
                                majorGridLines: const MajorGridLines(width: 0),
                                labelPlacement: LabelPlacement.onTicks,
                                axisLine: AxisLine(
                                  width: 1,
                                  color: Colors.white.withOpacity(0.5),
                                ),
                                majorTickLines: const MajorTickLines(size: 0),
                                labelStyle: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              primaryYAxis: NumericAxis(
                                minimum: 0,
                                maximum: _maxReferralValue,
                                interval: _maxReferralValue / 4,
                                majorGridLines: MajorGridLines(
                                  color: Colors.white.withOpacity(0.3),
                                  width: 1,
                                  dashArray: [3, 3],
                                ),
                                axisLine: AxisLine(
                                  width: 1,
                                  color: Colors.white.withOpacity(0.5),
                                ),
                                majorTickLines: const MajorTickLines(size: 0),
                                labelStyle: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              series: _getReferralChartSeries(),
                            ),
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

  Widget _buildFullScreenVisitsGraph() {
    // Get all months data (excluding Average)
    final fullData = _monthlyVisitGraphData
        .where((data) => data.month != 'Average')
        .toList();

    if (fullData.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black.withOpacity(0.9),
        body: Center(
          child: Text(
            'No visits data available',
            style: GoogleFonts.poppins(fontSize: 16, color: Colors.white),
          ),
        ),
      );
    }

    return WillPopScope(
      onWillPop: () async {
        _fullScreenAnimationController.reverse();
        await Future.delayed(const Duration(milliseconds: 300));
        setState(() {
          _showFullScreenVisitsGraph = false;
        });
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black.withOpacity(0.9),
        body: AnimatedBuilder(
          animation: _fullScreenAnimationController,
          builder: (context, child) {
            return Opacity(
              opacity: _fullScreenAnimation.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.8 + (_fullScreenAnimation.value * 0.2),
                child: Column(
                  children: [
                    AppBar(
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      leading: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () {
                          _fullScreenAnimationController.reverse();
                          Future.delayed(const Duration(milliseconds: 300), () {
                            setState(() {
                              _showFullScreenVisitsGraph = false;
                            });
                          });
                        },
                      ),
                      title: Text(
                        'DOCTOR VISITS - FULL VIEW',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: SizedBox(
                            height: MediaQuery.of(context).size.width - 40,
                            child: SfCartesianChart(
                              plotAreaBorderWidth: 0,
                              margin: const EdgeInsets.only(
                                top: 20,
                                bottom: 30,
                                right: 20,
                                left: 10,
                              ),
                              primaryXAxis: CategoryAxis(
                                majorGridLines: const MajorGridLines(width: 0),
                                labelPlacement: LabelPlacement.onTicks,
                                axisLine: AxisLine(
                                  width: 1,
                                  color: Colors.white.withOpacity(0.5),
                                ),
                                majorTickLines: const MajorTickLines(size: 0),
                                labelStyle: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              primaryYAxis: NumericAxis(
                                minimum: 0,
                                maximum: _maxVisitsValue,
                                interval: _maxVisitsValue / 4,
                                majorGridLines: MajorGridLines(
                                  color: Colors.white.withOpacity(0.3),
                                  width: 1,
                                  dashArray: [3, 3],
                                ),
                                axisLine: AxisLine(
                                  width: 1,
                                  color: Colors.white.withOpacity(0.5),
                                ),
                                majorTickLines: const MajorTickLines(size: 0),
                                labelStyle: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              series: _getVisitsChartSeries(),
                            ),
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

  List<CartesianSeries> _getReferralChartSeries() {
    final List<CartesianSeries> series = [];

    if (_visibleMonthlyGraphData.isEmpty) {
      return series;
    }

    // Add gradient background for the chart area
    // REFERRALS Area with gradient
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'REFERRALS AREA',
        dataSource: _visibleMonthlyGraphData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.referrals.toDouble(),
        color: const Color(0xFF7E57C2).withOpacity(0.2),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF7E57C2).withOpacity(0.3),
            const Color(0xFF7E57C2).withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 1500,
      ),
    );

    // EXTERNALS Area with gradient
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'EXTERNALS AREA',
        dataSource: _visibleMonthlyGraphData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.externals.toDouble(),
        color: const Color(0xFF42A5F5).withOpacity(0.2),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF42A5F5).withOpacity(0.3),
            const Color(0xFF42A5F5).withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 1500,
        animationDelay: 200,
      ),
    );

    // NEW ENTRANTS Area with gradient
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'NEW ENTRANTS AREA',
        dataSource: _visibleMonthlyGraphData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.newEntrants.toDouble(),
        color: const Color(0xFF66BB6A).withOpacity(0.2),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF66BB6A).withOpacity(0.3),
            const Color(0xFF66BB6A).withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 1500,
        animationDelay: 400,
      ),
    );

    // Add spline series for lines
    series.addAll([
      SplineSeries<MonthlyReferralData, String>(
        name: 'REFERRALS',
        dataSource: _visibleMonthlyGraphData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.referrals.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _lineColors[0],
        width: 3,
        animationDuration: 1500,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _lineColors[0],
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _lineColors[0],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
      SplineSeries<MonthlyReferralData, String>(
        name: 'EXTERNALS',
        dataSource: _visibleMonthlyGraphData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.externals.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _lineColors[1],
        width: 3,
        animationDuration: 1500,
        animationDelay: 300,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _lineColors[1],
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _lineColors[1],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
      SplineSeries<MonthlyReferralData, String>(
        name: 'NEW ENTRANTS',
        dataSource: _visibleMonthlyGraphData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.newEntrants.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _lineColors[2],
        width: 3,
        animationDuration: 1500,
        animationDelay: 600,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _lineColors[2],
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _lineColors[2],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
    ]);

    // Add average line if available (dotted lines matching dern_graph.png)
    if (_averageReferralData != null) {
      // Create a data point for each month with average values
      final List<MonthlyReferralData> avgData = [];
      for (var monthData in _visibleMonthlyGraphData) {
        avgData.add(
          MonthlyReferralData(
            month: monthData.month,
            referrals: _averageReferralData!.referrals,
            externals: _averageReferralData!.externals,
            newEntrants: _averageReferralData!.newEntrants,
          ),
        );
      }

      // Average line for referrals (dotted line)
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG REFERRALS',
          dataSource: avgData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.referrals.toDouble(),
          color: _lineColors[0].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5], // Dotted line style
          animationDuration: 1800,
        ),
      );

      // Average line for externals (dotted line)
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG EXTERNALS',
          dataSource: avgData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.externals.toDouble(),
          color: _lineColors[1].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5], // Dotted line style
          animationDuration: 1800,
          animationDelay: 200,
        ),
      );

      // Average line for new entrants (dotted line)
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG NEW ENTRANTS',
          dataSource: avgData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.newEntrants.toDouble(),
          color: _lineColors[2].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5], // Dotted line style
          animationDuration: 1800,
          animationDelay: 400,
        ),
      );
    }

    return series;
  }

  List<CartesianSeries> _getVisitsChartSeries() {
    final List<CartesianSeries> series = [];

    if (_visibleMonthlyVisitGraphData.isEmpty) {
      return series;
    }

    // Add area series with gradients
    series.addAll([
      AreaSeries<MonthlyVisitData, String>(
        name: 'TOTAL VISITS AREA',
        dataSource: _visibleMonthlyVisitGraphData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.totalVisits.toDouble(),
        color: const Color(0xFF2196F3).withOpacity(0.2),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF2196F3).withOpacity(0.3),
            const Color(0xFF2196F3).withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 1500,
      ),
      AreaSeries<MonthlyVisitData, String>(
        name: 'UNIQUE VISITS AREA',
        dataSource: _visibleMonthlyVisitGraphData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.uniqueVisits.toDouble(),
        color: const Color(0xFFFF9800).withOpacity(0.2),
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFF9800).withOpacity(0.3),
            const Color(0xFFFF9800).withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 1500,
        animationDelay: 200,
      ),
      AreaSeries<MonthlyVisitData, String>(
        name: 'NEW VISITS AREA',
        dataSource: _visibleMonthlyVisitGraphData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
        color: const Color(0xFF9C27B0).withOpacity(0.2),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF9C27B0).withOpacity(0.3),
            const Color(0xFF9C27B0).withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 1500,
        animationDelay: 400,
      ),
    ]);

    // Add spline series for lines
    series.addAll([
      SplineSeries<MonthlyVisitData, String>(
        name: 'TOTALV',
        dataSource: _visibleMonthlyVisitGraphData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.totalVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[0],
        width: 3,
        animationDuration: 1500,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _visitsLineColors[0],
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[0],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
      SplineSeries<MonthlyVisitData, String>(
        name: 'UNIQUEV',
        dataSource: _visibleMonthlyVisitGraphData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.uniqueVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[1],
        width: 3,
        animationDuration: 1500,
        animationDelay: 300,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _visitsLineColors[1],
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[1],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
      SplineSeries<MonthlyVisitData, String>(
        name: 'NEWV',
        dataSource: _visibleMonthlyVisitGraphData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[2],
        width: 3,
        animationDuration: 1500,
        animationDelay: 600,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _visitsLineColors[2],
          color: Colors.white,
          height: 8,
          width: 8,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[2],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
    ]);

    // Add average lines if available
    if (_averageVisitData != null) {
      final List<MonthlyVisitData> avgData = [];
      for (var monthData in _visibleMonthlyVisitGraphData) {
        avgData.add(
          MonthlyVisitData(
            month: monthData.month,
            totalVisits: _averageVisitData!.totalVisits,
            uniqueVisits: _averageVisitData!.uniqueVisits,
            newVisits: _averageVisitData!.newVisits,
          ),
        );
      }

      // Add average lines for each metric
      series.addAll([
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG TOTAL VISITS',
          dataSource: avgData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.totalVisits.toDouble(),
          color: _visitsLineColors[0].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 1800,
        ),
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG UNIQUE VISITS',
          dataSource: avgData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.uniqueVisits.toDouble(),
          color: _visitsLineColors[1].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 1800,
          animationDelay: 200,
        ),
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG NEW VISITS',
          dataSource: avgData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
          color: _visitsLineColors[2].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 1800,
          animationDelay: 400,
        ),
      ]);
    }

    return series;
  }

  Widget _buildSectionLoader(String message) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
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

  Widget _buildUpdateInfo() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.access_time, size: 12, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            _lastUpdated ?? 'Loading...',
            style: GoogleFonts.poppins(
              fontSize: 10,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedRatioCard({
    required String title,
    required int value,
    required int changePercentage,
    required bool showDivider,
    required int index,
  }) {
    final isNegative = changePercentage < 0;
    final formattedPercentage =
        '${isNegative ? '▼' : '▲'} ${changePercentage.abs().toString()}%';
    final changeColor = isNegative ? Colors.red : const Color(0xFF4CAF50);

    return Expanded(
      child: AnimatedBuilder(
        animation: _ratioAnimationController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, 30 * (1 - _ratioAnimation.value)),
            child: Opacity(
              opacity: _ratioAnimation.value.clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: showDivider
                    ? BoxDecoration(
                        border: Border(
                          right: BorderSide(color: _borderColor, width: 1),
                        ),
                      )
                    : null,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _numberAnimationController,
                      builder: (context, child) {
                        final animatedValue = (value * _numberAnimation.value)
                            .round();
                        return Text(
                          _formatNumberWithoutDecimal(animatedValue),
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                            height: 1.1,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isNegative
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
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
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _textSecondary,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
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

  Widget _buildAnimatedVisitsCard({
    required String title,
    required int value,
    required int changePercentage,
    required bool showDivider,
    required int index,
  }) {
    final isNegative = changePercentage < 0;
    final formattedPercentage =
        '${isNegative ? '▼' : '▲'} ${changePercentage.abs().toString()}%';
    final changeColor = isNegative ? Colors.red : const Color(0xFF4CAF50);
    final colors = [
      const Color(0xFF2196F3), // Blue for total visits
      const Color(0xFFFF9800), // Orange for unique visits
      const Color(0xFF9C27B0), // Purple for new visits
    ];

    return Expanded(
      child: AnimatedBuilder(
        animation: _ratioAnimationController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, 30 * (1 - _ratioAnimation.value)),
            child: Opacity(
              opacity: _ratioAnimation.value.clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: showDivider
                    ? BoxDecoration(
                        border: Border(
                          right: BorderSide(color: _borderColor, width: 1),
                        ),
                      )
                    : null,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: _numberAnimationController,
                      builder: (context, child) {
                        final animatedValue = (value * _numberAnimation.value)
                            .round();
                        return Text(
                          _formatNumberWithoutDecimal(animatedValue),
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: colors[index],
                            height: 1.1,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isNegative
                              ? Icons.arrow_downward
                              : Icons.arrow_upward,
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
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _textSecondary,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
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
            insetPadding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400, minWidth: 300),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.filter_alt, color: _primaryColor, size: 22),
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
                    _buildFilterDropdown(
                      label: 'Year',
                      value: tempSelectedYear,
                      items: years,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => tempSelectedYear = value);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildFilterDropdown(
                      label: 'Location',
                      value: tempSelectedLocation,
                      items: locations,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => tempSelectedLocation = value);
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primaryColor,
                              side: BorderSide(
                                color: _primaryColor.withOpacity(0.5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Close',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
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
                                _isLoading = true;
                                _isLoadingPieChart = true;
                                _isLoadingReferralRatio = true;
                                _isLoadingReferralGraph = true;
                                _isLoadingVisitsRatio = true;
                                _isLoadingVisitsGraph = true;
                              });
                              Navigator.pop(context);
                              _fetchAllDataSequentially();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 3,
                            ),
                            child: Text(
                              'Apply',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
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

  Widget _buildFilterDropdown({
    required String label,
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300, width: 1),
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
            value: value,
            isExpanded: true,
            underline: const SizedBox(),
            borderRadius: BorderRadius.circular(12),
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.black),
            items: items
                .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                .toList(),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showFullScreenReferralGraph) {
      return _buildFullScreenReferralGraph();
    }

    if (_showFullScreenVisitsGraph) {
      return _buildFullScreenVisitsGraph();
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
          title: AnimatedBuilder(
            animation: _fadeInController,
            builder: (context, child) {
              return Opacity(
                opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - _fadeInAnimation.value)),
                  child: Text(
                    'DERN ANALYTICS ',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
          leading: IconButton(
            icon: AnimatedBuilder(
              animation: _fadeInController,
              builder: (context, child) {
                return Opacity(
                  opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(-10 * (1 - _fadeInAnimation.value), 0),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.arrow_back,
                        color: _primaryColor,
                        size: 18,
                      ),
                    ),
                  ),
                );
              },
            ),
            onPressed: _sessionExpired || _appTokenExpired
                ? null
                : () => Navigator.of(context).pop(),
          ),
          actions: [
            AnimatedBuilder(
              animation: _fadeInController,
              builder: (context, child) {
                return Opacity(
                  opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(10 * (1 - _fadeInAnimation.value), 0),
                    child: IconButton(
                      icon: Icon(Icons.refresh, color: _primaryColor, size: 20),
                      onPressed: _sessionExpired || _appTokenExpired
                          ? null
                          : _fetchAllDataSequentially,
                    ),
                  ),
                );
              },
            ),
            AnimatedBuilder(
              animation: _fadeInController,
              builder: (context, child) {
                return Opacity(
                  opacity: _fadeInAnimation.value.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(10 * (1 - _fadeInAnimation.value), 0),
                    child: Container(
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
                  ),
                );
              },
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

  // Main Content - Shows all data in one scrollable view with Pie Chart at the top
  Widget _buildMainContent() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          _buildTopContainer(),
          const SizedBox(height: 20),

          // 1. PIE CHART SECTION
          _buildPieChartSection(),
          const SizedBox(height: 20),

          // 2. REFERRAL PERFORMANCE RATIO
          _buildReferralRatioSection(),
          const SizedBox(height: 20),

          // 3. REFERRAL MONTHLY GRAPH
          _buildReferralGraphSection(),
          const SizedBox(height: 20),

          // 4. VISITS PERFORMANCE RATIO
          _buildVisitsRatioSection(),
          const SizedBox(height: 20),

          // 5. VISITS MONTHLY GRAPH
          _buildVisitsGraphSection(),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildSessionExpiredUI() {
    return WillPopScope(
      onWillPop: () async => false,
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
                  Text(
                    "No Internet Connection",
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _textPrimary,
                    ),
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
                    onPressed: _fetchAllDataSequentially,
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
              onPressed: _fetchAllDataSequentially,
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

// Data Model Classes
class ReferralContributionData {
  final String referralType;
  final int contribution;

  ReferralContributionData({
    required this.referralType,
    required this.contribution,
  });
}

class MonthlyReferralData {
  final String month;
  final int referrals;
  final int externals;
  final int newEntrants;

  MonthlyReferralData({
    required this.month,
    required this.referrals,
    required this.externals,
    required this.newEntrants,
  });
}

class MonthlyVisitData {
  final String month;
  final int totalVisits; // Blue line - TOTALV (from TotalVisits)
  final int uniqueVisits; // Orange line - UNIQUEV (from UniqueVisits)
  final int newVisits; // Purple line - NEWV (from NewVisits)

  MonthlyVisitData({
    required this.month,
    required this.totalVisits,
    required this.uniqueVisits,
    required this.newVisits,
  });
}
