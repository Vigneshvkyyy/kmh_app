// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/home/widgets/pharmacy_next_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';

class PharmacyPage extends StatefulWidget {
  const PharmacyPage({super.key});

  @override
  State<PharmacyPage> createState() => _PharmacyPageState();
}

class _PharmacyPageState extends State<PharmacyPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2026"; // Default to 2026
  String selectedMonth = "";
  String selectedMonthName = "";
  List<PharmacyData> pharmacyData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  int _countdown = 10;
  Timer? _countdownTimer;

  // Enhanced Color Scheme - Same as DialysisPage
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
  final Color _clickableLocationColor = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _locationCellBg = Colors.deepPurple.withOpacity(0.08);

  // Scroll controllers for synchronization
  final ScrollController _headerHorizontalScrollController = ScrollController();
  final ScrollController _dataHorizontalScrollController = ScrollController();
  final ScrollController _locationVerticalScrollController = ScrollController();
  final ScrollController _dataVerticalScrollController = ScrollController();

  // FIXED: Location codes for main locations (including Medavakkam)
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Siruseri": "900900",
    "Medavakkam": "500500", // Added Medavakkam location
    "Mambakkam" : "600600"
  };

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

  String get currentMonth {
    return DateFormat('MM').format(DateTime.now());
  }

  String get currentMonthName {
    return DateFormat('MMM').format(DateTime.now());
  }

  @override
  void initState() {
    super.initState();
    // Generate years from 2026 down to 2015 (12 years total)
    years = List.generate(12, (i) => '${2026 - i}');
    selectedYear = years[selectedIndex]; // This will be "2026"
    selectedMonth = currentMonth;
    selectedMonthName = currentMonthName;

    // Setup scroll synchronization
    _setupScrollSync();

    _fetchPharmacyData();
  }

  void _setupScrollSync() {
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

    _locationVerticalScrollController.addListener(() {
      if (_locationVerticalScrollController.hasClients &&
          _dataVerticalScrollController.hasClients) {
        final locationOffset = _locationVerticalScrollController.offset;
        final dataOffset = _dataVerticalScrollController.offset;

        if ((locationOffset - dataOffset).abs() > 1.0) {
          _dataVerticalScrollController.jumpTo(locationOffset);
        }
      }
    });

    _dataVerticalScrollController.addListener(() {
      if (_dataVerticalScrollController.hasClients &&
          _locationVerticalScrollController.hasClients) {
        final dataOffset = _dataVerticalScrollController.offset;
        final locationOffset = _locationVerticalScrollController.offset;

        if ((dataOffset - locationOffset).abs() > 1.0) {
          _locationVerticalScrollController.jumpTo(dataOffset);
        }
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _headerHorizontalScrollController.dispose();
    _dataHorizontalScrollController.dispose();
    _locationVerticalScrollController.dispose();
    _dataVerticalScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchPharmacyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
      _sessionExpired = false;
      _appTokenExpired = false;
    });

    try {
      final year = selectedYear;
      final month = selectedMonth;
      // FIXED: Get location code from the map based on selected main location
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
        "mm": month,
        "yy": year,
        "locationid": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.pharmacy,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
        final List<PharmacyData> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        setState(() {
          pharmacyData = parsedData;
          isLoading = false;
        });
      } else if (apiResponse.statusCode == 401 ||
          apiResponse.statusCode == 403) {
        final responseBody =
            apiResponse.responce?.toString().toLowerCase() ?? '';

        if (responseBody.contains('invalid application token') ||
            responseBody.contains('app token') ||
            responseBody.contains('application token')) {
          setState(() {
            _appTokenExpired = true;
            isLoading = false;
            errorMessage = 'Application token expired. Please update the app.';
          });
        } else {
          setState(() {
            _sessionExpired = true;
            isLoading = false;
            errorMessage = 'Your session has ended. Please sign in again.';
            _countdown = 10;
          });

          _countdownTimer?.cancel();
          _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
            if (_countdown > 1) {
              setState(() {
                _countdown--;
              });
            } else {
              timer.cancel();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => LoginPage()),
                (route) => false,
              );
            }
          });
        }
      } else {
        throw Exception('Failed to load data: ${apiResponse.statusCode}');
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
        pharmacyData = [];
      });
    }
  }

  List<PharmacyData> _parseApiResponse(dynamic apiData) {
    final List<PharmacyData> data = [];

    if (apiData is List) {
      for (var item in apiData) {
        if (item is Map<String, dynamic>) {
          final location = _toString(item['Location']) ?? '';
          final walkInAmt = _parseAmount(item['WalkInAmt']);
          final opAmt = _parseAmount(item['OPAmt']);
          final ipAmt = _parseAmount(item['IPAmt']);
          final daycareAmt = _parseAmount(item['DaycareAmt']);
          final totalAmt = _parseAmount(item['TotalAmt']);

          final isSummary =
              location.toUpperCase().contains('TOTAL') ||
              location.toUpperCase().contains('AVERAGE') ||
              location.toUpperCase().contains('PROJECTION') ||
              location.toUpperCase().contains('GRAND TOTAL');

          data.add(
            PharmacyData(
              location: location.isEmpty ? "Unknown" : location,
              walkInAmt: _formatIndianCurrency(walkInAmt),
              opAmt: _formatIndianCurrency(opAmt),
              ipAmt: _formatIndianCurrency(ipAmt),
              daycareAmt: _formatIndianCurrency(daycareAmt),
              totalAmt: _formatIndianCurrency(totalAmt),
              rawWalkInAmt: walkInAmt,
              rawOpAmt: opAmt,
              rawIpAmt: ipAmt,
              rawDaycareAmt: daycareAmt,
              rawTotalAmt: totalAmt,
              isSummary: isSummary,
            ),
          );
        }
      }
    }

    return data;
  }

  String? _toString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    if (value is num) return value.toString();
    return value.toString();
  }

  double _parseAmount(dynamic amount) {
    if (amount == null) return 0.0;

    if (amount is String) {
      return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

  String _formatIndianCurrency(double amount) {
    if (amount == 0) return '0';

    String amountStr = amount.toStringAsFixed(0);
    bool isNegative = false;
    if (amountStr.startsWith('-')) {
      isNegative = true;
      amountStr = amountStr.substring(1);
    }

    String result = '';
    int length = amountStr.length;

    if (length <= 3) {
      result = amountStr;
    } else {
      result = amountStr.substring(length - 3);
      String remaining = amountStr.substring(0, length - 3);

      while (remaining.isNotEmpty) {
        if (remaining.length > 2) {
          result = '${remaining.substring(remaining.length - 2)},$result';
          remaining = remaining.substring(0, remaining.length - 2);
        } else {
          result = '$remaining,$result';
          remaining = '';
        }
      }
    }

    return isNegative ? '-$result' : result;
  }

  // FIXED: Always pass the MAIN location code based on filter selection
  void _onLocationCellClicked(String location, PharmacyData data) {
    if (!data.isSummary && !_sessionExpired && !_appTokenExpired) {
      // FIXED: Always use the main location code from filter selection
      final String mainLocationCode =
          locationCodes[selectedLocation] ?? "300300";

      print('Navigating to next page with:');
      print('  - Sub Location: $location');
      print('  - Main Location: $selectedLocation');
      print('  - Location Code: $mainLocationCode');
      print('  - Year: $selectedYear');
      print('  - Month: $selectedMonth');

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PharmacyNextPage(
            selectedLocation: location, // Sub-location like "IP PHARMACY"
            selectedYear: selectedYear,
            selectedMonth: selectedMonth,
            monthName: selectedMonthName,
            locationCode: mainLocationCode, // Always main location code
            locationRawData: selectedLocation, // Main location name
          ),
        ),
      );
    }
  }

  // UPDATED: Show filter dialog with improved style
  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    String tempSelectedMonth = selectedMonth;
    String tempSelectedMonthName = selectedMonthName;

    // Create dropdown keys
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
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.49,
                minHeight: 302,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Filter Header with Icon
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

                    // Month Dropdown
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
                          selectedValue: tempSelectedMonth.isEmpty
                              ? null
                              : tempSelectedMonth,
                          items: months.map((m) => m["number"]!).toList(),
                          onChanged: (value) {
                            final selectedMonthData = months.firstWhere(
                              (month) => month["number"] == value,
                              orElse: () => {
                                "name": "",
                                "shortName": "",
                                "number": "",
                              },
                            );
                            setState(() {
                              tempSelectedMonth = value;
                              tempSelectedMonthName =
                                  selectedMonthData["shortName"]!;
                            });
                          },
                          otherDropdownKeys: dropdownKeys,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Year Dropdown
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

                    // Location Dropdown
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
                              padding: const EdgeInsets.symmetric(vertical: 12),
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
                              if (tempSelectedMonth.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please select a month'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                return;
                              }

                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedYear = tempSelectedYear;
                                selectedMonth = tempSelectedMonth;
                                selectedMonthName = tempSelectedMonthName;
                              });
                              Navigator.of(context).pop();
                              _fetchPharmacyData();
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
                                fontSize: 14,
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
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchPharmacyData,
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
              child: Text(
                'Retry',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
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
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ENHANCED: App Token Expired UI with matching AdmissionsDischargePage design
  Widget _buildAppTokenExpiredUI() {
    return TokenExpiredScreen(
      message:
          'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
      title: 'App Update Required',
    );
  }

  // ENHANCED: Session Expired UI with matching AdmissionsDischargePage design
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
                          onPressed: () {
                            _navigateToLogin();
                          },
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

  void _navigateToLogin() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false,
      );
    } catch (e) {
      print("Error during logout: $e");
    }
  }

  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg", fit: BoxFit.contain),
    );
  }

  // ENHANCED: No Internet UI with matching AdmissionsDischargePage design
  Widget _buildNoInternetUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.35,
              width: MediaQuery.of(context).size.width,
              child: Image.asset(
                "assets/images/no-internet.jpg",
                fit: BoxFit.contain,
              ),
            ),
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
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 28,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        "No Internet Connection",
                        style: GoogleFonts.poppins(
                          fontSize: 20,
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
                    onPressed: _fetchPharmacyData,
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
          title: Text(
            'Pharmacy',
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
                    : () =>
                          setState(() => isHorizontalView = !isHorizontalView),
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
              : isLoading
              ? _buildLoadingState()
              : errorMessage.isNotEmpty && pharmacyData.isEmpty
              ? _buildErrorState()
              : pharmacyData.isEmpty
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
                      '$selectedMonthName - $selectedYear',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _headerTextColor,
                      ),
                    ),
                  ),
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
                child: PharmacyStyleTable(
                  key: ValueKey(
                    "horizontal_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                  ),
                  pharmacyData: pharmacyData,
                  selectedYear: selectedYear,
                  selectedLocation: selectedLocation,
                  currentMonthName: selectedMonthName,
                  isHorizontalView: true,
                  screenSize: screenSize,
                  onLocationCellClicked: _onLocationCellClicked,
                  primaryColor: _primaryColor,
                  textPrimary: _textPrimary,
                  textSecondary: _textSecondary,
                  textTertiary: _textTertiary,
                  tableHeaderBackground: _tableHeaderBg,
                  rowBackgroundEven: _rowEven,
                  rowBackgroundOdd: _rowOdd,
                  summaryBackgroundColor: _summaryBackground,
                  borderColor: _borderColor,
                  clickableLocationColor: _clickableLocationColor,
                  locationCellColor: _locationCellBg,
                  summaryTextColor: _summaryText,
                  headerHorizontalScrollController:
                      _headerHorizontalScrollController,
                  dataHorizontalScrollController:
                      _dataHorizontalScrollController,
                  locationVerticalScrollController:
                      _locationVerticalScrollController,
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
                  '$selectedMonthName - $selectedYear',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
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
            child: PharmacyStyleTable(
              key: ValueKey(
                "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
              ),
              pharmacyData: pharmacyData,
              selectedYear: selectedYear,
              selectedLocation: selectedLocation,
              currentMonthName: selectedMonthName,
              isHorizontalView: false,
              screenSize: MediaQuery.of(context).size,
              onLocationCellClicked: _onLocationCellClicked,
              primaryColor: _primaryColor,
              textPrimary: _textPrimary,
              textSecondary: _textSecondary,
              textTertiary: _textTertiary,
              tableHeaderBackground: _tableHeaderBg,
              rowBackgroundEven: _rowEven,
              rowBackgroundOdd: _rowOdd,
              summaryBackgroundColor: _summaryBackground,
              borderColor: _borderColor,
              clickableLocationColor: _clickableLocationColor,
              locationCellColor: _locationCellBg,
              summaryTextColor: _summaryText,
              headerHorizontalScrollController:
                  _headerHorizontalScrollController,
              dataHorizontalScrollController: _dataHorizontalScrollController,
              locationVerticalScrollController:
                  _locationVerticalScrollController,
              dataVerticalScrollController: _dataVerticalScrollController,
            ),
          ),
        ),
      ],
    );
  }
}

