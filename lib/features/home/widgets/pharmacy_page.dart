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
  String selectedYear = "2025";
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

  // FIXED: Location codes for main locations
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Siruseri": "900900",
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

  // Helper method to get short month name from month number
  // ignore: unused_element
  String _getShortMonthName(String monthNumber) {
    final month = months.firstWhere(
      (m) => m["number"] == monthNumber,
      orElse: () => {"name": "", "shortName": "", "number": ""},
    );
    return month["shortName"] ?? monthNumber;
  }

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[selectedIndex];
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
                maxHeight: MediaQuery.of(context).size.height * 0.48,
                minHeight: 300,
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

                    // Location Dropdown
                   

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

  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg"),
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
            onPressed: () => Navigator.of(context).pop(),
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
              ? TokenExpiredScreen(
                  message:
                      'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
                  title: '',
                )
              : _sessionExpired
              ? _buildSessionExpiredUI()
              : isLoading
              ? _buildLoadingState()
              : errorMessage.isNotEmpty
              ? _buildErrorState()
              : pharmacyData.isEmpty
              ? _buildEmptyState()
              : isHorizontalView
              ? SizedBox(
                  key: ValueKey(
                    "horizontal_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                  ),
                  width: screenSize.width,
                  height: screenSize.height,
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: SizedBox(
                      width: screenSize.height,
                      height: screenSize.width,
                      child: PharmacyStyleTable(
                        pharmacyData: pharmacyData,
                        selectedYear: selectedYear,
                        selectedLocation: selectedLocation,
                        currentMonthName: selectedMonthName,
                        isHorizontalView: true,
                        screenSize: screenSize,
                        onLocationCellClicked: _onLocationCellClicked,
                        headerHorizontalScrollController:
                            _headerHorizontalScrollController,
                        dataHorizontalScrollController:
                            _dataHorizontalScrollController,
                        locationVerticalScrollController:
                            _locationVerticalScrollController,
                        dataVerticalScrollController:
                            _dataVerticalScrollController,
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
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    // UPDATED: Header Card with clickable location button
                    Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _primaryColor,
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
                                '$selectedMonthName - $selectedYear',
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
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.35,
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
                          screenSize: screenSize,
                          onLocationCellClicked: _onLocationCellClicked,
                          headerHorizontalScrollController:
                              _headerHorizontalScrollController,
                          dataHorizontalScrollController:
                              _dataHorizontalScrollController,
                          locationVerticalScrollController:
                              _locationVerticalScrollController,
                          dataVerticalScrollController:
                              _dataVerticalScrollController,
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
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class PharmacyStyleTable extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: isHorizontalView
                  ? BorderRadius.circular(12)
                  : const BorderRadius.only(
                      bottomLeft: Radius.circular(12),
                      bottomRight: Radius.circular(12),
                    ),
            ),
            child: _buildTable(),
          ),
        ),
      ],
    );
  }

  Widget _buildTable() {
    if (isHorizontalView) {
      return _buildHorizontalTable();
    } else {
      return _buildVerticalTable();
    }
  }

  Widget _buildHorizontalTable() {
    final double locationColumnWidth = _calculateMaxLocationWidth() + 20;
    final double amountColumnWidth = _calculateMaxAmountWidth() + 16;
    final double totalWidth = locationColumnWidth + (amountColumnWidth * 5);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: SizedBox(
        width: totalWidth,
        child: Column(
          children: [
            _buildHorizontalHeader(locationColumnWidth, amountColumnWidth),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  width: totalWidth,
                  child: DataTable(
                    columns: [
                      DataColumn(label: Container()),
                      DataColumn(label: Container()),
                      DataColumn(label: Container()),
                      DataColumn(label: Container()),
                      DataColumn(label: Container()),
                      DataColumn(label: Container()),
                    ],
                    columnSpacing: 0,
                    horizontalMargin: 0,
                    dividerThickness: 1.5,
                    dataRowMaxHeight: 70,
                    headingRowHeight: 0,
                    dataTextStyle: GoogleFonts.poppins(
                      fontSize: 11,
                      color: textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    rows: pharmacyData.asMap().entries.map((entry) {
                      final index = entry.key;
                      final data = entry.value;
                      final isSummary = data.isSummary;
                      final bool isEvenRow = index % 2 == 0;
                      final Color rowColor = isEvenRow
                          ? rowBackgroundEven
                          : rowBackgroundOdd;

                      return DataRow(
                        color: WidgetStateProperty.resolveWith<Color?>((
                          states,
                        ) {
                          if (isSummary) {
                            return summaryBackgroundColor;
                          }
                          return rowColor;
                        }),
                        cells: [
                          DataCell(
                            InkWell(
                              onTap: () =>
                                  onLocationCellClicked(data.location, data),
                              child: Container(
                                width: locationColumnWidth,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 12,
                                ),
                                child: !isSummary
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: locationCellColor,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: primaryColor.withOpacity(
                                              0.2,
                                            ),
                                            width: 1,
                                          ),
                                        ),
                                        child: Text(
                                          data.location,
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            color: clickableLocationColor,
                                            fontSize: 11,
                                          ),
                                        ),
                                      )
                                    : Text(
                                        data.location,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w700,
                                          color: summaryTextColor,
                                          fontSize: 11,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              width: amountColumnWidth,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Text(
                                data.walkInAmt,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: isSummary
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSummary
                                      ? summaryTextColor
                                      : textPrimary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              width: amountColumnWidth,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Text(
                                data.opAmt,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: isSummary
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSummary
                                      ? summaryTextColor
                                      : textPrimary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              width: amountColumnWidth,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Text(
                                data.ipAmt,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: isSummary
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSummary
                                      ? summaryTextColor
                                      : textPrimary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              width: amountColumnWidth,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Text(
                                data.daycareAmt,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: isSummary
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSummary
                                      ? summaryTextColor
                                      : textPrimary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            Container(
                              width: amountColumnWidth,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Text(
                                data.totalAmt,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontWeight: isSummary
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSummary
                                      ? summaryTextColor
                                      : textPrimary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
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
              color: tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: Text(
              'LOCATION',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: textPrimary,
                fontSize: 11,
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
              color: tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: Text(
              'TOTAL',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: textPrimary,
                fontSize: 11,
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
      decoration: BoxDecoration(color: tableHeaderBackground),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: textPrimary,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildVerticalTable() {
    final double locationColumnWidth = _calculateMaxLocationWidth() + 20;
    final double amountColumnWidth = _calculateMaxAmountWidth() + 16;

    return Column(
      children: [
        Container(
          height: 52,
          decoration: BoxDecoration(
            color: tableHeaderBackground,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: locationColumnWidth,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: borderColor, width: 1),
                  ),
                ),
                child: Text(
                  'LOCATION',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: headerHorizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: amountColumnWidth * 5,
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
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: locationColumnWidth,
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: borderColor, width: 1),
                  ),
                ),
                child: _buildLocationColumn(locationColumnWidth),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: dataHorizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: amountColumnWidth * 5,
                    child: _buildAmountDataColumn(amountColumnWidth),
                  ),
                ),
              ),
            ],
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
          color: textPrimary,
          fontSize: 11,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildAmountDataColumn(double amountColumnWidth) {
    return SingleChildScrollView(
      controller: dataVerticalScrollController,
      child: Column(
        children: pharmacyData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final isSummary = data.isSummary;
          final bool isEvenRow = index % 2 == 0;
          final Color rowColor = isEvenRow
              ? rowBackgroundEven
              : rowBackgroundOdd;

          return Container(
            height: 46,
            color: isSummary ? summaryBackgroundColor : rowColor,
            child: Row(
              children: [
                _buildAmountDataCell(
                  data.walkInAmt,
                  amountColumnWidth,
                  isSummary,
                ),
                _buildAmountDataCell(data.opAmt, amountColumnWidth, isSummary),
                _buildAmountDataCell(data.ipAmt, amountColumnWidth, isSummary),
                _buildAmountDataCell(
                  data.daycareAmt,
                  amountColumnWidth,
                  isSummary,
                ),
                _buildAmountDataCell(
                  data.totalAmt,
                  amountColumnWidth,
                  isSummary,
                  isLastCell: true,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAmountDataCell(
    String value,
    double width,
    bool isSummary, {
    bool isLastCell = false,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          right: isLastCell
              ? BorderSide.none
              : BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Text(
        value,
        textAlign: TextAlign.center,
        style: GoogleFonts.poppins(
          fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
          color: isSummary ? summaryTextColor : textPrimary,
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _buildLocationColumn(double locationColumnWidth) {
    return SingleChildScrollView(
      controller: locationVerticalScrollController,
      child: Column(
        children: pharmacyData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final isSummary = data.isSummary;
          final bool isEvenRow = index % 2 == 0;
          final Color backgroundColor = isEvenRow
              ? rowBackgroundEven
              : rowBackgroundOdd;

          return Container(
            height: 46,
            width: locationColumnWidth,
            color: isSummary ? summaryBackgroundColor : backgroundColor,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: !isSummary
                    ? GestureDetector(
                        onTap: () => onLocationCellClicked(data.location, data),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: locationCellColor,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: primaryColor.withOpacity(0.2),
                              width: 1,
                            ),
                          ),
                          child: Tooltip(
                            message: data.location,
                            child: Text(
                              data.location,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                color: clickableLocationColor,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      )
                    : Text(
                        data.location,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          color: summaryTextColor,
                          fontSize: 10,
                        ),
                      ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  double _calculateMaxLocationWidth() {
    double maxWidth = isHorizontalView ? 120.0 : 100.0;
    final double charWidth = isHorizontalView
        ? 8.0
        : 7.0; // Approximate width per character

    for (var data in pharmacyData) {
      final textLength = data.location.length;
      final estimatedWidth = textLength * charWidth + 16; // Add padding
      maxWidth = math.max(maxWidth, estimatedWidth);
    }

    // Ensure minimum and maximum constraints
    return math.max(math.min(maxWidth, 200.0), 80.0);
  }

  double _calculateMaxAmountWidth() {
    double maxWidth = isHorizontalView ? 100.0 : 80.0;
    final double charWidth = isHorizontalView
        ? 7.5
        : 6.5; // Approximate width per character for numbers

    for (var data in pharmacyData) {
      final amounts = [
        data.walkInAmt,
        data.opAmt,
        data.ipAmt,
        data.daycareAmt,
        data.totalAmt,
      ];

      for (var amount in amounts) {
        final textLength = amount.length;
        final estimatedWidth = textLength * charWidth + 12; // Add padding
        maxWidth = math.max(maxWidth, estimatedWidth);
      }
    }

    // Ensure minimum and maximum constraints
    return math.max(math.min(maxWidth, 150.0), 70.0);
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
