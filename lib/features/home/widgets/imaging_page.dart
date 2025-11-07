// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/home/widgets/imaging_next_page.dart';
import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';

class ImagingPage extends StatefulWidget {
  const ImagingPage({super.key});

  @override
  State<ImagingPage> createState() => _ImagingPageState();
}

class _ImagingPageState extends State<ImagingPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  String selectedMonth = "";
  String selectedMonthName = "";
  List<ImagingData> imagingData = [];
  bool isLoading = true;
  String errorMessage = '';

  // Temporary variables for filter dialog
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025";
  String _tempSelectedMonth = "";
  String _tempSelectedMonthName = "";

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Medavakkam": "500500",
  };

  final List<Map<String, String>> months = [
    {"name": "January", "number": "01"},
    {"name": "February", "number": "02"},
    {"name": "March", "number": "03"},
    {"name": "April", "number": "04"},
    {"name": "May", "number": "05"},
    {"name": "June", "number": "06"},
    {"name": "July", "number": "07"},
    {"name": "August", "number": "08"},
    {"name": "September", "number": "09"},
    {"name": "October", "number": "10"},
    {"name": "November", "number": "11"},
    {"name": "December", "number": "12"},
  ];

  String get currentMonth {
    return DateFormat('MM').format(DateTime.now());
  }

  String get currentMonthName {
    return DateFormat('MMMM').format(DateTime.now());
  }

  @override
  void initState() {
    super.initState();
    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${DateTime.now().year - i + 1}');
    selectedYear = DateFormat('yyyy').format(DateTime.now());
    selectedMonth = currentMonth;
    selectedMonthName = currentMonthName;

    // Initialize temp variables
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;
    _tempSelectedMonth = selectedMonth;
    _tempSelectedMonthName = selectedMonthName;

    _fetchImagingData();
  }

  // Real API method for Imaging Statistics
  Future<void> _fetchImagingData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final year = selectedYear;
      final month = selectedMonth;
      final locationCode = branchLocationMap[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          (userData.isNotEmpty ? userData['LoginId'] : '');
      String authToken = userData.isNotEmpty ? userData['UserAuthToken'] : '';

      Map<String, String> queryParams = {
        "mm": month,
        "yy": year,
        "locationid": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.imaging,
        queryParams: queryParams,
        headers: headers,
      );

      print("API Response Status: ${apiResponse.statusCode}");
      print("API Response Data: ${apiResponse.responce}");

      if (apiResponse.statusCode == 200) {
        final List<dynamic> responseData = apiResponse.responce is List
            ? apiResponse.responce
            : [];
        print("Parsed response length: ${responseData.length}");

        final List<ImagingData> parsedData = _parseApiResponse(responseData);

        setState(() {
          imagingData = parsedData;
          isLoading = false;
        });

        print("Final imaging data length: ${imagingData.length}");
      } else {
        throw Exception(
          'Failed to load data: ${apiResponse.statusCode} - ${apiResponse.responce}',
        );
      }
    } catch (e) {
      print('API Error: $e');
      setState(() {
        isLoading = false;
        errorMessage = 'Failed to load data. Please try again. Error: $e';
        imagingData = [];
      });
    }
  }

  List<ImagingData> _parseApiResponse(List<dynamic> apiData) {
    final List<ImagingData> data = [];
    print("Parsing API data, items count: ${apiData.length}");

    for (var item in apiData) {
      try {
        // Parse the date - handle both "RepDate" format and extract day
        String repDate = '';
        if (item['RepDate'] != null) {
          final String fullDate = item['RepDate'].toString();
          // Extract just the day part from "2025-11-01"
          if (fullDate.contains('-')) {
            final parts = fullDate.split('-');
            if (parts.length >= 3) {
              repDate = parts[2]; // Get the day part
            }
          } else {
            repDate = fullDate;
          }
        }

        // Skip if we couldn't parse a valid day
        if (repDate.isEmpty || !RegExp(r'^\d{1,2}$').hasMatch(repDate)) {
          print("Skipping item with invalid date: ${item['RepDate']}");
          continue;
        }

        data.add(
          ImagingData(
            repDate: repDate,
            ctCount: item['CTCount']?.toString() ?? '0',
            ctAmount: _formatCurrency(_parseAmount(item['CTAmount'] ?? 0)),
            usgCount: item['USGCount']?.toString() ?? '0',
            usgAmount: _formatCurrency(_parseAmount(item['USGAmount'] ?? 0)),
            mriCount: item['MRICount']?.toString() ?? '0',
            mriAmount: _formatCurrency(_parseAmount(item['MRIAmount'] ?? 0)),
            xrayCount: item['XRayCount']?.toString() ?? '0',
            xrayAmount: _formatCurrency(_parseAmount(item['XRayAmount'] ?? 0)),
            othersCount: item['ImageCount']?.toString() ?? '0',
            othersAmount: _formatCurrency(
              _parseAmount(item['ImageAmount'] ?? 0),
            ),
            totalCount: item['TotalCount']?.toString() ?? '0',
            totalAmount: _formatCurrency(
              _parseAmount(item['TotalAmount'] ?? 0),
            ),
            isSummary: false,
          ),
        );

        print("Added data for date: $repDate");
      } catch (e) {
        print('Error parsing item: $e, item: $item');
        continue;
      }
    }

    // Sort by date (numerically)
    data.sort((a, b) => int.parse(a.repDate).compareTo(int.parse(b.repDate)));

    // Add summary rows if we have data
    if (data.isNotEmpty) {
      data.addAll(_calculateSummaryRows(data));
    }

    print("Final parsed data count: ${data.length}");
    return data;
  }

  List<ImagingData> _calculateSummaryRows(List<ImagingData> dailyData) {
    int totalCtCount = 0;
    double totalCtAmount = 0;
    int totalUsgCount = 0;
    double totalUsgAmount = 0;
    int totalMriCount = 0;
    double totalMriAmount = 0;
    int totalXrayCount = 0;
    double totalXrayAmount = 0;
    int totalOthersCount = 0;
    double totalOthersAmount = 0;
    int totalAllCount = 0;
    double totalAllAmount = 0;

    for (var data in dailyData) {
      if (data.isSummary) continue; // Skip existing summary rows

      totalCtCount += int.tryParse(data.ctCount) ?? 0;
      totalCtAmount += _parseAmountFromFormatted(data.ctAmount);
      totalUsgCount += int.tryParse(data.usgCount) ?? 0;
      totalUsgAmount += _parseAmountFromFormatted(data.usgAmount);
      totalMriCount += int.tryParse(data.mriCount) ?? 0;
      totalMriAmount += _parseAmountFromFormatted(data.mriAmount);
      totalXrayCount += int.tryParse(data.xrayCount) ?? 0;
      totalXrayAmount += _parseAmountFromFormatted(data.xrayAmount);
      totalOthersCount += int.tryParse(data.othersCount) ?? 0;
      totalOthersAmount += _parseAmountFromFormatted(data.othersAmount);
      totalAllCount += int.tryParse(data.totalCount) ?? 0;
      totalAllAmount += _parseAmountFromFormatted(data.totalAmount);
    }

    final int daysCount = dailyData.where((d) => !d.isSummary).length;

    return [
      // Total row
      ImagingData(
        repDate: "TOT",
        ctCount: totalCtCount.toString(),
        ctAmount: _formatCurrency(totalCtAmount),
        usgCount: totalUsgCount.toString(),
        usgAmount: _formatCurrency(totalUsgAmount),
        mriCount: totalMriCount.toString(),
        mriAmount: _formatCurrency(totalMriAmount),
        xrayCount: totalXrayCount.toString(),
        xrayAmount: _formatCurrency(totalXrayAmount),
        othersCount: totalOthersCount.toString(),
        othersAmount: _formatCurrency(totalOthersAmount),
        totalCount: totalAllCount.toString(),
        totalAmount: _formatCurrency(totalAllAmount),
        isSummary: true,
      ),
      // Average row
      ImagingData(
        repDate: "AVG",
        ctCount: daysCount > 0 ? (totalCtCount ~/ daysCount).toString() : "0",
        ctAmount: _formatCurrency(
          daysCount > 0 ? totalCtAmount / daysCount : 0,
        ),
        usgCount: daysCount > 0 ? (totalUsgCount ~/ daysCount).toString() : "0",
        usgAmount: _formatCurrency(
          daysCount > 0 ? totalUsgAmount / daysCount : 0,
        ),
        mriCount: daysCount > 0 ? (totalMriCount ~/ daysCount).toString() : "0",
        mriAmount: _formatCurrency(
          daysCount > 0 ? totalMriAmount / daysCount : 0,
        ),
        xrayCount: daysCount > 0
            ? (totalXrayCount ~/ daysCount).toString()
            : "0",
        xrayAmount: _formatCurrency(
          daysCount > 0 ? totalXrayAmount / daysCount : 0,
        ),
        othersCount: daysCount > 0
            ? (totalOthersCount ~/ daysCount).toString()
            : "0",
        othersAmount: _formatCurrency(
          daysCount > 0 ? totalOthersAmount / daysCount : 0,
        ),
        totalCount: daysCount > 0
            ? (totalAllCount ~/ daysCount).toString()
            : "0",
        totalAmount: _formatCurrency(
          daysCount > 0 ? totalAllAmount / daysCount : 0,
        ),
        isSummary: true,
      ),
    ];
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

  double _parseAmountFromFormatted(String formattedAmount) {
    if (formattedAmount == '-' || formattedAmount.isEmpty) return 0.0;
    final cleanAmount = formattedAmount.replaceAll('₹', '').replaceAll(',', '');
    return double.tryParse(cleanAmount) ?? 0.0;
  }

  String _formatCurrency(double amount) {
    if (amount == 0) return '-';
    return '${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  void _showFilterDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              width: MediaQuery.of(context).size.width * 0.9,
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.6,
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

                    // Location Dropdown
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Location',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 50, // Fixed height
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
                            items: branchLocationMap.keys.map((
                              String location,
                            ) {
                              return DropdownMenuItem<String>(
                                value: location,
                                child: Text(
                                  location,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setDialogState(() {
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
                        const Text(
                          'Year',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 50, // Fixed height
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
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setDialogState(() {
                                  _tempSelectedYear = newValue;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Month Dropdown
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Month',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 50, // Fixed height
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade400),
                          ),
                          child: DropdownButton<String>(
                            value: _tempSelectedMonth.isEmpty
                                ? null
                                : _tempSelectedMonth,
                            isExpanded: true,
                            underline: const SizedBox(),
                            hint: const Text(
                              'Select Month',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            items: months.map((Map<String, String> month) {
                              return DropdownMenuItem<String>(
                                value: month["number"],
                                child: Text(
                                  month["name"]!,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                final selectedMonthData = months.firstWhere(
                                  (month) => month["number"] == newValue,
                                  orElse: () => {"name": "", "number": ""},
                                );
                                setDialogState(() {
                                  _tempSelectedMonth = newValue;
                                  _tempSelectedMonthName =
                                      selectedMonthData["name"]!;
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
                                color: Colors.deepPurple.shade400,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Cancel',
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
                              if (_tempSelectedMonth.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please select a month'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                return;
                              }

                              setState(() {
                                selectedLocation = _tempSelectedLocation;
                                selectedYear = _tempSelectedYear;
                                selectedMonth = _tempSelectedMonth;
                                selectedMonthName = _tempSelectedMonthName;
                              });

                              Navigator.of(
                                context,
                              ).pop(); // Close filter dialog
                              _fetchImagingData(); // Fetch new data
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Apply',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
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
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: true,
        elevation: 3,
        title: const Text(
          'Imaging Statistics',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Colors.black,
          ),
        ),
        actions: [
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
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showFilterDialog(context),
              borderRadius: BorderRadius.circular(100),
              child: Container(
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
                  border: Border.all(color: Colors.deepPurple.withOpacity(0.3)),
                ),
                child: Icon(
                  Icons.filter_list_rounded,
                  size: 20,
                  color: Colors.deepPurple,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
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
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _fetchImagingData,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      child: const Text(
                        'Retry',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              )
            : imagingData.isEmpty
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.data_usage, size: 48, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'No data available for selected period',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ],
                ),
              )
            : isHorizontalView
            ? _buildHorizontalView(screenSize)
            : _buildVerticalView(screenSize),
      ),
    );
  }

  Widget _buildHorizontalView(Size screenSize) {
    return SizedBox(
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
          child: ImagingStyleTable(
            imagingData: imagingData,
            selectedYear: selectedYear,
            selectedLocation: selectedLocation,
            currentMonthName: selectedMonthName,
            isHorizontalView: true,
            screenSize: screenSize,
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalView(Size screenSize) {
    return ImagingStyleTable(
      key: ValueKey(
        "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
      ),
      imagingData: imagingData,
      selectedYear: selectedYear,
      selectedLocation: selectedLocation,
      currentMonthName: selectedMonthName,
      isHorizontalView: false,
      screenSize: screenSize,
    );
  }
}

class ImagingStyleTable extends StatelessWidget {
  final List<ImagingData> imagingData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final Size screenSize;

  const ImagingStyleTable({
    super.key,
    required this.imagingData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.screenSize,
  });

  void _onModalityTap(String modality, BuildContext context) {
    // Navigate to detailed page for the modality
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ImagingListScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.deepPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '$currentMonthName $selectedYear',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    selectedLocation,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Note - Updated with red color and smaller font
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              '*MHC investigations excluded',
              style: TextStyle(
                fontSize: 9, // Reduced from 10 to 9
                color: Colors.red.shade900, // Changed to red
                fontWeight: FontWeight.bold, // Made bold
                fontStyle: FontStyle.italic,
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Table Container
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade400, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: _buildTable(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(BuildContext context) {
    if (isHorizontalView) {
      return _buildHorizontalTable(context);
    } else {
      return _buildVerticalTable(context);
    }
  }

  Widget _buildHorizontalTable(BuildContext context) {
    final double dayColumnWidth = 55.0; // Further reduced width
    final double modalityColumnWidth = 115.0; // Further reduced width
    final double totalWidth = dayColumnWidth + (modalityColumnWidth * 6);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: totalWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHorizontalHeader(dayColumnWidth, modalityColumnWidth),
                  ...imagingData.map((data) {
                    return _buildHorizontalDataRow(
                      data,
                      dayColumnWidth,
                      modalityColumnWidth,
                      context,
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHorizontalHeader(
    double dayColumnWidth,
    double modalityColumnWidth,
  ) {
    return Container(
      child: Row(
        children: [
          // Date Column
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(
              horizontal: 3, // Further reduced padding
              vertical: 8, // Further reduced padding
            ),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: const Text(
              'Date',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 9, // Further reduced font size
              ),
            ),
          ),
          // Modality Columns
          _buildHorizontalModalityHeader('CT', modalityColumnWidth),
          _buildHorizontalModalityHeader('USG', modalityColumnWidth),
          _buildHorizontalModalityHeader('MRI', modalityColumnWidth),
          _buildHorizontalModalityHeader('X-Ray', modalityColumnWidth),
          _buildHorizontalModalityHeader('OTHERS', modalityColumnWidth),
          Container(
            width: modalityColumnWidth,
            padding: const EdgeInsets.symmetric(
              horizontal: 3, // Further reduced padding
              vertical: 8, // Further reduced padding
            ),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: const Text(
              'TOT',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 9, // Further reduced font size
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalModalityHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(
        horizontal: 3, // Further reduced padding
        vertical: 6, // Further reduced padding
      ),
      decoration: BoxDecoration(color: Colors.grey.shade300),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 9, // Further reduced font size
            ),
          ),
          const SizedBox(height: 1), // Further reduced spacing
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text(
                'CNT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 8, // Further reduced font size
                ),
              ),
              Text(
                'AMT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 8, // Further reduced font size
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalDataRow(
    ImagingData data,
    double dayColumnWidth,
    double modalityColumnWidth,
    BuildContext context,
  ) {
    final isSummary = data.isSummary;
    final bool isEvenRow = imagingData.indexOf(data) % 2 == 0;
    final Color rowColor = isEvenRow ? Colors.white : Colors.grey.shade100;
    final bool isClickable =
        !isSummary && data.repDate != "TOT" && data.repDate != "AVG";

    return Container(
      color: isSummary ? Colors.blue.shade50 : rowColor,
      child: Row(
        children: [
          // Date Cell - Fixed to have same background color
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(
              horizontal: 3, // Further reduced padding
              vertical: 8, // Further reduced padding
            ),
            decoration: BoxDecoration(
              color: isSummary ? Colors.blue.shade50 : rowColor,
            ),
            child: Text(
              data.repDate,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isSummary ? Colors.blue.shade800 : Colors.blue.shade700,
                fontSize: 9, // Further reduced font size
              ),
            ),
          ),
          // Modality Cells - Only CNT columns are clickable for non-summary rows
          _buildHorizontalModalityCell(
            data.ctCount,
            data.ctAmount,
            modalityColumnWidth,
            isSummary,
            isClickable ? () => _onModalityTap('CT', context) : null,
            rowColor,
          ),
          _buildHorizontalModalityCell(
            data.usgCount,
            data.usgAmount,
            modalityColumnWidth,
            isSummary,
            isClickable ? () => _onModalityTap('USG', context) : null,
            rowColor,
          ),
          _buildHorizontalModalityCell(
            data.mriCount,
            data.mriAmount,
            modalityColumnWidth,
            isSummary,
            isClickable ? () => _onModalityTap('MRI', context) : null,
            rowColor,
          ),
          _buildHorizontalModalityCell(
            data.xrayCount,
            data.xrayAmount,
            modalityColumnWidth,
            isSummary,
            isClickable ? () => _onModalityTap('X-Ray', context) : null,
            rowColor,
          ),
          _buildHorizontalModalityCell(
            data.othersCount,
            data.othersAmount,
            modalityColumnWidth,
            isSummary,
            isClickable ? () => _onModalityTap('OTHERS', context) : null,
            rowColor,
          ),
          _buildHorizontalModalityCell(
            data.totalCount,
            data.totalAmount,
            modalityColumnWidth,
            isSummary,
            null, // Total column never clickable
            rowColor,
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalModalityCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    VoidCallback? onTap,
    Color rowColor,
  ) {
    final isClickable = onTap != null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(
          horizontal: 3, // Further reduced padding
          vertical: 6, // Further reduced padding
        ),
        decoration: BoxDecoration(
          color: isSummary ? Colors.blue.shade50 : rowColor,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // CNT column - clickable
            GestureDetector(
              onTap: onTap,
              child: Container(
                width: width * 0.4,
                padding: const EdgeInsets.symmetric(vertical: 3), // Reduced
                decoration: BoxDecoration(
                  color: isClickable
                      ? Colors.yellow.withOpacity(0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(3), // Reduced
                ),
                child: Text(
                  count,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSummary
                        ? Colors.blue.shade800
                        : Colors.deepPurple.shade800,
                    fontSize: 8, // Further reduced font size
                  ),
                ),
              ),
            ),
            // AMT column - never clickable
            Container(
              width: width * 0.6,
              padding: const EdgeInsets.symmetric(vertical: 3), // Reduced
              child: Text(
                amount,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSummary
                      ? Colors.blue.shade800
                      : Colors.deepPurple.shade800,
                  fontSize: 8, // Further reduced font size
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerticalTable(BuildContext context) {
    final double dayColumnWidth = 55.0; // Further reduced width
    final double modalityColumnWidth = 115.0; // Further reduced width
    final double totalTableWidth = dayColumnWidth + (modalityColumnWidth * 6);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: totalTableWidth,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date Column
                  _buildDayColumn(dayColumnWidth),
                  // Modality Columns
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Headers
                        Container(
                          height: 45, // Further reduced height
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(8),
                            ),
                          ),
                          child: _buildModalityHeaders(modalityColumnWidth),
                        ),
                        // Data Rows
                        ...imagingData.map(
                          (data) => _buildModalityDataRow(
                            data,
                            modalityColumnWidth,
                            context,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDayColumn(double width) {
    return SizedBox(
      width: width,
      child: Column(
        children: [
          // Header
          Container(
            width: width,
            height: 45, // Further reduced height
            padding: const EdgeInsets.symmetric(
              horizontal: 3, // Further reduced padding
              vertical: 8, // Further reduced padding
            ),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: const Text(
              'Date',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 9, // Further reduced font size
              ),
            ),
          ),
          // Data Cells
          ...imagingData.map((data) {
            final isSummary = data.isSummary;
            final bool isEvenRow = imagingData.indexOf(data) % 2 == 0;
            final Color rowColor = isEvenRow
                ? Colors.white
                : Colors.grey.shade100;
            final bool isLastRow =
                imagingData.indexOf(data) == imagingData.length - 1;

            return Container(
              height: 45, // Further reduced height
              width: width,
              decoration: BoxDecoration(
                color: isSummary ? Colors.blue.shade50 : rowColor,
                border: Border(
                  bottom: isLastRow
                      ? BorderSide.none
                      : BorderSide(color: Colors.grey.shade300, width: 1),
                ),
              ),
              child: Center(
                child: Text(
                  data.repDate,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSummary
                        ? Colors.blue.shade800
                        : Colors.blue.shade700,
                    fontSize: 9, // Further reduced font size
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildModalityHeaders(double modalityColumnWidth) {
    return Row(
      children: [
        _buildModalityHeaderCell('CT', modalityColumnWidth),
        _buildModalityHeaderCell('USG', modalityColumnWidth),
        _buildModalityHeaderCell('MRI', modalityColumnWidth),
        _buildModalityHeaderCell('X-Ray', modalityColumnWidth),
        _buildModalityHeaderCell('OTHERS', modalityColumnWidth),
        _buildModalityHeaderCell('TOT', modalityColumnWidth),
      ],
    );
  }

  Widget _buildModalityHeaderCell(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(
        horizontal: 3, // Further reduced padding
        vertical: 6, // Further reduced padding
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center, // Center align vertically
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 9, // Further reduced font size
            ),
          ),
          const SizedBox(height: 1), // Further reduced spacing
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text(
                'CNT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 8, // Further reduced font size
                ),
              ),
              Text(
                'AMT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 8, // Further reduced font size
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModalityDataRow(
    ImagingData data,
    double modalityColumnWidth,
    BuildContext context,
  ) {
    final isSummary = data.isSummary;
    final bool isEvenRow = imagingData.indexOf(data) % 2 == 0;
    final Color rowColor = isEvenRow ? Colors.white : Colors.grey.shade100;
    final bool isLastRow = imagingData.indexOf(data) == imagingData.length - 1;
    final bool isClickable =
        !isSummary && data.repDate != "TOT" && data.repDate != "AVG";

    return Container(
      height: 45, // Further reduced height
      color: isSummary ? Colors.blue.shade50 : rowColor,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch, // Ensure full height
        children: [
          _buildModalityDataCell(
            data.ctCount,
            data.ctAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
            isClickable ? () => _onModalityTap('CT', context) : null,
            rowColor,
          ),
          _buildModalityDataCell(
            data.usgCount,
            data.usgAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
            isClickable ? () => _onModalityTap('USG', context) : null,
            rowColor,
          ),
          _buildModalityDataCell(
            data.mriCount,
            data.mriAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
            isClickable ? () => _onModalityTap('MRI', context) : null,
            rowColor,
          ),
          _buildModalityDataCell(
            data.xrayCount,
            data.xrayAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
            isClickable ? () => _onModalityTap('X-Ray', context) : null,
            rowColor,
          ),
          _buildModalityDataCell(
            data.othersCount,
            data.othersAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
            isClickable ? () => _onModalityTap('OTHERS', context) : null,
            rowColor,
          ),
          _buildModalityDataCell(
            data.totalCount,
            data.totalAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
            null, // Total column never clickable
            rowColor,
          ),
        ],
      ),
    );
  }

  Widget _buildModalityDataCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    bool isLastRow,
    VoidCallback? onTap,
    Color rowColor,
  ) {
    final isClickable = onTap != null;

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(
        horizontal: 3, // Further reduced padding
        vertical: 6, // Further reduced padding
      ),
      decoration: BoxDecoration(
        color: isSummary ? Colors.blue.shade50 : rowColor,
        border: Border(
          right: BorderSide(color: Colors.grey.shade300, width: 1),
          bottom: isLastRow
              ? BorderSide.none
              : BorderSide(color: Colors.grey.shade300, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        crossAxisAlignment:
            CrossAxisAlignment.center, // Center align vertically
        children: [
          // CNT column - clickable
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: width * 0.4,
              padding: const EdgeInsets.symmetric(vertical: 3), // Reduced
              decoration: BoxDecoration(
                color: isClickable
                    ? Colors.yellow.withOpacity(0.2)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(3), // Reduced
              ),
              child: Text(
                count,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSummary
                      ? Colors.blue.shade800
                      : Colors.deepPurple.shade800,
                  fontSize: 8, // Further reduced font size
                ),
              ),
            ),
          ),
          // AMT column - never clickable
          Container(
            width: width * 0.6,
            padding: const EdgeInsets.symmetric(vertical: 3), // Reduced
            child: Text(
              amount,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isSummary
                    ? Colors.blue.shade800
                    : Colors.deepPurple.shade800,
                fontSize: 8, // Further reduced font size
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ImagingData {
  final String repDate;
  final String ctCount;
  final String ctAmount;
  final String usgCount;
  final String usgAmount;
  final String mriCount;
  final String mriAmount;
  final String xrayCount;
  final String xrayAmount;
  final String othersCount;
  final String othersAmount;
  final String totalCount;
  final String totalAmount;
  final bool isSummary;

  const ImagingData({
    required this.repDate,
    required this.ctCount,
    required this.ctAmount,
    required this.usgCount,
    required this.usgAmount,
    required this.mriCount,
    required this.mriAmount,
    required this.xrayCount,
    required this.xrayAmount,
    required this.othersCount,
    required this.othersAmount,
    required this.totalCount,
    required this.totalAmount,
    this.isSummary = false,
  });
}
