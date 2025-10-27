// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

class BilledNextPage extends StatefulWidget {
  final String selectedMonth;
  final String selectedYear;
  final String selectedLocation;
  final String apiEndpoint;
  final String dataType;
  final String locationCode;

  const BilledNextPage({
    super.key,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
    required this.apiEndpoint,
    required this.dataType,
    required this.locationCode,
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

  // NEW: Dropdown state management for data type
  String selectedDataType =
      'Billed'; // 'Billed', 'Billed (Discharged)', 'Receipts'
  OverlayEntry? _dropdownOverlayEntry;
  final LayerLink _layerLink = LayerLink();
  bool _isDropdownOpen = false;

  // Scroll controllers for synchronized scrolling
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();

  // Location to endpoint mapping
  final Map<String, String> locationEndpoints = {
    "Pallikaranai": "300300",
    "Siruseri": "900900",
  };

  // NEW: API Endpoint mapping for daily data
  final Map<String, String> dailyApiEndpoints = {
    'Billed': 'billed/daywise/repMonth/repYear',
    'Billed (Discharged)': 'billed/daywise/discharged/repMonth/repYear',
    'Receipts': 'receipts/daywise/discharged/repMonth/repYear',
  };

  @override
  void initState() {
    super.initState();
    // Generate years in descending order: 2025-2026 to 2014-2015
    years = List.generate(12, (i) => '${2025 - i} - ${2026 - i}');
    selectedYear = widget.selectedYear;
    selectedLocation = widget.selectedLocation;
    selectedDataType = widget.dataType; // Set from parent

    // Setup scroll synchronization
    _setupScrollSync();

    _fetchDailyData();
  }

  // NEW: Dropdown toggle methods
  void _toggleDropdown() {
    if (_isDropdownOpen) {
      _closeDropdown();
    } else {
      _openDropdown();
    }
  }

  void _openDropdown() {
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;

    _dropdownOverlayEntry = OverlayEntry(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _closeDropdown,
        child: Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(child: Container(color: Colors.transparent)),
              Positioned(
                width: 200,
                child: CompositedTransformFollower(
                  link: _layerLink,
                  showWhenUnlinked: false,
                  offset: Offset(0, size.height + 4),
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildDropdownItem('Billed', Icons.receipt),
                          _buildDropdownItem(
                            'Billed (Discharged)',
                            Icons.assignment_turned_in,
                          ),
                          _buildDropdownItem('Receipts', Icons.payment),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    overlay.insert(_dropdownOverlayEntry!);
    setState(() {
      _isDropdownOpen = true;
    });
  }

  void _closeDropdown() {
    _dropdownOverlayEntry?.remove();
    _dropdownOverlayEntry = null;
    setState(() {
      _isDropdownOpen = false;
    });
  }

  Widget _buildDropdownItem(String title, IconData icon) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          _onDataTypeChanged(title);
          _closeDropdown();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selectedDataType == title
                    ? Colors.deepPurple
                    : Colors.grey.shade700,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: selectedDataType == title
                        ? Colors.deepPurple
                        : Colors.grey.shade800,
                  ),
                ),
              ),
              if (selectedDataType == title)
                Icon(Icons.check, size: 16, color: Colors.deepPurple),
            ],
          ),
        ),
      ),
    );
  }

  void _onDataTypeChanged(String newDataType) {
    if (newDataType != selectedDataType) {
      setState(() {
        selectedDataType = newDataType;
      });
      _fetchDailyData(); // Reload data with new API endpoint
    }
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
    _closeDropdown();
    _dateScrollController.dispose();
    _dataScrollController.dispose();
    super.dispose();
  }

  // COMPLETELY REWRITTEN: API call method with comprehensive error handling
  Future<void> _fetchDailyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // FIXED: Completely safe year extraction
      String year;
      try {
        if (selectedYear.contains(' - ')) {
          final parts = selectedYear.split(' - ');
          year = parts.isNotEmpty ? parts[0].trim() : '2025';
        } else {
          year = selectedYear.trim();
        }

        // Validate year format
        if (year.isEmpty) year = '2025';
        if (!RegExp(r'^\d{4}$').hasMatch(year)) {
          year = '2025'; // Default to 2025 if invalid format
        }
      } catch (e) {
        year = '2025'; // Fallback year
        print('Year parsing error, using default: $e');
      }

      // FIXED: Safe month number conversion
      final monthNumber = _getMonthNumber(widget.selectedMonth);

      // Get endpoint based on selected location
      final endpoint = locationEndpoints[selectedLocation] ?? "300300";

      // Get the appropriate API endpoint based on selected data type
      final apiPath =
          dailyApiEndpoints[selectedDataType] ??
          'billed/daywise/repMonth/repYear';

      // CORRECTED: Construct the API URL for daily data
      final url = Uri.parse(
        'http://111.93.118.27/KmhInternalsApi/skyranger/v1/statics/$apiPath/$endpoint?repMonth=$monthNumber&repYear=$year',
      );

      print('API URL: $url'); // Debug print

      // Make the GET request using http package
      final response = await http
          .get(url, headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        // Parse the JSON response
        final dynamic responseData = json.decode(
          utf8.decode(response.bodyBytes),
        );

        // Transform API data to DailyFinancialData objects
        final List<DailyFinancialData> parsedData = _parseDailyApiResponse(
          responseData,
        );

        setState(() {
          dailyData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception(
          'Failed to load daily data: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading daily data: ${e.toString()}';
        isLoading = false;
        dailyData = [];
      });
      print('API Error: $e'); // Debug print
    }
  }

  // COMPLETELY REWRITTEN: Parse daily API response with comprehensive error handling
  List<DailyFinancialData> _parseDailyApiResponse(dynamic apiData) {
    final List<DailyFinancialData> data = [];

    try {
      if (apiData is List) {
        for (var i = 0; i < apiData.length; i++) {
          try {
            final item = apiData[i];
            if (item is Map<String, dynamic>) {
              // FIXED: Completely safe string extraction
              String reportPeriod = '';
              String date = '';

              try {
                reportPeriod = item['ReportPeriod']?.toString() ?? '';
              } catch (e) {
                reportPeriod = '';
              }

              try {
                date = item['Date']?.toString() ?? '';
              } catch (e) {
                date = '';
              }

              // Use date if available, otherwise use reportPeriod
              String displayDate = date.isNotEmpty ? date : reportPeriod;

              // FIXED: Safe date format handling
              try {
                if (displayDate.contains('2025') && displayDate.length > 10) {
                  final parts = displayDate.split(' ');
                  if (parts.length >= 2) {
                    displayDate = '${parts[0]} ${parts[1]}';
                  }
                }
              } catch (e) {
                // Keep original displayDate if parsing fails
              }

              // Parse amounts and counts from API response with safe defaults
              double cashAmount = 0, creditAmount = 0, totalAmount = 0;
              int cashCount = 0, creditCount = 0, totalCount = 0;

              try {
                cashAmount = _parseAmount(
                  item['CashAmount'] ?? item['Cash'] ?? 0,
                );
              } catch (e) {
                cashAmount = 0;
              }

              try {
                creditAmount = _parseAmount(
                  item['CreditAmount'] ?? item['Credit'] ?? 0,
                );
              } catch (e) {
                creditAmount = 0;
              }

              try {
                totalAmount = _parseAmount(
                  item['TotalAmount'] ?? item['Total'] ?? 0,
                );
              } catch (e) {
                totalAmount = 0;
              }

              try {
                cashCount = _parseInt(
                  item['CashCnt'] ?? item['CashCount'] ?? 0,
                );
              } catch (e) {
                cashCount = 0;
              }

              try {
                creditCount = _parseInt(
                  item['CreditCnt'] ?? item['CreditCount'] ?? 0,
                );
              } catch (e) {
                creditCount = 0;
              }

              try {
                totalCount = _parseInt(
                  item['TotalCnt'] ?? item['TotalCount'] ?? 0,
                );
              } catch (e) {
                totalCount = 0;
              }

              // Determine if this is a summary row
              final isSummary =
                  displayDate.contains('Total') ||
                  displayDate.contains('Average') ||
                  displayDate.contains('Projection') ||
                  displayDate.contains('Grand Total');

              data.add(
                DailyFinancialData(
                  date: displayDate.isEmpty ? "Unknown" : displayDate,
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
          } catch (e) {
            print('Error parsing item $i: $e');
            // Continue with next item instead of stopping
          }
        }
      } else if (apiData is Map<String, dynamic>) {
        try {
          // Handle case where API returns a single object instead of array
          String reportPeriod = '';
          String date = '';

          try {
            reportPeriod = apiData['ReportPeriod']?.toString() ?? '';
          } catch (e) {
            reportPeriod = '';
          }

          try {
            date = apiData['Date']?.toString() ?? '';
          } catch (e) {
            date = '';
          }

          String displayDate = date.isNotEmpty ? date : reportPeriod;

          double cashAmount = 0, creditAmount = 0, totalAmount = 0;
          int cashCount = 0, creditCount = 0, totalCount = 0;

          try {
            cashAmount = _parseAmount(
              apiData['CashAmount'] ?? apiData['Cash'] ?? 0,
            );
          } catch (e) {
            cashAmount = 0;
          }

          try {
            creditAmount = _parseAmount(
              apiData['CreditAmount'] ?? apiData['Credit'] ?? 0,
            );
          } catch (e) {
            creditAmount = 0;
          }

          try {
            totalAmount = _parseAmount(
              apiData['TotalAmount'] ?? apiData['Total'] ?? 0,
            );
          } catch (e) {
            totalAmount = 0;
          }

          try {
            cashCount = _parseInt(
              apiData['CashCnt'] ?? apiData['CashCount'] ?? 0,
            );
          } catch (e) {
            cashCount = 0;
          }

          try {
            creditCount = _parseInt(
              apiData['CreditCnt'] ?? apiData['CreditCount'] ?? 0,
            );
          } catch (e) {
            creditCount = 0;
          }

          try {
            totalCount = _parseInt(
              apiData['TotalCnt'] ?? apiData['TotalCount'] ?? 0,
            );
          } catch (e) {
            totalCount = 0;
          }

          data.add(
            DailyFinancialData(
              date: displayDate.isEmpty ? "Unknown" : displayDate,
              creditAmount: _formatCurrency(creditAmount),
              cashAmount: _formatCurrency(cashAmount),
              totalAmount: _formatCurrency(totalAmount),
              rawCreditAmount: creditAmount,
              rawCashAmount: cashAmount,
              rawTotalAmount: totalAmount,
              cashCount: cashCount,
              creditCount: creditCount,
              totalCount: totalCount,
              isSummary: false,
            ),
          );
        } catch (e) {
          print('Error parsing single object: $e');
        }
      }
    } catch (e) {
      print('Error parsing API response: $e');
      // Return empty list instead of crashing
    }

    return data;
  }

  // FIXED: Month number conversion with comprehensive error handling
  String _getMonthNumber(String monthName) {
    // Handle null or empty month name
    if (monthName.isEmpty) {
      print('Month name is empty, defaulting to 1');
      return '1';
    }

    final months = {
      'January': '1',
      'February': '2',
      'March': '3',
      'April': '4',
      'May': '5',
      'June': '6',
      'July': '7',
      'August': '8',
      'September': '9',
      'October': '10',
      'November': '11',
      'December': '12',
      'Jan': '1',
      'Feb': '2',
      'Mar': '3',
      'Apr': '4',
      'May': '5',
      'Jun': '6',
      'Jul': '7',
      'Aug': '8',
      'Sep': '9',
      'Oct': '10',
      'Nov': '11',
      'Dec': '12',
    };

    try {
      // Clean the month name (remove any extra spaces or year info)
      String cleanMonthName = monthName.trim();

      // FIXED: Safe split operation
      final nameParts = cleanMonthName.split(' ');
      if (nameParts.isNotEmpty) {
        cleanMonthName = nameParts[0];
      }

      cleanMonthName = cleanMonthName.trim();

      final monthNumber = months[cleanMonthName] ?? '1';
      print(
        'Converting month: "$monthName" -> "$cleanMonthName" -> $monthNumber',
      );

      return monthNumber;
    } catch (e) {
      print('Error converting month "$monthName": $e');
      return '1';
    }
  }

  // Helper method to parse amount (handles both string and number formats)
  double _parseAmount(dynamic amount) {
    try {
      if (amount is String) {
        // Remove commas and convert to double
        final cleanAmount = amount.replaceAll(',', '');
        return double.tryParse(cleanAmount) ?? 0.0;
      } else if (amount is int) {
        return amount.toDouble();
      } else if (amount is double) {
        return amount;
      }
      return 0.0;
    } catch (e) {
      print('Error parsing amount: $amount, error: $e');
      return 0.0;
    }
  }

  // Helper method to parse integer values
  int _parseInt(dynamic value) {
    try {
      if (value is String) {
        final cleanValue = value.replaceAll(',', '');
        return int.tryParse(cleanValue) ?? 0;
      } else if (value is int) {
        return value;
      } else if (value is double) {
        return value.round();
      }
      return 0;
    } catch (e) {
      print('Error parsing integer: $value, error: $e');
      return 0;
    }
  }

  // Format currency with Indian numbering system - replace 0 with '-'
  String _formatCurrency(double amount) {
    try {
      if (amount == 0) {
        return '-';
      }
      // Show full number with commas (Indian numbering system)
      return '₹${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
    } catch (e) {
      return '-';
    }
  }

  // Format count - replace 0 with '-'
  String _formatCount(int count) {
    return count == 0 ? '-' : count.toString();
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    int tempSelectedIndex = years.indexOf(selectedYear);

    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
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
                                  yearDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [yearDropdownKey],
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
                                'Year',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                  fontSize: 11,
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
                                selectedYear = tempSelectedYear;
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
        title: CompositedTransformTarget(
          link: _layerLink,
          child: GestureDetector(
            onTap: _toggleDropdown,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Colors.transparent,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$selectedDataType - ${widget.selectedMonth}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _isDropdownOpen
                        ? Icons.arrow_drop_up
                        : Icons.arrow_drop_down,
                    color: Colors.deepPurple,
                    size: 18,
                  ),
                ],
              ),
            ),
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
                      size: 18,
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
        "horizontal_rotated_${widget.selectedMonth}_${widget.selectedYear}_${selectedDataType}_${DateTime.now().millisecondsSinceEpoch}",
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
            selectedMonth: widget.selectedMonth,
            selectedYear: selectedYear,
            selectedLocation: selectedLocation,
            dataType: selectedDataType,
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalDailyView(Size screenSize) {
    return Column(
      children: [
        // Header with Data Type, Month, Year and Location in Deep Purple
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$selectedDataType - ${widget.selectedMonth}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    selectedLocation,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${selectedYear.split(' - ')[0]} - ${selectedYear.split(' - ')[1]}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withOpacity(0.9),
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
          style: const TextStyle(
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
  final String selectedYear;
  final String selectedLocation;
  final String dataType;

  const HorizontalDailyTable({
    super.key,
    required this.dailyData,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
    required this.dataType,
  });

  String _formatCount(int count) {
    return count == 0 ? '-' : count.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Updated header with data type, month, year and location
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$dataType - $selectedMonth',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${selectedYear.split(' - ')[0]} - ${selectedYear.split(' - ')[1]}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                selectedLocation,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withOpacity(0.8),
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

// Keep your existing AnimatedFancyDropdown class exactly as it is...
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
                                  fontSize: 9,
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
                                size: 12,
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
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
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
                        fontSize: 8,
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
