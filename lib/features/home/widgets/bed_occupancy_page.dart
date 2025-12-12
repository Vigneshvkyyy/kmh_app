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

class _BedOccupancyScreenState extends State<BedOccupancyScreen> {
  // Enhanced Color Scheme - Professional & Minimal
  final Color _primaryColor = Colors.deepPurple;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Colors.black87;
  final Color _textSecondary = Colors.grey.shade700;
  final Color _textTertiary = Colors.grey.shade600;
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;

  // Progress bar gradient colors
  final Color _progressStartColor = Colors.deepPurple.shade300;
  final Color _progressEndColor = Colors.deepPurple.shade300;
  final Color _progressBackground = Colors.grey.shade200;

  final Color _occupiedColor = Colors.deepPurple;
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
  int totalVacant = 0;
  int totalBeds = 0;
  int cashCount = 0;
  int creditCount = 0;
  int currentAdmissions = 0;
  double currentBilledAmount = 0;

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

  @override
  void initState() {
    super.initState();
    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');
    _isMounted = true;
    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri"];
    _maxReportIndex = _visibleItemsCount.length;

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
    losBySpecialty.clear();
    calculateLOSSummary.clear();
    ageWiseclientData = [];
    treatmentWiseclientData = [];
    clientDataByRefPhysician = [];
    _visibleItemsCount = {0: 7, 1: 7, 2: 7, 3: 7, 4: 7, 5: 7, 6: 7, 7: 7};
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
          _isLoading = true; // Show loading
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
                  'Application token expired. Please update the app.';
              _apiMessageShown = false;
            });
          }
        } else {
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

        setState(() {
          _isLoading = false;
          errorMessage = ''; // Clear any previous error message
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

  void _calculateStatistics() {
    // Reset all counters
    totalOccupied = 0;
    totalVacant = 0;
    cashCount = 0;
    creditCount = 0;
    currentAdmissions = 0;
    currentBilledAmount = 0.0;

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

      // Count RoomStatus (Occupied vs Vacant)
      if (roomStatus == 'occupied' ||
          roomStatus == 'booked' ||
          roomStatus.contains('occ') ||
          roomStatus.contains('book')) {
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
      }

      // Count BillType (Cash vs Credit)
      if (billType == 'cash') {
        cashCount++;
      } else if (billType == 'credit') {
        creditCount++;
      }
    }

    // Ensure totals are accurate
    totalBeds = apiData.length;
    if (totalOccupied + totalVacant != totalBeds) {
      // Adjust vacant count if there's discrepancy
      totalVacant = totalBeds - totalOccupied;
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
          roomStatus == 'booked' ||
          roomStatus.contains('occ') ||
          roomStatus.contains('book')) {
        occupientData.add(item);
      }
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

        if (roomStatus == 'occupied' ||
            roomStatus == 'booked' ||
            roomStatus.contains('occ') ||
            roomStatus.contains('book')) {
          roomTypeMap[roomType]!.occupied++;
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

    // 2. Process Client Data
    Map<String, int> clientCounts = getGroupByColumndata("ClientName");

    clientData = clientCounts.entries.map((entry) {
      String name = entry.key;
      int count = entry.value;
      double contributionPercentage = totalOccupied > 0
          ? (count / totalOccupied * 100)
          : 0;

      return ClientData(
        name: name,
        count: count,
        contributionPercentage: double.parse(
          contributionPercentage.toStringAsFixed(2),
        ),
      );
    }).toList();

    clientData.sort((a, b) => b.count.compareTo(a.count));

    // 3. Process Age Wise Client Data
    clientCounts = getGroupByColumndata("AgeGroup");

    ageWiseclientData = clientCounts.entries.map((entry) {
      String name = entry.key;
      int count = entry.value;
      double contributionPercentage = totalOccupied > 0
          ? (count / totalOccupied * 100)
          : 0;

      return ClientData(
        name: name,
        count: count,
        contributionPercentage: double.parse(
          contributionPercentage.toStringAsFixed(2),
        ),
      );
    }).toList();

    ageWiseclientData.sort((a, b) => b.count.compareTo(a.count));

    // 4. Process Specialty Data
    clientCounts = getGroupByColumndata("Specialty");
    specialtyData = clientCounts.entries.map((entry) {
      return SpecialtyData(name: entry.key, count: entry.value);
    }).toList();

    specialtyData.sort((a, b) => b.count.compareTo(a.count));

    // 5. Process Treatment Wise Client Data
    clientCounts = getGroupByColumndata("TreatmentType");
    treatmentWiseclientData = clientCounts.entries.map((entry) {
      String name = entry.key;
      int count = entry.value;
      double contributionPercentage = totalOccupied > 0
          ? (count / totalOccupied * 100)
          : 0;

      return ClientData(
        name: name,
        count: count,
        contributionPercentage: double.parse(
          contributionPercentage.toStringAsFixed(2),
        ),
      );
    }).toList();
    treatmentWiseclientData.sort((a, b) => b.count.compareTo(a.count));

    // 6. RefphysicianName wise Client Data
    clientCounts = getGroupByColumndata("RefPhysicianName");
    clientDataByRefPhysician = clientCounts.entries.map((entry) {
      String name = entry.key;
      int count = entry.value;
      double contributionPercentage = totalOccupied > 0
          ? (count / totalOccupied * 100)
          : 0;

      return ClientData(
        name: name,
        count: count,
        contributionPercentage: double.parse(
          contributionPercentage.toStringAsFixed(2),
        ),
      );
    }).toList();
    clientDataByRefPhysician.sort((a, b) => b.count.compareTo(a.count));
  }

  void _toggleShowMore(int tabIndex, int totalItems) {
    setState(() {
      if (_visibleItemsCount[tabIndex] == maxTopRowCount) {
        _visibleItemsCount[tabIndex] = totalItems;
      } else {
        _visibleItemsCount[tabIndex] = maxTopRowCount;
      }
    });
  }

  List<dynamic> _getVisibleItems(int tabIndex, List<dynamic> allItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? maxTopRowCount;
    return allItems.take(visibleCount).toList();
  }

  bool _hasMoreItems(int tabIndex, int totalItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? maxTopRowCount;
    return totalItems > visibleCount;
  }

  bool _isShowingAll(int tabIndex, int totalItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? maxTopRowCount;
    return visibleCount >= totalItems;
  }

  // New method to show patient names dialog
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Patients List',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: _primaryColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              refPhysicianName,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: _textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close, color: _textTertiary),
                      ),
                    ],
                  ),
                ),

                // Info Row
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Patients',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: _textPrimary,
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
                  ),
                ),

                // Patients List
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: patients.isEmpty
                        ? Center(
                            child: Text(
                              'No patients found',
                              style: GoogleFonts.poppins(color: _textTertiary),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            itemCount: patients.length,
                            itemBuilder: (context, index) {
                              final patient = patients[index];
                              final patientName =
                                  patient['PatientName']?.toString() ??
                                  'Unknown';
                              final roomNo =
                                  patient['RoomNo']?.toString() ?? 'N/A';
                              final specialty =
                                  patient['Specialty']?.toString() ?? 'N/A';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: index % 2 == 0
                                      ? Colors.white
                                      : _surfaceColor,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: _borderColor),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                          '${index + 1}',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: _primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            patientName,
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: _textPrimary,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: _surfaceColor,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: _borderColor,
                                                  ),
                                                ),
                                                child: Text(
                                                  'Room: $roomNo',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: _textSecondary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: _surfaceColor,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                    border: Border.all(
                                                      color: _borderColor,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    specialty,
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: _textSecondary,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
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
                              );
                            },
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

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;

    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey =
        GlobalKey();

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
                maxHeight: MediaQuery.of(context).size.height * 0.25,
                minHeight: 150,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filter',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Location',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: _textPrimary,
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
                            onExpand: () {},
                            otherDropdownKeys: [],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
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
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                _currentReportIndex = 0;
                                _clearData();
                                _reportPageController.jumpToPage(0);
                                _fetchAdmissionsData();
                              });
                              Navigator.of(context).pop();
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
    ).then((_) {
      setState(() {});
    });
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
                      _lastUpdated != null ? "$_lastUpdated" : 'No Update Info',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    selectedLocation,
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
        // Percentage Circle Chart - FIXED: Added check for zero values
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

    // FIXED: Check if all pie chart values are zero
    final num totalPieValue =
        cashPercentage + creditPercentage + vacantPercentage;

    if (totalPieValue == 0) {
      return _buildEmptyPieChart();
    }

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
          Text(
            'Bed Occupancy Overview',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _primaryColor,
            ),
          ),
          const SizedBox(height: 25),
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  height: 200,
                  width: 200,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 70,
                      startDegreeOffset: 180,
                      sections: [
                        PieChartSectionData(
                          color: _cashColor,
                          value: cashPercentage > 0
                              ? cashPercentage.toDouble()
                              : 0.1, // FIXED: Ensure non-zero value
                          radius: 60,
                          title: '',
                          showTitle: true,
                        ),
                        PieChartSectionData(
                          color: _creditColor,
                          value: creditPercentage > 0
                              ? creditPercentage.toDouble()
                              : 0.1, // FIXED: Ensure non-zero value
                          radius: 60,
                          title: '',
                          showTitle: true,
                        ),
                        PieChartSectionData(
                          color: _vacantColor,
                          value: vacantPercentage > 0
                              ? vacantPercentage.toDouble()
                              : 0.1, // FIXED: Ensure non-zero value
                          radius: 60,
                          title: '',
                          showTitle: true,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 60,
                  child: Column(
                    children: [
                      Text(
                        'TOTAL',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _textTertiary,
                        ),
                      ),
                      Text(
                        '${totalOccupied.toString()} / ${totalBeds.toString()}',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: _primaryColor,
                        ),
                      ),
                      Text(
                        '${_occupiedPercentage.toStringAsFixed(1)}% Occupied',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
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
          const SizedBox(height: 30),
          // Summary Statistics Container
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Key Statistics',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildStatItem(
                      'Cash Patients',
                      cashCount.toString(),
                      _cashColor,
                    ),
                    _buildStatItem(
                      'Credit Patients',
                      creditCount.toString(),
                      _creditColor,
                    ),
                    _buildStatItem(
                      'Vacant Beds',
                      totalVacant.toString(),
                      _vacantColor,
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
                          'Occupancy Rate',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        // CHANGED: Deep purple to black for occupancy rate value
                        Text(
                          '${_occupiedPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.black, // Changed to black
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
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        // CHANGED: Deep purple to black for vacancy rate value
                        Text(
                          '${vacantPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.black, // Changed to black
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
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${avgLos.toStringAsFixed(1)} days',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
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
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${maxLos.toString()} days',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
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
                          'Date Admissions',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          currentAdmissions.toString(),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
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
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        // KEEP: Bill amount in green color as requested
                        Text(
                          formatter.format(currentBilledAmount),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _vacantColor, // Green color
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPieChart() {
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
          Text(
            'Bed Occupancy Overview',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _primaryColor,
            ),
          ),
          const SizedBox(height: 25),
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 200,
                  width: 200,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.bed_outlined,
                      size: 60,
                      color: Colors.grey.shade400,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 60,
                  child: Column(
                    children: [
                      Text(
                        'TOTAL',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _textTertiary,
                        ),
                      ),
                      Text(
                        '0 / 0',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: _primaryColor,
                        ),
                      ),
                      Text(
                        '0% Occupied',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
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
          const SizedBox(height: 30),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              children: [
                Icon(Icons.info_outline, size: 48, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                Text(
                  'No occupancy data available',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'There are currently no beds occupied or vacant.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _textTertiary,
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
                  child: Text(
                    _reportTitles[_currentReportIndex],
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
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
                    '${_currentReportIndex + 1}/$_maxReportIndex',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      // CHANGED: This value to black color as requested
                      color: Colors.black,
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
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: _textSecondary,
            ),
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

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Top Occupied Room Types',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      // CHANGED: This value to black color as requested
                      color: Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final bedData = entry.value;
            final totalOccupied = bedData.newO;
            final totalVacant = bedData.newV;

            return Container(
              margin: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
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
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),
                title: Text(
                  bedData.roomType,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _progressBackground,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: totalOccupied > 0 ? totalOccupied : 1,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    _progressStartColor,
                                    _progressEndColor,
                                  ],
                                ),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(4),
                                  bottomLeft: Radius.circular(4),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: totalVacant > 0 ? totalVacant : 1,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.deepPurple.shade100,
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(4),
                                  bottomRight: Radius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: 'Occupied: ',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: _textSecondary,
                                ),
                              ),
                              TextSpan(
                                text: '$totalOccupied',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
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
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: _textSecondary,
                                ),
                              ),
                              TextSpan(
                                text: '$totalVacant',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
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
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${bedData.occupancyRate}%',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _primaryColor,
                      ),
                    ),
                    Text(
                      'Occupancy',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: _textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(0, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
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
          const SizedBox(height: 20),
        ],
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

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Room Types by Capacity',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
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
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final data = entry.value;
            final occupancyPercentage = data.occupancyRate;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
              padding: const EdgeInsets.all(12),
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
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _primaryColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.roomType,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: double.infinity,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _progressBackground,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Stack(
                            children: [
                              Container(
                                width: double.infinity,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _progressBackground,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              FractionallySizedBox(
                                widthFactor: data.total > 0
                                    ? (data.newO / data.total)
                                    : 0,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        _progressStartColor,
                                        _progressEndColor,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${data.newO}/${data.total}',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      Text(
                        '${occupancyPercentage}%',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(1, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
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
          const SizedBox(height: 20),
        ],
      ),
    );
  }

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

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    headertext,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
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
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final client = entry.value;
            double clientOccupancyPercentage = totalBeds > 0
                ? (client.count / totalBeds * 100)
                : 0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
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
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isReferringPhysician
                            ? _physicianColor
                            : _primaryColor,
                      ),
                    ),
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                title: Text(
                  _getShortClientName(client.name),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _progressBackground,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Stack(
                        children: [
                          Container(
                            width: double.infinity,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _progressBackground,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: clientOccupancyPercentage / 100,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isReferringPhysician
                                      ? [
                                          _physicianColor.withOpacity(0.8),
                                          _physicianColor,
                                        ]
                                      : [
                                          _progressStartColor,
                                          _progressEndColor,
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${client.contributionPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${client.count} ${trailingsubtext?.toLowerCase() ?? 'beds'}',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: _textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                trailing: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isReferringPhysician
                        ? _physicianColor.withOpacity(0.1)
                        : _primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '${client.count}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isReferringPhysician
                            ? _physicianColor
                            : _primaryColor,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(resultindex, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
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
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSpecialtyLosAnalysisReport() {
    if (calculateLOSSummary.isEmpty) {
      return _buildEmptyReportWidget('No LOS data available');
    }

    final tabIndex = 4; // Specialty Analysis (Los) tab index
    final visibleItems = _getVisibleItems(tabIndex, calculateLOSSummary);
    final totalItems = calculateLOSSummary.length;
    final hasMoreItems = _hasMoreItems(tabIndex, totalItems);
    final isShowingAll = _isShowingAll(tabIndex, totalItems);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Specialty Analysis by LOS',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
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
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final summary = entry.value;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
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
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                title: Text(
                  _getShortSpecialtyName(summary.specialty),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: 'P.Count: ',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              TextSpan(
                                text: '${summary.patientCount}    ',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                              TextSpan(
                                text: 'Max Los: ',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              TextSpan(
                                text: '${summary.maxLos} days    ',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                              TextSpan(
                                text: 'Avg Los: ',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              TextSpan(
                                text:
                                    '${summary.avgLos.toStringAsFixed(1)} days',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),
                  ],
                ),

                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.deepPurple.shade400,
                        Colors.deepPurple.shade600,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'LOS',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(tabIndex, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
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
          const SizedBox(height: 20),
        ],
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

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Specialties by Patient Count',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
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
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final specialty = entry.value;
            double specialtyPercentage = totalBeds > 0
                ? (specialty.count / totalBeds * 100)
                : 0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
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
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                title: Text(
                  _getShortSpecialtyName(specialty.name),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _progressBackground,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Stack(
                        children: [
                          Container(
                            width: double.infinity,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _progressBackground,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: specialtyPercentage / 100,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.deepPurple.shade300,
                                    Colors.deepPurple.shade500,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${specialtyPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${specialty.count} patients',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: _textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                trailing: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '${specialty.count}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(3, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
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
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  String _getShortSpecialtyName(String fullName) {
    if (fullName.isEmpty) return 'Unknown';
    if (fullName.length <= 22) return fullName;
    return '${fullName.substring(0, 19)}...';
  }

  String _getShortClientName(String fullName) {
    if (fullName.isEmpty) return 'Unknown';
    if (fullName.length <= 20) return fullName;
    return '${fullName.substring(0, 17)}...';
  }

  Widget _buildStatItem(String title, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: _textTertiary,
          ),
        ),
      ],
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
              onPressed: _fetchAdmissionsData,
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
          // Try to parse LOS as integer
          int? los;
          if (entry['LOS'] is int) {
            los = entry['LOS'] as int;
          } else if (entry['LOS'] is String) {
            los = int.tryParse(entry['LOS'].toString().replaceAll(',', ''));
          } else if (entry['LOS'] is double) {
            los = (entry['LOS'] as double).round();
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
        // Skip entries with invalid LOS data
        continue;
      }
    }

    losBySpecialty.forEach((specialty, losList) {
      if (losList.isEmpty) return;

      final int patientCount = losList.length;
      final int totalLos = losList.fold(0, (sum, los) => sum + los);

      // FIXED: Safely find max LOS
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
      // FIXED: Safely find max and average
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
                left: offset.dx,
                top: offset.dy + size.height + 3,
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(12),
                  child: _buildDropdownItems(size.width),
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

  Widget _buildDropdownItems(double width) {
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
            width: width,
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
              ).copyWith(scrollbars: false),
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

    return Column(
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
    );
  }
}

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
