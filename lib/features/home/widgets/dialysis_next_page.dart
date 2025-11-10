// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DialysisNextPage extends StatefulWidget {
  final String selectedMonth;
  final String selectedYear;
  final String selectedLocation;

  const DialysisNextPage({
    super.key,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
  });

  @override
  State<DialysisNextPage> createState() => _DialysisNextPageState();
}

class _DialysisNextPageState extends State<DialysisNextPage> {
  List<DailyFinancialData> dailyData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedMonth = "January";
  late List<String> months;
  int selectedIndex = 0;

  // Scroll controllers for synchronized scrolling
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();

  // Location to endpoint mapping
  final Map<String, String> locationEndpoints = {
    "Pallikaranai": "300300",
    "Siruseri": "900900",
    "Adyar": "400400",
    "Medavakkam": "500500",
  };

  @override
  void initState() {
    super.initState();
    // Generate months
    months = [
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December",
    ];
    selectedMonth = widget.selectedMonth;
    selectedLocation = widget.selectedLocation;

    // Setup scroll synchronization
    _setupScrollSync();

    _fetchDailyData();
  }

  // FIXED: Improved scroll synchronization without delay
  void _setupScrollSync() {
    _dateScrollController.addListener(() {
      if (_dateScrollController.hasClients &&
          _dataScrollController.hasClients) {
        final dateOffset = _dateScrollController.offset;
        final dataOffset = _dataScrollController.offset;

        if ((dateOffset - dataOffset).abs() > 1.0) {
          _dataScrollController.jumpTo(dateOffset);
        }
      }
    });

    _dataScrollController.addListener(() {
      if (_dataScrollController.hasClients &&
          _dateScrollController.hasClients) {
        final dataOffset = _dataScrollController.offset;
        final dateOffset = _dateScrollController.offset;

        if ((dataOffset - dateOffset).abs() > 1.0) {
          _dateScrollController.jumpTo(dataOffset);
        }
      }
    });
  }

  @override
  void dispose() {
    _dateScrollController.dispose();
    _dataScrollController.dispose();
    super.dispose();
  }

  // FIXED: API call method to fetch daily financial data using http package
  Future<void> _fetchDailyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // Extract year from selectedYear (e.g., "2025 - 2026" -> 2025)
      final year = widget.selectedYear.split(' - ')[0];

      // FIXED: Convert month name to number with better handling
      final monthNumber = _getMonthNumber(selectedMonth);

      // Get endpoint based on selected location
      final endpoint = locationEndpoints[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> queryParams = {
        "mm": monthNumber,
        "yy": year,
        "locationid": endpoint,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };
      final apiResponce = await ApiService().get(
        ApiEndpoints.dailysisDayWise,
        queryParams: queryParams,
        headers: headers,
      );
      apiResponces resp = apiResponce;

      if (resp.statusCode == 200) {
        // Parse the JSON response
        final List<DailyFinancialData> parsedData = _parseDailyApiResponse(
          resp.responce,
        );

        setState(() {
          dailyData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load daily data: ${resp.statusCode}');
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading daily data: $e';
        isLoading = false;
        dailyData = [];
      });
    }
  }

  // FIXED: Improved month number conversion
  String _getMonthNumber(String monthName) {
    final months = {
      'January': '01',
      'February': '02',
      'March': '03',
      'April': '04',
      'May': '05',
      'June': '06',
      'July': '07',
      'August': '08',
      'September': '09',
      'October': '10',
      'November': '11',
      'December': '12',
      'Jan': '01',
      'Feb': '02',
      'Mar': '03',
      'Apr': '04',
      'May': '05',
      'Jun': '06',
      'Jul': '07',
      'Aug': '08',
      'Sep': '09',
      'Oct': '10',
      'Nov': '11',
      'Dec': '12',
    };

    // Clean the month name (remove any extra spaces or year info)
    String cleanMonthName = monthName.trim().split(' ')[0];

    final monthNumber = months[cleanMonthName] ?? '01';
    return monthNumber;
  }

