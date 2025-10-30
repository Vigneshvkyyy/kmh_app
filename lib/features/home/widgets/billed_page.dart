// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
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
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  // List of enabled locations
  final List<String> enabledLocations = ["Pallikaranai"];
  final List<String> disabledLocations = ["Adyar", "Medavakkam", "Siruseri"];

  // API Endpoint mapping for monthly/daily
  final Map<String, Map<String, String>> apiPathPatterns = {
    'Billed': {
      'monthly': 'billed/repMonth/repYear',
      'daily': 'billed/dayWise/repMonth/repYear',
    },
    'Billed (Discharged)': {
      'monthly': 'billed/discharged/repMonth/repYear',
      'daily': 'billed/dayWise/discharged/repMonth/repYear',
    },
    'Receipts': {
      'monthly': 'receipts/repMonth/repYear',
      'daily': 'receipts/dayWise/discharged/repMonth/repYear',
    },
  };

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
      final year = selectedYear.split('-')[1];
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      // Get the correct API endpoint based on bottom nav index
      final endpoint = _apiEndpoints[_currentBottomNavIndex];

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> _queryParams = {
        "repYear": year,
        "repMonth": "0",
        "locationid": locationCode,
      };
      Map<String, String> _headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponce = await ApiService().get(
        endpoint, // Use the dynamically selected endpoint
        queryParams: _queryParams,
        headers: _headers,
      );

      apiResponces resp = apiResponce;

      if (resp.statusCode == 200) {
        final List<FinancialData> parsedData = _parseApiResponse(resp.responce);

        setState(() {
          financialData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception(
          'Failed to load data: ${resp.statusCode} - ${resp.responce}',
        );
      }
    } catch (e) {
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
    final year = selectedYear.split('-')[0];
    final locationCode = locationCodes[selectedLocation] ?? "300300";

    final dailyPattern =
        apiPathPatterns[_dataTypes[_currentBottomNavIndex]]?['daily'] ??
        'billed/dayWise/repMonth/repYear';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BilledNextPage(
          selectedMonth: month,
          selectedYear: year,
          selectedLocation: selectedLocation,
          apiEndpoint: dailyPattern,
          dataType: _dataTypes[_currentBottomNavIndex],
          locationCode: locationCode,
        ),
      ),
    );
  }

  List<FinancialData> _parseApiResponse(dynamic apiData) {
    final List<FinancialData> data = [];

    if (apiData is List && apiData.isNotEmpty) {
      for (var item in apiData) {
        if (item is Map<String, dynamic>) {
          final reportMonth = item['ReportMonth']?.toString() ?? '';
          final reportPeriod = item['ReportPeriod']?.toString() ?? '';

          double credit, cash, total;

          // Correct API key mapping based on data type
          if (_dataTypes[_currentBottomNavIndex] == 'Receipts') {
            credit = _parseAmount(item['Billed'] ?? 0);
            cash = _parseAmount(item['Sales'] ?? 0);
            total = _parseAmount(item['Collection'] ?? 0);
          } else if (_dataTypes[_currentBottomNavIndex] ==
              'Billed (Discharged)') {
            credit = _parseAmount(item['Billed'] ?? 0);
            cash = _parseAmount(item['Sales'] ?? 0);
            total = _parseAmount(item['Collection'] ?? 0);
          } else {
            // Billed
            credit = _parseAmount(item['Billed'] ?? 0);
            cash = _parseAmount(item['Sales'] ?? 0);
            total = _parseAmount(item['Collection'] ?? 0);
          }

          String period = 'UNKNOWN';

          if (reportMonth == null || reportMonth.isEmpty) {
            if (reportPeriod.isNotEmpty) {
              period = reportPeriod.toUpperCase();
            }
          } else if (reportMonth.isNotEmpty) {
            try {
              final dateTime = DateTime.parse(reportMonth);
              period = _getMonthName(dateTime.month);
            } catch (e) {
              period = reportPeriod.isNotEmpty
                  ? _getMonthFromReportPeriod(reportPeriod)
                  : 'UNKNOWN';
            }
          }

          if (period != 'UNKNOWN') {
            data.add(
              FinancialData(
                period: period,
                credit: _formatNumber(credit),
                cash: _formatNumber(cash),
                total: _formatNumber(total),
                rawCredit: credit,
                rawCash: cash,
                rawTotal: total,
                dateTime: reportMonth != ''
                    ? DateTime.parse(reportMonth)
                    : DateTime.now(),
              ),
            );
          }
        }
      }
    }

    // Filter out only monthly data (exclude summary rows that might already exist)
    final monthlyData = data
        .where(
          (item) => ![
            'TOTAL',
            'AVERAGE',
            'PROJECTION',
            'UNKNOWN',
          ].contains(item.period),
        )
        .toList();

    // Calculate summary rows from real data only if we have monthly data
    if (monthlyData.isNotEmpty) {
      // Add TOTAL row
      final totalCredit = monthlyData.fold(
        0.0,
        (sum, item) => sum + item.rawCredit,
      );
      final totalCash = monthlyData.fold(
        0.0,
        (sum, item) => sum + item.rawCash,
      );
      final totalAmount = monthlyData.fold(
        0.0,
        (sum, item) => sum + item.rawTotal,
      );

      data.add(
        FinancialData(
          period: 'TOTAL',
          credit: _formatNumber(totalCredit),
          cash: _formatNumber(totalCash),
          total: _formatNumber(totalAmount),
          rawCredit: totalCredit,
          rawCash: totalCash,
          rawTotal: totalAmount,
          dateTime: DateTime.now(),
        ),
      );

      // Add AVERAGE row
      final count = monthlyData.length;
      final avgCredit = totalCredit / count;
      final avgCash = totalCash / count;
      final avgTotal = totalAmount / count;

      data.add(
        FinancialData(
          period: 'AVERAGE',
          credit: _formatNumber(avgCredit),
          cash: _formatNumber(avgCash),
          total: _formatNumber(avgTotal),
          rawCredit: avgCredit,
          rawCash: avgCash,
          rawTotal: avgTotal,
          dateTime: DateTime.now(),
        ),
      );

      // Add PROJECTION row (assuming 12 months projection)
      final projectionCredit = totalCredit * 12 / count;
      final projectionCash = totalCash * 12 / count;
      final projectionTotal = totalAmount * 12 / count;

      data.add(
        FinancialData(
          period: 'PROJECTION',
          credit: _formatNumber(projectionCredit),
          cash: _formatNumber(projectionCash),
          total: _formatNumber(projectionTotal),
          rawCredit: projectionCredit,
          rawCash: projectionCash,
          rawTotal: projectionTotal,
          dateTime: DateTime.now(),
        ),
      );
    }

    return data;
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

    return reportPeriod.split(' ').first.toUpperCase();
  }

  double _parseAmount(dynamic amount) {
    if (amount is String) {
      return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

  String _formatNumber(double amount) {
    // Return full amount without symbols like Cr, L, K
    return amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );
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
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    int tempSelectedIndex = selectedIndex;

    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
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
                    const Text(
                      'Filter',
                      style: TextStyle(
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
                              const Text(
                                'Location',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedFancyDropdown(
                                key: locationDropdownKey,
                                selectedValue: tempSelectedLocation,
                                enabledItems: enabledLocations,
                                disabledItems: disabledLocations,
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(
                                      () => tempSelectedLocation = value,
                                    );
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  yearDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [yearDropdownKey],
                                maxDropdownHeight: 120,
                                items: const [
                                  "Pallikaranai",
                                  "Adyar",
                                  "Medavakkam",
                                  "Siruseri",
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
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
                              const SizedBox(height: 8),
                              AnimatedFancyDropdown(
                                key: yearDropdownKey,
                                selectedValue: tempSelectedYear,
                                items: years,
                                onChanged: (value) {
                                  final newIndex = years.indexOf(value);
                                  if (newIndex != -1) {
                                    setState(() {
                                      tempSelectedYear = value;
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
                            child: const Text(
                              'Close',
                              style: TextStyle(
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
                                selectedYear = tempSelectedYear;
                                selectedIndex = tempSelectedIndex;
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
                            child: const Text(
                              'Apply',
                              style: TextStyle(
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
          _dataTypes[_currentBottomNavIndex],
          style: const TextStyle(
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
                  style: const TextStyle(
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
              style: const TextStyle(fontSize: 12, color: Colors.red),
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
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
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
            const Text(
              'No data available',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalView() {
    // Remove duplicate summary rows
    final filteredData = _removeDuplicateSummaryRows(financialData);

    return RotatedBox(
      quarterTurns: 1,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Section for Horizontal View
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
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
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
              // Table for Horizontal View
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
                      // Table Header - BLACK AND BOLD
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
                              width: 120, // Increased width
                              child: const Center(
                                child: Text(
                                  'MONTH',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.black, // Black color
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140, // Increased width
                              child: const Center(
                                child: Text(
                                  'CREDIT',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.black, // Black color
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140, // Increased width
                              child: const Center(
                                child: Text(
                                  'CASH',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.black, // Black color
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 140, // Increased width
                              child: const Center(
                                child: Text(
                                  'TOTAL',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.black, // Black color
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Table Data
                      Expanded(
                        child: ListView.builder(
                          itemCount: filteredData.length,
                          itemBuilder: (context, index) {
                            final data = filteredData[index];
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
                                    width: 120, // Increased width
                                    child: Center(
                                      child: isMonthCell
                                          ? TextButton(
                                              onPressed: () =>
                                                  _onMonthCellClicked(
                                                    data.dateTime.month
                                                        .toString()
                                                        .padLeft(2, '0'),
                                                    data.dateTime.year
                                                        .toString(),
                                                  ),
                                              style: TextButton.styleFrom(
                                                padding: EdgeInsets.zero,
                                                minimumSize: Size.zero,
                                              ),
                                              child: Text(
                                                data.period,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 11,
                                                  color: Colors.blue.shade800,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                            )
                                          : Text(
                                              data.period,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 11,
                                                color: isSummaryRow
                                                    ? Colors
                                                          .blue
                                                          .shade800 // Sky blue for summary
                                                    : Colors
                                                          .blue
                                                          .shade800, // Sky blue for month column
                                              ),
                                            ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 140, // Increased width
                                    child: Center(
                                      child: Text(
                                        data.credit,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11,
                                          color: isSummaryRow
                                              ? Colors
                                                    .blue
                                                    .shade800 // Sky blue for summary
                                              : Colors.deepPurple.shade800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 140, // Increased width
                                    child: Center(
                                      child: Text(
                                        data.cash,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11,
                                          color: isSummaryRow
                                              ? Colors
                                                    .blue
                                                    .shade800 // Sky blue for summary
                                              : Colors.deepPurple.shade700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 140, // Increased width
                                    child: Center(
                                      child: Text(
                                        data.total,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11,
                                          color: isSummaryRow
                                              ? Colors
                                                    .blue
                                                    .shade800 // Sky blue for summary
                                              : Colors.deepPurple.shade900,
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
    // Remove duplicate summary rows
    final filteredData = _removeDuplicateSummaryRows(financialData);

    return Column(
      children: [
        // Modern Header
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
                style: const TextStyle(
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Modern Table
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
            child: _buildModernVerticalTable(filteredData),
          ),
        ),
      ],
    );
  }

  Widget _buildModernVerticalTable(List<FinancialData> filteredData) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final monthColumnWidth = constraints.maxWidth * 0.3;
        final dataColumnWidth = (constraints.maxWidth - monthColumnWidth) / 3;

        return Row(
          children: [
            // Month Column
            Container(
              width: monthColumnWidth,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Column(
                children: [
                  // Month Header - BLACK AND BOLD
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
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        color: Colors.black, // Black color
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  // Month Data
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _monthScrollController,
                      child: Column(
                        children: filteredData.asMap().entries.map((entry) {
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
                              ? Colors.blue.shade50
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
                                  ? TextButton(
                                      onPressed: () => _onMonthCellClicked(
                                        data.dateTime.month.toString().padLeft(
                                          2,
                                          '0',
                                        ),
                                        data.dateTime.year.toString(),
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: Size.zero,
                                      ),
                                      child: Text(
                                        data.period,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          color: Colors
                                              .blue
                                              .shade800, // Sky blue for month column
                                          fontSize: isSummaryRow ? 11 : 10,
                                          letterSpacing: 0.3,
                                          decoration: TextDecoration.underline,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    )
                                  : Text(
                                      data.period,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: isSummaryRow
                                            ? Colors
                                                  .blue
                                                  .shade800 // Sky blue for summary
                                            : Colors
                                                  .blue
                                                  .shade800, // Sky blue for month column
                                        fontSize: isSummaryRow ? 11 : 10,
                                        letterSpacing: 0.3,
                                      ),
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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

            // Data Columns
            Expanded(
              child: Column(
                children: [
                  // Data Headers - BLACK AND BOLD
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

                  // Data Rows
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      child: Column(
                        children: filteredData.asMap().entries.map((entry) {
                          final data = entry.value;
                          final isSummaryRow = [
                            'TOTAL',
                            'AVERAGE',
                            'PROJECTION',
                          ].contains(data.period);
                          final backgroundColor = isSummaryRow
                              ? Colors.blue.shade50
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
                                  Colors.deepPurple.shade800,
                                ),
                                _buildVerticalDataCell(
                                  data.cash,
                                  dataColumnWidth,
                                  isSummaryRow,
                                  Colors.deepPurple.shade700,
                                ),
                                _buildVerticalDataCell(
                                  data.total,
                                  dataColumnWidth,
                                  isSummaryRow,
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

  Widget _buildVerticalHeaderCell(String text, double width) {
    return Container(
      width: width,
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 12,
          color: Colors.black, // Black color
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
        style: TextStyle(
          fontWeight: FontWeight.w900,
          color: isSummary
              ? Colors
                    .blue
                    .shade800 // Sky blue for summary rows
              : textColor,
          fontSize: 10,
          letterSpacing: 0.1,
        ),
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected
                        ? Colors.deepPurple
                        : Colors.grey.shade700,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper method to remove duplicate summary rows
  List<FinancialData> _removeDuplicateSummaryRows(List<FinancialData> data) {
    final List<FinancialData> filteredData = [];
    final Set<String> seenSummaryRows = {};

    for (final item in data) {
      if (['TOTAL', 'AVERAGE', 'PROJECTION'].contains(item.period)) {
        if (!seenSummaryRows.contains(item.period)) {
          seenSummaryRows.add(item.period);
          filteredData.add(item);
        }
      } else {
        filteredData.add(item);
      }
    }

    return filteredData;
  }
}

// ====================== ANIMATED DROPDOWN ======================
class AnimatedFancyDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final List<String>? enabledItems;
  final List<String>? disabledItems;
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
    this.enabledItems,
    this.disabledItems,
    required this.onChanged,
    required this.isExpanded,
    required this.onExpand,
    this.errorText,
    this.otherDropdownKeys = const [],
    this.maxDropdownHeight = 200,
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
      builder: (context) => Positioned(
        left: offset.dx,
        top: offset.dy + size.height + 4,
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
    if (_isItemEnabled(val)) {
      setState(() {
        _selected = val;
        _isExpanded = false;
        _removeOverlay();
        _controller.reverse();
      });
      widget.onChanged(val);
    }
  }

  bool _isItemEnabled(String item) {
    if (widget.enabledItems != null && widget.enabledItems!.isNotEmpty) {
      return widget.enabledItems!.contains(item);
    }
    if (widget.disabledItems != null && widget.disabledItems!.isNotEmpty) {
      return !widget.disabledItems!.contains(item);
    }
    return true;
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
                  final isEnabled = _isItemEnabled(item);

                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: isEnabled ? () => _select(item) : null,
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
                                  color: isEnabled
                                      ? (isSelected
                                            ? Colors.deepPurple
                                            : Colors.black87)
                                      : Colors.grey.shade400,
                                ),
                              ),
                            ),
                            if (isSelected && isEnabled)
                              Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.deepPurple,
                              ),
                            if (!isEnabled)
                              Icon(
                                Icons.lock_outline,
                                size: 14,
                                color: Colors.grey.shade400,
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
    final isSelectedItemEnabled = _isItemEnabled(_selected ?? '');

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
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: hasValue
                            ? (isSelectedItemEnabled
                                  ? Colors.black
                                  : Colors.grey)
                            : Colors.grey,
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
