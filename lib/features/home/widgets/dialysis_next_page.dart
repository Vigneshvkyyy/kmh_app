// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

class BilledNextPage extends StatefulWidget {
  final String selectedMonth;
  final String selectedYear;
  final String selectedLocation;

  const BilledNextPage({
    super.key,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
  });

  @override
  State<BilledNextPage> createState() => _BilledNextPageState();
}

class _BilledNextPageState extends State<BilledNextPage> {
  List<DailyFinancialData> dailyData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025 - 2026";
  late List<String> years;
  int selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    // Generate years in descending order: 2025-2026 to 2014-2015
    years = List.generate(12, (i) => '${2025 - i} - ${2026 - i}');
    selectedYear = widget.selectedYear;
    selectedLocation = widget.selectedLocation;
    _fetchDailyData();
  }

  // API call method to fetch daily financial data using HttpClient
  Future<void> _fetchDailyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // Extract year from selectedYear (e.g., "2025 - 2026" -> 2025)
      final year = selectedYear.split(' - ')[0];
      
      // Convert month name to number (e.g., "January" -> "01")
      final monthNumber = _getMonthNumber(widget.selectedMonth);
      
      // Construct the API URL for daily data
      final url = 'http://111.93.118.27/kmhinternalsapi/skyranger/v1/statics/dailysis/daywise/$monthNumber/$year/300300';
      
      // Create HttpClient instance
      final httpClient = HttpClient();
      
      // Make the GET request
      final request = await httpClient.getUrl(Uri.parse(url));
      
      // Add headers
      request.headers.add('Authorization', 'Bearer your_token_here');
      request.headers.add('Content-Type', 'application/json');
      
      // Get response
      final response = await request.close();
      
      if (response.statusCode == 200) {
        // Read response body
        final responseBody = await response.transform(utf8.decoder).join();
        
        // Parse the JSON response
        final List<dynamic> responseData = json.decode(responseBody);
        
        // Transform API data to DailyFinancialData objects
        final List<DailyFinancialData> parsedData = _parseDailyApiResponse(responseData);
        
        setState(() {
          dailyData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load daily data: ${response.statusCode}');
      }
      
      // Close the client
      httpClient.close();
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading daily data: $e';
        isLoading = false;
        // Fallback to empty data if API fails
        dailyData = [];
      });
    }
  }

  // Convert month name to two-digit number
  String _getMonthNumber(String monthName) {
    final months = {
      'January': '01', 'February': '02', 'March': '03', 'April': '04',
      'May': '05', 'June': '06', 'July': '07', 'August': '08',
      'September': '09', 'October': '10', 'November': '11', 'December': '12'
    };
    return months[monthName] ?? '01';
  }

  // Parse daily API response and convert to DailyFinancialData objects
  List<DailyFinancialData> _parseDailyApiResponse(List<dynamic> apiData) {
    final List<DailyFinancialData> data = [];

    for (var item in apiData) {
      final reportPeriod = item['ReportPeriod']?.toString() ?? '';
      final cashAmount = _parseAmount(item['CashAmount'] ?? 0);
      final creditAmount = _parseAmount(item['CreditAmount'] ?? 0);
      final totalAmount = _parseAmount(item['TotalAmount'] ?? 0);
      final cashCount = _parseInt(item['CashCnt'] ?? 0);
      final creditCount = _parseInt(item['CreditCnt'] ?? 0);
      final totalCount = _parseInt(item['TotalCnt'] ?? 0);

      // Determine if this is a summary row
      final isSummary = reportPeriod.contains('Total') || 
                        reportPeriod.contains('Average') || 
                        reportPeriod.contains('Projection') ||
                        reportPeriod.contains('Grand Total');

      data.add(DailyFinancialData(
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
      ));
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

  // ADDED: Same filter dialog logic as main page
  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    int tempSelectedIndex = years.indexOf(selectedYear);

    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey = GlobalKey();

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
                    // Title
                    const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // === DROPDOWNS ROW ===
                    Row(
                      children: [
                        // Location Dropdown - Left Side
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
                                items: const [
                                  "Pallikaranai",
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => tempSelectedLocation = value);
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  yearDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [yearDropdownKey],
                                maxDropdownHeight: 120,
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(width: 12),
                        
                        // Year Dropdown - Right Side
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
                    
                    const Spacer(),
                    
                    // Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.deepPurple,
                              side: BorderSide(color: Colors.deepPurple.shade200),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: const Text(
                              'Close',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Update the main state with selected values
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedYear = tempSelectedYear;
                                selectedIndex = tempSelectedIndex;
                              });
                              Navigator.of(context).pop();
                              // Fetch new data when filters are applied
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
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                child: const Text(
                                  'Apply',
                                  style: TextStyle(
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
          'Dialysis (DV)',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Colors.black,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
        // ADDED: Rotate and Filter buttons in app bar
        actions: [
          // Rotate View Button
          IconButton(
            tooltip: "Rotate View",
            icon: Icon(
              isHorizontalView
                  ? Icons.screen_rotation_alt
                  : Icons.screen_rotation,
              color: Colors.deepPurple,
              size: 20,
            ),
            onPressed: () {
              setState(() {
                isHorizontalView = !isHorizontalView;
              });
            },
          ),
          // Filter Button
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showFilterDialog(context),
              borderRadius: BorderRadius.circular(100),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.deepPurple.withOpacity(0.08),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                      border: Border.all(
                        color: Colors.deepPurple.withOpacity(0.3),
                      ),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 20,
                      color: Colors.deepPurple,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.deepPurple, strokeWidth: 2))
            : errorMessage.isNotEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          errorMessage,
                          style: const TextStyle(color: Colors.red, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _fetchDailyData,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          ),
                          child: const Text('Retry', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  )
                : dailyData.isEmpty
                    ? const Center(
                        child: Text(
                          'No daily data available',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      )
                    : isHorizontalView
                        ? _buildHorizontalRotatedView(screenSize)
                        : _buildVerticalDailyView(screenSize),
      ),
    );
  }

  // FIXED: Build horizontal rotated view without overflow
  Widget _buildHorizontalRotatedView(Size screenSize) {
    return Container(
      key: ValueKey("horizontal_rotated_${widget.selectedMonth}_${widget.selectedYear}_${DateTime.now().millisecondsSinceEpoch}"),
      width: screenSize.width,
      height: screenSize.height,
      child: RotatedBox(
        quarterTurns: 1,
        child: Container(
          width: screenSize.height,
          height: screenSize.width,
          padding: const EdgeInsets.all(12),
          child: HorizontalDailyTable(
            dailyData: dailyData,
            selectedMonth: widget.selectedMonth,
            selectedYear: selectedYear,
            selectedLocation: selectedLocation,
          ),
        ),
      ),
    );
  }

  // IMPROVED: Build vertical daily view with modern UI
  Widget _buildVerticalDailyView(Size screenSize) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Modern Header Card - FIXED: Show month and year only once
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.deepPurple.shade600,
                  Colors.deepPurple.shade800,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.deepPurple.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // FIXED: Show month and year only once
                Text(
                  '${widget.selectedMonth} ${selectedYear.split(' - ')[0]}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                // FIXED: Show location in smaller text
                Text(
                  selectedLocation,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Data Table Card
          Expanded(
            child: Container(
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
                border: Border.all(
                  color: Colors.grey.shade200,
                  width: 1,
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  physics: const BouncingScrollPhysics(),
                  child: _buildDataTable(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataTable() {
    return DataTable(
      headingRowColor: MaterialStateProperty.resolveWith<Color?>(
        (Set<MaterialState> states) => Colors.grey.shade50,
      ),
      headingTextStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 12,
        color: Colors.black87,
      ),
      dataRowColor: MaterialStateProperty.resolveWith<Color?>(
        (Set<MaterialState> states) {
          if (states.contains(MaterialState.selected)) {
            return Colors.deepPurple.withOpacity(0.1);
          }
          return Colors.white;
        },
      ),
      dataTextStyle: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 11,
        color: Colors.black87,
      ),
      columns: const [
        DataColumn(
          label: Text('DATE'),
          numeric: false,
        ),
        DataColumn(
          label: Text('CASH CNT'),
          numeric: true,
        ),
        DataColumn(
          label: Text('CASH AMT'),
          numeric: true,
        ),
        DataColumn(
          label: Text('CREDIT CNT'),
          numeric: true,
        ),
        DataColumn(
          label: Text('CREDIT AMT'),
          numeric: true,
        ),
        DataColumn(
          label: Text('TOTAL CNT'),
          numeric: true,
        ),
        DataColumn(
          label: Text('TOTAL AMT'),
          numeric: true,
        ),
      ],
      rows: dailyData.map((data) {
        final isSummary = data.isSummary;
        
        return DataRow(
          color: MaterialStateProperty.resolveWith<Color?>(
            (Set<MaterialState> states) {
              if (isSummary) {
                return Colors.blue.shade50;
              }
              return null;
            },
          ),
          cells: [
            DataCell(
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: isSummary 
                    ? null
                    : BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.grey.shade300,
                          width: 1,
                        ),
                      ),
                child: Text(
                  data.date,
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
            DataCell(
              Center(
                child: Text(
                  _formatCount(data.cashCount),
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
            DataCell(
              Center(
                child: Text(
                  data.cashAmount,
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
            DataCell(
              Center(
                child: Text(
                  _formatCount(data.creditCount),
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
            DataCell(
              Center(
                child: Text(
                  data.creditAmount,
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
            DataCell(
              Center(
                child: Text(
                  _formatCount(data.totalCount),
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
            DataCell(
              Center(
                child: Text(
                  data.totalAmount,
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isSummary ? 12 : 11,
                  ),
                ),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }
}

// IMPROVED: Horizontal Daily Table with modern UI
class HorizontalDailyTable extends StatelessWidget {
  final List<DailyFinancialData> dailyData;
  final String selectedMonth;
  final String selectedYear;
  final String selectedLocation;
  
  const HorizontalDailyTable({
    super.key, 
    required this.dailyData,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
  });

  // Format count - replace 0 with '-'
  String _formatCount(int count) {
    return count == 0 ? '-' : count.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Modern Header - FIXED: Show month and year only once
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.deepPurple.shade600,
                Colors.deepPurple.shade800,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.deepPurple.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // FIXED: Show month and year only once
              Text(
                '$selectedMonth ${selectedYear.split(' - ')[0]}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              // FIXED: Show location in smaller text
              Text(
                selectedLocation,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        
        // Horizontal Table
        Expanded(
          child: Container(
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
              border: Border.all(
                color: Colors.grey.shade200,
                width: 1,
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: DataTable(
                  headingRowColor: MaterialStateProperty.resolveWith<Color?>(
                    (Set<MaterialState> states) => Colors.grey.shade50,
                  ),
                  headingTextStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                  dataRowColor: MaterialStateProperty.resolveWith<Color?>(
                    (Set<MaterialState> states) {
                      if (states.contains(MaterialState.selected)) {
                        return Colors.deepPurple.withOpacity(0.1);
                      }
                      return Colors.white;
                    },
                  ),
                  dataTextStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: Colors.black87,
                  ),
                  columns: const [
                    DataColumn(
                      label: Text('DATE'),
                      numeric: false,
                    ),
                    DataColumn(
                      label: Text('CASH CNT'),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text('CASH AMT'),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text('CREDIT CNT'),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text('CREDIT AMT'),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text('TOTAL CNT'),
                      numeric: true,
                    ),
                    DataColumn(
                      label: Text('TOTAL AMT'),
                      numeric: true,
                    ),
                  ],
                  rows: dailyData.map((data) {
                    final isSummary = data.isSummary;
                    
                    return DataRow(
                      color: MaterialStateProperty.resolveWith<Color?>(
                        (Set<MaterialState> states) {
                          if (isSummary) {
                            return Colors.blue.shade50;
                          }
                          return null;
                        },
                      ),
                      cells: [
                        DataCell(
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: isSummary 
                                ? null
                                : BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                      width: 1,
                                    ),
                                  ),
                            child: Text(
                              data.date,
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Center(
                            child: Text(
                              _formatCount(data.cashCount),
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Center(
                            child: Text(
                              data.cashAmount,
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Center(
                            child: Text(
                              _formatCount(data.creditCount),
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Center(
                            child: Text(
                              data.creditAmount,
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Center(
                            child: Text(
                              _formatCount(data.totalCount),
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
                              ),
                            ),
                          ),
                        ),
                        DataCell(
                          Center(
                            child: Text(
                              data.totalAmount,
                              style: TextStyle(
                                fontWeight: isSummary ? FontWeight.bold : FontWeight.w600,
                                color: isSummary ? Colors.blue.shade800 : Colors.black87,
                                fontSize: isSummary ? 12 : 11,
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

// ====================== ANIMATED DROPDOWN ======================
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

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 1.0, curve: Curves.easeIn),
    ));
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
        // Close other dropdowns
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
            behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: true,
            ),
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
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item,
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  color: isSelected ? Colors.deepPurple : Colors.black87,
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
          // Dropdown box
          GestureDetector(
            onTap: _handleTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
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
                        fontSize: 9,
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
          
          // Error text
          if (widget.errorText != null) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                widget.errorText!,
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}