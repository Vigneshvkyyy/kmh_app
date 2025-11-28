// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';

class AdmissionAndDischargePage extends StatefulWidget {
  const AdmissionAndDischargePage({super.key});

  @override
  State<AdmissionAndDischargePage> createState() =>
      _AdmissionAndDischargePageState();
}

class _AdmissionAndDischargePageState extends State<AdmissionAndDischargePage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  String selectedMonth = "";
  String selectedMonthName = "";
  List<AdmissionDischargeData> admissionData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  int _countdown = 10;
  Timer? _countdownTimer;

  // Enhanced Color Scheme - Same as PharmacyPage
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
  final Color _clickableCellColor = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _dataCellBg = Colors.deepPurple.withOpacity(0.08);

  // Scroll controllers for synchronization
  final ScrollController _headerHorizontalScrollController = ScrollController();
  final ScrollController _dataHorizontalScrollController = ScrollController();
  final ScrollController _dayVerticalScrollController = ScrollController();
  final ScrollController _dataVerticalScrollController = ScrollController();

  // Location codes for main locations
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

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[selectedIndex];
    selectedMonth = currentMonth;
    selectedMonthName = currentMonthName;

    // Setup scroll synchronization
    _setupScrollSync();

    _fetchAdmissionData();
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

    _dayVerticalScrollController.addListener(() {
      if (_dayVerticalScrollController.hasClients &&
          _dataVerticalScrollController.hasClients) {
        final dayOffset = _dayVerticalScrollController.offset;
        final dataOffset = _dataVerticalScrollController.offset;

        if ((dayOffset - dataOffset).abs() > 1.0) {
          _dataVerticalScrollController.jumpTo(dayOffset);
        }
      }
    });

    _dataVerticalScrollController.addListener(() {
      if (_dataVerticalScrollController.hasClients &&
          _dayVerticalScrollController.hasClients) {
        final dataOffset = _dataVerticalScrollController.offset;
        final dayOffset = _dayVerticalScrollController.offset;

        if ((dataOffset - dayOffset).abs() > 1.0) {
          _dayVerticalScrollController.jumpTo(dataOffset);
        }
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _headerHorizontalScrollController.dispose();
    _dataHorizontalScrollController.dispose();
    _dayVerticalScrollController.dispose();
    _dataVerticalScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchAdmissionData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
      _sessionExpired = false;
      _appTokenExpired = false;
    });

    try {
      // Use the sample data directly instead of API call
      await Future.delayed(
        const Duration(milliseconds: 500),
      ); // Simulate loading

      final List<AdmissionDischargeData> parsedData = _getSampleData();

      print("✅ Using sample data with count: ${parsedData.length}");
      if (parsedData.isNotEmpty) {
        print("📋 Sample Data Preview:");
        for (int i = 0; i < math.min(parsedData.length, 3); i++) {
          final data = parsedData[i];
          print(
            "  Day ${data.day}: DC=${data.dc}, OP=${data.op}, IP-A=${data.ipA}, IP-D=${data.ipD}, MHC=${data.mhc}",
          );
        }
      }

      setState(() {
        admissionData = parsedData;
        isLoading = false;
      });
    } catch (e) {
      print("❌ Error in _fetchAdmissionData: $e");
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
        admissionData = _getSampleData(); // Fallback to sample data
      });
    }
  }

  List<AdmissionDischargeData> _parseApiResponse(dynamic apiData) {
    // Always return sample data since we're not using API
    return _getSampleData();
  }

  List<AdmissionDischargeData> _getSampleData() {
    print("📋 Using integrated sample data");
    return [
      // Data from first screenshot (Nov 1-11)
      AdmissionDischargeData(
        day: '01',
        dc: '25',
        op: '701',
        ipA: '38',
        ipD: '47',
        mhc: '20',
      ),
      AdmissionDischargeData(
        day: '02',
        dc: '0',
        op: '97',
        ipA: '27',
        ipD: '24',
        mhc: '9',
      ),
      AdmissionDischargeData(
        day: '03',
        dc: '20',
        op: '620',
        ipA: '33',
        ipD: '35',
        mhc: '16',
      ),
      AdmissionDischargeData(
        day: '04',
        dc: '27',
        op: '580',
        ipA: '42',
        ipD: '30',
        mhc: '11',
      ),
      AdmissionDischargeData(
        day: '05',
        dc: '76',
        op: '619',
        ipA: '58',
        ipD: '41',
        mhc: '20',
      ),
      AdmissionDischargeData(
        day: '06',
        dc: '27',
        op: '540',
        ipA: '37',
        ipD: '42',
        mhc: '15',
      ),
      AdmissionDischargeData(
        day: '07',
        dc: '31',
        op: '599',
        ipA: '36',
        ipD: '45',
        mhc: '13',
      ),
      AdmissionDischargeData(
        day: '08',
        dc: '22',
        op: '734',
        ipA: '30',
        ipD: '61',
        mhc: '25',
      ),
      AdmissionDischargeData(
        day: '09',
        dc: '1',
        op: '131',
        ipA: '29',
        ipD: '19',
        mhc: '8',
      ),
      AdmissionDischargeData(
        day: '10',
        dc: '90',
        op: '710',
        ipA: '44',
        ipD: '31',
        mhc: '32',
      ),
      AdmissionDischargeData(
        day: '11',
        dc: '30',
        op: '644',
        ipA: '49',
        ipD: '34',
        mhc: '22',
      ),

      // Data from second screenshot (Nov 12-21)
      AdmissionDischargeData(
        day: '12',
        dc: '23',
        op: '576',
        ipA: '44',
        ipD: '36',
        mhc: '44',
      ),
      AdmissionDischargeData(
        day: '13',
        dc: '26',
        op: '492',
        ipA: '41',
        ipD: '46',
        mhc: '47',
      ),
      AdmissionDischargeData(
        day: '14',
        dc: '20',
        op: '605',
        ipA: '40',
        ipD: '41',
        mhc: '82',
      ),
      AdmissionDischargeData(
        day: '15',
        dc: '22',
        op: '765',
        ipA: '41',
        ipD: '48',
        mhc: '100',
      ),
      AdmissionDischargeData(
        day: '16',
        dc: '2',
        op: '103',
        ipA: '32',
        ipD: '26',
        mhc: '36',
      ),
      AdmissionDischargeData(
        day: '17',
        dc: '60',
        op: '628',
        ipA: '33',
        ipD: '43',
        mhc: '62',
      ),
      AdmissionDischargeData(
        day: '18',
        dc: '71',
        op: '574',
        ipA: '40',
        ipD: '41',
        mhc: '110',
      ),
      AdmissionDischargeData(
        day: '19',
        dc: '30',
        op: '530',
        ipA: '39',
        ipD: '47',
        mhc: '75',
      ),
      AdmissionDischargeData(
        day: '20',
        dc: '21',
        op: '487',
        ipA: '44',
        ipD: '31',
        mhc: '78',
      ),
      AdmissionDischargeData(
        day: '21',
        dc: '22',
        op: '519',
        ipA: '34',
        ipD: '32',
        mhc: '98',
      ),

      // Data from third screenshot (Nov 22-25 + Totals)
      AdmissionDischargeData(
        day: '22',
        dc: '38',
        op: '719',
        ipA: '35',
        ipD: '40',
        mhc: '76',
      ),
      AdmissionDischargeData(
        day: '23',
        dc: '8',
        op: '107',
        ipA: '35',
        ipD: '27',
        mhc: '50',
      ),
      AdmissionDischargeData(
        day: '24',
        dc: '58',
        op: '667',
        ipA: '53',
        ipD: '42',
        mhc: '66',
      ),
      AdmissionDischargeData(
        day: '25',
        dc: '55',
        op: '472',
        ipA: '31',
        ipD: '8',
        mhc: '63',
      ),

      // Summary rows (from third screenshot)
      AdmissionDischargeData(
        day: 'TOTAL',
        dc: '805',
        op: '13219',
        ipA: '965',
        ipD: '917',
        mhc: '1178',
        isSummary: true,
      ),
      AdmissionDischargeData(
        day: 'AVERAGE',
        dc: '31',
        op: '531',
        ipA: '38',
        ipD: '37',
        mhc: '46',
        isSummary: true,
      ),
    ];
  }

  String? _toString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value.trim();
    if (value is num) return value.toString();
    if (value is bool) return value ? '1' : '0';

    final stringValue = value.toString();
    return stringValue == 'null' ? null : stringValue;
  }

  void _onCellClicked(String day, String columnHeader, String value) {
    if (!_sessionExpired &&
        !_appTokenExpired &&
        day != 'TOTAL' &&
        day != 'AVERAGE' &&
        value != '0' &&
        value != '∞' &&
        columnHeader != 'Day') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AdmissionDischargeNextPage(
            selectedDay: day,
            selectedColumn: columnHeader,
            selectedValue: value,
            selectedYear: selectedYear,
            selectedMonth: selectedMonth,
            monthName: selectedMonthName,
            locationCode: locationCodes[selectedLocation] ?? "300300",
            locationRawData: selectedLocation,
          ),
        ),
      );
    }
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    String tempSelectedMonth = selectedMonth;
    String tempSelectedMonthName = selectedMonthName;

    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey =
        GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> monthDropdownKey = GlobalKey();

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
                maxHeight: MediaQuery.of(context).size.height * 0.45,
                minHeight: 220,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Location Dropdown
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Location',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: locationDropdownKey,
                            selectedValue: tempSelectedLocation,
                            items: locationCodes.keys.toList(),
                            onChanged: (value) =>
                                setState(() => tempSelectedLocation = value),
                            isExpanded: false,
                            onExpand: () {
                              yearDropdownKey.currentState?.collapse();
                              monthDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [
                              yearDropdownKey,
                              monthDropdownKey,
                            ],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Year Dropdown
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Year',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: yearDropdownKey,
                            selectedValue: tempSelectedYear,
                            items: years,
                            onChanged: (value) =>
                                setState(() => tempSelectedYear = value),
                            isExpanded: false,
                            onExpand: () {
                              locationDropdownKey.currentState?.collapse();
                              monthDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [
                              locationDropdownKey,
                              monthDropdownKey,
                            ],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Month Dropdown
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Month',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: monthDropdownKey,
                            selectedValue: tempSelectedMonth.isEmpty
                                ? null
                                : tempSelectedMonth,
                            items: months.map((m) => m["number"]!).toList(),
                            onChanged: (value) {
                              if (value != null) {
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
                              }
                            },
                            isExpanded: false,
                            onExpand: () {
                              locationDropdownKey.currentState?.collapse();
                              yearDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [
                              locationDropdownKey,
                              yearDropdownKey,
                            ],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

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
                              _fetchAdmissionData();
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
              onPressed: _fetchAdmissionData,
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
          foregroundColor: Colors.white, // White back arrow
          centerTitle: true,
          elevation: 0,
          title: Text(
            'Admission & Discharge',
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
              : admissionData.isEmpty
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
                      child: AdmissionDischargeStyleTable(
                        admissionData: admissionData,
                        selectedYear: selectedYear,
                        selectedLocation: selectedLocation,
                        currentMonthName: selectedMonthName,
                        isHorizontalView: true,
                        screenSize: screenSize,
                        onCellClicked: _onCellClicked,
                        headerHorizontalScrollController:
                            _headerHorizontalScrollController,
                        dataHorizontalScrollController:
                            _dataHorizontalScrollController,
                        dayVerticalScrollController:
                            _dayVerticalScrollController,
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
                        clickableCellColor: _clickableCellColor,
                        dataCellColor: _dataCellBg,
                        summaryTextColor: _summaryText,
                      ),
                    ),
                  ),
                )
              : AdmissionDischargeStyleTable(
                  key: ValueKey(
                    "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                  ),
                  admissionData: admissionData,
                  selectedYear: selectedYear,
                  selectedLocation: selectedLocation,
                  currentMonthName: selectedMonthName,
                  isHorizontalView: false,
                  screenSize: screenSize,
                  onCellClicked: _onCellClicked,
                  headerHorizontalScrollController:
                      _headerHorizontalScrollController,
                  dataHorizontalScrollController:
                      _dataHorizontalScrollController,
                  dayVerticalScrollController: _dayVerticalScrollController,
                  dataVerticalScrollController: _dataVerticalScrollController,
                  primaryColor: _primaryColor,
                  textPrimary: _textPrimary,
                  textSecondary: _textSecondary,
                  textTertiary: _textTertiary,
                  tableHeaderBackground: _tableHeaderBg,
                  rowBackgroundEven: _rowEven,
                  rowBackgroundOdd: _rowOdd,
                  summaryBackgroundColor: _summaryBackground,
                  borderColor: _borderColor,
                  clickableCellColor: _clickableCellColor,
                  dataCellColor: _dataCellBg,
                  summaryTextColor: _summaryText,
                ),
        ),
      ),
    );
  }
}

