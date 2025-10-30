// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/auth/widgets/api_service.dart'
    hide ApiService;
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
    "Adyar": "400400", // Added Adyar
    "Medavakkam": "500500", // Added Medavakkam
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

      // Construct the API URL for daily data
      // final url = Uri.parse(
      //   'http://182.74.26.249/kmhinternalsapi/skyranger/v1/statics/dailysis/daywise/$monthNumber/$year/$endpoint',
      // );

      // print(
      //   'API URL----------------------------------------==: $url',
      // ); // Debug print

      // // Make the GET request using http package
      // final response = await http.get(
      //   url,
      //   headers: {
      //     'Authorization': 'Bearer your_token_here',
      //     'Content-Type': 'application/json',
      //   },
      // );

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> _queryParams = {
        "mm": monthNumber,
        "yy": year,
        "locationid": endpoint,
      };
      Map<String, String> _headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };
      final apiResponce = await ApiService().get(
        ApiEndpoints.dailysisDayWise,
        queryParams: _queryParams,
        headers: _headers,
      );
      apiResponces resp = apiResponce;

      if (resp.statusCode == 200) {
        // Parse the JSON response
        // final List<DailyFinancialData> responseData = json.decode(
        //   resp.responce,
        // );

        // Transform API data to DailyFinancialData objects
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
      // ignore: equal_keys_in_map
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
    print(
      'Converting month: "$monthName" -> "$cleanMonthName" -> $monthNumber',
    ); // Debug print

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
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.25,
                minHeight: 140,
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
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Location',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AnimatedFancyDropdown(
                                key: locationDropdownKey,
                                selectedValue: tempSelectedLocation,
                                items: const ["Pallikaranai", "Siruseri"],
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

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Month',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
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

                    const Spacer(),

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
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: const Text(
                              'Close',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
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
                                selectedMonth = tempSelectedMonth;
                                selectedIndex = tempSelectedIndex;
                              });
                              Navigator.of(context).pop();
                              _fetchDailyData();
                            },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 3,
                              shadowColor: Colors.deepPurple.withOpacity(0.2),
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Colors.deepPurple,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: const Text(
                                  'Apply',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 11,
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

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: true,
        elevation: 3,
        title: Text(
          'Dialysis - (DV)',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: Colors.black,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: "Rotate View",
            icon: Icon(
              isHorizontalView
                  ? Icons.screen_rotation_alt
                  : Icons.screen_rotation,
              color: Colors.deepPurple,
              size: 18,
            ),
            onPressed: () {
              setState(() {
                isHorizontalView = !isHorizontalView;
              });
            },
          ),
          // Material(
          //   color: Colors.transparent,
          //   child: InkWell(
          //     onTap: () => _showFilterDialog(context),
          //     borderRadius: BorderRadius.circular(100),
          //     child: Stack(
          //       clipBehavior: Clip.none,
          //       children: [
          //         Container(
          //           padding: const EdgeInsets.all(4),
          //           decoration: BoxDecoration(
          //             color: Colors.white,
          //             shape: BoxShape.circle,
          //             boxShadow: [
          //               BoxShadow(
          //                 color: Colors.deepPurple.withOpacity(0.08),
          //                 blurRadius: 4,
          //                 offset: const Offset(0, 1),
          //               ),
          //             ],
          //             border: Border.all(
          //               color: Colors.deepPurple.withOpacity(0.3),
          //             ),
          //           ),
          //           child: Icon(
          //             Icons.filter_list_rounded,
          //             size: 18,
          //             color: Colors.deepPurple,
          //           ),
          //         ),
          //       ],
          //     ),
          //   ),
          // ),
          const SizedBox(width: 8),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Colors.deepPurple,
                  strokeWidth: 2,
                ),
              )
            : errorMessage.isNotEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      errorMessage,
                      style: const TextStyle(color: Colors.red, fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _fetchDailyData,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      child: const Text(
                        'Retry',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              )
            : dailyData.isEmpty
            ? const Center(
                child: Text(
                  'No daily data available',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              )
            : isHorizontalView
            ? _buildHorizontalRotatedView(screenSize)
            : _buildVerticalDailyView(screenSize),
      ),
    );
  }

  Widget _buildHorizontalRotatedView(Size screenSize) {
    return SizedBox(
      key: ValueKey(
        "horizontal_rotated_${selectedMonth}_${widget.selectedYear}_${DateTime.now().millisecondsSinceEpoch}",
      ),
      width: screenSize.width,
      height: screenSize.height,
      child: RotatedBox(
        quarterTurns: 1,
        child: SizedBox(
          width: screenSize.height,
          height: screenSize.width,
          child: HorizontalDailyTable(
            dailyData: dailyData,
            selectedMonth: selectedMonth,
            selectedLocation: selectedLocation,
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalDailyView(Size screenSize) {
    return Column(
      children: [
        // UPDATED: Header with Month only and Location in single row
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.deepPurple.shade600, Colors.deepPurple.shade800],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Month only (no year)
              Text(
                selectedMonth,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),

              // Location
              Text(
                selectedLocation,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
              border: Border.all(color: Colors.grey.shade200, width: 1),
            ),
            child: _buildVerticalTableWithSyncScroll(),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalTableWithSyncScroll() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;

        // FIXED: More generous column widths to prevent overflow
        final double dateColumnWidth = availableWidth * 0.25; // 25% for dates
        final double remainingWidth = availableWidth - dateColumnWidth;

        // Distribute remaining width equally among the 6 data columns
        final double dataColumnWidth = remainingWidth / 6;

        return Row(
          children: [
            // Date Column - Fixed width with alternating colors
            Container(
              width: dateColumnWidth,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Column(
                children: [
                  // Header - Changed to deep purple
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    child: const Text(
                      'DATE',
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  // Date List with alternating colors
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dateScrollController,
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        children: dailyData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummary = data.isSummary;

                          // Alternating colors: even index = light grey, odd index = dark grey
                          final backgroundColor = index % 2 == 0
                              ? Colors
                                    .grey
                                    .shade100 // Light grey
                              : Colors.grey.shade300; // Dark grey

                          return Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            alignment: Alignment.center,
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
                            child: Text(
                              data.date,
                              style: TextStyle(
                                fontWeight: isSummary
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                                color: isSummary
                                    ? Colors.blue.shade800
                                    : Colors.black87,
                                fontSize: isSummary ? 10 : 9,
                              ),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Data Columns - Flexible width
            Expanded(
              child: Column(
                children: [
                  // Header Row with deep purple background
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildHeaderCell('CASH\nCNT', dataColumnWidth),
                        _buildHeaderCell('CASH\nAMT', dataColumnWidth),
                        _buildHeaderCell('CREDIT\nCNT', dataColumnWidth),
                        _buildHeaderCell('CREDIT\nAMT', dataColumnWidth),
                        _buildHeaderCell('TOTAL\nCNT', dataColumnWidth),
                        _buildHeaderCell('TOTAL\nAMT', dataColumnWidth),
                      ],
                    ),
                  ),
                  // Data Rows with alternating colors
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        children: dailyData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final isSummary = data.isSummary;

                          // Alternating colors: even index = light grey, odd index = dark grey
                          final backgroundColor = index % 2 == 0
                              ? Colors
                                    .grey
                                    .shade100 // Light grey
                              : Colors.grey.shade300; // Dark grey

                          return Container(
                            height: 32,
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
                                _buildDataCell(
                                  _formatCount(data.cashCount),
                                  dataColumnWidth,
                                  isSummary,
                                ),
                                _buildDataCell(
                                  data.cashAmount,
                                  dataColumnWidth,
                                  isSummary,
                                ),
                                _buildDataCell(
                                  _formatCount(data.creditCount),
                                  dataColumnWidth,
                                  isSummary,
                                ),
                                _buildDataCell(
                                  data.creditAmount,
                                  dataColumnWidth,
                                  isSummary,
                                ),
                                _buildDataCell(
                                  _formatCount(data.totalCount),
                                  dataColumnWidth,
                                  isSummary,
                                ),
                                _buildDataCell(
                                  data.totalAmount,
                                  dataColumnWidth,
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
          ],
        );
      },
    );
  }

  // Helper method to build header cells
  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontWeight: FontWeight.w900, // Bold w900
            fontSize: 9,
            color: Colors.white, // White text on dark background
          ),
        ),
      ),
    );
  }

  // Helper method to build data cells
  Widget _buildDataCell(String text, double width, bool isSummary) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w900, // Bold w900 for amounts
            color: Colors.black87, // Dark black color
            fontSize: 9,
          ),
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class HorizontalDailyTable extends StatelessWidget {
  final List<DailyFinancialData> dailyData;
  final String selectedMonth;
  final String selectedLocation;

  const HorizontalDailyTable({
    super.key,
    required this.dailyData,
    required this.selectedMonth,
    required this.selectedLocation,
  });

  String _formatCount(int count) {
    return count == 0 ? '-' : count.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // UPDATED: Header with Month only and Location in single row
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.deepPurple.shade600, Colors.deepPurple.shade800],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Month only (no year)
              Text(
                selectedMonth,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),

              // Location
              Text(
                selectedLocation,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.deepPurple.shade600, Colors.deepPurple.shade800],
            ),
            border: Border.all(color: Colors.grey.shade300, width: 1),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(8),
              topRight: Radius.circular(8),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 70,
                child: Text(
                  'DATE',
                  style: TextStyle(
                    fontWeight: FontWeight.w900, // Bold w900
                    fontSize: 11,
                    color: Colors.white, // White text on dark background
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text(
                      'CASH\nCNT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white, // White text on dark background
                      ),
                    ),
                    Text(
                      'CASH\nAMT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white, // White text on dark background
                      ),
                    ),
                    Text(
                      'CREDIT\nCNT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white, // White text on dark background
                      ),
                    ),
                    Text(
                      'CREDIT\nAMT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white, // White text on dark background
                      ),
                    ),
                    Text(
                      'TOTAL\nCNT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white, // White text on dark background
                      ),
                    ),
                    Text(
                      'TOTAL\nAMT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900, // Bold w900
                        fontSize: 10,
                        color: Colors.white, // White text on dark background
                      ),
                    ),
                  ],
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
              border: Border.all(color: Colors.grey.shade200, width: 1),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(8),
                bottomRight: Radius.circular(8),
              ),
            ),
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              itemCount: dailyData.length,
              itemBuilder: (context, index) {
                final data = dailyData[index];
                final isSummary = data.isSummary;

                // Alternating colors for horizontal view too
                final backgroundColor = index % 2 == 0
                    ? Colors
                          .grey
                          .shade100 // Light grey
                    : Colors.grey.shade300; // Dark grey

                return Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSummary ? Colors.blue.shade50 : backgroundColor,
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
                        width: 70,
                        child: Text(
                          data.date,
                          style: TextStyle(
                            fontWeight: isSummary
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: isSummary
                                ? Colors.blue.shade800
                                : Colors.black87,
                            fontSize: isSummary ? 10 : 9,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            SizedBox(
                              width: 45,
                              child: Center(
                                child: Text(
                                  _formatCount(data.cashCount),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900, // Bold w900
                                    color: Colors.black87, // Dark black
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 65,
                              child: Center(
                                child: Text(
                                  data.cashAmount,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900, // Bold w900
                                    color: Colors.black87, // Dark black
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 45,
                              child: Center(
                                child: Text(
                                  _formatCount(data.creditCount),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900, // Bold w900
                                    color: Colors.black87, // Dark black
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 65,
                              child: Center(
                                child: Text(
                                  data.creditAmount,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900, // Bold w900
                                    color: Colors.black87, // Dark black
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 45,
                              child: Center(
                                child: Text(
                                  _formatCount(data.totalCount),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900, // Bold w900
                                    color: Colors.black87, // Dark black
                                    fontSize: 9,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 65,
                              child: Center(
                                child: Text(
                                  data.totalAmount,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900, // Bold w900
                                    color: Colors.black87, // Dark black
                                    fontSize: 9,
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
        ),
      ],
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
  final bool enabled; // Added enabled property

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
    this.enabled = true, // Default to enabled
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
    if (!widget.enabled) return; // Don't handle tap if disabled

    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _showOverlay(context);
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

  void _showOverlay(BuildContext context) {
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        left: offset.dx,
        top: offset.dy + size.height + 3,
        width: size.width,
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

    return SizeTransition(
      sizeFactor: _expandAnimation,
      axisAlignment: -1.0,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: Container(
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
                  final isDisabled = !widget.enabled && isSelected;

                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.enabled ? () => _select(item) : null,
                      child: Container(
                        height: itemHeight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isDisabled ? Colors.grey.shade100 : null,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item,
                                style: GoogleFonts.poppins(
                                  fontSize: 9,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: isDisabled
                                      ? Colors.grey
                                      : (isSelected
                                            ? Colors.deepPurple
                                            : Colors.black87),
                                ),
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check,
                                size: 12,
                                color: isDisabled
                                    ? Colors.grey
                                    : Colors.deepPurple,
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
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: !widget.enabled
                      ? Colors.grey.shade300
                      : (_isExpanded
                            ? Colors.deepPurple
                            : Colors.grey.shade300),
                  width: _isExpanded ? 1.2 : 1,
                ),
                color: !widget.enabled ? Colors.grey.shade100 : Colors.white,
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
                        fontSize: 8,
                        fontWeight: FontWeight.w500,
                        color: !widget.enabled
                            ? Colors.grey
                            : (hasValue ? Colors.black : Colors.grey),
                      ),
                    ),
                  ),
                  if (widget.enabled) // Only show arrow if enabled
                    AnimatedRotation(
                      duration: const Duration(milliseconds: 250),
                      turns: _isExpanded ? 0.5 : 0,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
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
                style: GoogleFonts.poppins(fontSize: 9, color: Colors.red),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