  // Parse daily API response and convert to DailyFinancialData objects
  List<DailyFinancialData> _parseDailyApiResponse(List<dynamic> apiData) {
    final List<DailyFinancialData> data = [];

    for (var item in apiData) {
      String reportPeriod = item['ReportPeriod']?.toString() ?? '';

      // Fix date format - remove extra year if present
      if (reportPeriod.contains('2025') && reportPeriod.length > 10) {
        // Extract just the day and month part (e.g., "17 Jan" instead of "17 Jan 2025")
        final parts = reportPeriod.split(' ');
        if (parts.length >= 2) {
          reportPeriod = '${parts[0]} ${parts[1]}';
        }
      }

      final cashAmount = _parseAmount(item['CashAmount'] ?? 0);
      final creditAmount = _parseAmount(item['CreditAmount'] ?? 0);
      final totalAmount = _parseAmount(item['TotalAmount'] ?? 0);
      final cashCount = _parseInt(item['CashCnt'] ?? 0);
      final creditCount = _parseInt(item['CreditCnt'] ?? 0);
      final totalCount = _parseInt(item['Total'] ?? 0);

      // Determine if this is a summary row
      final isSummary =
          reportPeriod.contains('Total') ||
          reportPeriod.contains('Average') ||
          reportPeriod.contains('Projection') ||
          reportPeriod.contains('Grand Total');

      data.add(
        DailyFinancialData(
          date: reportPeriod.isEmpty ? "Unknown" : reportPeriod,
          creditAmount: _formatCurrency(creditAmount),
          cashAmount: _formatCurrency(cashAmount),
          totalAmount: _formatCurrency(totalAmount),
          rawCreditAmount: creditAmount,
          rawCashAmount: cashAmount,
          rawTotalAmount: totalAmount,
          cashCount: cashCount,
          creditCount: creditCount,
          totalCount: totalCount,
          isSummary: isSummary,
        ),
      );
    }

    return data;
  }

