// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/home/widgets/dialysis_next_page.dart';

class DialysisPage extends StatefulWidget {
  const DialysisPage({super.key});

  @override
  State<DialysisPage> createState() => _DialysisPageState();
}

class _DialysisPageState extends State<DialysisPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025-2026";
  List<FinancialData> financialData = [];
  bool isLoading = true;
  String errorMessage = '';

  // Single scroll controller for synchronized scrolling
  final ScrollController _horizontalScrollController = ScrollController();

  // Location mapping
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "300301",
    "Medavakkam": "300302",
    "Siruseri": "900900",
  };

  // List of enabled locations
  final List<String> enabledLocations = ["Pallikaranai"];
  final List<String> disabledLocations = ["Adyar", "Medavakkam", "Siruseri"];

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2025 - i}-${2026 - i}');
    selectedYear = years[selectedIndex];
    _fetchFinancialData();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchFinancialData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final year = selectedYear.split('-')[0];
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData.isNotEmpty) ? userData['LoginId']?.toString() ?? '' : '');
      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> queryParams = {
        "yy": year,
        "locationid": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.dailysisMonthWise,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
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

  List<FinancialData> _parseApiResponse(dynamic apiData) {
    final List<FinancialData> allData = [];

    if (apiData is List && apiData.isNotEmpty) {
      final List<FinancialData> monthlyData = [];
      final List<FinancialData> summaryData = [];

      for (var item in apiData) {
        if (item is Map<String, dynamic>) {
          final reportPeriod = item['ReportPeriod']?.toString() ?? '';
          final cashAmount = _parseAmount(item['CashAmount'] ?? 0);
          final creditAmount = _parseAmount(item['CreditAmount'] ?? 0);
          final totalAmount = _parseAmount(item['TotalAmount'] ?? 0);
          final cashCount = _parseInt(item['CashCnt'] ?? 0);
          final creditCount = _parseInt(item['CreditCnt'] ?? 0);
          final totalCount = _parseInt(item['Total'] ?? 0);

          String period = 'UNKNOWN';

          if (reportPeriod.isNotEmpty) {
            period = _getMonthFromReportPeriod(reportPeriod);
          }

          // Skip if period is still unknown and values are 0
          if (period == 'UNKNOWN' &&
              creditAmount == 0 &&
              cashAmount == 0 &&
              totalAmount == 0) {
            continue;
          }

          final financialDataItem = FinancialData(
            period: period,
            creditAmount: _formatNumber(creditAmount),
            cashAmount: _formatNumber(cashAmount),
            totalAmount: _formatNumber(totalAmount),
            rawCreditAmount: creditAmount,
            rawCashAmount: cashAmount,
            rawTotalAmount: totalAmount,
            cashCount: cashCount,
            creditCount: creditCount,
            totalCount: totalCount,
            isSummary: _isSummaryPeriod(period),
          );

          if (!_isSummaryPeriod(period)) {
            monthlyData.add(financialDataItem);
          } else {
            summaryData.add(financialDataItem);
          }
        }
      }

      // Combine months with summary rows
      allData.addAll(monthlyData);
      allData.addAll(summaryData);
    }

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

    // First check for exact matches in monthMap keys
    for (var entry in monthMap.entries) {
      if (reportPeriod.toLowerCase().contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }

    // Check for summary rows
    final cleanedPeriod = reportPeriod.toUpperCase().trim();
    if (_isSummaryPeriod(cleanedPeriod)) {
      return cleanedPeriod;
    }

    // Try to extract from common patterns
    if (cleanedPeriod.contains('TOTAL')) return 'TOTAL';
    if (cleanedPeriod.contains('AVERAGE')) return 'AVERAGE';
    if (cleanedPeriod.contains('PROJECTION')) return 'PROJECTION';
    if (cleanedPeriod.contains('GRAND')) return 'GRAND TOTAL';

    return 'TOTAL'; // Default to TOTAL if unknown but has data
  }

  double _parseAmount(dynamic amount) {
    if (amount == null) return 0.0;

    if (amount is String) {
      final cleaned = amount.replaceAll(RegExp(r'[^\d.]'), '');
      final parsed = double.tryParse(cleaned) ?? 0.0;
      return parsed;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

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

  String _formatNumber(double amount) {
    if (amount == 0) return '0';

    return amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );
  }

  void _onMonthCellClicked(String month, FinancialData data) {
    if (!data.isSummary) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DialysisNextPage(
            selectedMonth: month,
            selectedYear: selectedYear.split('-')[0],
            selectedLocation: selectedLocation,
          ),
        ),
      );
    }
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
        title: const Text(
          'Dialysis',
          style: TextStyle(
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
        child: isLoading
            ? _buildLoadingState()
            : errorMessage.isNotEmpty
            ? _buildErrorState()
            : financialData.isEmpty
            ? _buildEmptyState()
            : isHorizontalView
            ? _buildHorizontalView()
            : _buildModernVerticalView(),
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
                      // Fixed Header Row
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
                              child: const Center(
                                child: Text(
                                  'MONTH',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // Combined CASH header
                            Container(
                              width: 180,
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'CASH',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 10,
                                      color: Colors.black,
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      Text(
                                        'CNT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          color: Colors.black,
                                        ),
                                      ),
                                      Text(
                                        'AMT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            // Combined CREDIT header
                            Container(
                              width: 180,
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'CREDIT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 10,
                                      color: Colors.black,
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      Text(
                                        'CNT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          color: Colors.black,
                                        ),
                                      ),
                                      Text(
                                        'AMT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            // Combined TOTAL header
                            Container(
                              width: 180,
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'TOTAL',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 10,
                                      color: Colors.black,
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      Text(
                                        'CNT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          color: Colors.black,
                                        ),
                                      ),
                                      Text(
                                        'AMT',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 9,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Scrollable Data Rows
                      Expanded(
                        child: ListView.builder(
                          itemCount: financialData.length,
                          itemBuilder: (context, index) {
                            final data = financialData[index];
                            final isSummaryRow = data.isSummary;
                            final isMonthCell = !isSummaryRow;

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
                                  // Month Column
                                  SizedBox(
                                    width: 100,
                                    child: Center(
                                      child: isMonthCell
                                          ? TextButton(
                                              onPressed: () =>
                                                  _onMonthCellClicked(
                                                    data.period,
                                                    data,
                                                  ),
                                              style: TextButton.styleFrom(
                                                padding: EdgeInsets.zero,
                                                minimumSize: Size.zero,
                                              ),
                                              child: Text(
                                                data.period,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 9,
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
                                                fontSize: 9,
                                                color: Colors.blue.shade800,
                                              ),
                                            ),
                                    ),
                                  ),
                                  // Cash Data
                                  Container(
                                    width: 180,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: Center(
                                            child: Text(
                                              data.cashCount.toString(),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 9,
                                                color: isSummaryRow
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade800,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 100,
                                          child: Center(
                                            child: Text(
                                              data.cashAmount,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 9,
                                                color: isSummaryRow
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
                                  // Credit Data
                                  Container(
                                    width: 180,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: Center(
                                            child: Text(
                                              data.creditCount.toString(),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 9,
                                                color: isSummaryRow
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade800,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 100,
                                          child: Center(
                                            child: Text(
                                              data.creditAmount,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 9,
                                                color: isSummaryRow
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
                                  // Total Data
                                  Container(
                                    width: 180,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        SizedBox(
                                          width: 60,
                                          child: Center(
                                            child: Text(
                                              data.totalCount.toString(),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 9,
                                                color: isSummaryRow
                                                    ? Colors.blue.shade800
                                                    : Colors
                                                          .deepPurple
                                                          .shade800,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 100,
                                          child: Center(
                                            child: Text(
                                              data.totalAmount,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 9,
                                                color: isSummaryRow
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
    final monthColumnWidth = 80.0;
    final dataColumnWidth = 120.0;
    final totalDataWidth = dataColumnWidth * 3;

    return Column(
      children: [
        // Fixed Header Row - Now scrollable horizontally with data
        Container(
          height: 60,
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          child: Row(
            children: [
              // Fixed Month Header
              Container(
                width: monthColumnWidth,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: const Text(
                  'MONTH',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 10,
                    color: Colors.black,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              // Scrollable Data Headers
              Expanded(
                child: SingleChildScrollView(
                  controller: _horizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  child: Container(
                    width: totalDataWidth,
                    child: Row(
                      children: [
                        // CASH Header
                        Container(
                          width: dataColumnWidth,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'CASH',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  color: Colors.black,
                                ),
                              ),
                              SizedBox(height: 2),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Text(
                                    'CNT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.black,
                                    ),
                                  ),
                                  Text(
                                    'AMT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // CREDIT Header
                        Container(
                          width: dataColumnWidth,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'CREDIT',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  color: Colors.black,
                                ),
                              ),
                              SizedBox(height: 2),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Text(
                                    'CNT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.black,
                                    ),
                                  ),
                                  Text(
                                    'AMT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // TOTAL Header
                        Container(
                          width: dataColumnWidth,
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'TOTAL',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                  color: Colors.black,
                                ),
                              ),
                              SizedBox(height: 2),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Text(
                                    'CNT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.black,
                                    ),
                                  ),
                                  Text(
                                    'AMT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9,
                                      color: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
        // Scrollable Content
        Expanded(
          child: Row(
            children: [
              // Fixed Month Column - Now properly fixed with vertical scroll only
              Container(
                width: monthColumnWidth,
                child: ListView.builder(
                  itemCount: financialData.length,
                  itemBuilder: (context, index) {
                    final data = financialData[index];
                    final isSummaryRow = data.isSummary;
                    final isMonthCell = !isSummaryRow;

                    final backgroundColor = isSummaryRow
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
                          right: BorderSide(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: isMonthCell
                            ? TextButton(
                                onPressed: () =>
                                    _onMonthCellClicked(data.period, data),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                ),
                                child: Text(
                                  data.period,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: Colors.blue.shade800,
                                    fontSize: 9,
                                    letterSpacing: 0.3,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              )
                            : Text(
                                data.period,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.blue.shade800,
                                  fontSize: 9,
                                  letterSpacing: 0.3,
                                ),
                              ),
                      ),
                    );
                  },
                ),
              ),
              // Scrollable Data Columns - Now synchronized with header
              Expanded(
                child: SingleChildScrollView(
                  controller: _horizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: totalDataWidth,
                    child: ListView.builder(
                      itemCount: financialData.length,
                      itemBuilder: (context, index) {
                        final data = financialData[index];
                        final isSummaryRow = data.isSummary;
                        final backgroundColor = isSummaryRow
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
                              // Cash Data
                              Container(
                                width: dataColumnWidth,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    SizedBox(
                                      width: 40,
                                      child: Center(
                                        child: Text(
                                          data.cashCount.toString(),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: isSummaryRow
                                                ? Colors.blue.shade800
                                                : Colors.deepPurple.shade800,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 70,
                                      child: Center(
                                        child: Text(
                                          data.cashAmount,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: isSummaryRow
                                                ? Colors.blue.shade800
                                                : Colors.deepPurple.shade700,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Credit Data
                              Container(
                                width: dataColumnWidth,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    SizedBox(
                                      width: 40,
                                      child: Center(
                                        child: Text(
                                          data.creditCount.toString(),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: isSummaryRow
                                                ? Colors.blue.shade800
                                                : Colors.deepPurple.shade800,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 70,
                                      child: Center(
                                        child: Text(
                                          data.creditAmount,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: isSummaryRow
                                                ? Colors.blue.shade800
                                                : Colors.deepPurple.shade700,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Total Data
                              Container(
                                width: dataColumnWidth,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    SizedBox(
                                      width: 40,
                                      child: Center(
                                        child: Text(
                                          data.totalCount.toString(),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: isSummaryRow
                                                ? Colors.blue.shade800
                                                : Colors.deepPurple.shade800,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 70,
                                      child: Center(
                                        child: Text(
                                          data.totalAmount,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: isSummaryRow
                                                ? Colors.blue.shade800
                                                : Colors.deepPurple.shade900,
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
              ),
            ],
          ),
        ),
      ],
    );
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

  const FinancialData({
    required this.period,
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