class PharmacyStyleTable extends StatefulWidget {
  final List<PharmacyData> pharmacyData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, PharmacyData) onLocationCellClicked;

  final ScrollController headerHorizontalScrollController;
  final ScrollController dataHorizontalScrollController;
  final ScrollController locationVerticalScrollController;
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
  final Color clickableLocationColor;
  final Color locationCellColor;
  final Color summaryTextColor;

  const PharmacyStyleTable({
    super.key,
    required this.pharmacyData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.screenSize,
    required this.onLocationCellClicked,
    required this.headerHorizontalScrollController,
    required this.dataHorizontalScrollController,
    required this.locationVerticalScrollController,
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
    this.clickableLocationColor = Colors.deepPurple,
    this.locationCellColor = Colors.yellow,
    this.summaryTextColor = Colors.deepPurple,
  });

  @override
  State<PharmacyStyleTable> createState() => _PharmacyStyleTableState();
}

class _PharmacyStyleTableState extends State<PharmacyStyleTable> {
  @override
  Widget build(BuildContext context) {
    return widget.isHorizontalView
        ? _buildHorizontalTable()
        : _buildVerticalTable();
  }

  Widget _buildHorizontalTable() {
    final double locationColumnWidth = _calculateMaxLocationWidth() + 20;
    final double amountColumnWidth = _calculateMaxAmountWidth() + 16;

    // Calculate total width
    final double availableWidth = widget.screenSize.width * 0.95;
    final double calculatedTotalWidth =
        locationColumnWidth + (amountColumnWidth * 2.1);
    final double scaleFactor = availableWidth / calculatedTotalWidth;

    final double scaledLocationColumnWidth = locationColumnWidth * scaleFactor;
    final double scaledAmountColumnWidth = amountColumnWidth * scaleFactor;
    final double totalWidth =
        scaledLocationColumnWidth + (scaledAmountColumnWidth * 5);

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
                  scaledLocationColumnWidth,
                  scaledAmountColumnWidth,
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
                          SizedBox(
                            width: scaledLocationColumnWidth,
                            child: _buildHorizontalLocationColumn(
                              scaledLocationColumnWidth,
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: scaledAmountColumnWidth * 5,
                                child: _buildHorizontalDataColumn(
                                  scaledAmountColumnWidth,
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
    double locationColumnWidth,
    double amountColumnWidth,
  ) {
    return Container(
      child: Row(
        children: [
          Container(
            width: locationColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: Text(
              'LOCATION',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: widget.textPrimary,
                fontSize: 12,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _buildHorizontalAmountHeader('WALK-IN', amountColumnWidth),
          _buildHorizontalAmountHeader('OP', amountColumnWidth),
          _buildHorizontalAmountHeader('IP', amountColumnWidth),
          _buildHorizontalAmountHeader('DAYCARE', amountColumnWidth),
          Container(
            width: amountColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: widget.tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: Text(
              'TOTAL',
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

  Widget _buildHorizontalAmountHeader(String title, double width) {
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

  Widget _buildHorizontalLocationColumn(double locationColumnWidth) {
    return SingleChildScrollView(
      child: Column(
        children: widget.pharmacyData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final bool isEvenRow = index % 2 == 0;
          final Color rowColor = isEvenRow
              ? widget.rowBackgroundEven
              : widget.rowBackgroundOdd;
          final isSummary = data.isSummary;

          return Container(
            height: 50,
            width: locationColumnWidth,
            color: isSummary ? widget.summaryBackgroundColor : rowColor,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: GestureDetector(
                  onTap: () =>
                      widget.onLocationCellClicked(data.location, data),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isSummary
                          ? widget.summaryBackgroundColor
                          : widget.locationCellColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: widget.primaryColor.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      data.location,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: isSummary
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSummary
                            ? widget.summaryTextColor
                            : widget.clickableLocationColor,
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

  Widget _buildHorizontalDataColumn(double amountColumnWidth) {
    return SingleChildScrollView(
      child: Column(
        children: widget.pharmacyData.asMap().entries.map((entry) {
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
                  data.walkInAmt,
                  amountColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.opAmt,
                  amountColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.ipAmt,
                  amountColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.daycareAmt,
                  amountColumnWidth,
                  false,
                  isSummary,
                ),
                _buildCountDataCell(
                  data.totalAmt,
                  amountColumnWidth,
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
    final double locationColumnWidth = _calculateMaxLocationWidth() + 25;
    final double amountColumnWidth = _calculateMaxAmountWidth() + 20;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: locationColumnWidth,
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: widget.borderColor, width: 1),
            ),
          ),
          child: _buildVerticalLocationColumn(locationColumnWidth),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: amountColumnWidth * 5,
              child: Column(
                children: [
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
                        _buildAmountHeaderCell('WALK-IN', amountColumnWidth),
                        _buildAmountHeaderCell('OP', amountColumnWidth),
                        _buildAmountHeaderCell('IP', amountColumnWidth),
                        _buildAmountHeaderCell('DAYCARE', amountColumnWidth),
                        _buildAmountHeaderCell('TOTAL', amountColumnWidth),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: widget.dataVerticalScrollController,
                      child: Column(
                        children: widget.pharmacyData.asMap().entries.map((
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
                                _buildAmountDataCell(
                                  data.walkInAmt,
                                  amountColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildAmountDataCell(
                                  data.opAmt,
                                  amountColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildAmountDataCell(
                                  data.ipAmt,
                                  amountColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildAmountDataCell(
                                  data.daycareAmt,
                                  amountColumnWidth,
                                  false,
                                  isSummary,
                                ),
                                _buildAmountDataCell(
                                  data.totalAmt,
                                  amountColumnWidth,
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

  Widget _buildAmountHeaderCell(String title, double width) {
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

  Widget _buildAmountDataCell(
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
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _buildVerticalLocationColumn(double locationColumnWidth) {
    return SizedBox(
      width: locationColumnWidth,
      child: Column(
        children: [
          Container(
            width: locationColumnWidth,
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
                'LOCATION',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: widget.textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: widget.locationVerticalScrollController,
              child: Column(
                children: widget.pharmacyData.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  final bool isEvenRow = index % 2 == 0;
                  final Color backgroundColor = isEvenRow
                      ? widget.rowBackgroundEven
                      : widget.rowBackgroundOdd;
                  final isSummary = data.isSummary;

                  return Container(
                    height: 46,
                    width: locationColumnWidth,
                    color: isSummary
                        ? widget.summaryBackgroundColor
                        : backgroundColor,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: GestureDetector(
                          onTap: () =>
                              widget.onLocationCellClicked(data.location, data),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: isSummary
                                  ? widget.summaryBackgroundColor
                                  : widget.locationCellColor,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: widget.primaryColor.withOpacity(0.2),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              data.location,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: isSummary
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: isSummary
                                    ? widget.summaryTextColor
                                    : widget.clickableLocationColor,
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

  double _calculateMaxLocationWidth() {
    double maxWidth = widget.isHorizontalView ? 120.0 : 100.0;

    // Use approximate character width calculation instead of TextPainter
    final double charWidth = widget.isHorizontalView ? 8.0 : 7.0;

    for (var data in widget.pharmacyData) {
      final textLength = data.location.length;
      final estimatedWidth = textLength * charWidth + 20;
      maxWidth = math.max(maxWidth, estimatedWidth);
    }

    return maxWidth;
  }

  double _calculateMaxAmountWidth() {
    double maxWidth = widget.isHorizontalView ? 90.0 : 80.0;

    // Use approximate character width calculation instead of TextPainter
    final double charWidth = widget.isHorizontalView ? 7.5 : 6.5;

    for (var data in widget.pharmacyData) {
      final amounts = [
        data.walkInAmt,
        data.opAmt,
        data.ipAmt,
        data.daycareAmt,
        data.totalAmt,
      ];

      for (var amount in amounts) {
        final textLength = amount.length;
        final estimatedWidth = textLength * charWidth + 16;
        maxWidth = math.max(maxWidth, estimatedWidth);
      }
    }

    return maxWidth;
  }
}

class PharmacyData {
  final String location;
  final String walkInAmt;
  final String opAmt;
  final String ipAmt;
  final String daycareAmt;
  final String totalAmt;
  final double rawWalkInAmt;
  final double rawOpAmt;
  final double rawIpAmt;
  final double rawDaycareAmt;
  final double rawTotalAmt;
  final bool isSummary;

  const PharmacyData({
    required this.location,
    required this.walkInAmt,
    required this.opAmt,
    required this.ipAmt,
    required this.daycareAmt,
    required this.totalAmt,
    this.rawWalkInAmt = 0,
    this.rawOpAmt = 0,
    this.rawIpAmt = 0,
    this.rawDaycareAmt = 0,
    this.rawTotalAmt = 0,
    this.isSummary = false,
  });
}

// ====================== IMPROVED DROPDOWN WIDGET ======================
class ImprovedDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final Function(String) onChanged;
  final List<GlobalKey<ImprovedDropdownState>> otherDropdownKeys;

  const ImprovedDropdown({
    super.key,
    required this.selectedValue,
    required this.items,
    required this.onChanged,
    required this.otherDropdownKeys,
  });

  @override
  ImprovedDropdownState createState() => ImprovedDropdownState();
}

class ImprovedDropdownState extends State<ImprovedDropdown> {
  bool _isExpanded = false;
  OverlayEntry? _overlayEntry;
  final GlobalKey _buttonKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  bool get isExpanded => _isExpanded;

  @override
  void initState() {
    super.initState();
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
          if (key.currentState != null &&
              key.currentState!.isExpanded &&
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
