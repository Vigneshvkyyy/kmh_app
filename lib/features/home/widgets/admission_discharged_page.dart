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
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'dart:math' as math;

class AdmissionsDischargePage extends StatefulWidget {
  const AdmissionsDischargePage({super.key});
  @override
  State<AdmissionsDischargePage> createState() =>
      _AdmissionsDischargePageState();
}

class _AdmissionsDischargePageState extends State<AdmissionsDischargePage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedMonth = "";
  String selectedMonthName = "";
  String selectedYear = "2025";
  List<AdmissionDischargeData> admissionData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  bool _apiMessageShown = false;

  // Temporary variables for filter dialog
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025";
  String _tempSelectedMonth = "";
  String _tempSelectedMonthName = "";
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
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  // Month mapping
  final Map<String, String> monthNames = {
    "01": "Jan",
    "02": "Feb",
    "03": "Mar",
    "04": "Apr",
    "05": "May",
    "06": "Jun",
    "07": "Jul",
    "08": "Aug",
    "09": "Sep",
    "10": "Oct",
    "11": "Nov",
    "12": "Dec",
  };

  // Month list for dropdown
  final List<Map<String, String>> months = [
    {"name": "January", "shortName": "Jan", "number": "01"},
    {"name": "February", "shortName": "Feb", "number": "02"},
    {"name": "March", "shortName": "Mar", "number": "03"},
    {"name": "April", "shortName": "Apr", "number": "04"},
    {"name": "May", "shortName": "May", "number": "05"},
    {"name": "June", "shortName": "Jun", "number": "06"},
    {"name": "July", "shortName": "Jul", "number": "07"},
    {"name": "August", "shortName": "Aug", "number": "08"},
    {"name": "September", "shortName": "Sep", "number": "09"},
    {"name": "October", "shortName": "Oct", "number": "10"},
    {"name": "November", "shortName": "Nov", "number": "11"},
    {"name": "December", "shortName": "Dec", "number": "12"},
  ];

  // Enhanced Color Scheme - Matching PharmacyPage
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
  final Color _clickableDay = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _monthCellBg = Colors.deepPurple.withOpacity(
    0.08,
  ); // Added month cell background

  bool _isMounted = false;
  String _getMonthName(String monthNumber) {
    try {
      final month = months.firstWhere(
        (m) => m["number"] == monthNumber,
        orElse: () => {"name": "Unknown", "number": monthNumber},
      );
      return month["name"]!;
    } catch (e) {
      return "Unknown";
    }
  }

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    // Generate years dynamically - from current year down to 2014
    _generateYears();

    // Set current month and year as default
    final now = DateTime.now();
    selectedMonth = now.month.toString().padLeft(2, '0');
    selectedMonthName = _getMonthName(selectedMonth);
    selectedYear = now.year.toString();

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

    // Setup scroll synchronization
    _setupScrollSync();

    _fetchAdmissionsData();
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

  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  // Setup scroll synchronization
  void _setupScrollSync() {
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
        await _fetchAdmissionsData();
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
      final selectedLocation = this.selectedLocation;
      final selectedMonthName = monthNames[month] ?? "";
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      Object userId =
          prefs.getInt('firstId') ??
          ((userData.isNotEmpty) ? userData['LoginId']?.toString() ?? '' : '');

      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> queryParams = {
        "ReportMonth": selectedMonth.toString(),
        "ReportYear": selectedYear,
        "loginid": userId.toString(),
        "locationid": locationCode,
      };

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.admissionAndDischarge,
        queryParams: queryParams,
        headers: headers,
      );

      if (!_isMounted) return;

      if (apiResponse.statusCode == 200) {
        final List<AdmissionDischargeData> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        if (_isMounted) {
          _safeSetState(() {
            admissionData = parsedData;
            isLoading = false;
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
              admissionData = [];
              isLoading = false;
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
              admissionData = [];
              isLoading = false;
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
            admissionData = [];
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'No data available for the selected period.';
          });
        }
      } else if (apiResponse.statusCode == 500) {
        if (_isMounted) {
          _safeSetState(() {
            admissionData = [];
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'Server error. Please try again later.';
            _apiMessageShown = false;
          });
        }
      } else {
        if (_isMounted) {
          _safeSetState(() {
            admissionData = [];
            isLoading = false;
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

  List<AdmissionDischargeData> _parseApiResponse(dynamic apiData) {
    final List<AdmissionDischargeData> allData = [];

    try {
      if (apiData == null) {
        return allData;
      }

      if (apiData is String) {
        try {
          apiData = jsonDecode(apiData);
        } catch (e) {
          return allData;
        }
      }

      if (apiData is List) {
        for (var item in apiData) {
          if (item is Map) {
            final Map<String, dynamic> itemMap = {};
            item.forEach((key, value) {
              itemMap[key.toString()] = value;
            });

            String? title;
            if (itemMap.containsKey('TitLe')) {
              title = itemMap['TitLe']?.toString();
            } else if (itemMap.containsKey('title')) {
              title = itemMap['title']?.toString();
            } else if (itemMap.containsKey('Title')) {
              title = itemMap['Title']?.toString();
            }

            if (title != null && title.isNotEmpty) {
              final dcCount = _parseInt(
                itemMap['DCCount'] ??
                    itemMap['dcCount'] ??
                    itemMap['DcCount'] ??
                    0,
              );

              final opCount = _parseInt(
                itemMap['OPCount'] ??
                    itemMap['opCount'] ??
                    itemMap['OpCount'] ??
                    0,
              );

              final ipaCount = _parseInt(
                itemMap['IPACount'] ??
                    itemMap['ipaCount'] ??
                    itemMap['IpaCount'] ??
                    0,
              );

              final ipdCount = _parseInt(
                itemMap['IPDCount'] ??
                    itemMap['ipdCount'] ??
                    itemMap['IpdCount'] ??
                    0,
              );

              final mhcCount = _parseInt(
                itemMap['MHCCount'] ??
                    itemMap['mhcCount'] ??
                    itemMap['MhcCount'] ??
                    0,
              );

              allData.add(
                AdmissionDischargeData(
                  title: title,
                  dcCount: dcCount,
                  opCount: opCount,
                  ipaCount: ipaCount,
                  ipdCount: ipdCount,
                  mhcCount: mhcCount,
                  isSummary: _isSummaryRow(title),
                ),
              );
            } else {
              String? alternativeTitle;
              if (itemMap.containsKey('Date')) {
                alternativeTitle = itemMap['Date']?.toString();
              } else if (itemMap.containsKey('date')) {
                alternativeTitle = itemMap['date']?.toString();
              } else if (itemMap.containsKey('DAY')) {
                alternativeTitle = itemMap['DAY']?.toString();
              } else if (itemMap.containsKey('Day')) {
                alternativeTitle = itemMap['Day']?.toString();
              }

              if (alternativeTitle != null) {
                final dcCount = _parseInt(itemMap['DCCount'] ?? 0);
                final opCount = _parseInt(itemMap['OPCount'] ?? 0);
                final ipaCount = _parseInt(itemMap['IPACount'] ?? 0);
                final ipdCount = _parseInt(itemMap['IPDCount'] ?? 0);
                final mhcCount = _parseInt(itemMap['MHCCount'] ?? 0);

                allData.add(
                  AdmissionDischargeData(
                    title: alternativeTitle,
                    dcCount: dcCount,
                    opCount: opCount,
                    ipaCount: ipaCount,
                    ipdCount: ipdCount,
                    mhcCount: mhcCount,
                    isSummary: _isSummaryRow(alternativeTitle),
                  ),
                );
              }
            }
          } else if (item is String) {
            allData.add(
              AdmissionDischargeData(
                title: item,
                dcCount: 0,
                opCount: 0,
                ipaCount: 0,
                ipdCount: 0,
                mhcCount: 0,
                isSummary: _isSummaryRow(item),
              ),
            );
          }
        }
      } else if (apiData is Map) {
        if (apiData.containsKey('TitLe') || apiData.containsKey('title')) {
          String? title =
              apiData['TitLe']?.toString() ?? apiData['title']?.toString();
          if (title != null) {
            final dcCount = _parseInt(apiData['DCCount'] ?? 0);
            final opCount = _parseInt(apiData['OPCount'] ?? 0);
            final ipaCount = _parseInt(apiData['IPACount'] ?? 0);
            final ipdCount = _parseInt(apiData['IPDCount'] ?? 0);
            final mhcCount = _parseInt(apiData['MHCCount'] ?? 0);

            allData.add(
              AdmissionDischargeData(
                title: title,
                dcCount: dcCount,
                opCount: opCount,
                ipaCount: ipaCount,
                ipdCount: ipdCount,
                mhcCount: mhcCount,
                isSummary: _isSummaryRow(title),
              ),
            );
          }
        } else {
          apiData.forEach((key, value) {
            if (value is Map) {
              final Map<String, dynamic> dayMap = {};
              value.forEach((k, v) {
                dayMap[k.toString()] = v;
              });

              String? title =
                  dayMap['TitLe']?.toString() ??
                  dayMap['title']?.toString() ??
                  key.toString();

              final dcCount = _parseInt(dayMap['DCCount'] ?? 0);
              final opCount = _parseInt(dayMap['OPCount'] ?? 0);
              final ipaCount = _parseInt(dayMap['IPACount'] ?? 0);
              final ipdCount = _parseInt(dayMap['IPDCount'] ?? 0);
              final mhcCount = _parseInt(dayMap['MHCCount'] ?? 0);

              allData.add(
                AdmissionDischargeData(
                  title: title,
                  dcCount: dcCount,
                  opCount: opCount,
                  ipaCount: ipaCount,
                  ipdCount: ipdCount,
                  mhcCount: mhcCount,
                  isSummary: _isSummaryRow(title),
                ),
              );
            }
          });
        }
      }
    } catch (e) {
      _handleError("Error parsing API response: $e");
    }

    return allData;
  }

  bool _isSummaryRow(String title) {
    final upperTitle = title.toUpperCase().trim();
    return upperTitle.contains('TOTAL') ||
        upperTitle.contains('AVERAGE') ||
        upperTitle.contains('PROJECTION') ||
        upperTitle.contains('GRAND');
  }

  int _parseInt(dynamic value) {
    try {
      if (value == null) return 0;
      if (value is String) {
        final parsed = int.tryParse(value.replaceAll(',', '').trim()) ?? 0;
        return parsed;
      } else if (value is int) {
        return value;
      } else if (value is double) {
        return value.round();
      } else if (value is bool) {
        return value ? 1 : 0;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  void _onCellClicked(String title, AdmissionDischargeData data) {
    try {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Details for $title'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('📍 Location: $selectedLocation'),
              Text('📅 Month: $title'),
              const SizedBox(height: 10),
              Text('🏥 DC Count: ${data.dcCount}'),
              Text('🏥 OP Count: ${data.opCount}'),
              Text('🏥 IPA Count: ${data.ipaCount}'),
              Text('🏥 IPD Count: ${data.ipdCount}'),
              Text('🏥 MHC Count: ${data.mhcCount}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      _handleError("Error handling cell click: $e");
    }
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
                maxHeight: MediaQuery.of(context).size.height * 0.65,
                minHeight: 400,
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
                            key: dropdownKeys[0],
                            selectedValue: months.firstWhere(
                              (m) => m["number"] == tempSelectedMonth,
                              orElse: () => months.last,
                            )["name"]!,
                            items: months.map((m) => m["name"]!).toList(),
                            onChanged: (value) {
                              final month = months.firstWhere(
                                (m) => m["name"] == value,
                                orElse: () => months.last,
                              );
                              setState(
                                () => tempSelectedMonth = month["number"]!,
                              );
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
                            key: dropdownKeys[2],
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
                                  selectedMonth = tempSelectedMonth;
                                  selectedMonthName = _getMonthName(
                                    selectedMonth,
                                  );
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
    final screenSize = MediaQuery.of(context).size;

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
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Admissions & Discharge',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary,
                  ),
                ),
              ),
            ],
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
            // Rotation Button
            Container(
              margin: const EdgeInsets.only(right: 4),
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
            // Filter Button (same style as rotation button)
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
              : admissionData.isEmpty
              ? _buildEmptyState()
              : isHorizontalView
              ? _buildHorizontalView(screenSize)
              : _buildModernVerticalView(),
        ),
      ),
    );
  }

  Widget _buildHorizontalView(Size screenSize) {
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
                      '${monthNames[selectedMonth] ?? "Dec"} - $selectedYear',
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
                child: AdmissionsDischargeTable(
                  key: ValueKey(
                    "horizontal_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                  ),
                  admissionData: admissionData,
                  selectedYear: selectedYear,
                  selectedLocation: selectedLocation,
                  currentMonthName: monthNames[selectedMonth] ?? "Dec",
                  isHorizontalView: true,
                  screenSize: screenSize,
                  onCellClicked: _onCellClicked,
                  primaryColor: _primaryColor,
                  textPrimary: _textPrimary,
                  textSecondary: _textSecondary,
                  textTertiary: _textTertiary,
                  tableHeaderBackground: _tableHeaderBg,
                  rowBackgroundEven: _rowEven,
                  rowBackgroundOdd: _rowOdd,
                  summaryBackgroundColor: _summaryBackground,
                  borderColor: _borderColor,
                  clickableDayColor: _clickableDay,
                  summaryTextColor: _summaryText,
                  monthCellBg: _monthCellBg,
                  headerHorizontalScrollController:
                      _headerHorizontalScrollController,
                  dataHorizontalScrollController:
                      _dataHorizontalScrollController,
                  monthVerticalScrollController: _monthVerticalScrollController,
                  dataVerticalScrollController: _dataVerticalScrollController,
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
              Flexible(
                child: Text(
                  '${monthNames[selectedMonth] ?? "Dec"} - $selectedYear',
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

        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
            child: AdmissionsDischargeTable(
              key: ValueKey(
                "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
              ),
              admissionData: admissionData,
              selectedYear: selectedYear,
              selectedLocation: selectedLocation,
              currentMonthName: monthNames[selectedMonth] ?? "Dec",
              isHorizontalView: false,
              screenSize: MediaQuery.of(context).size,
              onCellClicked: _onCellClicked,
              primaryColor: _primaryColor,
              textPrimary: _textPrimary,
              textSecondary: _textSecondary,
              textTertiary: _textTertiary,
              tableHeaderBackground: _tableHeaderBg,
              rowBackgroundEven: _rowEven,
              rowBackgroundOdd: _rowOdd,
              summaryBackgroundColor: _summaryBackground,
              borderColor: _borderColor,
              clickableDayColor: _clickableDay,
              summaryTextColor: _summaryText,
              monthCellBg: _monthCellBg,
              headerHorizontalScrollController:
                  _headerHorizontalScrollController,
              dataHorizontalScrollController: _dataHorizontalScrollController,
              monthVerticalScrollController: _monthVerticalScrollController,
              dataVerticalScrollController: _dataVerticalScrollController,
            ),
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
            Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.7,
              ),
              child: Text(
                errorMessage,
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.red),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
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
              'No admissions data available',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              'for ${monthNames[selectedMonth]} $selectedYear',
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchAdmissionsData,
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

  // Image methods
  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg", fit: BoxFit.contain),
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

class AdmissionsDischargeTable extends StatefulWidget {
  final List<AdmissionDischargeData> admissionData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, AdmissionDischargeData) onCellClicked;

  // Scroll controllers
  final ScrollController headerHorizontalScrollController;
  final ScrollController dataHorizontalScrollController;
  final ScrollController monthVerticalScrollController;
  final ScrollController dataVerticalScrollController;

  final Color primaryColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color tableHeaderBackground;
  final Color rowBackgroundEven;
  final Color rowBackgroundOdd;
  final Color summaryBackgroundColor;
  final Color borderColor;
  final Color clickableDayColor;
  final Color summaryTextColor;
  final Color monthCellBg;

  const AdmissionsDischargeTable({
    super.key,
    required this.admissionData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.screenSize,
    required this.onCellClicked,
    required this.headerHorizontalScrollController,
    required this.dataHorizontalScrollController,
    required this.monthVerticalScrollController,
    required this.dataVerticalScrollController,
    this.primaryColor = Colors.deepPurple,
    this.textPrimary = Colors.black87,
    this.textSecondary = Colors.grey,
    this.textTertiary = Colors.grey,
    this.tableHeaderBackground = Colors.grey,
    this.rowBackgroundEven = Colors.white,
    this.rowBackgroundOdd = Colors.grey,
    this.summaryBackgroundColor = Colors.deepPurple,
    this.borderColor = Colors.grey,
    this.clickableDayColor = Colors.deepPurple,
    this.summaryTextColor = Colors.deepPurple,
    this.monthCellBg = Colors.deepPurple,
  });

  @override
  State<AdmissionsDischargeTable> createState() =>
      _AdmissionsDischargeTableState();
}

class _AdmissionsDischargeTableState extends State<AdmissionsDischargeTable> {
  // Helper method to format month title (remove year if present)
  String _formatMonthTitle(String originalTitle) {
    // If title contains year like "01 Nov 2025", remove the year
    final yearPattern = RegExp(r'\s+\d{4}$');
    if (yearPattern.hasMatch(originalTitle)) {
      return originalTitle.replaceAll(yearPattern, '').trim();
    }
    return originalTitle;
  }

  @override
  Widget build(BuildContext context) {
    return widget.isHorizontalView
        ? _buildHorizontalTable()
        : _buildVerticalTable();
  }

  Widget _buildHorizontalTable() {
    final double dayColumnWidth =
        _calculateMaxDayWidth() + 25; // Increased padding for better spacing
    final double countColumnWidth =
        _calculateMaxCountWidth() + 25; // Increased padding

    // Calculate total width - use 95% of screen width to ensure it occupies full screen
    final double availableWidth = widget.screenSize.width * 0.95;
    final double calculatedTotalWidth =
        dayColumnWidth + (countColumnWidth * 2.1);

    // Scale factor to fill the available width
    final double scaleFactor = availableWidth / calculatedTotalWidth;

    // Apply scaling to make table occupy more width
    final double scaledDayColumnWidth = dayColumnWidth * scaleFactor;
    final double scaledCountColumnWidth = countColumnWidth * scaleFactor;

    final double totalWidth =
        scaledDayColumnWidth + (scaledCountColumnWidth * 5);

    return RotatedBox(
      quarterTurns: 1,
      child: SizedBox(
        width: widget.screenSize.height,
        height: widget.screenSize.width,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SizedBox(
            width: totalWidth,
            child: Column(
              children: [
                _buildHorizontalHeader(
                  scaledDayColumnWidth,
                  scaledCountColumnWidth,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    physics: const BouncingScrollPhysics(),
                    child: SizedBox(
                      width: totalWidth,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Fixed Day Column
                          SizedBox(
                            width: scaledDayColumnWidth,
                            child: _buildHorizontalDayColumn(
                              scaledDayColumnWidth,
                            ),
                          ),
                          // Scrollable Data Columns
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: scaledCountColumnWidth * 5,
                                child: _buildHorizontalDataColumn(
                                  scaledCountColumnWidth,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHorizontalHeader(
    double dayColumnWidth,
    double countColumnWidth,
  ) {
    return Container(
      child: Row(
        children: [
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: Text(
              'MONTH',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: widget.textPrimary,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _buildHorizontalCountHeader('DC', countColumnWidth),
          _buildHorizontalCountHeader('OP', countColumnWidth),
          _buildHorizontalCountHeader('IP-A', countColumnWidth),
          _buildHorizontalCountHeader('IP-D', countColumnWidth),
          Container(
            width: countColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: Text(
              'MHC',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: widget.textPrimary,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalCountHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(color: widget.tableHeaderBackground),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: widget.textPrimary,
          fontSize: 12,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildHorizontalDayColumn(double dayColumnWidth) {
    return SingleChildScrollView(
      child: Column(
        children: widget.admissionData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final bool isEvenRow = index % 2 == 0;
          final Color rowColor = isEvenRow
              ? widget.rowBackgroundEven
              : widget.rowBackgroundOdd;
          final isSummary = data.isSummary;

          return Container(
            height: 50,
            width: dayColumnWidth,
            color: isSummary ? widget.summaryBackgroundColor : rowColor,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: GestureDetector(
                  onTap: () => widget.onCellClicked(data.title, data),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isSummary
                          ? widget.summaryBackgroundColor
                          : widget.monthCellBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: widget.primaryColor.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _formatMonthTitle(data.title), // Use formatted title
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: isSummary
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSummary
                            ? widget.summaryTextColor
                            : widget.clickableDayColor,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHorizontalDataColumn(double countColumnWidth) {
    return SingleChildScrollView(
      child: Column(
        children: widget.admissionData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final bool isEvenRow = index % 2 == 0;
          final Color rowColor = isEvenRow
              ? widget.rowBackgroundEven
              : widget.rowBackgroundOdd;
          final isSummary = data.isSummary;

          return Container(
            height: 50,
            color: isSummary ? widget.summaryBackgroundColor : rowColor,
            child: Row(
              children: [
                _buildCountDataCell(
                  data.dcCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.opCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.ipaCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.ipdCount.toString(),
                  countColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.mhcCount.toString(),
                  countColumnWidth,
                  true,
                  isSummary,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCountDataCell(
    String value,
    double width,
    bool isLastCell,
    bool isSummary,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          right: isLastCell
              ? BorderSide.none
              : BorderSide(color: widget.borderColor, width: 1),
        ),
      ),
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
          color: isSummary ? widget.summaryTextColor : widget.textPrimary,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildVerticalTable() {
    final double dayColumnWidth = _calculateMaxDayWidth() + 25;
    final double countColumnWidth = _calculateMaxCountWidth() + 20;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Month Column
        Container(
          width: dayColumnWidth,
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: widget.borderColor, width: 1),
            ),
          ),
          child: _buildVerticalDayColumn(dayColumnWidth),
        ),
        // Scrollable Data Columns
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: countColumnWidth * 5,
              child: Column(
                children: [
                  // Header
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: widget.tableHeaderBackground,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildCountHeaderCell('DC', countColumnWidth),
                        _buildCountHeaderCell('OP', countColumnWidth),
                        _buildCountHeaderCell('IP-A', countColumnWidth),
                        _buildCountHeaderCell('IP-D', countColumnWidth),
                        _buildCountHeaderCell('MHC', countColumnWidth),
                      ],
                    ),
                  ),
                  // Data Rows
                  Expanded(
                    child: SingleChildScrollView(
                      controller: widget.dataVerticalScrollController,
                      child: Column(
                        children: widget.admissionData.asMap().entries.map((
                          entry,
                        ) {
                          final index = entry.key;
                          final data = entry.value;
                          final bool isEvenRow = index % 2 == 0;
                          final Color backgroundColor = isEvenRow
                              ? widget.rowBackgroundEven
                              : widget.rowBackgroundOdd;
                          final isSummary = data.isSummary;

                          return Container(
                            height: 46,
                            color: isSummary
                                ? widget.summaryBackgroundColor
                                : backgroundColor,
                            child: Row(
                              children: [
                                _buildCountDataCell(
                                  data.dcCount.toString(),
                                  countColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildCountDataCell(
                                  data.opCount.toString(),
                                  countColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildCountDataCell(
                                  data.ipaCount.toString(),
                                  countColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildCountDataCell(
                                  data.ipdCount.toString(),
                                  countColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildCountDataCell(
                                  data.mhcCount.toString(),
                                  countColumnWidth,
                                  true,
                                  isSummary,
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
          ),
        ),
      ],
    );
  }

  Widget _buildCountHeaderCell(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: widget.textPrimary,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildVerticalDayColumn(double dayColumnWidth) {
    return SizedBox(
      width: dayColumnWidth,
      child: Column(
        children: [
          // Month Header
          Container(
            width: dayColumnWidth,
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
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
                  color: widget.textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          // Month Data Rows
          Expanded(
            child: SingleChildScrollView(
              controller: widget.monthVerticalScrollController,
              child: Column(
                children: widget.admissionData.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  final bool isEvenRow = index % 2 == 0;
                  final Color backgroundColor = isEvenRow
                      ? widget.rowBackgroundEven
                      : widget.rowBackgroundOdd;
                  final isSummary = data.isSummary;

                  return Container(
                    height: 46,
                    width: dayColumnWidth,
                    color: isSummary
                        ? widget.summaryBackgroundColor
                        : backgroundColor,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: GestureDetector(
                          onTap: () => widget.onCellClicked(data.title, data),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: isSummary
                                  ? widget.summaryBackgroundColor
                                  : widget.monthCellBg,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: widget.primaryColor.withOpacity(0.2),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              _formatMonthTitle(
                                data.title,
                              ), // Use formatted title
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: isSummary
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: isSummary
                                    ? widget.summaryTextColor
                                    : widget.clickableDayColor,
                                fontSize: 10,
                              ),
                            ),
                          ),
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

  double _calculateMaxDayWidth() {
    double maxWidth = widget.isHorizontalView ? 120.0 : 100.0;
    final textStyle = GoogleFonts.poppins(
      fontSize: widget.isHorizontalView ? 11 : 10,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (var data in widget.admissionData) {
      final formattedTitle = _formatMonthTitle(data.title);
      textPainter.text = TextSpan(text: formattedTitle, style: textStyle);
      textPainter.layout();
      maxWidth = math.max(maxWidth, textPainter.width + 20);
    }

    return maxWidth;
  }

  double _calculateMaxCountWidth() {
    double maxWidth = widget.isHorizontalView ? 90.0 : 80.0;
    final textStyle = GoogleFonts.poppins(
      fontSize: widget.isHorizontalView ? 11 : 10,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (var data in widget.admissionData) {
      final counts = [
        data.dcCount.toString(),
        data.opCount.toString(),
        data.ipaCount.toString(),
        data.ipdCount.toString(),
        data.mhcCount.toString(),
      ];

      for (var count in counts) {
        textPainter.text = TextSpan(text: count, style: textStyle);
        textPainter.layout();
        maxWidth = math.max(maxWidth, textPainter.width + 16);
      }
    }

    return maxWidth;
  }
}

class AdmissionDischargeData {
  final String title;
  final int dcCount;
  final int opCount;
  final int ipaCount;
  final int ipdCount;
  final int mhcCount;
  final bool isSummary;

  const AdmissionDischargeData({
    required this.title,
    required this.dcCount,
    required this.opCount,
    required this.ipaCount,
    required this.ipdCount,
    required this.mhcCount,
    this.isSummary = false,
  });

  @override
  String toString() {
    return 'AdmissionDischargeData{title: $title, dcCount: $dcCount, opCount: $opCount, ipaCount: $ipaCount, ipdCount: $ipdCount, mhcCount: $mhcCount, isSummary: $isSummary}';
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