  // Helper method to parse amount (handles both string and number formats)
  double _parseAmount(dynamic amount) {
    if (amount is String) {
      // Remove commas and convert to double
      return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

  // Helper method to parse integer values
  int _parseInt(dynamic value) {
    if (value is String) {
      return int.tryParse(value.replaceAll(',', '')) ?? 0;
    } else if (value is int) {
      return value;
    } else if (value is double) {
      return value.round();
    }
    return 0;
  }

  // Format currency with Indian numbering system - replace 0 with '-'
  String _formatCurrency(double amount) {
    if (amount == 0) {
      return '-';
    }
    // Show full number with commas (Indian numbering system)
    return '₹${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  // Format count - replace 0 with '-'
  String _formatCount(int count) {
    return count == 0 ? '-' : count.toString();
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedMonth = selectedMonth;
    int tempSelectedIndex = months.indexOf(selectedMonth);

    final GlobalKey<_AnimatedFancyDropdownState> monthDropdownKey = GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey =
        GlobalKey();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              width: MediaQuery.of(context).size.width * 0.9,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.4,
                minHeight: 200,
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filter',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Location',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedFancyDropdown(
                                key: locationDropdownKey,
                                selectedValue: tempSelectedLocation,
                                items: const [
                                  "Pallikaranai",
                                  "Siruseri",
                                  "Adyar",
                                  "Medavakkam",
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(
                                      () => tempSelectedLocation = value,
                                    );
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  monthDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [monthDropdownKey],
                                maxDropdownHeight: 120,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Month',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedFancyDropdown(
                                key: monthDropdownKey,
                                selectedValue: tempSelectedMonth,
                                items: months,
                                onChanged: (value) {
                                  final newIndex = months.indexOf(value);
                                  if (newIndex != -1) {
                                    setState(() {
                                      tempSelectedMonth = value;
                                      tempSelectedIndex = newIndex;
                                    });
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  locationDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [locationDropdownKey],
                                maxDropdownHeight: 120,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.deepPurple,
                              side: BorderSide(
                                color: Colors.deepPurple.shade200,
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
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedMonth = tempSelectedMonth;
                                selectedIndex = tempSelectedIndex;
                              });
                              Navigator.of(context).pop();
                              _fetchDailyData();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 3,
                              shadowColor: Colors.deepPurple.withOpacity(0.2),
                            ),
                            child: Text(
                              'Apply',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: true,
        elevation: 4,
        shadowColor: Colors.deepPurple.withOpacity(0.1),
        title: Text(
          'Dialysis - (DV)',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.deepPurple,
          ),
        ),
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.deepPurple.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.arrow_back, color: Colors.deepPurple, size: 18),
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
                  color: Colors.deepPurple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isHorizontalView
                      ? Icons.screen_rotation_outlined
                      : Icons.screen_rotation_outlined,
                  color: Colors.deepPurple,
                  size: 18,
                ),
              ),
              onPressed: () =>
                  setState(() => isHorizontalView = !isHorizontalView),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _showFilterDialog(context),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 18,
                    color: Colors.deepPurple,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: isLoading
          ? _buildLoadingState()
          : errorMessage.isNotEmpty
          ? _buildErrorState()
          : dailyData.isEmpty
          ? _buildEmptyState()
          : isHorizontalView
          ? _buildHorizontalView()
          : _buildModernVerticalView(),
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
                  color: Colors.deepPurple.withOpacity(0.1),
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
                    color: Colors.deepPurple,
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
              onPressed: _fetchDailyData,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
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
              'No data available',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalView() {
    return RotatedBox(
      quarterTurns: 1,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.deepPurple.shade600,
                      Colors.deepPurple.shade800,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      selectedMonth,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      selectedLocation,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 100,
                              child: Center(
                                child: Text(
                                  'DATE',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // CASH Section
                            Container(
                              width: 140,
                              child: Center(
                                child: Text(
                                  'CASH',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // CREDIT Section
                            Container(
                              width: 140,
                              child: Center(
                                child: Text(
                                  'CREDIT',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // TOTAL Section
                            Container(
                              width: 140,
                              child: Center(
                                child: Text(
                                  'TOTAL',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          border: Border(
                            bottom: BorderSide(
                              color: Colors.grey.shade300,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(width: 100), // Spacer for DATE column
                            // CASH sub-headers
                            Container(
                              width: 140,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: 60,
                                    child: Center(
                                      child: Text(
                                        'CNT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Center(
                                      child: Text(
                                        'AMT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // CREDIT sub-headers
                            Container(
                              width: 140,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: 60,
                                    child: Center(
                                      child: Text(
                                        'CNT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Center(
                                      child: Text(
                                        'AMT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // TOTAL sub-headers
                            Container(
                              width: 140,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  SizedBox(
                                    width: 60,
                                    child: Center(
                                      child: Text(
                                        'CNT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Center(
                                      child: Text(
                                        'AMT',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: dailyData.length,
                          itemBuilder: (context, index) {
                            final data = dailyData[index];
                            final isSummary = data.isSummary;

                            final backgroundColor = index % 2 == 0
                                ? Colors.grey.shade100
                                : Colors.grey.shade300;

                            return Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSummary
                                    ? Colors.blue.shade50
                                    : backgroundColor,
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.grey.shade200,
                                    width: 0.5,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 100,
                                    child: Center(
                                      child: Text(
                                        data.date,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 10,
                                          color: isSummary
                                              ? Colors.blue.shade800
                                              : Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ),
                                  // CASH data
                                  Container(
                                    width: 140,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: Center(
                                            child: Text(
                                              _formatCount(data.cashCount),
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade800,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 70,
                                          child: Center(
                                            child: Text(
                                              data.cashAmount,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade800,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // CREDIT data
                                  Container(
                                    width: 140,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: Center(
                                            child: Text(
                                              _formatCount(data.creditCount),
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 70,
                                          child: Center(
                                            child: Text(
                                              data.creditAmount,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // TOTAL data
                                  Container(
                                    width: 140,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: Center(
                                            child: Text(
                                              _formatCount(data.totalCount),
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade900,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 70,
                                          child: Center(
                                            child: Text(
                                              data.totalAmount,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                                color: isSummary
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade900,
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
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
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
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.deepPurple.shade600, Colors.deepPurple.shade800],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                selectedMonth,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  selectedLocation,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final dateColumnWidth = constraints.maxWidth * 0.25;
        final dataColumnWidth = (constraints.maxWidth - dateColumnWidth) / 6;

        return Row(
          children: [
            Container(
              width: dateColumnWidth,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Column(
                children: [
                  // DATE header with extra height to align with main headers
                  Container(
                    height: 80, // Increased height to match main + sub headers
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        bottom: 30,
                      ), // Push down to align with data rows
                      child: Text(
                        'DATE',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dateScrollController,
                      child: Column(
                        children: dailyData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummary = data.isSummary;

                          final backgroundColor = isSummary
                              ? Colors.blue.shade50
                              : index % 2 == 0
                              ? Colors.white
                              : Colors.grey.shade50;

                          return Container(
                            height: 45,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.grey.shade200,
                                  width: 0.5,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                data.date,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  color: isSummary
                                      ? Colors.blue.shade800
                                      : Colors.black87,
                                  fontSize: isSummary ? 11 : 10,
                                  letterSpacing: 0.3,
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
            ),
            Expanded(
              child: Column(
                children: [
                  // Main headers row
                  Container(
                    height: 50, // Main header height
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildMainHeaderCell('CASH', dataColumnWidth * 2),
                        _buildMainHeaderCell('CREDIT', dataColumnWidth * 2),
                        _buildMainHeaderCell('TOTAL', dataColumnWidth * 2),
                      ],
                    ),
                  ),
                  // Sub-headers row
                  Container(
                    height: 30, // Sub header height
                    decoration: BoxDecoration(color: Colors.grey.shade50),
                    child: Row(
                      children: [
                        _buildSubHeaderCell('CNT', dataColumnWidth),
                        _buildSubHeaderCell('AMT', dataColumnWidth),
                        _buildSubHeaderCell('CNT', dataColumnWidth),
                        _buildSubHeaderCell('AMT', dataColumnWidth),
                        _buildSubHeaderCell('CNT', dataColumnWidth),
                        _buildSubHeaderCell('AMT', dataColumnWidth),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      child: Column(
                        children: dailyData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummary = data.isSummary;

                          final backgroundColor = isSummary
                              ? Colors.blue.shade50
                              : index % 2 == 0
                              ? Colors.white
                              : Colors.grey.shade50;

                          return Container(
                            height: 45,
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.grey.shade200,
                                  width: 0.5,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildVerticalDataCell(
                                  _formatCount(data.cashCount),
                                  dataColumnWidth,
                                  isSummary,
                                  Colors.deepPurple.shade800,
                                ),
                                _buildVerticalDataCell(
                                  data.cashAmount,
                                  dataColumnWidth,
                                  isSummary,
                                  Colors.deepPurple.shade800,
                                ),
                                _buildVerticalDataCell(
                                  _formatCount(data.creditCount),
                                  dataColumnWidth,
                                  isSummary,
                                  Colors.deepPurple.shade700,
                                ),
                                _buildVerticalDataCell(
                                  data.creditAmount,
                                  dataColumnWidth,
                                  isSummary,
                                  Colors.deepPurple.shade700,
                                ),
                                _buildVerticalDataCell(
                                  _formatCount(data.totalCount),
                                  dataColumnWidth,
                                  isSummary,
                                  Colors.deepPurple.shade900,
                                ),
                                _buildVerticalDataCell(
                                  data.totalAmount,
                                  dataColumnWidth,
                                  isSummary,
                                  Colors.deepPurple.shade900,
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
          ],
        );
      },
    );
  }

  Widget _buildMainHeaderCell(String text, double width) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: Colors.black,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSubHeaderCell(String text, double width) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.bold,
          fontSize: 10,
          color: Colors.black87,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildVerticalDataCell(
    String text,
    double width,
    bool isSummary,
    Color textColor,
  ) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.bold,
          color: isSummary ? Colors.blue.shade800 : textColor,
          fontSize: 9,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}

class DailyFinancialData {
  final String date;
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

  const DailyFinancialData({
    required this.date,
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

class AnimatedFancyDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final Function(String) onChanged;
  final String? errorText;
  final bool isExpanded;
  final VoidCallback onExpand;
  final List<GlobalKey<_AnimatedFancyDropdownState>> otherDropdownKeys;
  final double maxDropdownHeight;
  final bool enabled;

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
    this.enabled = true,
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
      duration: const Duration(milliseconds: 300),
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
    if (!widget.enabled) return;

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

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        width: size.width,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: Offset(0, size.height + 4),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(14),
            child: _buildDropdownItems(),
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
    final itemHeight = 35.0;
    final maxVisibleItems = (widget.maxDropdownHeight / itemHeight).floor();
    final visibleItems = widget.items.length > maxVisibleItems
        ? maxVisibleItems
        : widget.items.length;
    final dropdownHeight = visibleItems * itemHeight;

    return SizeTransition(
      sizeFactor: _expandAnimation,
      axisAlignment: -1.0,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: Container(
          height: dropdownHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 4),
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
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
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
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isExpanded ? Colors.deepPurple : Colors.grey.shade300,
                  width: _isExpanded ? 1.5 : 1,
                ),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selected ?? 'Select...',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: hasValue ? Colors.black : Colors.grey,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 300),
                    turns: _isExpanded ? 0.5 : 0,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: _isExpanded ? Colors.deepPurple : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.errorText != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(
                widget.errorText!,
                style: GoogleFonts.poppins(fontSize: 11, color: Colors.red),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
