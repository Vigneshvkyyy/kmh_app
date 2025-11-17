// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'dart:convert';

import 'package:kmh_my_app/features/home/widgets/billed_next_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BilledPage extends StatefulWidget {
  final int reporttype;
  const BilledPage({super.key, this.reporttype = 0});

  @override
  State<BilledPage> createState() => _BilledPageState();
}

class _BilledPageState extends State<BilledPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025-2026";
  List<FinancialData> financialData = [];
  bool isLoading = true;
  String errorMessage = '';

  // Scroll controllers for synchronized scrolling
  final ScrollController _monthScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();

  // Bottom navigation state management
  int _currentBottomNavIndex = 0;
  final List<String> _dataTypes = ['Billed', 'Billed (Discharged)', 'Receipts'];

  // API Endpoint mapping for bottom navigation
  final List<String> _apiEndpoints = [
    ApiEndpoints.billed,
    ApiEndpoints.billedDischarged,
    ApiEndpoints.receipts,
  ];

  // Location mapping
  final Map<String, String> locationCodes = {"Pallikaranai": "300300"};

  // Filter dialog variables
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025-2026";

  @override
  void initState() {
    super.initState();
    _currentBottomNavIndex = widget.reporttype;
    years = List.generate(12, (i) => '${2025 - i}-${2026 - i}');
    selectedYear = years[selectedIndex];
    _setupScrollSync();
    _fetchFinancialData();
  }

  void _setupScrollSync() {
    _monthScrollController.addListener(() {
      if (_monthScrollController.hasClients &&
          _dataScrollController.hasClients &&
          _monthScrollController.offset != _dataScrollController.offset) {
        _dataScrollController.jumpTo(_monthScrollController.offset);
      }
    });

    _dataScrollController.addListener(() {
      if (_dataScrollController.hasClients &&
          _monthScrollController.hasClients &&
          _dataScrollController.offset != _monthScrollController.offset) {
        _monthScrollController.jumpTo(_dataScrollController.offset);
      }
    });
  }

  @override
  void dispose() {
    _monthScrollController.dispose();
    _dataScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchFinancialData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // CORRECTED: Use the first part of the year (2025 from "2025-2026")
      final year = selectedYear.split('-')[1];
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      // Get the correct API endpoint based on bottom nav index
      final endpoint = _apiEndpoints[_currentBottomNavIndex];

      // DEBUG: Print the full URL being called
      final fullUrl =
          '$endpoint?repYear=$year&repMonth=0&locationid=$locationCode';
      print('FULL URL BEING CALLED: $fullUrl');

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      // String userId = prefs.getInt('firstId').toString();
      int userId = userData["LoginId"];

      print("iiiiiiiiiiiiiiiiiiiddddddddddddddddddddd${userData["LoginId"]}");
      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> queryParams = {
        "repYear": year,
        "repMonth": "0", // 0 for all months
        "locationid": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      print('Fetching data from: $endpoint');
      print('Query params: $queryParams');

      final apiResponse = await ApiService().get(
        endpoint,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
        print('API Response received: ${apiResponse.responce}');

        final List<FinancialData> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        setState(() {
          financialData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception(
          'Failed to load data: ${apiResponse.statusCode} - ${apiResponse.responce}',
        );
      }
    } catch (e) {
      print('Error fetching data: $e');
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
        financialData = [];
      });
    }
  }

  void _onBottomNavItemTapped(int index) {
    if (_currentBottomNavIndex != index) {
      setState(() {
        _currentBottomNavIndex = index;
      });
      _fetchFinancialData();
    }
  }

  void _onMonthCellClicked(String month, String year) {
    final locationCode = locationCodes[selectedLocation] ?? "300300";

    // Get the correct daily endpoint based on current data type
    String dailyEndpoint;
    switch (_dataTypes[_currentBottomNavIndex]) {
      case 'Billed (Discharged)':
        dailyEndpoint = 'billed/dayWise/discharged/repMonth/repYear';
        break;
      case 'Receipts':
        dailyEndpoint = 'receipts/dayWise/discharged/repMonth/repYear';
        break;
      case 'Billed':
      default:
        dailyEndpoint = 'billed/dayWise/repMonth/repYear';
        break;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BilledNextPage(
          selectedMonth: month,
          selectedYear: year,
          selectedLocation: selectedLocation,
          apiEndpoint: dailyEndpoint,
          dataType: _dataTypes[_currentBottomNavIndex],
          locationCode: locationCode,
        ),
      ),
    );
  }

  List<FinancialData> _parseApiResponse(dynamic apiData) {
    final List<FinancialData> allData = [];

    print('=== START API RESPONSE PARSING ===');
    print('API Response type: ${apiData.runtimeType}');

    if (apiData is List && apiData.isNotEmpty) {
      final List<FinancialData> monthlyData = [];
      FinancialData? totalRow;
      FinancialData? averageRow;
      FinancialData? projectionRow;

      for (var item in apiData) {
        if (item is Map<String, dynamic>) {
          print('\n=== PROCESSING ITEM ===');
          print('ReportMonth: ${item['ReportMonth']}');
          print('ReportPeriod: ${item['ReportPeriod']}');

          final reportMonth = item['ReportMonth']?.toString() ?? '';
          final reportPeriod = item['ReportPeriod']?.toString() ?? '';

          // DEBUG: Print key financial fields
          print('Billed: ${item['Billed']}');
          print('Sales: ${item['Sales']}');
          print('Collection: ${item['Collection']}');

          // Parse amounts - use the exact field names from API
          double credit = _parseAmount(item['Billed'] ?? 0);
          double cash = _parseAmount(item['Sales'] ?? 0);
          double total = _parseAmount(item['Collection'] ?? 0);

          print('Parsed values - Credit: $credit, Cash: $cash, Total: $total');

          String period = 'UNKNOWN';

          // FIXED: Handle projection specifically by checking ReportPeriod
          if (reportPeriod.toUpperCase() == 'PROJECTION') {
            period = 'PROJECTION';
            print('✅ Identified as PROJECTION row');
          } else if (reportPeriod.toUpperCase() == 'TOTAL' ||
              reportPeriod.toUpperCase() == 'GRAND TOTAL') {
            period = 'TOTAL';
            print('Identified as TOTAL row');
          } else if (reportPeriod.toUpperCase() == 'AVERAGE') {
            period = 'AVERAGE';
            print('Identified as AVERAGE row');
          } else if (reportMonth.isNotEmpty && reportMonth != 'null') {
            try {
              final dateTime = DateTime.parse(reportMonth);
              period = _getMonthName(dateTime.month);
              print('Identified as monthly data: $period');
            } catch (e) {
              print('Error parsing date: $e');
              period = _getMonthFromReportPeriod(reportPeriod);
            }
          } else if (reportPeriod.isNotEmpty) {
            period = _getMonthFromReportPeriod(reportPeriod);
          }

          print('Final period determination: $period');

          // FIXED: For projection rows, use current date or a specific date
          final DateTime dateTime;
          if (period == 'PROJECTION') {
            // Use a future date or current date for projection
            dateTime = DateTime.now().add(
              Duration(days: 365),
            ); // Future date for projection
          } else if (reportMonth.isNotEmpty && reportMonth != 'null') {
            dateTime = DateTime.parse(reportMonth);
          } else {
            dateTime = DateTime.now();
          }

          final financialDataItem = FinancialData(
            period: period,
            credit: _formatNumber(credit),
            cash: _formatNumber(cash),
            total: _formatNumber(total),
            rawCredit: credit,
            rawCash: cash,
            rawTotal: total,
            dateTime: dateTime,
          );

          if (!_isSummaryPeriod(period)) {
            monthlyData.add(financialDataItem);
            print('Added to monthly data');
          } else {
            if (period == 'TOTAL') {
              totalRow = financialDataItem;
              print('Stored as TOTAL row');
            } else if (period == 'AVERAGE') {
              averageRow = financialDataItem;
              print('Stored as AVERAGE row');
            } else if (period == 'PROJECTION') {
              projectionRow = financialDataItem;
              print('✅ Stored as PROJECTION row');
            }
          }
        }
      }

      // Sort monthly data by date
      monthlyData.sort((a, b) => a.dateTime.compareTo(b.dateTime));

      // FIXED: Add all monthly data first, then summary rows in correct order
      allData.addAll(monthlyData);

      // Add summary rows if they exist
      if (totalRow != null) allData.add(totalRow);
      if (averageRow != null) allData.add(averageRow);
      if (projectionRow != null) allData.add(projectionRow);

      print('\n=== FINAL PARSED DATA SUMMARY ===');
      print('Total items: ${allData.length}');
      print('Monthly items: ${monthlyData.length}');
      print('Projection row: ${projectionRow != null ? "EXISTS" : "MISSING"}');

      if (projectionRow != null) {
        print('✅ Projection Data:');
        print('   Credit: ${projectionRow.credit}');
        print('   Cash: ${projectionRow.cash}');
        print('   Total: ${projectionRow.total}');
        print(
          '   Raw Values - Credit: ${projectionRow.rawCredit}, Cash: ${projectionRow.rawCash}, Total: ${projectionRow.rawTotal}',
        );
      }

      // Debug: Print all final data
      for (var data in allData) {
        print(
          '${data.period}: Credit=${data.credit}, Cash=${data.cash}, Total=${data.total}',
        );
      }
    } else {
      print('❌ API data is empty or not a list');
    }

    print('=== END API RESPONSE PARSING ===');
    return allData;
  }

  bool _isSummaryPeriod(String period) {
    return [
      'TOTAL',
      'AVERAGE',
      'PROJECTION',
      'GRAND TOTAL',
    ].contains(period.toUpperCase());
  }

  String _getMonthFromReportPeriod(String reportPeriod) {
    final monthMap = {
      'Jan': 'JAN',
      'Feb': 'FEB',
      'Mar': 'MAR',
      'Apr': 'APR',
      'May': 'MAY',
      'Jun': 'JUN',
      'Jul': 'JUL',
      'Aug': 'AUG',
      'Sep': 'SEP',
      'Oct': 'OCT',
      'Nov': 'NOV',
      'Dec': 'DEC',
    };

    for (var entry in monthMap.entries) {
      if (reportPeriod.contains(entry.key)) {
        return entry.value;
      }
    }

    // Try to extract month from various formats
    final cleanedPeriod = reportPeriod.toUpperCase().trim();
    for (var month in monthMap.values) {
      if (cleanedPeriod.contains(month)) {
        return month;
      }
    }

    // Check if it's a summary row
    if (_isSummaryPeriod(cleanedPeriod)) {
      return cleanedPeriod;
    }

    return 'UNKNOWN';
  }

  double _parseAmount(dynamic amount) {
    if (amount == null) return 0.0;

    if (amount is String) {
      // Handle null string
      if (amount == 'null') return 0.0;

      // Remove any commas and non-numeric characters except decimal point
      final cleaned = amount.replaceAll(RegExp(r'[^\d.]'), '');
      if (cleaned.isEmpty) return 0.0;

      final parsed = double.tryParse(cleaned) ?? 0.0;
      return parsed;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

  String _formatNumber(double amount) {
    // Format with Indian numbering system (e.g., 4,65,837 instead of 465,837)
    if (amount == 0) return '0';

    String amountStr = amount.toStringAsFixed(0);
    String result = '';

    // Handle the last 3 digits
    int len = amountStr.length;
    if (len > 3) {
      result = amountStr.substring(len - 3);
      amountStr = amountStr.substring(0, len - 3);
    } else {
      return amountStr;
    }

    // Handle the remaining digits in pairs of 2
    while (amountStr.isNotEmpty) {
      if (amountStr.length > 2) {
        result = '${amountStr.substring(amountStr.length - 2)},$result';
        amountStr = amountStr.substring(0, amountStr.length - 2);
      } else {
        result = '$amountStr,$result';
        amountStr = '';
      }
    }

    return result;
  }

  String _getMonthName(int month) {
    final months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return months[month - 1];
  }

  void _showFilterDialog(BuildContext context) {
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;

    showDialog(
      context: context,
      barrierDismissible: true,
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
                        fontWeight: FontWeight.w600, // Reduced thickness
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Location Dropdown
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Location',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w500, // Reduced thickness
                            color: Colors.black87,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 50,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade400),
                          ),
                          child: DropdownButton<String>(
                            value: _tempSelectedLocation,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: locationCodes.keys.map((String location) {
                              return DropdownMenuItem<String>(
                                value: location,
                                child: Text(
                                  location,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight:
                                        FontWeight.w400, // Normal weight
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setState(() {
                                  _tempSelectedLocation = newValue;
                                });
                              }
                            },
                          ),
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
                            fontWeight: FontWeight.w500, // Reduced thickness
                            color: Colors.black87,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 50,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade400),
                          ),
                          child: DropdownButton<String>(
                            value: _tempSelectedYear,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: years.map((String year) {
                              return DropdownMenuItem<String>(
                                value: year,
                                child: Text(
                                  year,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight:
                                        FontWeight.w400, // Normal weight
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setState(() {
                                  _tempSelectedYear = newValue;
                                });
                              }
                            },
                          ),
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
                              foregroundColor: Colors.deepPurple,
                              side: BorderSide(
                                color: Colors.deepPurple.withOpacity(0.5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Close',
                              style: GoogleFonts.poppins(
                                fontWeight:
                                    FontWeight.w500, // Reduced thickness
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
                                selectedLocation = _tempSelectedLocation;
                                selectedYear = _tempSelectedYear;
                                selectedIndex = years.indexOf(selectedYear);
                              });
                              Navigator.of(context).pop();
                              _fetchFinancialData();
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
                                fontWeight:
                                    FontWeight.w500, // Reduced thickness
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
          _dataTypes[_currentBottomNavIndex],
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600, // Reduced thickness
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
            child: const Icon(
              Icons.arrow_back,
              color: Colors.deepPurple,
              size: 18,
            ),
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
                  child: const Icon(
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
          : financialData.isEmpty
          ? _buildEmptyState()
          : isHorizontalView
          ? _buildHorizontalView()
          : _buildModernVerticalView(),
      bottomNavigationBar: _buildBottomNavigationBar(),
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
                    fontWeight: FontWeight.w500, // Reduced thickness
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
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.red,
                fontWeight: FontWeight.w400, // Normal weight
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchFinancialData,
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
              child: Text(
                'Retry',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500, // Reduced thickness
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
                fontWeight: FontWeight.w400, // Normal weight
              ),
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
                      selectedYear,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600, // Reduced thickness
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      selectedLocation,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w500, // Reduced thickness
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
                              width: 120,
                              child: Center(
                                child: Text(
                                  'MONTH',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w600, // Reduced thickness
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140,
                              child: Center(
                                child: Text(
                                  'CREDIT',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w600, // Reduced thickness
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140,
                              child: Center(
                                child: Text(
                                  'CASH',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w600, // Reduced thickness
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140,
                              child: Center(
                                child: Text(
                                  'TOTAL',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w600, // Reduced thickness
                                    fontSize: 12,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: financialData.length,
                          itemBuilder: (context, index) {
                            final data = financialData[index];
                            final isSummaryRow = [
                              'TOTAL',
                              'AVERAGE',
                              'PROJECTION',
                            ].contains(data.period);
                            final isMonthCell =
                                !isSummaryRow &&
                                ![
                                  'UNKNOWN',
                                  'TOTAL',
                                  'AVERAGE',
                                  'PROJECTION',
                                ].contains(data.period);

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
                                color: isSummaryRow
                                    ? Colors.deepPurple.shade50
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
                                    width: 120,
                                    child: Center(
                                      child: isMonthCell
                                          ? GestureDetector(
                                              onTap: () => _onMonthCellClicked(
                                                data.dateTime.month
                                                    .toString()
                                                    .padLeft(2, '0'),
                                                data.dateTime.year.toString(),
                                              ),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.yellow
                                                      .withOpacity(0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  data.period,
                                                  style: GoogleFonts.poppins(
                                                    fontWeight: FontWeight
                                                        .w600, // Reduced thickness
                                                    fontSize: 11,
                                                    color: Colors.black,
                                                  ),
                                                ),
                                              ),
                                            )
                                          : Text(
                                              data.period,
                                              style: GoogleFonts.poppins(
                                                fontWeight: FontWeight
                                                    .w600, // Reduced thickness
                                                fontSize: 11,
                                                color: isSummaryRow
                                                    ? Colors.deepPurple.shade800
                                                    : Colors.black,
                                              ),
                                            ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 140,
                                    child: Center(
                                      child: Text(
                                        data.credit,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Reduced thickness
                                          fontSize: 11,
                                          color: isSummaryRow
                                              ? Colors.deepPurple.shade800
                                              : Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 140,
                                    child: Center(
                                      child: Text(
                                        data.cash,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Reduced thickness
                                          fontSize: 11,
                                          color: isSummaryRow
                                              ? Colors.deepPurple.shade800
                                              : Colors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 140,
                                    child: Center(
                                      child: Text(
                                        data.total,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Reduced thickness
                                          fontSize: 11,
                                          color: isSummaryRow
                                              ? Colors.deepPurple.shade800
                                              : Colors.black,
                                        ),
                                      ),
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
                selectedYear,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600, // Reduced thickness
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
                    fontWeight: FontWeight.w500, // Reduced thickness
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
        final monthColumnWidth = constraints.maxWidth * 0.3;
        final dataColumnWidth = (constraints.maxWidth - monthColumnWidth) / 3;

        return Row(
          children: [
            Container(
              width: monthColumnWidth,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'MONTH',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600, // Reduced thickness
                        fontSize: 12,
                        color: Colors.black,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _monthScrollController,
                      child: Column(
                        children: financialData.asMap().entries.map((entry) {
                          final data = entry.value;
                          final isSummaryRow = [
                            'TOTAL',
                            'AVERAGE',
                            'PROJECTION',
                          ].contains(data.period);
                          final isMonthCell =
                              !isSummaryRow &&
                              ![
                                'UNKNOWN',
                                'TOTAL',
                                'AVERAGE',
                                'PROJECTION',
                              ].contains(data.period);

                          final backgroundColor = isSummaryRow
                              ? Colors.deepPurple.shade50
                              : entry.key % 2 == 0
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
                              child: isMonthCell
                                  ? GestureDetector(
                                      onTap: () => _onMonthCellClicked(
                                        data.dateTime.month.toString().padLeft(
                                          2,
                                          '0',
                                        ),
                                        data.dateTime.year.toString(),
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.yellow.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          data.period,
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight
                                                .w600, // Reduced thickness
                                            color: Colors.black,
                                            fontSize: isSummaryRow ? 11 : 10,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    )
                                  : Text(
                                      data.period,
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight
                                            .w600, // Reduced thickness
                                        color: isSummaryRow
                                            ? Colors.deepPurple.shade800
                                            : Colors.black,
                                        fontSize: isSummaryRow ? 11 : 10,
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
                  Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildVerticalHeaderCell('CREDIT', dataColumnWidth),
                        _buildVerticalHeaderCell('CASH', dataColumnWidth),
                        _buildVerticalHeaderCell('TOTAL', dataColumnWidth),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      child: Column(
                        children: financialData.asMap().entries.map((entry) {
                          final data = entry.value;
                          final isSummaryRow = [
                            'TOTAL',
                            'AVERAGE',
                            'PROJECTION',
                          ].contains(data.period);
                          final backgroundColor = isSummaryRow
                              ? Colors.deepPurple.shade50
                              : entry.key % 2 == 0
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
                                  data.credit,
                                  dataColumnWidth,
                                  isSummaryRow,
                                  Colors.black,
                                ),
                                _buildVerticalDataCell(
                                  data.cash,
                                  dataColumnWidth,
                                  isSummaryRow,
                                  Colors.black,
                                ),
                                _buildVerticalDataCell(
                                  data.total,
                                  dataColumnWidth,
                                  isSummaryRow,
                                  Colors.black,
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

  Widget _buildVerticalHeaderCell(String text, double width) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600, // Reduced thickness
          fontSize: 12,
          color: Colors.black,
          letterSpacing: 0.5,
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
          fontWeight: FontWeight.w600, // Reduced thickness
          color: isSummary ? Colors.deepPurple.shade800 : textColor,
          fontSize: 10,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, -4),
            ),
          ],
          border: Border(
            top: BorderSide(color: Colors.grey.shade300, width: 1),
          ),
        ),
        child: Container(
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              _buildBottomNavItem(0, Icons.receipt, 'Billed'),
              _buildBottomNavItem(
                1,
                Icons.assignment_turned_in,
                'Billed (Discharged)',
              ),
              _buildBottomNavItem(2, Icons.payment, 'Receipts'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(int index, IconData icon, String label) {
    final isSelected = _currentBottomNavIndex == index;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onBottomNavItemTapped(index),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.deepPurple.withOpacity(0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: isSelected
                  ? Border.all(color: Colors.deepPurple, width: 2)
                  : Border.all(color: Colors.grey.shade300, width: 1),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Colors.deepPurple.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? Colors.deepPurple : Colors.grey.shade700,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w500, // Reduced thickness
                    color: isSelected
                        ? Colors.deepPurple
                        : Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FinancialData {
  final String period;
  final String credit;
  final String cash;
  final String total;
  final double rawCredit;
  final double rawCash;
  final double rawTotal;
  final DateTime dateTime;

  const FinancialData({
    required this.period,
    required this.credit,
    required this.cash,
    required this.total,
    required this.dateTime,
    this.rawCredit = 0,
    this.rawCash = 0,
    this.rawTotal = 0,
  });
}