class AdmissionDischargeStyleTable extends StatelessWidget {
  final List<AdmissionDischargeData> admissionData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, String, String) onCellClicked;

  final ScrollController headerHorizontalScrollController;
  final ScrollController dataHorizontalScrollController;
  final ScrollController dayVerticalScrollController;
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
  final Color clickableCellColor;
  final Color dataCellColor;
  final Color summaryTextColor;

  const AdmissionDischargeStyleTable({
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
    required this.dayVerticalScrollController,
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
    this.clickableCellColor = Colors.deepPurple,
    this.dataCellColor = Colors.yellow,
    this.summaryTextColor = Colors.deepPurple,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header Card
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: primaryColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withOpacity(0.15),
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
                    '$currentMonthName - $selectedYear',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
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
    final double dayColumnWidth = _calculateMaxDayWidth() + 20;
    final double dataColumnWidth = _calculateMaxDataWidth() + 16;
    final double totalWidth = dayColumnWidth + (dataColumnWidth * 5);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: SizedBox(
        width: totalWidth,
        child: Column(
          children: [
            _buildHorizontalHeader(dayColumnWidth, dataColumnWidth),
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
                    rows: admissionData.asMap().entries.map((entry) {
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
                            Container(
                              width: dayColumnWidth,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 12,
                              ),
                              child: Text(
                                data.day,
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
                            _buildClickableCell(
                              data.day,
                              'DC',
                              data.dc,
                              dataColumnWidth,
                              isSummary,
                            ),
                          ),
                          DataCell(
                            _buildClickableCell(
                              data.day,
                              'OP',
                              data.op,
                              dataColumnWidth,
                              isSummary,
                            ),
                          ),
                          DataCell(
                            _buildClickableCell(
                              data.day,
                              'IP-A',
                              data.ipA,
                              dataColumnWidth,
                              isSummary,
                            ),
                          ),
                          DataCell(
                            _buildClickableCell(
                              data.day,
                              'IP-D',
                              data.ipD,
                              dataColumnWidth,
                              isSummary,
                            ),
                          ),
                          DataCell(
                            _buildClickableCell(
                              data.day,
                              'MHC',
                              data.mhc,
                              dataColumnWidth,
                              isSummary,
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

  Widget _buildClickableCell(
    String day,
    String columnHeader,
    String value,
    double width,
    bool isSummary,
  ) {
    final bool isClickable =
        !isSummary &&
        day != 'TOTAL' &&
        day != 'AVERAGE' &&
        value != '0' &&
        value != '∞';

    return GestureDetector(
      onTap: isClickable ? () => onCellClicked(day, columnHeader, value) : null,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: isClickable
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: dataCellColor,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: primaryColor.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    color: clickableCellColor,
                    fontSize: 11,
                  ),
                ),
              )
            : Text(
                value,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                  color: isSummary ? summaryTextColor : textPrimary,
                  fontSize: 11,
                ),
              ),
      ),
    );
  }

  Widget _buildHorizontalHeader(double dayColumnWidth, double dataColumnWidth) {
    return Container(
      child: Row(
        children: [
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: Text(
              'DAY',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: textPrimary,
                fontSize: 11,
                letterSpacing: 0.5,
              ),
            ),
          ),
          _buildHorizontalDataHeader('DC', dataColumnWidth),
          _buildHorizontalDataHeader('OP', dataColumnWidth),
          _buildHorizontalDataHeader('IP-A', dataColumnWidth),
          _buildHorizontalDataHeader('IP-D', dataColumnWidth),
          Container(
            width: dataColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: tableHeaderBackground,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: Text(
              'MHC',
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

  Widget _buildHorizontalDataHeader(String title, double width) {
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
    final double dayColumnWidth = _calculateMaxDayWidth() + 20;
    final double dataColumnWidth = _calculateMaxDataWidth() + 16;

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
                width: dayColumnWidth,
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
                  'DAY',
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
                    width: dataColumnWidth * 5,
                    child: Row(
                      children: [
                        _buildDataHeaderCell('DC', dataColumnWidth),
                        _buildDataHeaderCell('OP', dataColumnWidth),
                        _buildDataHeaderCell('IP-A', dataColumnWidth),
                        _buildDataHeaderCell('IP-D', dataColumnWidth),
                        _buildDataHeaderCell('MHC', dataColumnWidth),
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
                width: dayColumnWidth,
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: borderColor, width: 1),
                  ),
                ),
                child: _buildDayColumn(dayColumnWidth),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: dataHorizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: dataColumnWidth * 5,
                    child: _buildDataColumn(dataColumnWidth),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDataHeaderCell(String title, double width) {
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

  Widget _buildDataColumn(double dataColumnWidth) {
    return SingleChildScrollView(
      controller: dataVerticalScrollController,
      child: Column(
        children: admissionData.asMap().entries.map((entry) {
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
                _buildDataCell(
                  data.day,
                  'DC',
                  data.dc,
                  dataColumnWidth,
                  isSummary,
                ),
                _buildDataCell(
                  data.day,
                  'OP',
                  data.op,
                  dataColumnWidth,
                  isSummary,
                ),
                _buildDataCell(
                  data.day,
                  'IP-A',
                  data.ipA,
                  dataColumnWidth,
                  isSummary,
                ),
                _buildDataCell(
                  data.day,
                  'IP-D',
                  data.ipD,
                  dataColumnWidth,
                  isSummary,
                ),
                _buildDataCell(
                  data.day,
                  'MHC',
                  data.mhc,
                  dataColumnWidth,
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

  Widget _buildDataCell(
    String day,
    String columnHeader,
    String value,
    double width,
    bool isSummary, {
    bool isLastCell = false,
  }) {
    final bool isClickable =
        !isSummary &&
        day != 'TOTAL' &&
        day != 'AVERAGE' &&
        value != '0' &&
        value != '∞';

    return GestureDetector(
      onTap: isClickable ? () => onCellClicked(day, columnHeader, value) : null,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            right: isLastCell
                ? BorderSide.none
                : BorderSide(color: borderColor, width: 1),
          ),
        ),
        child: isClickable
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: dataCellColor,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: primaryColor.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    color: clickableCellColor,
                    fontSize: 10,
                  ),
                ),
              )
            : Text(
                value,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                  color: isSummary ? summaryTextColor : textPrimary,
                  fontSize: 10,
                ),
              ),
      ),
    );
  }

  Widget _buildDayColumn(double dayColumnWidth) {
    return SingleChildScrollView(
      controller: dayVerticalScrollController,
      child: Column(
        children: admissionData.asMap().entries.map((entry) {
          final index = entry.key;
          final data = entry.value;
          final isSummary = data.isSummary;
          final bool isEvenRow = index % 2 == 0;
          final Color backgroundColor = isEvenRow
              ? rowBackgroundEven
              : rowBackgroundOdd;

          return Container(
            height: 46,
            width: dayColumnWidth,
            color: isSummary ? summaryBackgroundColor : backgroundColor,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  data.day,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: isSummary ? FontWeight.w700 : FontWeight.w600,
                    color: isSummary ? summaryTextColor : textPrimary,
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

  double _calculateMaxDayWidth() {
    double maxWidth = isHorizontalView ? 80.0 : 60.0;
    final textStyle = GoogleFonts.poppins(
      fontSize: isHorizontalView ? 12 : 10,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);

    for (var data in admissionData) {
      textPainter.text = TextSpan(text: data.day, style: textStyle);
      textPainter.layout();
      maxWidth = math.max(maxWidth, textPainter.width + 16);
    }

    return maxWidth;
  }

  double _calculateMaxDataWidth() {
    double maxWidth = isHorizontalView ? 80.0 : 70.0;
    final textStyle = GoogleFonts.poppins(
      fontSize: isHorizontalView ? 12 : 10,
      fontWeight: FontWeight.w600,
    );
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);

    for (var data in admissionData) {
      final values = [data.dc, data.op, data.ipA, data.ipD, data.mhc];

      for (var value in values) {
        textPainter.text = TextSpan(text: value, style: textStyle);
        textPainter.layout();
        maxWidth = math.max(maxWidth, textPainter.width + 16);
      }
    }

    return maxWidth;
  }
}

class AdmissionDischargeData {
  final String day;
  final String dc;
  final String op;
  final String ipA;
  final String ipD;
  final String mhc;
  final bool isSummary;

  const AdmissionDischargeData({
    required this.day,
    required this.dc,
    required this.op,
    required this.ipA,
    required this.ipD,
    required this.mhc,
    this.isSummary = false,
  });

  @override
  String toString() {
    return 'AdmissionDischargeData{day: $day, dc: $dc, op: $op, ipA: $ipA, ipD: $ipD, mhc: $mhc, isSummary: $isSummary}';
  }
}

// Next Page for Admission & Discharge
class AdmissionDischargeNextPage extends StatelessWidget {
  final String selectedDay;
  final String selectedColumn;
  final String selectedValue;
  final String selectedYear;
  final String selectedMonth;
  final String monthName;
  final String locationCode;
  final String locationRawData;

  const AdmissionDischargeNextPage({
    super.key,
    required this.selectedDay,
    required this.selectedColumn,
    required this.selectedValue,
    required this.selectedYear,
    required this.selectedMonth,
    required this.monthName,
    required this.locationCode,
    required this.locationRawData,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        title: Text(
          'Details - Day $selectedDay',
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Admission & Discharge Details',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow('Day', selectedDay),
                    _buildDetailRow('Category', selectedColumn),
                    _buildDetailRow('Value', selectedValue),
                    _buildDetailRow('Month', '$monthName $selectedYear'),
                    _buildDetailRow('Location', locationRawData),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: Text(
                  'Detailed data for $selectedColumn on Day $selectedDay',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              '$label:',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
        ],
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
