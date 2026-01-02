// Full BedOccupancyScreen with enhanced token expiry handling and pie chart animation
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BedOccupancyScreen extends StatefulWidget {
  const BedOccupancyScreen({super.key});

  @override
  _BedOccupancyScreenState createState() => _BedOccupancyScreenState();
}

class _BedOccupancyScreenState extends State<BedOccupancyScreen>
    with SingleTickerProviderStateMixin {
  // Enhanced Color Scheme - Professional & Minimal
  final Color _primaryColor = Colors.deepPurple;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Color(0xFF374151);
  final Color _textSecondary = Color(0xFF6B7280);
  final Color _textTertiary = Color(0xFF9CA3AF);
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;

  // Progress bar gradient colors - Made lighter
  final Color _progressStartColor = Colors.deepPurple.shade100;
  final Color _progressEndColor = Colors.deepPurple.shade300;
  final Color _progressBackground = Colors.grey.shade200;

  final Color _vacantColor = Colors.green.shade600;
  final Color _cashColor = Color(0xFF6CA0DC);
  final Color _creditColor = Color(0xFFF08080);
  final Color _physicianColor = Colors.deepPurple;

  // Loading state
  bool _isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  bool _apiMessageShown = false;

  // Timer for session expiry
  int _countdown = 5;
  Timer? _countdownTimer;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Filter variables
  String selectedLocation = "Pallikaranai";
  List<String> years = [];
  late List<String> locations;

  // Main data from API
  List<dynamic> apiData = [];
  List<dynamic> occupientApiData = [];
  List<BedData> bedData = [];
  List<ClientData> clientData = [];
  List<ClientData> ageWiseclientData = [];
  List<ClientData> treatmentWiseclientData = [];
  List<ClientData> clientDataByRefPhysician = [];
  List<SpecialtyData> specialtyData = [];
  Map<String, List<int>> losBySpecialty = {};
  List<SpecialtySummary> calculateLOSSummary = [];
  int maxLos = 0;
  double avgLos = 0.0;

  // Summary totals calculated from API
  int totalOccupied = 0;
  int totalBooked = 0;
  int totalVacant = 0;
  int totalBeds = 0;
  int cashCount = 0;
  int creditCount = 0;
  int currentAdmissions = 0;
  double currentBilledAmount = 0;

  // Vacant beds data by category
  Map<String, List<Map<String, dynamic>>> vacantBedsByCategory = {};
  Map<String, bool> categoryExpandedState = {};

  final formatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: 'Rs.',
    decimalDigits: 2,
  );

  int maxTopRowCount = 4;
  String? _lastUpdated;

  // Page controller for the tabbed reports
  final PageController _reportPageController = PageController();
  int _currentReportIndex = 0;

  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Siruseri": "900900",
  };

  // Report titles for each tab
  final List<String> _reportTitles = [
    'Occupancy & Vacant Rooms',
    'Room Type Analysis',
    'Client Analysis',
    'Specialty Analysis',
    'Specialty Analysis (Los)',
    'Age Wise Analysis',
    'Treatment Wise Analysis',
    'Referring Physician Wise Analysis',
  ];

  // Pagination states for each tab
  Map<int, int> _visibleItemsCount = {
    0: 7,
    1: 7,
    2: 7,
    3: 7,
    4: 7,
    5: 7,
    6: 7,
    7: 7,
  };

  bool _isMounted = false;
  int _maxReportIndex = 7;

  // Bill amount average calculation - UPDATED: Calculate correctly
  double _averageBilledAmount = 0.0;

  // Animation Controller for pie chart - ADDED FROM REFERENCE
  late AnimationController _animationController;
  late Animation<double> _animation;

  // Track which section is selected/touched - ADDED FROM REFERENCE
  int? _touchedIndex;

  @override
  void initState() {
    super.initState();
    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');
    _isMounted = true;
    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri"];
    _maxReportIndex = _visibleItemsCount.length;

    // Initialize animation controller - ADDED FROM REFERENCE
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

    // Call the API when screen loads
    _fetchAdmissionsData();
  }

  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  void _clearData() {
    apiData = [];
    occupientApiData = [];
    specialtyData = [];
    clientData = [];
    bedData = [];
    totalOccupied = 0;
    totalVacant = 0;
    totalBeds = 0;
    cashCount = 0;
    creditCount = 0;
    _lastUpdated = null;
    currentAdmissions = 0;
    currentBilledAmount = 0.0;
    maxLos = 0;
    avgLos = 0.0;
    _averageBilledAmount = 0.0;
    losBySpecialty.clear();
    calculateLOSSummary.clear();
    ageWiseclientData = [];
    treatmentWiseclientData = [];
    clientDataByRefPhysician = [];
    vacantBedsByCategory.clear();
    categoryExpandedState.clear();
    _visibleItemsCount = {0: 7, 1: 7, 2: 7, 3: 7, 4: 7, 5: 7, 6: 7, 7: 7};
    _touchedIndex = null; // Reset touched index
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
          errorMessage = '';
          _isLoading = true;
        });
        await _fetchAdmissionsData();
      }
      // If we lost connectivity, show error message
      else if (previouslyConnected && !_isConnected && _isMounted) {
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
    _reportPageController.dispose();
    _animationController.dispose(); // Dispose animation controller
    super.dispose();
  }

  Future<void> _fetchAdmissionsData() async {
    // First, check the current connectivity status
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (_isMounted) {
      _safeSetState(() {
        _isConnected = currentlyConnected;
      });
    }

    // Don't try to fetch data if there's no internet connection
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
            ApiEndpoints.bedOccupancy,
            queryParams: {"locationid": locationCode},
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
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
            _isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            _apiMessageShown = false;
          });
        }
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
              _clearData();
              _isLoading = false;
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
              _clearData();
              _isLoading = false;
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
              _clearData();
              _isLoading = false;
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
            _clearData();
            _isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'No data available for the selected period.';
          });
        }
      } else if (apiResponse.statusCode == 500) {
        if (_isMounted) {
          _safeSetState(() {
            _clearData();
            _isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'Server error. Please try again later.';
            _apiMessageShown = false;
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            _clearData();
            _isLoading = false;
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
          _isLoading = false;
          errorMessage = 'No internet connection.';
          _clearData();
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

  void _processApiData(dynamic data) {
    try {
      if (data is List) {
        if (data.isEmpty) {
          // Handle empty data scenario
          setState(() {
            apiData = [];
            occupientApiData = [];
            totalBeds = 0;
            _lastUpdated = null;
            _isLoading = false;
            errorMessage = 'No bed occupancy data available.';
          });
          return;
        }

        apiData = data;
        occupientApiData = getOccupientData();
        totalBeds = data.length;

        // Collect vacant beds data by category
        _collectVacantBedsByCategory();

        // Safely get last updated time
        try {
          if (data[0]['CreatedOn'] != null &&
              data[0]['CreatedOn'].toString().isNotEmpty) {
            _lastUpdated = DateFormat(
              "yyyy-MM-dd HH:mm",
            ).format(DateTime.parse(data[0]['CreatedOn'].toString()));
          } else {
            _lastUpdated = null;
          }
        } catch (e) {
          _lastUpdated = null;
        }

        // Calculate statistics from API data
        _calculateStatistics();
        _calculateLOSStatistics();

        // Process data for tabs
        _processTabData();

        // NEW: Print room status counts and duplicates
        _printRoomStatusCounts();

        // Start animation - ADDED FROM REFERENCE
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

  // NEW: Enhanced method to print room status counts, booked rooms, and duplicates
  void _printRoomStatusCounts() {
    Map<String, int> statusCounts = {};
    Map<String, int> roomCounts = {};
    List<String> duplicateRooms = [];
    List<String> bookedRooms = [];

    if (apiData.isNotEmpty) {
      for (var item in apiData) {
        String roomStatus = item['RoomStatus']?.toString() ?? 'Unknown';
        String roomNo = item['RoomNo']?.toString() ?? 'Unknown';
        String roomType = item['RoomType']?.toString() ?? 'Unknown';

        // Count room statuses
        statusCounts[roomStatus] = (statusCounts[roomStatus] ?? 0) + 1;

        // Count room numbers for duplicates
        roomCounts[roomNo] = (roomCounts[roomNo] ?? 0) + 1;

        // Collect booked rooms
        if (roomStatus.toLowerCase() == 'booked') {
          bookedRooms.add('$roomNo ($roomType)');
        }
      }

      // Find duplicate rooms
      roomCounts.forEach((roomNo, count) {
        if (count > 1) {
          duplicateRooms.add('$roomNo (count: $count)');
        }
      });

      // Print to console
      print('\n══════════════════════════════════════════════════');
      print('📊 ROOM STATUS ANALYSIS');
      print('══════════════════════════════════════════════════');

      print('\n📈 ROOM STATUS COUNTS:');
      statusCounts.forEach((status, count) {
        print('   $status: $count');
      });

      if (bookedRooms.isNotEmpty) {
        print('\n📅 BOOKED ROOMS (${bookedRooms.length}):');
        for (var room in bookedRooms) {
          print('   • $room');
        }
      }

      if (duplicateRooms.isNotEmpty) {
        print('\n⚠️  DUPLICATE ROOMS FOUND:');
        for (var room in duplicateRooms) {
          print('   • $room');
        }
      } else {
        print('\n✅ No duplicate rooms found');
      }

      print('\n📊 SUMMARY:');
      print('   Total Rooms: ${apiData.length}');
      print('   Occupied: $totalOccupied');
      print('   Vacant: $totalVacant');
      print('   Booked: $totalBooked');
      print('══════════════════════════════════════════════════\n');
    }
  }

  // ADDED: Show booked beds tooltip method
 // Replace the existing _showBookedBedsTooltip method with this:
  void _showBookedBedsTooltip() {
    List<String> bookedRooms = [];

    if (apiData.isNotEmpty) {
      for (var item in apiData) {
        String roomStatus =
            item['RoomStatus']?.toString().toLowerCase().trim() ?? '';
        String roomNo = item['RoomNo']?.toString() ?? 'Unknown';
        String roomType = item['RoomType']?.toString() ?? 'Unknown';

        if (roomStatus == 'booked') {
          bookedRooms.add('$roomNo ($roomType)');
        }
      }
    }

    if (bookedRooms.isEmpty) return;

    // Calculate dialog dimensions based on content
    int dialogHeight = bookedRooms.length <= 5
        ? 200 + (bookedRooms.length * 40)
        : 400; // Max height for scrollable content

    // Show dialog instead of snackbar
    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (context) {
        // Auto-close timer
        Timer(Duration(seconds: 2), () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        });

        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.white,
          insetPadding: EdgeInsets.symmetric(
            horizontal: MediaQuery.of(context).size.width * 0.1,
            vertical: MediaQuery.of(context).size.height * 0.2,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.4,
              minHeight: dialogHeight.toDouble(),
              minWidth: MediaQuery.of(context).size.width * 0.8,
              maxWidth: MediaQuery.of(context).size.width * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.calendar_today,
                        color: Colors.orange.shade700,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Booked Beds',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          bookedRooms.length.toString(),
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.orange.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Content Area
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: bookedRooms.length <= 5
                        ? Column(
                            children: [
                             
                              const SizedBox(height: 16),
                              ...bookedRooms.map((room) {
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _surfaceColor,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.orange.withOpacity(0.2),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.bed_outlined,
                                        size: 16,
                                        color: Colors.orange.shade600,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          room,
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ],
                          )
                        : Column(
                            children: [
                              Text(
                                'Showing ${bookedRooms.length} booked beds:',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: _textSecondary,
                                  // textAlign: TextAlign.center,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Expanded(
                                child: Scrollbar(
                                  thumbVisibility: true,
                                  child: ListView.builder(
                                    shrinkWrap: true,
                                    itemCount: bookedRooms.length,
                                    itemBuilder: (context, index) {
                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: index.isEven
                                              ? _surfaceColor
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: Colors.orange.withOpacity(
                                              0.2,
                                            ),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 24,
                                              height: 24,
                                              decoration: BoxDecoration(
                                                color: Colors.orange
                                                    .withOpacity(0.1),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  '${index + 1}',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        Colors.orange.shade700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                bookedRooms[index],
                                                style: GoogleFonts.poppins(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  color: _textPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                // Auto-close notice
                
              ],
            ),
          ),
        );
      },
    );
  }

  void _collectVacantBedsByCategory() {
    vacantBedsByCategory.clear();
    categoryExpandedState.clear();

    if (apiData.isEmpty) return;

    for (var item in apiData) {
      String roomStatus = '';
      if (item['RoomStatus'] != null) {
        roomStatus = item['RoomStatus'].toString().toLowerCase().trim();
      }

      if (roomStatus == 'vacant' ||
          roomStatus == 'vaccant' ||
          roomStatus.isEmpty) {
        String roomType = item['RoomType']?.toString() ?? 'Unknown';
        String category = 'General';

        // Categorize room types
        if (roomType.toLowerCase().contains('a/c') ||
            roomType.toLowerCase().contains('ac') ||
            roomType.toLowerCase().contains('air conditioned')) {
          category = 'A/C';
        } else if (roomType.toLowerCase().contains('picu')) {
          category = 'PICU';
        } else if (roomType.toLowerCase().contains('nicu')) {
          category = 'NICU';
        } else if (roomType.toLowerCase().contains('deluxe') ||
            roomType.toLowerCase().contains('suite')) {
          category = 'Deluxe';
        } else if (roomType.toLowerCase().contains('ward') ||
            roomType.toLowerCase().contains('general')) {
          category = 'General Ward';
        }

        vacantBedsByCategory.putIfAbsent(category, () => []).add({
          'RoomType': roomType,
          'RoomNo': item['RoomNo']?.toString() ?? 'N/A',
          'RoomStatus': item['RoomStatus']?.toString() ?? 'Vacant',
        });

        // Initialize expanded state for each category
        if (!categoryExpandedState.containsKey(category)) {
          categoryExpandedState[category] = false;
        }
      }
    }
  }

  void _showVacantBedsDialog() {
    if (vacantBedsByCategory.isEmpty) return;

    // Track which dropdowns are open
    Map<String, GlobalKey<_CustomExpansionTileState>> expansionTileKeys = {};
    for (var category in vacantBedsByCategory.keys) {
      expansionTileKeys[category] = GlobalKey<_CustomExpansionTileState>();
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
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
              maxHeight: MediaQuery.of(context).size.height * 0.73,
              maxWidth: MediaQuery.of(context).size.width * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _vacantColor.withOpacity(0.1),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Vacant Beds List - ',
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _vacantColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    totalVacant.toString(),
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: _vacantColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Categorized by Room Type",
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: _textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Vacant Beds List by Category
                Expanded(
                  child: Scrollbar(
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        child: Column(
                          children: vacantBedsByCategory.entries.map((entry) {
                            final category = entry.key;
                            final beds = entry.value;

                            return CustomExpansionTile(
                              key: expansionTileKeys[category],
                              title: category,
                              bedCount: beds.length,
                              beds: beds,
                              onExpansionChanged: (expanded) {
                                // Close other expansion tiles when one opens
                                if (expanded) {
                                  for (var key in expansionTileKeys.values) {
                                    if (key.currentState != null &&
                                        key.currentState!.isExpanded &&
                                        key != expansionTileKeys[category]) {
                                      key.currentState!.collapse();
                                    }
                                  }
                                }
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),

                // Close Button
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _vacantColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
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
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _calculateStatistics() {
    // Reset all counters
    totalOccupied = 0;
    totalVacant = 0;
    totalBooked = 0;
    cashCount = 0;
    creditCount = 0;
    currentAdmissions = 0;
    currentBilledAmount = 0.0;
    _averageBilledAmount = 0.0;

    if (apiData.isEmpty) return;

    final currentDate = DateFormat("yyyy-MM-dd").format(DateTime.now());

    for (var item in apiData) {
      // Safely handle RoomStatus
      String roomStatus = '';
      if (item['RoomStatus'] != null) {
        roomStatus = item['RoomStatus'].toString().toLowerCase().trim();
      }

      // Safely handle BillType
      String billType = '';
      if (item['BillType'] != null) {
        billType = item['BillType'].toString().toLowerCase().trim();
      }

      // Count RoomStatus (Occupied vs Vacant vs Booked)
      if (roomStatus == 'occupied' || roomStatus.contains('occ')) {
        totalOccupied++;

        // Count current day admissions
        try {
          if (item['DoAdmission'] != null &&
              item['DoAdmission'].toString().isNotEmpty) {
            String doAdmission = DateFormat(
              "yyyy-MM-dd",
            ).format(DateTime.parse(item['DoAdmission'].toString()));
            if (doAdmission == currentDate) {
              currentAdmissions++;
            }
          }
        } catch (e) {
          // Skip if date parsing fails
        }

        // Add billed amount
        try {
          if (item['BilledAmount'] != null) {
            String billedAmountStr = item['BilledAmount'].toString();
            double billedAmount =
                double.tryParse(billedAmountStr.replaceAll(',', '')) ?? 0.0;
            currentBilledAmount += billedAmount;
          }
        } catch (e) {
          // Skip if amount parsing fails
        }
      } else if (roomStatus == 'vacant' ||
          roomStatus == 'vaccant' ||
          roomStatus.isEmpty) {
        totalVacant++;
      } else if (roomStatus == 'booked' || roomStatus.contains('book')) {
        totalBooked++;
      }

      // Count BillType (Cash vs Credit)
      if (billType == 'cash') {
        cashCount++;
      } else if (billType == 'credit') {
        creditCount++;
      }
    }

    // Calculate average billed amount CORRECTLY: total billed amount / total occupied patients
    if (totalOccupied > 0) {
      _averageBilledAmount = currentBilledAmount / totalOccupied;
    }

    // Ensure totals are accurate
    totalBeds = apiData.length;
    if (totalOccupied + totalVacant + totalBooked != totalBeds) {
      totalVacant = totalBeds - totalOccupied - totalBooked;
    }
  }

  List<dynamic> getOccupientData() {
    List<dynamic> occupientData = [];

    if (apiData.isEmpty) return occupientData;

    for (var item in apiData) {
      String roomStatus = '';
      if (item['RoomStatus'] != null) {
        roomStatus = item['RoomStatus'].toString().toLowerCase().trim();
      }

      // Only include occupied rooms
      if (roomStatus == 'occupied' ||
          // roomStatus == 'booked' ||
          // roomStatus.contains('book') ||
          roomStatus.contains('occ')) {
        occupientData.add(item);
      }
      //else if (roomStatus == 'booked' || roomStatus.contains('book')) {}
    }

    return occupientData;
  }

  Map<String, int> getGroupByColumndata(String columnName) {
    Map<String, int> groupedData = {};

    if (occupientApiData.isEmpty) return groupedData;

    for (var item in occupientApiData) {
      if (item[columnName] != null) {
        String value = item[columnName].toString().trim();
        if (value.isNotEmpty) {
          groupedData[value] = (groupedData[value] ?? 0) + 1;
        }
      }
    }

    return groupedData;
  }

  void _processTabData() {
    // 1. Process Room Type Data for Occupancy & Vacant Rooms tab
    Map<String, RoomTypeStats> roomTypeMap = {};

    if (apiData.isNotEmpty) {
      for (var item in apiData) {
        String roomType = item['RoomType']?.toString() ?? 'Unknown';
        String roomStatus =
            item['RoomStatus']?.toString().toLowerCase().trim() ?? '';

        if (!roomTypeMap.containsKey(roomType)) {
          roomTypeMap[roomType] = RoomTypeStats(occupied: 0, vacant: 0);
        }

        if (roomStatus == 'occupied' || roomStatus.contains('occ')) {
          roomTypeMap[roomType]!.occupied++;
        } else if (roomStatus == 'booked' || roomStatus.contains('book')) {
          //roomTypeMap[roomType]!.occupied++;
        } else {
          roomTypeMap[roomType]!.vacant++;
        }
      }
    }

    // Convert to BedData list
    bedData = roomTypeMap.entries.map((entry) {
      String roomType = entry.key;
      int occupied = entry.value.occupied;
      int vacant = entry.value.vacant;
      int total = occupied + vacant;
      int occupancyRate = total > 0 ? ((occupied / total) * 100).round() : 0;

      return BedData(
        roomType: roomType,
        mainO: 0,
        mainV: 0,
        newO: occupied,
        newV: vacant,
        total: total,
        occupancyRate: occupancyRate,
      );
    }).toList();

    bedData.sort((a, b) => b.newO.compareTo(a.newO));

    // 2. Process Client Data - FIXED: Use accurate counting
    clientData = _processDataWithAccurateCount("ClientName", totalOccupied);
    clientData.sort((a, b) => b.count.compareTo(a.count));

    // 3. Process Age Wise Client Data
    ageWiseclientData = _processDataWithAccurateCount(
      "AgeGroup",
      totalOccupied,
    );
    ageWiseclientData.sort((a, b) => b.count.compareTo(a.count));

    // 4. Process Specialty Data - FIXED: Use accurate counting
    specialtyData = _processSpecialtyDataWithAccurateCount();
    specialtyData.sort((a, b) => b.count.compareTo(a.count));

    // 5. Process Treatment Wise Client Data
    treatmentWiseclientData = _processDataWithAccurateCount(
      "TreatmentType",
      totalOccupied,
    );
    treatmentWiseclientData.sort((a, b) => b.count.compareTo(a.count));

    // 6. RefphysicianName wise Client Data
    clientDataByRefPhysician = _processDataWithAccurateCount(
      "RefPhysicianName",
      totalOccupied,
    );
    clientDataByRefPhysician.sort((a, b) => b.count.compareTo(a.count));
  }

  // FIXED: Accurate data processing method
  List<ClientData> _processDataWithAccurateCount(
    String columnName,
    int totalForPercentage,
  ) {
    Map<String, int> counts = {};

    if (occupientApiData.isEmpty) return [];

    for (var item in occupientApiData) {
      if (item[columnName] != null) {
        String value = item[columnName].toString().trim();
        if (value.isNotEmpty) {
          counts[value] = (counts[value] ?? 0) + 1;
        } else {
          counts["Unknown"] = (counts["Unknown"] ?? 0) + 1;
        }
      } else {
        counts["Unknown"] = (counts["Unknown"] ?? 0) + 1;
      }
    }

    return counts.entries.map((entry) {
      String name = entry.key;
      int count = entry.value;
      double contributionPercentage = totalForPercentage > 0
          ? (count / totalForPercentage * 100)
          : 0;

      return ClientData(
        name: name,
        count: count,
        contributionPercentage: double.parse(
          contributionPercentage.toStringAsFixed(2),
        ),
      );
    }).toList();
  }

  // FIXED: Accurate specialty data processing
  List<SpecialtyData> _processSpecialtyDataWithAccurateCount() {
    Map<String, int> counts = {};

    if (occupientApiData.isEmpty) return [];

    for (var item in occupientApiData) {
      if (item['Specialty'] != null) {
        String value = item['Specialty'].toString().trim();
        if (value.isNotEmpty) {
          counts[value] = (counts[value] ?? 0) + 1;
        } else {
          counts["Unknown"] = (counts["Unknown"] ?? 0) + 1;
        }
      } else {
        counts["Unknown"] = (counts["Unknown"] ?? 0) + 1;
      }
    }

    return counts.entries.map((entry) {
      return SpecialtyData(name: entry.key, count: entry.value);
    }).toList();
  }

  void _toggleShowMore(int tabIndex, int totalItems) {
    setState(() {
      if (_visibleItemsCount[tabIndex]! < totalItems) {
        _visibleItemsCount[tabIndex] = totalItems;
      } else {
        _visibleItemsCount[tabIndex] = maxTopRowCount;
      }
    });
  }

  List<dynamic> _getVisibleItems(int tabIndex, List<dynamic> allItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? maxTopRowCount;
    return visibleCount >= allItems.length
        ? allItems
        : allItems.take(visibleCount).toList();
  }

  bool _hasMoreItems(int tabIndex, int totalItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? maxTopRowCount;
    return totalItems > visibleCount;
  }

  bool _isShowingAll(int tabIndex, int totalItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? maxTopRowCount;
    return visibleCount >= totalItems;
  }

  void _showPatientNamesDialog(String refPhysicianName) {
    // Filter patients by referring physician
    final patients = occupientApiData.where((item) {
      final physician = item['RefPhysicianName']?.toString().trim() ?? '';
      return physician == refPhysicianName;
    }).toList();

    if (patients.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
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
              maxHeight: MediaQuery.of(context).size.height * 0.8,
              maxWidth: MediaQuery.of(context).size.width * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Patients List - ',
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _primaryColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    patients.length.toString(),
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: _primaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: double.infinity,
                              child: Center(
                                child: Text(
                                  refPhysicianName,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: _textSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Patients List with Scrollbar
                Expanded(
                  child: Scrollbar(
                    thumbVisibility: true,
                    child: ListView(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      children: patients.asMap().entries.map((entry) {
                        final index = entry.key;
                        final patient = entry.value;
                        final patientName =
                            patient['PatientName']?.toString() ?? 'Unknown';
                        final roomNo = patient['RoomNo']?.toString() ?? 'N/A';
                        final specialty =
                            patient['Specialty']?.toString() ?? 'N/A';
                        final age = patient['Age']?.toString() ?? 'N/A';
                        final uHID = patient['UHID']?.toString() ?? 'N/A';
                        final physicianName =
                            (patient['PhysicianName']?.toString() ?? 'N/A')
                                .replaceAll(RegExp(r'\s*\(.*?\)'), '');

                        final sex = patient['Sex']?.toString().toLowerCase();

                        final genderShort = sex == 'male'
                            ? 'M'
                            : sex == 'female'
                            ? 'F'
                            : 'N/A';

                        final rawDate = patient['FromDate']?.toString();
                        String fDate = 'N/A';

                        if (rawDate != null && rawDate.isNotEmpty) {
                          try {
                            final parsed = DateTime.parse(rawDate);
                            fDate = DateFormat(
                              "dd-MM-yyyy h:mma",
                            ).format(parsed);
                          } catch (_) {
                            fDate = rawDate;
                          }
                        }
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: index.isEven ? Colors.white : _surfaceColor,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // ================= INDEX =================
                              Container(
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _primaryColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${index + 1}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _primaryColor,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 10),

                              // ================= CONTENT =================
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // -------- NAME --------
                                    Text(
                                      patientName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),

                                    const SizedBox(height: 6),

                                    // -------- META ROW --------
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            uHID,
                                            style: GoogleFonts.poppins(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            '${age}Y / $genderShort',
                                            style: GoogleFonts.poppins(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),

                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            fDate,
                                            style: GoogleFonts.poppins(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 8),

                                    // -------- DOCTOR --------
                                    Text(
                                      'P/O: Dr. $physicianName',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: _textSecondary,
                                      ),
                                    ),

                                    const SizedBox(height: 6),

                                    // -------- SPECIALTY --------
                                    Tooltip(
                                      message: specialty,
                                      waitDuration: const Duration(
                                        milliseconds: 400,
                                      ),
                                      child: Text(
                                        specialty,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: _primaryColor,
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

                // Close Button
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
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
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // UPDATED: Filter Dialog with Improved Dropdown
  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;

    // Create a list of dropdown keys to manage multiple dropdowns
    List<GlobalKey<ImprovedDropdownState>> dropdownKeys = [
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
                maxHeight: MediaQuery.of(context).size.height * 0.35,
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
                            'Filter Location',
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
                              color: Colors.grey.shade700,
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
                                  selectedLocation = tempSelectedLocation;
                                  _currentReportIndex = 0;
                                  _clearData();
                                  _reportPageController.jumpToPage(0);
                                });
                                Navigator.of(context).pop();
                                _fetchAdmissionsData();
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
            'Bed Occupancy',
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
            ? _buildAppTokenExpiredUI()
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

  Widget _chipText(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
        // ❌ no border
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          // Header Card - FIXED: Only location button is clickable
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
                          _lastUpdated.toString(),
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
                // Only the location button is clickable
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
          _buildBedOccupancyWithTable(),
        ],
      ),
    );
  }

  Widget _buildBedOccupancyWithTable() {
    if (apiData.isEmpty || totalBeds == 0) {
      return _buildEmptyDataState();
    }

    return Column(
      children: [
        // Percentage Circle Chart
        _buildHalfPieChartWithCashCredit(),
        const SizedBox(height: 20),
        // Tabbed Reports Section
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildTabbedReportsSection(),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  // UPDATED: Pie chart with animation from reference code
  Widget _buildHalfPieChartWithCashCredit() {
    // FIXED: Check if all values are zero before calculating percentages
    if (totalBeds == 0) {
      return _buildEmptyPieChart();
    }

    // Calculate percentages safely
    final cashPercentage = totalBeds > 0 ? (cashCount / totalBeds * 100) : 0;
    final creditPercentage = totalBeds > 0
        ? (creditCount / totalBeds * 100)
        : 0;
    final _occupiedPercentage = totalBeds > 0
        ? (totalOccupied / totalBeds * 100)
        : 0;
    final vacantPercentage = totalBeds > 0
        ? (totalVacant / totalBeds * 100)
        : 0;
    final bookedPercentage = totalBeds > 0
        ? (totalBooked / totalBeds * 100)
        : 0;

    // FIXED: Check if all pie chart values are zero
    final num totalPieValue =
        cashPercentage + creditPercentage + vacantPercentage;

    if (totalPieValue == 0) {
      return _buildEmptyPieChart();
    }

    // Prepare pie chart sections with animation
    final List<PieChartSectionData> pieChartSections = [
      PieChartSectionData(
        color: _cashColor,
        value: cashPercentage > 0 ? cashPercentage.toDouble() : 0.1,
        radius: _touchedIndex == 0 ? 85.0 : 70.0, // Animated radius
        title: '',
        titleStyle: GoogleFonts.poppins(
          fontSize: _touchedIndex == 0 ? 16 : 14,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        titlePositionPercentageOffset: 0.6,
        borderSide: _touchedIndex == 0
            ? const BorderSide(color: Colors.white, width: 3)
            : BorderSide.none,
        showTitle: _touchedIndex == 0,
        badgeWidget: _touchedIndex != 0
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
                      '${cashPercentage.toStringAsFixed(0)}%',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _cashColor,
                      ),
                    ),
                  ),
                ],
              )
            : null,
        badgePositionPercentageOffset: 0.95,
      ),
      PieChartSectionData(
        color: _creditColor,
        value: creditPercentage > 0 ? creditPercentage.toDouble() : 0.1,
        radius: _touchedIndex == 1 ? 85.0 : 70.0, // Animated radius
        title: '',
        titleStyle: GoogleFonts.poppins(
          fontSize: _touchedIndex == 1 ? 16 : 14,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        titlePositionPercentageOffset: 0.6,
        borderSide: _touchedIndex == 1
            ? const BorderSide(color: Colors.white, width: 3)
            : BorderSide.none,
        showTitle: _touchedIndex == 1,
        badgeWidget: _touchedIndex != 1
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
                      '${creditPercentage.toStringAsFixed(0)}%',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _creditColor,
                      ),
                    ),
                  ),
                ],
              )
            : null,
        badgePositionPercentageOffset: 0.95,
      ),
      PieChartSectionData(
        color: _vacantColor,
        value: vacantPercentage > 0 ? vacantPercentage.toDouble() : 0.1,
        radius: _touchedIndex == 2 ? 85.0 : 70.0, // Animated radius
        title: '',
        titleStyle: GoogleFonts.poppins(
          fontSize: _touchedIndex == 2 ? 16 : 14,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        titlePositionPercentageOffset: 0.6,
        borderSide: _touchedIndex == 2
            ? const BorderSide(color: Colors.white, width: 3)
            : BorderSide.none,
        showTitle: _touchedIndex == 2,
        badgeWidget: _touchedIndex != 2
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
                      '${vacantPercentage.toStringAsFixed(0)}%',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _vacantColor,
                      ),
                    ),
                  ),
                ],
              )
            : null,
        badgePositionPercentageOffset: 0.95,
      ),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chart Title
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(
              'BED OCCUPANCY OVERVIEW',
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
              color: Colors.white,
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
            padding: const EdgeInsets.fromLTRB(24, 45, 24, 24),
            child: Column(
              children: [
                // Pie Chart - Animated (FROM REFERENCE)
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
                              centerSpaceRadius: 70,
                              startDegreeOffset: 180,
                              sections: pieChartSections,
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
                                          return;
                                        }
                                        _touchedIndex = pieTouchResponse
                                            .touchedSection!
                                            .touchedSectionIndex;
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

                // Total Occupied/Vacant/Booked
                const SizedBox(height: 50),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.bed, color: _primaryColor, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Total Occupied: ',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                          Text(
                            '$totalOccupied / $totalBeds',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _primaryColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '(${_occupiedPercentage.toStringAsFixed(1)}%)',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _textSecondary,
                            ),
                          ),
                        ],
                      ),
                     
                    ],
                  ),
                ),

                // Legend at Bottom
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: _cashColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Cash Patients',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '$cashCount (${cashPercentage.toStringAsFixed(1)}%)',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _cashColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: _creditColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Credit Patients',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '$creditCount (${creditPercentage.toStringAsFixed(1)}%)',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _creditColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: _vacantColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Vacant Beds',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: totalVacant > 0
                                  ? () => _showVacantBedsDialog()
                                  : null,
                              child: Text(
                                '$totalVacant (${vacantPercentage.toStringAsFixed(1)}%)',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _vacantColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (totalBooked > 0) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: GestureDetector(
                            onTap: _showBookedBedsTooltip,
                            child: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: Colors.orange,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Booked Beds',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$totalBooked (${bookedPercentage.toStringAsFixed(1)}%)',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.orange,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Summary Statistics Container (Keep your existing statistics container)
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Key Statistics',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Occupancy Rate',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${_occupiedPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Vacancy Rate',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${vacantPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Average LOS',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${avgLos.toStringAsFixed(1)} days',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Maximum LOS',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${maxLos.toString()} days',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Today Admissions',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          currentAdmissions.toString(),
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Bill Amount',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          formatter.format(currentBilledAmount),
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: _vacantColor,
                          ),
                        ),
                        SizedBox(height: 4),
                        // FIXED: Show average bill amount correctly
                        Text(
                          'Avg: ${formatter.format(_averageBilledAmount)}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: _textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    String title,
    String value,
    Color color, {
    bool isZoomed = false,
  }) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: isZoomed ? 18 : 16,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: isZoomed ? 11 : 10,
            color: _textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyPieChart() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Text(
              'BED OCCUPANCY OVERVIEW',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _textPrimary,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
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
                SizedBox(
                  height: 220,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.bed_outlined,
                          size: 70,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No occupancy data available',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Center(
                    child: Text(
                      'There are currently no beds occupied or vacant.',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: _textTertiary,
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
  }

  Widget _buildTabbedReportsSection() {
    // FIXED: Check if there's any data to show in reports
    bool hasReportsData =
        bedData.isNotEmpty ||
        clientData.isNotEmpty ||
        specialtyData.isNotEmpty ||
        calculateLOSSummary.isNotEmpty ||
        ageWiseclientData.isNotEmpty ||
        treatmentWiseclientData.isNotEmpty ||
        clientDataByRefPhysician.isNotEmpty;

    if (!hasReportsData) {
      return Container(
        padding: const EdgeInsets.all(20),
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
        child: Column(
          children: [
            Icon(
              Icons.analytics_outlined,
              size: 48,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              'No Report Data Available',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'There is no data to display in the reports section.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12, color: _textTertiary),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Active Tab Title
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: _borderColor, width: 1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Tooltip(
                    message: _reportTitles[_currentReportIndex],
                    child: Text(
                      _reportTitles[_currentReportIndex],
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_getCurrentTabItemCount()}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Swipeable Reports Container
          Container(
            constraints: BoxConstraints(
              minHeight: 400,
              maxHeight: MediaQuery.of(context).size.height * 0.55,
            ),
            child: PageView(
              controller: _reportPageController,
              onPageChanged: (index) {
                setState(() {
                  _currentReportIndex = index;
                });
              },
              children: [
                bedData.isNotEmpty
                    ? _buildOccupancyVacantReport()
                    : _buildEmptyReportWidget('No room type data available'),
                bedData.isNotEmpty
                    ? _buildRoomTypeAnalysisReport()
                    : _buildEmptyReportWidget('No room type data available'),
                clientData.isNotEmpty
                    ? _buildClientAnalysisReport(
                        clientData,
                        2,
                        "Top Clients by Bed Occupancy",
                        "Beds",
                      )
                    : _buildEmptyReportWidget('No client data available'),
                specialtyData.isNotEmpty
                    ? _buildSpecialtyAnalysisReport()
                    : _buildEmptyReportWidget('No specialty data available'),
                calculateLOSSummary.isNotEmpty
                    ? _buildSpecialtyLosAnalysisReport()
                    : _buildEmptyReportWidget('No LOS data available'),
                ageWiseclientData.isNotEmpty
                    ? _buildClientAnalysisReport(
                        ageWiseclientData,
                        5,
                        "Age Wise by Bed Occupancy",
                        "Patients",
                      )
                    : _buildEmptyReportWidget('No age-wise data available'),
                treatmentWiseclientData.isNotEmpty
                    ? _buildClientAnalysisReport(
                        treatmentWiseclientData,
                        6,
                        "Treatment Wise by Bed Occupancy",
                        "Patients",
                      )
                    : _buildEmptyReportWidget(
                        'No treatment-wise data available',
                      ),
                clientDataByRefPhysician.isNotEmpty
                    ? _buildClientAnalysisReport(
                        clientDataByRefPhysician,
                        7,
                        "Referring Physician Wise by Bed Occupancy",
                        "Patients",
                        isReferringPhysician: true,
                      )
                    : _buildEmptyReportWidget(
                        'No referring physician data available',
                      ),
              ],
            ),
          ),

          // Enhanced Navigation Controls
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Previous Button
                Container(
                  margin: const EdgeInsets.only(left: 16),
                  child: ElevatedButton(
                    onPressed: _currentReportIndex > 0
                        ? () {
                            _reportPageController.previousPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _currentReportIndex > 0
                          ? _primaryColor
                          : Colors.grey,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.arrow_back, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Previous',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Navigation Dots - Compact
                Container(
                  child: Row(
                    children: List.generate(
                      _maxReportIndex,
                      (index) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        width: _currentReportIndex == index ? 24 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _currentReportIndex == index
                              ? _primaryColor
                              : Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),

                // Next Button
                Container(
                  margin: const EdgeInsets.only(right: 16),
                  child: ElevatedButton(
                    onPressed: _currentReportIndex < _maxReportIndex - 1
                        ? () {
                            _reportPageController.nextPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _currentReportIndex < _maxReportIndex - 1
                          ? _primaryColor
                          : Colors.grey,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Next',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.arrow_forward, size: 16),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _getCurrentTabItemCount() {
    switch (_currentReportIndex) {
      case 0:
        return bedData.length;
      case 1:
        return bedData.length;
      case 2:
        return clientData.length;
      case 3:
        return specialtyData.length;
      case 4:
        return calculateLOSSummary.length;
      case 5:
        return ageWiseclientData.length;
      case 6:
        return treatmentWiseclientData.length;
      case 7:
        return clientDataByRefPhysician.length;
      default:
        return 0;
    }
  }

  Widget _buildEmptyReportWidget(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.insert_chart_outlined,
            size: 64,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: GoogleFonts.poppins(fontSize: 14, color: _textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildOccupancyVacantReport() {
    if (bedData.isEmpty) {
      return _buildEmptyReportWidget('No room type data available');
    }

    final visibleItems = _getVisibleItems(0, bedData);
    final totalItems = bedData.length;
    final hasMoreItems = _hasMoreItems(0, totalItems);
    final isShowingAll = _isShowingAll(0, totalItems);

    final ScrollController scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...visibleItems.asMap().entries.map((entry) {
                final index = entry.key;
                final bedData = entry.value;
                final totalOccupied = bedData.newO;
                final totalVacant = bedData.newV;
                final progressPercentage = (bedData.newO / bedData.total) * 100;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '#${index + 1}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                    title: Tooltip(
                      message: bedData.roomType,
                      child: Text(
                        bedData.roomType,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        // Progress bar
                        Container(
                          width: double.infinity,
                          height: 20,
                          decoration: BoxDecoration(
                            color: _progressBackground,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Stack(
                            children: [
                              Container(
                                width: double.infinity,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: _progressBackground,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: bedData.total > 0
                                    ? (bedData.newO / bedData.total)
                                    : 0,
                                child: Container(
                                  height: 20,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        _progressStartColor,
                                        _progressEndColor,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: Center(
                                  child: Text(
                                    '${progressPercentage.toStringAsFixed(1)}%',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Occupied: ',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      color: _textSecondary,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '$totalOccupied',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: _primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Vacant: ',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      color: _textSecondary,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '$totalVacant',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.deepPurple.shade300,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    trailing: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              bedData.total.toString(),
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),

              // Show More/Less Button
              if (totalItems > maxTopRowCount)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: GestureDetector(
                    onTap: () => _toggleShowMore(0, totalItems),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _primaryColor.withOpacity(0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isShowingAll
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 16,
                            color: _primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isShowingAll ? 'Show Less' : 'Show More',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomTypeAnalysisReport() {
    if (bedData.isEmpty) {
      return _buildEmptyReportWidget('No room type data available');
    }

    List<BedData> sortedByTotal = List.from(bedData)
      ..sort((a, b) => b.total.compareTo(a.total));

    final visibleItems = _getVisibleItems(1, sortedByTotal);
    final totalItems = sortedByTotal.length;
    final hasMoreItems = _hasMoreItems(1, totalItems);
    final isShowingAll = _isShowingAll(1, totalItems);

    final ScrollController scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...visibleItems.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final occupancyPercentage = data.occupancyRate;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            '#${index + 1}',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _primaryColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tooltip(
                              message: data.roomType,
                              child: Text(
                                data.roomType,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              height: 18,
                              decoration: BoxDecoration(
                                color: _progressBackground,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Stack(
                                children: [
                                  Container(
                                    width: double.infinity,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: _progressBackground,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: data.total > 0
                                        ? (data.newO / data.total)
                                        : 0,
                                    child: Container(
                                      height: 18,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            _progressStartColor,
                                            _progressEndColor,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: Center(
                                      child: Text(
                                        '$occupancyPercentage%',
                                        style: GoogleFonts.poppins(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${data.newO}',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: _primaryColor,
                                ),
                              ),
                              Container(
                                height: 1,
                                width: 20,
                                color: _primaryColor.withOpacity(0.3),
                                margin: const EdgeInsets.symmetric(vertical: 2),
                              ),
                              Text(
                                '${data.total}',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: _textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              // Show More/Less Button
              if (totalItems > maxTopRowCount)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: GestureDetector(
                    onTap: () => _toggleShowMore(1, totalItems),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _primaryColor.withOpacity(0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isShowingAll
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 16,
                            color: _primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isShowingAll ? 'Show Less' : 'Show More',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // UPDATED: Client Analysis Report with Tooltip for Long Text
  Widget _buildClientAnalysisReport(
    List<ClientData> resultdata,
    int resultindex,
    String headertext,
    String? trailingsubtext, {
    bool isReferringPhysician = false,
  }) {
    if (resultdata.isEmpty) {
      return _buildEmptyReportWidget('No data available for this report');
    }

    final visibleItems = _getVisibleItems(resultindex, resultdata);
    final totalItems = resultdata.length;
    final hasMoreItems = _hasMoreItems(resultindex, totalItems);
    final isShowingAll = _isShowingAll(resultindex, totalItems);

    final ScrollController scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...visibleItems.asMap().entries.map((entry) {
                final index = entry.key;
                final client = entry.value;
                double clientOccupancyPercentage = totalBeds > 0
                    ? (client.count / totalBeds * 100)
                    : 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    onTap: isReferringPhysician
                        ? () => _showPatientNamesDialog(client.name)
                        : null,
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isReferringPhysician
                            ? _physicianColor.withOpacity(0.1)
                            : _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '#${index + 1}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isReferringPhysician
                                ? _physicianColor
                                : _primaryColor,
                          ),
                        ),
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    title: Tooltip(
                      message: client.name == "Unknown"
                          ? "Unknown"
                          : client.name,
                      child: Text(
                        client.name == "Unknown" ? "Unknown" : client.name,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          height: 18,
                          decoration: BoxDecoration(
                            color: _progressBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Stack(
                            children: [
                              Container(
                                width: double.infinity,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: _progressBackground,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: clientOccupancyPercentage / 100,
                                child: Container(
                                  height: 18,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: isReferringPhysician
                                          ? [
                                              _physicianColor.withOpacity(0.3),
                                              _physicianColor.withOpacity(0.6),
                                            ]
                                          : [
                                              _progressStartColor,
                                              _progressEndColor,
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: Center(
                                  child: Text(
                                    '${client.contributionPercentage.toStringAsFixed(1)}%',
                                    style: GoogleFonts.poppins(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                    ),
                    trailing: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isReferringPhysician
                            ? _physicianColor.withOpacity(0.1)
                            : _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${client.count}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isReferringPhysician
                                    ? _physicianColor
                                    : _primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),

              // Show More/Less Button
              if (totalItems > maxTopRowCount)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: GestureDetector(
                    onTap: () => _toggleShowMore(resultindex, totalItems),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _primaryColor.withOpacity(0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isShowingAll
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 16,
                            color: _primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isShowingAll ? 'Show Less' : 'Show More',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpecialtyLosAnalysisReport() {
    if (calculateLOSSummary.isEmpty) {
      return _buildEmptyReportWidget('No LOS data available');
    }

    final tabIndex = 4;
    final visibleItems = _getVisibleItems(tabIndex, calculateLOSSummary);
    final totalItems = calculateLOSSummary.length;
    final hasMoreItems = _hasMoreItems(tabIndex, totalItems);
    final isShowingAll = _isShowingAll(tabIndex, totalItems);

    final ScrollController scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...visibleItems.asMap().entries.map((entry) {
                final index = entry.key;
                final summary = entry.value;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '#${index + 1}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    title: Tooltip(
                      message: summary.specialty == "Unknown"
                          ? "Unknown"
                          : summary.specialty,
                      child: Text(
                        summary.specialty == "Unknown"
                            ? "Unknown"
                            : summary.specialty,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Max: ',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '${summary.maxLos} days    ',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.black,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'Avg: ',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  TextSpan(
                                    text:
                                        '${summary.avgLos.toStringAsFixed(1)} days',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
                    trailing: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.deepPurple.shade300,
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '${summary.patientCount}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.deepPurple.shade700,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),

              // Show More/Less Button
              if (totalItems > maxTopRowCount)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: GestureDetector(
                    onTap: () => _toggleShowMore(tabIndex, totalItems),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _primaryColor.withOpacity(0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isShowingAll
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 16,
                            color: _primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isShowingAll ? 'Show Less' : 'Show More',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpecialtyAnalysisReport() {
    if (specialtyData.isEmpty) {
      return _buildEmptyReportWidget('No specialty data available');
    }

    final visibleItems = _getVisibleItems(3, specialtyData);
    final totalItems = specialtyData.length;
    final hasMoreItems = _hasMoreItems(3, totalItems);
    final isShowingAll = _isShowingAll(3, totalItems);

    final ScrollController scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...visibleItems.asMap().entries.map((entry) {
                final index = entry.key;
                final specialty = entry.value;
                double specialtyPercentage = totalBeds > 0
                    ? (specialty.count / totalBeds * 100)
                    : 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 6, left: 16, right: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '#${index + 1}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    title: Tooltip(
                      message: specialty.name == "Unknown"
                          ? "Unknown"
                          : specialty.name,
                      child: Text(
                        specialty.name == "Unknown"
                            ? "Unknown"
                            : specialty.name,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          height: 18,
                          decoration: BoxDecoration(
                            color: _progressBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Stack(
                            children: [
                              Container(
                                width: double.infinity,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: _progressBackground,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: specialtyPercentage / 100,
                                child: Container(
                                  height: 18,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.deepPurple.shade100,
                                        Colors.deepPurple.shade300,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                              Positioned.fill(
                                child: Center(
                                  child: Text(
                                    '${(specialtyPercentage).toStringAsFixed(1)}%',
                                    style: GoogleFonts.poppins(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                    ),
                    trailing: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${specialty.count}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),

              // Show More/Less Button
              if (totalItems > maxTopRowCount)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: GestureDetector(
                    onTap: () => _toggleShowMore(3, totalItems),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _primaryColor.withOpacity(0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isShowingAll
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 16,
                            color: _primaryColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isShowingAll ? 'Show Less' : 'Show More',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ENHANCED: App Token Expired UI - Uses TokenExpiredScreen Widget
  Widget _buildAppTokenExpiredUI() {
    return TokenExpiredScreen(
      message:
          'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
      title: 'App Update Required',
    );
  }

  // ENHANCED: Session Expired UI with improved visuals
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
                    onPressed: _fetchAdmissionsData,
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
              onPressed: _fetchAdmissionsData,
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

  Widget _buildEmptyDataState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bed_outlined, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No bed occupancy data available',
            style: GoogleFonts.poppins(color: _textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            'There are currently no beds in the system.',
            style: GoogleFonts.poppins(color: _textTertiary, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _fetchAdmissionsData,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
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

  void _calculateLOSStatistics() {
    final List<int> allLos = [];
    losBySpecialty.clear();
    calculateLOSSummary.clear();

    if (occupientApiData.isEmpty) return;

    for (var entry in occupientApiData) {
      try {
        if (entry['LOS'] != null) {
          int? los;
          if (entry['LOS'] is int) {
            los = entry['LOS'] as int;
          } else if (entry['LOS'] is String) {
            los = int.tryParse(entry['LOS'].toString().replaceAll(',', ''));
          } else if (entry['LOS'] is double) {
            los = (entry['LOS'] as double).round();
          } else if (entry['LOS'] is bool) {
            los = entry['LOS'] ? 1 : 0;
          }

          if (los != null && los > 0) {
            String specialty = (entry['Specialty'] ?? 'Unknown')
                .toString()
                .trim();
            if (specialty.isEmpty) {
              specialty = 'Unknown';
            }

            allLos.add(los);
            losBySpecialty.putIfAbsent(specialty, () => []).add(los);
          }
        }
      } catch (e) {
        continue;
      }
    }

    losBySpecialty.forEach((specialty, losList) {
      if (losList.isEmpty) return;

      final int patientCount = losList.length;
      final int totalLos = losList.fold(0, (sum, los) => sum + los);

      int maxLosValue = 0;
      for (var los in losList) {
        if (los > maxLosValue) {
          maxLosValue = los;
        }
      }

      final double avgLosValue = patientCount > 0
          ? totalLos / patientCount
          : 0.0;

      calculateLOSSummary.add(
        SpecialtySummary(
          specialty: specialty,
          patientCount: patientCount,
          maxLos: maxLosValue,
          avgLos: avgLosValue,
        ),
      );
    });

    calculateLOSSummary.sort((a, b) => b.maxLos.compareTo(a.maxLos));

    if (allLos.isNotEmpty) {
      int overallMaxLos = 0;
      int totalLosSum = 0;

      for (var los in allLos) {
        if (los > overallMaxLos) {
          overallMaxLos = los;
        }
        totalLosSum += los;
      }

      maxLos = overallMaxLos;
      avgLos = allLos.isNotEmpty ? totalLosSum / allLos.length : 0.0;
    } else {
      maxLos = 0;
      avgLos = 0.0;
    }
  }

  // Helper method for LOS chips
  Widget _buildLosChip(String text, Color backgroundColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300, width: 0.5),
      ),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
      ),
    );
  }
}

// ====================== CUSTOM EXPANSION TILE FOR VACANT BEDS ======================
class CustomExpansionTile extends StatefulWidget {
  final String title;
  final int bedCount;
  final List<Map<String, dynamic>> beds;
  final Function(bool)? onExpansionChanged;

  const CustomExpansionTile({
    Key? key,
    required this.title,
    required this.bedCount,
    required this.beds,
    this.onExpansionChanged,
  }) : super(key: key);

  @override
  _CustomExpansionTileState createState() => _CustomExpansionTileState();
}

class _CustomExpansionTileState extends State<CustomExpansionTile> {
  bool _isExpanded = false;

  bool get isExpanded => _isExpanded;

  void collapse() {
    if (_isExpanded) {
      setState(() {
        _isExpanded = false;
      });
      widget.onExpansionChanged?.call(false);
    }
  }

  void expand() {
    if (!_isExpanded) {
      setState(() {
        _isExpanded = true;
      });
      widget.onExpansionChanged?.call(true);
    }
  }

  void toggle() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
    widget.onExpansionChanged?.call(_isExpanded);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          // Category Header
          ListTile(
            onTap: toggle,
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.green.shade600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  widget.bedCount.toString(),
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.green.shade600,
                  ),
                ),
              ),
            ),
            title: Tooltip(
              message: widget.title,
              child: Text(
                widget.title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            trailing: Icon(
              _isExpanded ? Icons.expand_less : Icons.expand_more,
              color: Colors.green.shade600,
            ),
          ),

          // Beds List (Collapsible)
          if (_isExpanded)
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
              child: Column(
                children: widget.beds.map((bed) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Tooltip(
                                message: bed['RoomType'] ?? 'Unknown',
                                child: Text(
                                  bed['RoomType'] ?? 'Unknown',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Room ${bed['RoomNo']}',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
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

  // Add this getter
  bool get isExpanded => _isExpanded;

  @override
  void initState() {
    super.initState();
    // Add this dropdown to the list of other dropdowns
    widget.otherDropdownKeys.add(GlobalKey<ImprovedDropdownState>());
  }

  @override
  void dispose() {
    _removeOverlay();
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
              key.currentState!.isExpanded && // Now this will work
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
                  child: SingleChildScrollView(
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

// ====================== DATA CLASSES ======================
class SpecialtySummary {
  final String specialty;
  final int patientCount;
  final int maxLos;
  final double avgLos;

  SpecialtySummary({
    required this.specialty,
    required this.patientCount,
    required this.maxLos,
    required this.avgLos,
  });
}

class BedData {
  final String roomType;
  final int mainO;
  final int mainV;
  final int newO;
  final int newV;
  final int total;
  final int occupancyRate;

  BedData({
    required this.roomType,
    required this.mainO,
    required this.mainV,
    required this.newO,
    required this.newV,
    required this.total,
    required this.occupancyRate,
  });
}

class ClientData {
  final String name;
  final int count;
  final double contributionPercentage;

  ClientData({
    required this.name,
    required this.count,
    required this.contributionPercentage,
  });
}

class SpecialtyData {
  final String name;
  final int count;

  SpecialtyData({required this.name, required this.count});
}

class RoomTypeStats {
  int occupied;
  int vacant;

  RoomTypeStats({required this.occupied, required this.vacant});
}
