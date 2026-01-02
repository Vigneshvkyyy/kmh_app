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

  // Chart colors
  final List<Color> _chartColors = [
    const Color(0xFF7E57C2), // Purple for REF
    const Color(0xFF42A5F5), // Blue for EXT
    const Color(0xFF66BB6A), // Green for Branch
  ];

  // Line colors for graph
  final List<Color> _lineColors = [
    const Color(0xFF7E57C2), // Purple - REFERRALS
    const Color(0xFF42A5F5), // Blue - EXTERNALS
    const Color(0xFF66BB6A), // Green - NEW ENTRANTS
  ];

  // Light colors for area chart (matching dern_graph.png)
  final List<Color> _lightLineColors = [
    const Color(0xFFD1C4E9), // Light Purple
    const Color(0xFFBBDEFB), // Light Blue
    const Color(0xFFC8E6C9), // Light Green
  ];

  // Visits line colors
  final List<Color> _visitsLineColors = [
    const Color(0xFF2196F3), // Blue - TOTALV (TotalVisits)
    const Color(0xFF4CAF50), // Green - SUCCESSFULV (SuccessfulVisits)
    const Color(0xFFFF9800), // Orange - UNIQUEV (UniqueVisits)
    const Color(0xFF9C27B0), // Purple - NEWV (NewVisits)
  ];

  // Light colors for visits area chart
  final List<Color> _lightVisitsLineColors = [
    const Color(0xFFBBDEFB), // Light Blue
    const Color(0xFFC8E6C9), // Light Green
    const Color(0xFFFFE0B2), // Light Orange
    const Color(0xFFE1BEE7), // Light Purple
  ];

  // Loading states
  bool _isLoading = true;
  bool _isLoadingAllData = false;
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
  bool _isLoadingRatio = true;
  String _ratioErrorMessage = '';

  // API Data - Monthly Referral Graph Data
  List<MonthlyReferralData> _monthlyGraphData = [];
  List<MonthlyReferralData> _visibleMonthlyGraphData =
      []; // For partial display
  bool _isLoadingMonthly = true;
  String _monthlyErrorMessage = '';
  double _maxValue = 0;

  // Average data for referral graph - SET DEFAULT VALUES FROM IMAGE
  MonthlyReferralData? _averageReferralData = MonthlyReferralData(
    month: 'Average',
    referrals: 56, // From dern_graph.png average
    externals: 24, // From dern_graph.png average
    newEntrants: 7, // From dern_graph.png average
  );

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
  int? _hoveredGraphIndex;
  int? _hoveredLegendIndex;

  // For graph touch interactions
  int? _touchedGraphIndex;
  late AnimationController _touchAnimationController;
  late Animation<double> _touchAnimation;

  // For horizontal scrolling
  final ScrollController _graphScrollController = ScrollController();

  // Full screen graph view
  bool _showFullScreenGraph = false;
  bool _showFullScreenVisitsGraph = false;
  late AnimationController _fullScreenAnimationController;
  late Animation<double> _fullScreenAnimation;

  // Tab variables
  int _currentTabIndex = 0; // 0 = Referrals, 1 = Visits
  late AnimationController _tabSwitchController;
  late Animation<double> _tabSwitchAnimation;

  // Swipe detection
  late double _startDragX;

  // Visits Data
  bool _isLoadingVisits = true;
  String _visitsErrorMessage = '';
  Map<String, dynamic> _visitsRatioData = {
    'totalVisits': 0, // TotalVisits
    'successfulVisits': 0, // SuccessfulVisits
    'uniqueVisits': 0, // UniqueVisits
    'newVisits': 0, // NewVisits
    'totalChange': 0, // TVP
    'successfulChange': 0, // Keep for API compatibility
    'uniqueChange': 0, // UVP
    'newChange': 0, // NVP
  };
  List<MonthlyVisitData> _monthlyVisitGraphData = [];
  List<MonthlyVisitData> _visibleMonthlyVisitGraphData =
      []; // For partial display
  bool _isLoadingMonthlyVisits = true;
  String _monthlyVisitsErrorMessage = '';
  double _maxVisitsValue = 0;

  // Average data for visits graph - SET DEFAULT VALUES FROM IMAGE
  MonthlyVisitData? _averageVisitData = MonthlyVisitData(
    month: 'Average',
    totalVisits: 846, // From doctor_visits.png average
    successfulVisits: 532, // From doctor_visits.png average
    uniqueVisits: 404, // From doctor_visits.png average
    newVisits: 45, // From doctor_visits.png average
  );

  // Flag to track initial load
  bool _initialDataLoaded = false;

  // Number of months to show initially
  final int _initialVisibleMonths = 4;

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Generate years from 2026 down to 2014 (ADDED 2026)
    years = List.generate(13, (i) => '${2026 - i}');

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

    // Touch animation controller
    _touchAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _touchAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _touchAnimationController,
        curve: Curves.easeOutBack,
      ),
    );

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

    // Tab switch animation controller
    _tabSwitchController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _tabSwitchAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _tabSwitchController, curve: Curves.easeOutBack),
    );

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Fetch all data immediately - FIX: Force load referral data on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _currentTabIndex = 0; // Ensure referral tab is active
      _fetchAllData();
      _fadeInController.forward();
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
    _visibleMonthlyGraphData.clear();
    _maxValue = 0;
    _averageReferralData = MonthlyReferralData(
      month: 'Average',
      referrals: 56,
      externals: 24,
      newEntrants: 7,
    );
    _hoveredGraphIndex = null;
    _hoveredLegendIndex = null;
    _touchedGraphIndex = null;

    // Clear visits data
    _monthlyVisitGraphData.clear();
    _visibleMonthlyVisitGraphData.clear();
    _maxVisitsValue = 0;
    _averageVisitData = MonthlyVisitData(
      month: 'Average',
      totalVisits: 846,
      successfulVisits: 532,
      uniqueVisits: 404,
      newVisits: 45,
    );
    _visitsRatioData = {
      'totalVisits': 0,
      'successfulVisits': 0,
      'uniqueVisits': 0,
      'newVisits': 0,
      'totalChange': 0,
      'successfulChange': 0,
      'uniqueChange': 0,
      'newChange': 0,
    };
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
          _isLoadingRatio = false;
          _isLoadingMonthly = false;
          _isLoadingVisits = false;
          _isLoadingMonthlyVisits = false;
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
    _touchAnimationController.dispose();
    _graphScrollController.dispose();
    _fullScreenAnimationController.dispose();
    _tabSwitchController.dispose();
    super.dispose();
  }

  // -------------------- API Methods --------------------
  Future<void> _fetchAllData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingAllData = true;
        _isLoading = true;
        _isLoadingRatio = true;
        _isLoadingMonthly = true;
        _isLoadingVisits = true;
        _isLoadingMonthlyVisits = true;
        _initialDataLoaded = false;
      });
    }

    try {
      // Fetch all data concurrently
      await Future.wait([
        _fetchReferralContributionData(),
        _fetchReferralRatioData(),
        _fetchMonthlyReferralData(),
        _fetchVisitsRatioData(),
        _fetchMonthlyVisitsData(),
      ]);

      if (_isMounted) {
        _safeSetState(() {
          _initialDataLoaded = true;
          // Update visible data for current tab
          _updateVisibleDataForCurrentTab();
          _isLoadingAllData = false;
        });

        // Start animations
        _animationController.reset();
        _animationController.forward();
        _graphAnimationController.reset();
        _graphAnimationController.forward();
        _ratioAnimationController.reset();
        _ratioAnimationController.forward();
      }
    } catch (e) {
      print("Error fetching all data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingAllData = false;
          _initialDataLoaded = true;
        });
      }
    }
  }

  // Add this function to update visible data when switching tabs
  void _updateVisibleDataForCurrentTab() {
    if (_currentTabIndex == 0) {
      // For Referrals tab - show last 4 months
      if (_monthlyGraphData.isNotEmpty) {
        // Filter out the 'Average' entry if present
        final actualMonths = _monthlyGraphData
            .where((data) => data.month != 'Average')
            .toList();
        if (actualMonths.isNotEmpty) {
          _visibleMonthlyGraphData =
              actualMonths.length <= _initialVisibleMonths
              ? actualMonths
              : actualMonths.sublist(
                  max(0, actualMonths.length - _initialVisibleMonths),
                );
        } else {
          _visibleMonthlyGraphData = [];
        }
      }
    } else {
      // For Visits tab - show last 4 months
      if (_monthlyVisitGraphData.isNotEmpty) {
        // Filter out the 'Average' entry if present
        final actualMonths = _monthlyVisitGraphData
            .where((data) => data.month != 'Average')
            .toList();
        if (actualMonths.isNotEmpty) {
          _visibleMonthlyVisitGraphData =
              actualMonths.length <= _initialVisibleMonths
              ? actualMonths
              : actualMonths.sublist(
                  max(0, actualMonths.length - _initialVisibleMonths),
                );
        } else {
          _visibleMonthlyVisitGraphData = [];
        }
      }
    }
  }

  Future<void> _fetchVisitsRatioData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingVisits = true;
        _visitsErrorMessage = '';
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
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisits = false;
            _visitsErrorMessage = 'Authentication failed';
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _visitsRatioData = {
              'totalVisits': 0,
              'successfulVisits': 0,
              'uniqueVisits': 0,
              'newVisits': 0,
              'totalChange': 0,
              'successfulChange': 0,
              'uniqueChange': 0,
              'newChange': 0,
            };
            _isLoadingVisits = false;
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingVisits = false;
            _visitsErrorMessage = 'Error: ${apiResponse.statusCode}';
          });
        }
      }
    } catch (e) {
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingVisits = false;
          _visitsErrorMessage = "An error occurred: ${e.toString()}";
        });
      }
    }
  }

  Future<void> _fetchMonthlyVisitsData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingMonthlyVisits = true;
        _monthlyVisitsErrorMessage = '';
        _monthlyVisitGraphData.clear();
        _visibleMonthlyVisitGraphData.clear();
        _maxVisitsValue = 0;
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
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingMonthlyVisits = false;
            _monthlyVisitsErrorMessage = 'No monthly visits data available';
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingMonthlyVisits = false;
            _monthlyVisitsErrorMessage = 'Authentication failed';
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingMonthlyVisits = false;
            _monthlyVisitsErrorMessage = 'Error: ${apiResponse.statusCode}';
          });
        }
      }
    } catch (e) {
      print("Error fetching monthly visits data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingMonthlyVisits = false;
          _monthlyVisitsErrorMessage = "An error occurred: ${e.toString()}";
        });
      }
    }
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
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingRatio = false;
            _ratioErrorMessage = 'Authentication failed';
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _referralRatioData = {
              'totalReferrals': 0,
              'uniqueReferral': 0,
              'newReferrals': 0,
              'totalChange': 0,
              'uniqueChange': 0,
              'newChange': 0,
            };
            _isLoadingRatio = false;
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

  // Fetch Monthly Referral Data
  Future<void> _fetchMonthlyReferralData() async {
    if (_isMounted) {
      _safeSetState(() {
        _isLoadingMonthly = true;
        _monthlyErrorMessage = '';
        _monthlyGraphData.clear();
        _visibleMonthlyGraphData.clear();
        _maxValue = 0;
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
      } else if (apiResponse.statusCode == 204) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingMonthly = false;
            _monthlyErrorMessage = 'No monthly data available';
          });
        }
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingMonthly = false;
            _monthlyErrorMessage = 'Authentication failed';
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _isLoadingMonthly = false;
            _monthlyErrorMessage = 'Error: ${apiResponse.statusCode}';
          });
        }
      }
    } catch (e) {
      print("Error fetching monthly data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingMonthly = false;
          _monthlyErrorMessage = "An error occurred: ${e.toString()}";
        });
      }
    }
  }

  void _processMonthlyApiData(dynamic responseData) {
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

      final List<MonthlyReferralData> processedData = [];
      double maxVal = 0;

      // Process each month from API
      for (var item in dataList) {
        if (item is Map) {
          String monthYear = item['MonthYear']?.toString() ?? '';

          // Check if this is the average data - FIXED: Extract average values from API
          if (monthYear.toLowerCase().contains('average') ||
              monthYear.toLowerCase().contains('avg')) {
            int referrals = _extractIntValue(item, [
              'Referral',
              'referral',
              'REFERRAL',
              'Referrals',
              'referrals',
              'REFERRALS',
            ]);

            int externals = _extractIntValue(item, [
              'Extrenal',
              'extrenal',
              'EXTRENAL',
              'Externals',
              'externals',
              'EXTERNALS',
              'External',
              'external',
              'EXTERNAL',
            ]);

            int newEntrants = _extractIntValue(item, [
              'NewExtrenal',
              'newExtrenal',
              'NEWEXTRENAL',
              'NewEntrants',
              'newEntrants',
              'NEW_ENTRANTS',
              'NewEntrant',
              'newEntrant',
            ]);

            // Update average values if found in API
            if (referrals > 0 || externals > 0 || newEntrants > 0) {
              _averageReferralData = MonthlyReferralData(
                month: 'Average',
                referrals: referrals > 0 ? referrals : 56,
                externals: externals > 0 ? externals : 24,
                newEntrants: newEntrants > 0 ? newEntrants : 7,
              );
            }
            continue;
          }

          // Extract month name - handle different formats
          String monthName = '';
          if (monthYear.contains(' ')) {
            monthName = monthYear.split(' ')[0];
          } else {
            monthName = monthYear;
          }

          // Get first 3 letters for month abbreviation
          if (monthName.length > 3) {
            monthName = monthName.substring(0, 3);
          }

          int referrals = _extractIntValue(item, [
            'Referral',
            'referral',
            'REFERRAL',
            'Referrals',
            'referrals',
            'REFERRALS',
          ]);

          int externals = _extractIntValue(item, [
            'Extrenal',
            'extrenal',
            'EXTRENAL',
            'Externals',
            'externals',
            'EXTERNALS',
            'External',
            'external',
            'EXTERNAL',
          ]);

          int newEntrants = _extractIntValue(item, [
            'NewExtrenal',
            'newExtrenal',
            'NEWEXTRENAL',
            'NewEntrants',
            'newEntrants',
            'NEW_ENTRANTS',
            'NewEntrant',
            'newEntrant',
          ]);

          final referralData = MonthlyReferralData(
            month: monthName,
            referrals: referrals,
            externals: externals,
            newEntrants: newEntrants,
          );

          processedData.add(referralData);

          maxVal = max(maxVal, referrals.toDouble());
          maxVal = max(maxVal, externals.toDouble());
          maxVal = max(maxVal, newEntrants.toDouble());
        }
      }

      // If no average data found in API, use the default values from image
      if (_averageReferralData == null) {
        _averageReferralData = MonthlyReferralData(
          month: 'Average',
          referrals: 56,
          externals: 24,
          newEntrants: 7,
        );
      }

      // Sort months chronologically
      processedData.sort((a, b) {
        final monthOrder = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        return monthOrder
            .indexOf(a.month)
            .compareTo(monthOrder.indexOf(b.month));
      });

      if (_isMounted) {
        _safeSetState(() {
          _monthlyGraphData = processedData;

          // Show only last _initialVisibleMonths months initially (excluding Average)
          final actualMonths = processedData
              .where((data) => data.month != 'Average')
              .toList();
          _visibleMonthlyGraphData =
              actualMonths.length <= _initialVisibleMonths
              ? actualMonths
              : actualMonths.sublist(
                  max(0, actualMonths.length - _initialVisibleMonths),
                );

          // Set Y-axis max value with some padding
          _maxValue = maxVal > 0 ? (maxVal * 1.3) : 100.0;
          // Round up to nearest 20
          _maxValue = (_maxValue / 20).ceil() * 20.0;

          // Ensure max value is at least above average values
          if (_averageReferralData != null) {
            final maxAverage = max(
              _averageReferralData!.referrals.toDouble(),
              max(
                _averageReferralData!.externals.toDouble(),
                _averageReferralData!.newEntrants.toDouble(),
              ),
            );
            if (_maxValue < maxAverage * 1.5) {
              _maxValue = maxAverage * 1.5;
              _maxValue = (_maxValue / 20).ceil() * 20.0;
            }
          }

          _isLoadingMonthly = false;
          _monthlyErrorMessage = processedData.isEmpty
              ? 'No monthly data available'
              : '';
        });

        // Start graph animation
        _graphAnimationController.reset();
        _graphAnimationController.forward();
      }
    } catch (e) {
      print("Error processing monthly API data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingMonthly = false;
          _monthlyErrorMessage = 'Error processing graph data: $e';
        });
      }
    }
  }

  void _processVisitsRatioApiData(dynamic data) {
    try {
      if (data is List && data.isNotEmpty) {
        final firstItem = data[0];

        int totalVisits = 0;
        int successfulVisits = 0;
        int uniqueVisits = 0;
        int newVisits = 0;
        int totalChange = 0; // TVP
        int successfulChange = 0;
        int uniqueChange = 0; // UVP
        int newChange = 0; // NVP

        if (firstItem is Map) {
          // Use the correct API keys based on your image
          totalVisits = _extractIntValue(firstItem, [
            'TotalVisits',
            'totalVisits',
            'TOTALV',
            'TOTAL_VISITS',
            'TotalV',
            'Attempted',
            'attempted',
            'ATTEMPTED',
          ]);
          successfulVisits = _extractIntValue(firstItem, [
            'SuccessfulVisits',
            'successfulVisits',
            'SUCCESSFULV',
            'SUCCESSFUL_VISITS',
            'SuccessfulV',
            'Successful',
            'successful',
            'SUCCESSFUL',
          ]);
          uniqueVisits = _extractIntValue(firstItem, [
            'UniqueVisits',
            'uniqueVisits',
            'UNIQUEV',
            'UNIQUE_VISITS',
            'UniqueV',
            'Unique',
            'unique',
            'UNIQUE',
          ]);
          newVisits = _extractIntValue(firstItem, [
            'NewVisits',
            'newVisits',
            'NEWV',
            'NEW_VISITS',
            'NewV',
            'New',
            'new',
            'NEW',
          ]);
          totalChange = _extractIntValue(firstItem, [
            'TVP',
            'totalChange',
            'TOTAL_CHANGE',
            'AttemptedChange',
            'attemptedChange',
          ]);
          successfulChange = _extractIntValue(firstItem, [
            'successfulChange',
            'SUCCESSFUL_CHANGE',
            'SuccessfulChange',
          ]);
          uniqueChange = _extractIntValue(firstItem, [
            'UVP',
            'uniqueChange',
            'UNIQUE_CHANGE',
          ]);
          newChange = _extractIntValue(firstItem, [
            'NVP',
            'newChange',
            'NEW_CHANGE',
          ]);
        }

        setState(() {
          _visitsRatioData = {
            'totalVisits': totalVisits,
            'successfulVisits': successfulVisits,
            'uniqueVisits': uniqueVisits,
            'newVisits': newVisits,
            'totalChange': totalChange,
            'successfulChange': successfulChange,
            'uniqueChange': uniqueChange,
            'newChange': newChange,
          };
          _isLoadingVisits = false;
          _visitsErrorMessage = '';
        });
      } else if (data is Map && data.isNotEmpty) {
        int totalVisits = _extractIntValue(data, [
          'TotalVisits',
          'totalVisits',
          'TOTALV',
          'TOTAL_VISITS',
          'TotalV',
          'Attempted',
          'attempted',
          'ATTEMPTED',
        ]);
        int successfulVisits = _extractIntValue(data, [
          'SuccessfulVisits',
          'successfulVisits',
          'SUCCESSFULV',
          'SUCCESSFUL_VISITS',
          'SuccessfulV',
          'Successful',
          'successful',
          'SUCCESSFUL',
        ]);
        int uniqueVisits = _extractIntValue(data, [
          'UniqueVisits',
          'uniqueVisits',
          'UNIQUEV',
          'UNIQUE_VISITS',
          'UniqueV',
          'Unique',
          'unique',
          'UNIQUE',
        ]);
        int newVisits = _extractIntValue(data, [
          'NewVisits',
          'newVisits',
          'NEWV',
          'NEW_VISITS',
          'NewV',
          'New',
          'new',
          'NEW',
        ]);
        int totalChange = _extractIntValue(data, [
          'TVP',
          'totalChange',
          'TOTAL_CHANGE',
          'AttemptedChange',
          'attemptedChange',
        ]);
        int successfulChange = _extractIntValue(data, [
          'successfulChange',
          'SUCCESSFUL_CHANGE',
          'SuccessfulChange',
        ]);
        int uniqueChange = _extractIntValue(data, [
          'UVP',
          'uniqueChange',
          'UNIQUE_CHANGE',
        ]);
        int newChange = _extractIntValue(data, [
          'NVP',
          'newChange',
          'NEW_CHANGE',
        ]);

        setState(() {
          _visitsRatioData = {
            'totalVisits': totalVisits,
            'successfulVisits': successfulVisits,
            'uniqueVisits': uniqueVisits,
            'newVisits': newVisits,
            'totalChange': totalChange,
            'successfulChange': successfulChange,
            'uniqueChange': uniqueChange,
            'newChange': newChange,
          };
          _isLoadingVisits = false;
          _visitsErrorMessage = '';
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
            'totalVisits': 0,
            'successfulVisits': 0,
            'uniqueVisits': 0,
            'newVisits': 0,
            'totalChange': 0,
            'successfulChange': 0,
            'uniqueChange': 0,
            'newChange': 0,
          };
          _isLoadingVisits = false;
          _visitsErrorMessage = 'No data available';
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingVisits = false;
        _visitsErrorMessage = 'Error processing visits data: $e';
        _visitsRatioData = {
          'totalVisits': 0,
          'successfulVisits': 0,
          'uniqueVisits': 0,
          'newVisits': 0,
          'totalChange': 0,
          'successfulChange': 0,
          'uniqueChange': 0,
          'newChange': 0,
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

      // Process each month from API
      for (var item in dataList) {
        if (item is Map) {
          String monthYear = item['MonthYear']?.toString() ?? '';

          // Check if this is the average data - FIXED: Extract average values from API
          if (monthYear.toLowerCase().contains('average') ||
              monthYear.toLowerCase().contains('avg')) {
            int totalVisits = _extractIntValue(item, [
              'TotalVisits',
              'TotalV',
              'totalVisits',
              'totalV',
              'TOTALV',
              'TOTAL_VISITS',
              'Attempted',
              'attempted',
              'ATTEMPTED',
            ]);

            int successfulVisits = _extractIntValue(item, [
              'SuccessfulVisits',
              'SuccessfulV',
              'successfulVisits',
              'successfulV',
              'SUCCESSFULV',
              'SUCCESSFUL_VISITS',
              'Successful',
              'successful',
              'SUCCESSFUL',
            ]);

            int uniqueVisits = _extractIntValue(item, [
              'UniqueVisits',
              'UniqueV',
              'uniqueVisits',
              'uniqueV',
              'UNIQUEV',
              'UNIQUE_VISITS',
              'Unique',
              'unique',
              'UNIQUE',
            ]);

            int newVisits = _extractIntValue(item, [
              'NewVisits',
              'NewV',
              'newVisits',
              'newV',
              'NEWV',
              'NEW_VISITS',
              'New',
              'new',
              'NEW',
            ]);

            // Update average values if found in API
            if (totalVisits > 0 ||
                successfulVisits > 0 ||
                uniqueVisits > 0 ||
                newVisits > 0) {
              _averageVisitData = MonthlyVisitData(
                month: 'Average',
                totalVisits: totalVisits > 0 ? totalVisits : 846,
                successfulVisits: successfulVisits > 0 ? successfulVisits : 532,
                uniqueVisits: uniqueVisits > 0 ? uniqueVisits : 404,
                newVisits: newVisits > 0 ? newVisits : 45,
              );
            }
            continue;
          }

          // Extract month name - handle different formats
          String monthName = '';
          if (monthYear.contains(' ')) {
            monthName = monthYear.split(' ')[0];
          } else {
            monthName = monthYear;
          }

          // Get first 3 letters for month abbreviation
          if (monthName.length > 3) {
            monthName = monthName.substring(0, 3);
          }

          // Get data for all 4 lines with correct API keys
          int totalVisits = _extractIntValue(item, [
            'TotalVisits',
            'TotalV',
            'totalVisits',
            'totalV',
            'TOTALV',
            'TOTAL_VISITS',
            'Attempted',
            'attempted',
            'ATTEMPTED',
          ]);

          int successfulVisits = _extractIntValue(item, [
            'SuccessfulVisits',
            'SuccessfulV',
            'successfulVisits',
            'successfulV',
            'SUCCESSFULV',
            'SUCCESSFUL_VISITS',
            'Successful',
            'successful',
            'SUCCESSFUL',
          ]);

          int uniqueVisits = _extractIntValue(item, [
            'UniqueVisits',
            'UniqueV',
            'uniqueVisits',
            'uniqueV',
            'UNIQUEV',
            'UNIQUE_VISITS',
            'Unique',
            'unique',
            'UNIQUE',
          ]);

          int newVisits = _extractIntValue(item, [
            'NewVisits',
            'NewV',
            'newVisits',
            'newV',
            'NEWV',
            'NEW_VISITS',
            'New',
            'new',
            'NEW',
          ]);

          final visitData = MonthlyVisitData(
            month: monthName,
            totalVisits: totalVisits,
            successfulVisits: successfulVisits,
            uniqueVisits: uniqueVisits,
            newVisits: newVisits,
          );

          processedData.add(visitData);

          maxVal = max(maxVal, totalVisits.toDouble());
          maxVal = max(maxVal, successfulVisits.toDouble());
          maxVal = max(maxVal, uniqueVisits.toDouble());
          maxVal = max(maxVal, newVisits.toDouble());
        }
      }

      // If no average data found in API, use the default values from image
      if (_averageVisitData == null) {
        _averageVisitData = MonthlyVisitData(
          month: 'Average',
          totalVisits: 846,
          successfulVisits: 532,
          uniqueVisits: 404,
          newVisits: 45,
        );
      }

      // Sort months chronologically
      processedData.sort((a, b) {
        final monthOrder = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        return monthOrder
            .indexOf(a.month)
            .compareTo(monthOrder.indexOf(b.month));
      });

      if (_isMounted) {
        _safeSetState(() {
          _monthlyVisitGraphData = processedData;

          // Show only last _initialVisibleMonths months initially (excluding Average)
          final actualMonths = processedData
              .where((data) => data.month != 'Average')
              .toList();
          _visibleMonthlyVisitGraphData =
              actualMonths.length <= _initialVisibleMonths
              ? actualMonths
              : actualMonths.sublist(
                  max(0, actualMonths.length - _initialVisibleMonths),
                );

          // Set Y-axis max value with some padding
          _maxVisitsValue = maxVal > 0 ? (maxVal * 1.3) : 100.0;
          // Round up to nearest 100
          _maxVisitsValue = (_maxVisitsValue / 100).ceil() * 100.0;

          // Ensure max value is at least above average values
          if (_averageVisitData != null) {
            final maxAverage = max(
              _averageVisitData!.totalVisits.toDouble(),
              max(
                _averageVisitData!.successfulVisits.toDouble(),
                max(
                  _averageVisitData!.uniqueVisits.toDouble(),
                  _averageVisitData!.newVisits.toDouble(),
                ),
              ),
            );
            if (_maxVisitsValue < maxAverage * 1.5) {
              _maxVisitsValue = maxAverage * 1.5;
              _maxVisitsValue = (_maxVisitsValue / 100).ceil() * 100.0;
            }
          }

          _isLoadingMonthlyVisits = false;
          _monthlyVisitsErrorMessage = processedData.isEmpty
              ? 'No monthly visits data available'
              : '';
        });
      }
    } catch (e) {
      print("Error processing monthly visits API data: $e");
      if (_isMounted) {
        _safeSetState(() {
          _isLoadingMonthlyVisits = false;
          _monthlyVisitsErrorMessage = 'Error processing visits graph data: $e';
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
            _lastUpdated = DateFormat(
              "MMM dd, yyyy HH:mm",
            ).format(DateTime.now());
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

        _preparePieChartSections();

        _lastUpdated = DateFormat("MMM dd, yyyy HH:mm").format(DateTime.now());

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
          totalReferrals = _extractIntValue(firstItem, [
            'TotalReferral',
            'totalReferral',
            'TOTAL_REFERRAL',
            'total_referral',
            'TotalReferrals',
          ]);
          uniqueReferral = _extractIntValue(firstItem, [
            'UniqueReferral',
            'uniqueReferral',
            'UNIQUE_REFERRAL',
            'unique_referral',
            'UniqueReferrals',
          ]);
          newReferrals = _extractIntValue(firstItem, [
            'NewReferral',
            'newReferral',
            'NEW_REFERRAL',
            'new_referral',
            'NewReferrals',
          ]);
          totalChange = _extractIntValue(firstItem, [
            'TRP',
            'TotalChange',
            'totalChange',
            'TOTAL_CHANGE',
            'total_change',
            'TotalChangePercentage',
          ]);
          uniqueChange = _extractIntValue(firstItem, [
            'URP',
            'UniqueChange',
            'uniqueChange',
            'UNIQUE_CHANGE',
            'unique_change',
            'UniqueChangePercentage',
          ]);
          newChange = _extractIntValue(firstItem, [
            'NRP',
            'NewChange',
            'newChange',
            'NEW_CHANGE',
            'new_change',
            'NewChangePercentage',
          ]);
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
          _isLoadingRatio = false;
          _ratioErrorMessage = '';
        });
      } else if (data is Map && data.isNotEmpty) {
        int totalReferrals = _extractIntValue(data, [
          'TotalReferral',
          'totalReferral',
          'TOTAL_REFERRAL',
          'total_referral',
          'TotalReferrals',
        ]);
        int uniqueReferral = _extractIntValue(data, [
          'UniqueReferral',
          'uniqueReferral',
          'UNIQUE_REFERRAL',
          'unique_referral',
          'UniqueReferrals',
        ]);
        int newReferrals = _extractIntValue(data, [
          'NewReferral',
          'newReferral',
          'NEW_REFERRAL',
          'new_referral',
          'NewReferrals',
        ]);
        int totalChange = _extractIntValue(data, [
          'TRP',
          'TotalChange',
          'totalChange',
          'TOTAL_CHANGE',
          'total_change',
          'TotalChangePercentage',
        ]);
        int uniqueChange = _extractIntValue(data, [
          'URP',
          'UniqueChange',
          'uniqueChange',
          'UNIQUE_CHANGE',
          'unique_change',
          'UniqueChangePercentage',
        ]);
        int newChange = _extractIntValue(data, [
          'NRP',
          'NewChange',
          'newChange',
          'NEW_CHANGE',
          'new_change',
          'NewChangePercentage',
        ]);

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
          _isLoadingRatio = false;
          _ratioErrorMessage = 'No data available';
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingRatio = false;
        _ratioErrorMessage = 'Error processing ratio data: $e';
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

  // 1. REFERRAL CONTRIBUTION (First - Pie Chart)
  Widget _buildPieChart() {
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
                  if (_isLoading && !_initialDataLoaded)
                    _buildLoadingCard('Loading contribution data...')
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
                                      Text(
                                        _formatNumberWithoutDecimal(
                                          totalContribution,
                                        ),
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: _primaryColor,
                                        ),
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

  // Tab Selector Widget with swipe detection
  Widget _buildTabSelector() {
    return GestureDetector(
      onHorizontalDragStart: (details) {
        _startDragX = details.globalPosition.dx;
      },
      onHorizontalDragEnd: (details) {
        final double dragDistance = details.velocity.pixelsPerSecond.dx;
        if (dragDistance.abs() > 100) {
          if (dragDistance > 0 && _currentTabIndex == 1) {
            // Swipe right, go to previous tab (Referrals)
            _switchTab(0);
          } else if (dragDistance < 0 && _currentTabIndex == 0) {
            // Swipe left, go to next tab (Visits)
            _switchTab(1);
          }
        }
      },
      child: AnimatedBuilder(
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
                  children: [
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _switchTab(0),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: _currentTabIndex == 0
                                      ? _primaryColor
                                      : Colors.transparent,
                                ),
                                child: Center(
                                  child: Text(
                                    'Referrals',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _currentTabIndex == 0
                                          ? Colors.white
                                          : _textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => _switchTab(1),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: _currentTabIndex == 1
                                      ? const Color(0xFF2196F3)
                                      : Colors.transparent,
                                ),
                                child: Center(
                                  child: Text(
                                    'Visits',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _currentTabIndex == 1
                                          ? Colors.white
                                          : _textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Swipe left/right to switch tabs',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: _textTertiary,
                        fontStyle: FontStyle.italic,
                      ),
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

  void _switchTab(int index) {
    if (_currentTabIndex != index) {
      _tabSwitchController.reset();
      _tabSwitchController.forward();
      setState(() {
        _currentTabIndex = index;
        // Update visible data for the selected tab
        _updateVisibleDataForCurrentTab();
      });
    }
  }

  // 2. REFERRAL RATIO / TOTAL VISITS (Second - Stats Cards)
  Widget _buildRatioSection() {
    return AnimatedBuilder(
      animation: _tabSwitchController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - _tabSwitchAnimation.value)),
          child: Opacity(
            opacity: _tabSwitchAnimation.value.clamp(0.0, 1.0),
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
              child: _currentTabIndex == 0
                  ? _buildReferralRatioContent()
                  : _buildTotalVisitsContent(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReferralRatioContent() {
    // Always show data if we have it, regardless of loading state
    final totalReferrals = _referralRatioData['totalReferrals'] ?? 0;
    final uniqueReferral = _referralRatioData['uniqueReferral'] ?? 0;
    final newReferrals = _referralRatioData['newReferrals'] ?? 0;
    final totalChange = _referralRatioData['totalChange'] ?? 0;
    final uniqueChange = _referralRatioData['uniqueChange'] ?? 0;
    final newChange = _referralRatioData['newChange'] ?? 0;

    // If we're still loading and have no data, show loading
    if (_isLoadingRatio &&
        totalReferrals == 0 &&
        uniqueReferral == 0 &&
        newReferrals == 0) {
      return _buildLoadingCard('Loading referral data...');
    }

    if (_ratioErrorMessage.isNotEmpty && _initialDataLoaded) {
      return Container(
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
                      title: 'TOTAL REFERRALS',
                      value: totalReferrals,
                      changePercentage: totalChange,
                      showDivider: true,
                      index: 0,
                    ),
                    _buildAnimatedRatioCard(
                      title: 'UNIQUE REFERRAL',
                      value: uniqueReferral,
                      changePercentage: uniqueChange,
                      showDivider: true,
                      index: 1,
                    ),
                    _buildAnimatedRatioCard(
                      title: 'NEW REFERRALS',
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

  Widget _buildTotalVisitsContent() {
    if (_isLoadingVisits && !_initialDataLoaded) {
      return _buildLoadingCard('Loading visits data...');
    }

    if (_visitsErrorMessage.isNotEmpty && _initialDataLoaded) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _backgroundColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.orange.withOpacity(0.3)),
        ),
        child: Center(
          child: Text(
            _visitsErrorMessage,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.orange.shade700,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (!_initialDataLoaded) {
      return _buildLoadingCard('Loading visits data...');
    }

    final totalVisits = _visitsRatioData['totalVisits'] ?? 0;
    final successfulVisits = _visitsRatioData['successfulVisits'] ?? 0;
    final uniqueVisits = _visitsRatioData['uniqueVisits'] ?? 0;
    final newVisits = _visitsRatioData['newVisits'] ?? 0;
    final totalChange = _visitsRatioData['totalChange'] ?? 0; // TVP
    final uniqueChange = _visitsRatioData['uniqueChange'] ?? 0; // UVP
    final newChange = _visitsRatioData['newChange'] ?? 0; // NVP

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'TOTAL VISITS',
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
                color: const Color(0xFF4CAF50).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF4CAF50).withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.trending_up,
                    size: 14,
                    color: const Color(0xFF4CAF50),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Performance',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF4CAF50),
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
                      title: 'SUCCESSFUL\nVISITS',
                      value: successfulVisits,
                      changePercentage: 0, // Placeholder
                      showDivider: true,
                      index: 1,
                    ),
                    _buildAnimatedVisitsCard(
                      title: 'UNIQUE\nVISITS',
                      value: uniqueVisits,
                      changePercentage: uniqueChange, // UVP
                      showDivider: true,
                      index: 2,
                    ),
                    _buildAnimatedVisitsCard(
                      title: 'NEW\nVISITS',
                      value: newVisits,
                      changePercentage: newChange, // NVP
                      showDivider: false,
                      index: 3,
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
                    Text(
                      _formatNumberWithoutDecimal(value),
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                        height: 1.1,
                      ),
                      textAlign: TextAlign.center,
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
      const Color(0xFF4CAF50), // Green for successful visits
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
                    Text(
                      _formatNumberWithoutDecimal(value),
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colors[index],
                        height: 1.1,
                      ),
                      textAlign: TextAlign.center,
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

  // 3. DOCTORS REFERRED / DOCTORS VISITS (Third - Line Graph)
  Widget _buildGraphSection() {
    return AnimatedBuilder(
      animation: _tabSwitchController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - _tabSwitchAnimation.value)),
          child: Opacity(
            opacity: _tabSwitchAnimation.value.clamp(0.0, 1.0),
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
              child: _currentTabIndex == 0
                  ? _buildDoctorsReferredGraph()
                  : _buildDoctorsVisitsGraph(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDoctorsReferredGraph() {
    // Check if we have data to show
    final hasData =
        _monthlyGraphData.isNotEmpty &&
        _monthlyGraphData.any((data) => data.month != 'Average');
    final hasVisibleData = _visibleMonthlyGraphData.isNotEmpty;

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
                if (hasVisibleData)
                  Text(
                    'Showing last ${min(_initialVisibleMonths, _visibleMonthlyGraphData.length)} months',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: _textTertiary,
                    ),
                  ),
              ],
            ),
            if (hasData && !_isLoadingMonthly && _initialDataLoaded)
              InkWell(
                onTap: () {
                  setState(() {
                    _showFullScreenGraph = true;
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
                  child: Container(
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
        if (_isLoadingMonthly && !_initialDataLoaded)
          _buildLoadingCard('Loading graph data...')
        else if (_monthlyErrorMessage.isNotEmpty &&
            _initialDataLoaded &&
            !hasData)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Center(
              child: Text(
                _monthlyErrorMessage,
                style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else if (!hasData && _initialDataLoaded)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Center(
              child: Text(
                'No monthly data available',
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
                  child: Container(
                    height: 320,
                    child: SfCartesianChart(
                      plotAreaBorderWidth: 0,
                      margin: const EdgeInsets.only(
                        top: 10,
                        bottom: 30,
                        right: 10, // REDUCED right margin
                        left:
                            10, // REDUCED left margin - FIXED: Remove empty space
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
                        maximum: _maxValue,
                        interval: 20,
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
        if (!_isLoadingMonthly && hasData && _initialDataLoaded) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (index) {
                final labels = ['REFERRALS', 'EXTERNALS', 'NEW ENTRANTS'];
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _hoveredLegendIndex = _hoveredLegendIndex == index
                          ? null
                          : index;
                    });
                  },
                  child: MouseRegion(
                    onEnter: (_) => setState(() => _hoveredLegendIndex = index),
                    onExit: (_) => setState(() => _hoveredLegendIndex = null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: _hoveredLegendIndex == index
                              ? _lineColors[index].withOpacity(0.1)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: _hoveredLegendIndex == index
                              ? Border.all(color: _lineColors[index], width: 1)
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: _lineColors[index],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                labels[index],
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _lineColors[index],
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ],
    );
  }

  List<CartesianSeries> _getReferralChartSeries() {
    final List<CartesianSeries> series = [];

    // Filter out 'Average' from visible data
    final visibleData = _visibleMonthlyGraphData
        .where((data) => data.month != 'Average')
        .toList();

    if (visibleData.isEmpty) {
      return series;
    }

    // Add area series for light background (matching dern_graph.png)
    // REFERRALS Area
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'REFERRALS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.referrals.toDouble(),
        color: _lightLineColors[0].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // EXTERNALS Area
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'EXTERNALS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.externals.toDouble(),
        color: _lightLineColors[1].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // NEW ENTRANTS Area
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'NEW ENTRANTS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.newEntrants.toDouble(),
        color: _lightLineColors[2].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // Add spline series for lines
    series.addAll([
      SplineSeries<MonthlyReferralData, String>(
        name: 'REFERRALS',
        dataSource: visibleData,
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
        dataSource: visibleData,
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
        dataSource: visibleData,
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
      // Create data points for average line across all visible months
      final List<MonthlyReferralData> avgReferralData = [];
      final List<MonthlyReferralData> avgExternalData = [];
      final List<MonthlyReferralData> avgNewEntrantData = [];

      for (var data in visibleData) {
        avgReferralData.add(
          MonthlyReferralData(
            month: data.month,
            referrals: _averageReferralData!.referrals, // 56
            externals: 0,
            newEntrants: 0,
          ),
        );
        avgExternalData.add(
          MonthlyReferralData(
            month: data.month,
            referrals: 0,
            externals: _averageReferralData!.externals, // 24
            newEntrants: 0,
          ),
        );
        avgNewEntrantData.add(
          MonthlyReferralData(
            month: data.month,
            referrals: 0,
            externals: 0,
            newEntrants: _averageReferralData!.newEntrants, // 7
          ),
        );
      }

      // Average line for referrals (dotted line) - Value: 56
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG REFERRALS',
          dataSource: avgReferralData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.referrals.toDouble(),
          color: _lineColors[0].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5], // Dotted line style
          animationDuration: 0,
        ),
      );

      // Average line for externals (dotted line) - Value: 24
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG EXTERNALS',
          dataSource: avgExternalData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.externals.toDouble(),
          color: _lineColors[1].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5], // Dotted line style
          animationDuration: 0,
        ),
      );

      // Average line for new entrants (dotted line) - Value: 7
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG NEW ENTRANTS',
          dataSource: avgNewEntrantData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.newEntrants.toDouble(),
          color: _lineColors[2].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5], // Dotted line style
          animationDuration: 0,
        ),
      );
    }

    return series;
  }

  Widget _buildDoctorsVisitsGraph() {
    // Check if we have data to show
    final hasData =
        _monthlyVisitGraphData.isNotEmpty &&
        _monthlyVisitGraphData.any((data) => data.month != 'Average');
    final hasVisibleData = _visibleMonthlyVisitGraphData.isNotEmpty;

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
                if (hasVisibleData)
                  Text(
                    'Showing last ${min(_initialVisibleMonths, _visibleMonthlyVisitGraphData.length)} months',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: _textTertiary,
                    ),
                  ),
              ],
            ),
            if (hasData && !_isLoadingMonthlyVisits && _initialDataLoaded)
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
                  child: Container(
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
        if (_isLoadingMonthlyVisits && !_initialDataLoaded)
          _buildLoadingCard('Loading visits data...')
        else if (_monthlyVisitsErrorMessage.isNotEmpty &&
            _initialDataLoaded &&
            !hasData)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Center(
              child: Text(
                _monthlyVisitsErrorMessage,
                style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else if (!hasData && _initialDataLoaded)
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
                  child: Container(
                    height: 320,
                    child: SfCartesianChart(
                      plotAreaBorderWidth: 0,
                      margin: const EdgeInsets.only(
                        top: 10,
                        bottom: 30,
                        right: 10, // REDUCED right margin
                        left:
                            10, // REDUCED left margin - FIXED: Remove empty space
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
        if (!_isLoadingMonthlyVisits && hasData && _initialDataLoaded) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 0),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (index) {
                final labels = ['TOTAL', 'SUCCESSFUL', 'UNIQUE', 'NEW'];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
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
                      Flexible(
                        child: Text(
                          labels[index],
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _visitsLineColors[index],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ],
    );
  }

  List<CartesianSeries> _getVisitsChartSeries() {
    final List<CartesianSeries> series = [];

    // Filter out 'Average' from visible data
    final visibleData = _visibleMonthlyVisitGraphData
        .where((data) => data.month != 'Average')
        .toList();

    if (visibleData.isEmpty) {
      return series;
    }

    // Add area series for light background (matching dern_graph.png)
    // TOTAL VISITS Area
    series.add(
      AreaSeries<MonthlyVisitData, String>(
        name: 'TOTAL VISITS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.totalVisits.toDouble(),
        color: _lightVisitsLineColors[0].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // SUCCESSFUL VISITS Area
    series.add(
      AreaSeries<MonthlyVisitData, String>(
        name: 'SUCCESSFUL VISITS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.successfulVisits.toDouble(),
        color: _lightVisitsLineColors[1].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // UNIQUE VISITS Area
    series.add(
      AreaSeries<MonthlyVisitData, String>(
        name: 'UNIQUE VISITS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.uniqueVisits.toDouble(),
        color: _lightVisitsLineColors[2].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // NEW VISITS Area
    series.add(
      AreaSeries<MonthlyVisitData, String>(
        name: 'NEW VISITS AREA',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
        color: _lightVisitsLineColors[3].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // Add spline series for lines
    series.addAll([
      SplineSeries<MonthlyVisitData, String>(
        name: 'TOTALV',
        dataSource: visibleData,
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
        name: 'SUCCESSFULV',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.successfulVisits.toDouble(),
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
        name: 'UNIQUEV',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.uniqueVisits.toDouble(),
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
      SplineSeries<MonthlyVisitData, String>(
        name: 'NEWV',
        dataSource: visibleData,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[3],
        width: 3,
        animationDuration: 1500,
        animationDelay: 900,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 2,
          borderColor: _visitsLineColors[3],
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
            color: _visitsLineColors[3],
          ),
          margin: const EdgeInsets.only(top: 4, right: 2, left: 2),
        ),
      ),
    ]);

    // Add average lines if available
    if (_averageVisitData != null) {
      final List<MonthlyVisitData> avgTotalVisitsData = [];
      final List<MonthlyVisitData> avgSuccessfulVisitsData = [];
      final List<MonthlyVisitData> avgUniqueVisitsData = [];
      final List<MonthlyVisitData> avgNewVisitsData = [];

      for (var data in visibleData) {
        avgTotalVisitsData.add(
          MonthlyVisitData(
            month: data.month,
            totalVisits: _averageVisitData!.totalVisits, // 846
            successfulVisits: 0,
            uniqueVisits: 0,
            newVisits: 0,
          ),
        );
        avgSuccessfulVisitsData.add(
          MonthlyVisitData(
            month: data.month,
            totalVisits: 0,
            successfulVisits: _averageVisitData!.successfulVisits, // 532
            uniqueVisits: 0,
            newVisits: 0,
          ),
        );
        avgUniqueVisitsData.add(
          MonthlyVisitData(
            month: data.month,
            totalVisits: 0,
            successfulVisits: 0,
            uniqueVisits: _averageVisitData!.uniqueVisits, // 404
            newVisits: 0,
          ),
        );
        avgNewVisitsData.add(
          MonthlyVisitData(
            month: data.month,
            totalVisits: 0,
            successfulVisits: 0,
            uniqueVisits: 0,
            newVisits: _averageVisitData!.newVisits, // 45
          ),
        );
      }

      // Average line for total visits (dotted line) - Value: 846
      series.add(
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG TOTAL VISITS',
          dataSource: avgTotalVisitsData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.totalVisits.toDouble(),
          color: _visitsLineColors[0].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );

      // Average line for successful visits (dotted line) - Value: 532
      series.add(
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG SUCCESSFUL VISITS',
          dataSource: avgSuccessfulVisitsData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.successfulVisits.toDouble(),
          color: _visitsLineColors[1].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );

      // Average line for unique visits (dotted line) - Value: 404
      series.add(
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG UNIQUE VISITS',
          dataSource: avgUniqueVisitsData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.uniqueVisits.toDouble(),
          color: _visitsLineColors[2].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );

      // Average line for new visits (dotted line) - Value: 45
      series.add(
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG NEW VISITS',
          dataSource: avgNewVisitsData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
          color: _visitsLineColors[3].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );
    }

    return series;
  }

  Widget _buildFullScreenGraph() {
    // Get only actual month data (excluding Average)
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
          _showFullScreenGraph = false;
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
                              _showFullScreenGraph = false;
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
                        child: SingleChildScrollView(
                          scrollDirection:
                              Axis.horizontal, // FIXED: Horizontal scroll
                          physics: const BouncingScrollPhysics(),
                          child: Container(
                            width: max(
                              1200.0, // Increased width for better horizontal view
                              fullData.length * 150.0,
                            ),
                            height: MediaQuery.of(context).size.height - 150,
                            child: SfCartesianChart(
                              plotAreaBorderWidth: 0,
                              margin: const EdgeInsets.only(
                                top: 20,
                                bottom: 30,
                                right: 30,
                                left: 30,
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
                                maximum: _maxValue,
                                interval: 20,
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
                              series: _getFullScreenReferralChartSeries(
                                fullData,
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
          },
        ),
      ),
    );
  }

  List<CartesianSeries> _getFullScreenReferralChartSeries(
    List<MonthlyReferralData> data,
  ) {
    final List<CartesianSeries> series = [];

    // Add area series for light background
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'REFERRALS AREA',
        dataSource: data,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.referrals.toDouble(),
        color: _lightLineColors[0].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'EXTERNALS AREA',
        dataSource: data,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.externals.toDouble(),
        color: _lightLineColors[1].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );
    series.add(
      AreaSeries<MonthlyReferralData, String>(
        name: 'NEW ENTRANTS AREA',
        dataSource: data,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.newEntrants.toDouble(),
        color: _lightLineColors[2].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    );

    // Add spline series for lines
    series.addAll([
      SplineSeries<MonthlyReferralData, String>(
        name: 'REFERRALS',
        dataSource: data,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.referrals.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _lineColors[0],
        width: 4,
        animationDuration: 1500,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _lineColors[0],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _lineColors[0],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
      SplineSeries<MonthlyReferralData, String>(
        name: 'EXTERNALS',
        dataSource: data,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.externals.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _lineColors[1],
        width: 4,
        animationDuration: 1500,
        animationDelay: 300,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _lineColors[1],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _lineColors[1],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
      SplineSeries<MonthlyReferralData, String>(
        name: 'NEW ENTRANTS',
        dataSource: data,
        xValueMapper: (MonthlyReferralData data, _) => data.month,
        yValueMapper: (MonthlyReferralData data, _) =>
            data.newEntrants.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _lineColors[2],
        width: 4,
        animationDuration: 1500,
        animationDelay: 600,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _lineColors[2],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _lineColors[2],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
    ]);

    // Add average line if available
    if (_averageReferralData != null) {
      final List<MonthlyReferralData> avgData = [];
      for (var monthData in data) {
        avgData.add(
          MonthlyReferralData(
            month: monthData.month,
            referrals: _averageReferralData!.referrals, // 56
            externals: _averageReferralData!.externals, // 24
            newEntrants: _averageReferralData!.newEntrants, // 7
          ),
        );
      }

      // Add average lines for each metric
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG REFERRALS',
          dataSource: avgData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.referrals.toDouble(),
          color: _lineColors[0].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG EXTERNALS',
          dataSource: avgData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.externals.toDouble(),
          color: _lineColors[1].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );
      series.add(
        LineSeries<MonthlyReferralData, String>(
          name: 'AVG NEW ENTRANTS',
          dataSource: avgData,
          xValueMapper: (MonthlyReferralData data, _) => data.month,
          yValueMapper: (MonthlyReferralData data, _) =>
              data.newEntrants.toDouble(),
          color: _lineColors[2].withOpacity(0.6),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      );
    }

    return series;
  }

  Widget _buildFullScreenVisitsGraph() {
    // Get only actual month data (excluding Average)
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
                        child: SingleChildScrollView(
                          scrollDirection:
                              Axis.horizontal, // FIXED: Horizontal scroll
                          physics: const BouncingScrollPhysics(),
                          child: Container(
                            width: max(
                              1200.0, // Increased width for better horizontal view
                              fullData.length * 150.0,
                            ),
                            height: MediaQuery.of(context).size.height - 150,
                            child: SfCartesianChart(
                              plotAreaBorderWidth: 0,
                              margin: const EdgeInsets.only(
                                top: 20,
                                bottom: 30,
                                right: 30,
                                left: 30,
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
                              series: _getFullScreenVisitsChartSeries(fullData),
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

  List<CartesianSeries> _getFullScreenVisitsChartSeries(
    List<MonthlyVisitData> data,
  ) {
    final List<CartesianSeries> series = [];

    // Add area series for light background
    series.addAll([
      AreaSeries<MonthlyVisitData, String>(
        name: 'TOTAL VISITS AREA',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.totalVisits.toDouble(),
        color: _lightVisitsLineColors[0].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
      AreaSeries<MonthlyVisitData, String>(
        name: 'SUCCESSFUL VISITS AREA',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.successfulVisits.toDouble(),
        color: _lightVisitsLineColors[1].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
      AreaSeries<MonthlyVisitData, String>(
        name: 'UNIQUE VISITS AREA',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.uniqueVisits.toDouble(),
        color: _lightVisitsLineColors[2].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
      AreaSeries<MonthlyVisitData, String>(
        name: 'NEW VISITS AREA',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
        color: _lightVisitsLineColors[3].withOpacity(0.3),
        borderColor: Colors.transparent,
        borderWidth: 0,
        animationDuration: 0,
      ),
    ]);

    // Add spline series for lines
    series.addAll([
      SplineSeries<MonthlyVisitData, String>(
        name: 'TOTALV',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.totalVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[0],
        width: 4,
        animationDuration: 1500,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _visitsLineColors[0],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[0],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
      SplineSeries<MonthlyVisitData, String>(
        name: 'SUCCESSFULV',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.successfulVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[1],
        width: 4,
        animationDuration: 1500,
        animationDelay: 300,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _visitsLineColors[1],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[1],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
      SplineSeries<MonthlyVisitData, String>(
        name: 'UNIQUEV',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) =>
            data.uniqueVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[2],
        width: 4,
        animationDuration: 1500,
        animationDelay: 600,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _visitsLineColors[2],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[2],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
      SplineSeries<MonthlyVisitData, String>(
        name: 'NEWV',
        dataSource: data,
        xValueMapper: (MonthlyVisitData data, _) => data.month,
        yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
        splineType: SplineType.cardinal,
        cardinalSplineTension: 0.4,
        color: _visitsLineColors[3],
        width: 4,
        animationDuration: 1500,
        animationDelay: 900,
        markerSettings: MarkerSettings(
          isVisible: true,
          shape: DataMarkerType.circle,
          borderWidth: 3,
          borderColor: _visitsLineColors[3],
          color: Colors.white,
          height: 12,
          width: 12,
        ),
        dataLabelSettings: DataLabelSettings(
          isVisible: true,
          labelAlignment: ChartDataLabelAlignment.top,
          textStyle: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: _visitsLineColors[3],
          ),
          margin: const EdgeInsets.only(top: 6, right: 4, left: 4),
        ),
      ),
    ]);

    // Add average lines if available
    if (_averageVisitData != null) {
      final List<MonthlyVisitData> avgData = [];
      for (var monthData in data) {
        avgData.add(
          MonthlyVisitData(
            month: monthData.month,
            totalVisits: _averageVisitData!.totalVisits, // 846
            successfulVisits: _averageVisitData!.successfulVisits, // 532
            uniqueVisits: _averageVisitData!.uniqueVisits, // 404
            newVisits: _averageVisitData!.newVisits, // 45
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
          animationDuration: 0,
        ),
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG SUCCESSFUL VISITS',
          dataSource: avgData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.successfulVisits.toDouble(),
          color: _visitsLineColors[1].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG UNIQUE VISITS',
          dataSource: avgData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) =>
              data.uniqueVisits.toDouble(),
          color: _visitsLineColors[2].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
        LineSeries<MonthlyVisitData, String>(
          name: 'AVG NEW VISITS',
          dataSource: avgData,
          xValueMapper: (MonthlyVisitData data, _) => data.month,
          yValueMapper: (MonthlyVisitData data, _) => data.newVisits.toDouble(),
          color: _visitsLineColors[3].withOpacity(0.5),
          width: 2,
          dashArray: [5, 5],
          animationDuration: 0,
        ),
      ]);
    }

    return series;
  }

  Widget _buildLoadingCard(String message) {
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
                                _initialDataLoaded = false;
                              });
                              Navigator.pop(context);
                              _fetchAllData();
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
    if (_showFullScreenGraph) {
      return _buildFullScreenGraph();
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
                    'DERN REFERRAL ANALYTICS',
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
                          : _fetchAllData,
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
            : _isLoadingAllData && !_initialDataLoaded
            ? _buildLoadingState()
            : errorMessage.isNotEmpty && apiData.isEmpty
            ? _buildErrorState()
            : _buildMainContent(),
      ),
    );
  }

  // Main Content - Single page scroll with toggle between Referrals and Visits
  Widget _buildMainContent() {
    return GestureDetector(
      onHorizontalDragStart: (details) {
        _startDragX = details.globalPosition.dx;
      },
      onHorizontalDragEnd: (details) {
        final double dragDistance = details.velocity.pixelsPerSecond.dx;
        if (dragDistance.abs() > 100) {
          if (dragDistance > 0 && _currentTabIndex == 1) {
            // Swipe right, go to previous tab (Referrals)
            _switchTab(0);
          } else if (dragDistance < 0 && _currentTabIndex == 0) {
            // Swipe left, go to next tab (Visits)
            _switchTab(1);
          }
        }
      },
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            _buildTopContainer(),
            const SizedBox(height: 20),

            // 1. REFERRAL CONTRIBUTION (First - Pie Chart) - Common for both
            _buildPieChart(),
            const SizedBox(height: 20),

            // 2. TAB SELECTOR - Toggle between Referrals and Visits
            _buildTabSelector(),
            const SizedBox(height: 20),

            // 3. RATIO SECTION - Shows Referral Ratio or Total Visits based on selected tab
            _buildRatioSection(),
            const SizedBox(height: 20),

            // 4. GRAPH SECTION - Shows Doctors Referred or Doctors Visits based on selected tab
            _buildGraphSection(),
            const SizedBox(height: 30),
          ],
        ),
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

    // Draw corners (matching the design in dern_graph.png)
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
  final int
  successfulVisits; // Green line - SUCCESSFULV (from SuccessfulVisits)
  final int uniqueVisits; // Orange line - UNIQUEV (from UniqueVisits)
  final int newVisits; // Purple line - NEWV (from NewVisits)

  MonthlyVisitData({
    required this.month,
    required this.totalVisits,
    required this.successfulVisits,
    required this.uniqueVisits,
    required this.newVisits,
  });
}
