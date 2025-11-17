// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/home/widgets/imaging_next_page.dart';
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

  // Scroll controllers for synchronized scrolling
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();
  final ScrollController _horizontalHeaderScrollController = ScrollController();
  final ScrollController _horizontalDataScrollController = ScrollController();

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
    {"name": "January", "abbr": "Jan", "number": "01"},
    {"name": "February", "abbr": "Feb", "number": "02"},
    {"name": "March", "abbr": "Mar", "number": "03"},
    {"name": "April", "abbr": "Apr", "number": "04"},
    {"name": "May", "abbr": "May", "number": "05"},
    {"name": "June", "abbr": "Jun", "number": "06"},
    {"name": "July", "abbr": "Jul", "number": "07"},
    {"name": "August", "abbr": "Aug", "number": "08"},
    {"name": "September", "abbr": "Sep", "number": "09"},
    {"name": "October", "abbr": "Oct", "number": "10"},
    {"name": "November", "abbr": "Nov", "number": "11"},
    {"name": "December", "abbr": "Dec", "number": "12"},
  ];

  String get currentMonth {
    return DateFormat('MM').format(DateTime.now());
  }

  String get currentMonthName {
    return _getMonthAbbreviation(DateFormat('MMMM').format(DateTime.now()));
  }

  // Helper method to get month abbreviation
  String _getMonthAbbreviation(String fullMonthName) {
    try {
      final month = months.firstWhere(
        (m) => m["name"] == fullMonthName,
        orElse: () => {"abbr": fullMonthName.substring(0, 3)},
      );
      return month["abbr"] ?? fullMonthName.substring(0, 3);
    } catch (e) {
      return fullMonthName.substring(0, 3);
    }
  }

  // Add this to track if the widget is mounted
  bool _isMounted = false;

  @override
  void initState() {
    super.initState();
    _isMounted = true;

    try {
      // Generate years from current year down to 2014
      final currentYear = DateTime.now().year;
      years = List.generate(12, (i) => '${currentYear - i}');

      selectedYear = DateFormat('yyyy').format(DateTime.now());
      selectedMonth = currentMonth;
      selectedMonthName = currentMonthName;

      // Initialize temp variables
      _tempSelectedLocation = selectedLocation;
      _tempSelectedYear = selectedYear;
      _tempSelectedMonth = selectedMonth;
      _tempSelectedMonthName = selectedMonthName;

      _setupScrollSync();
      _fetchImagingData();
    } catch (e) {
      _safeSetState(() {
        isLoading = false;
        errorMessage = 'Initialization error: $e';
      });
    }
  }

  void _setupScrollSync() {
    // Sync vertical scrolling between date and data columns
    _dateScrollController.addListener(() {
      if (_dateScrollController.hasClients &&
          _dataScrollController.hasClients &&
          _dateScrollController.offset != _dataScrollController.offset) {
        _dataScrollController.jumpTo(_dateScrollController.offset);
      }
    });

    _dataScrollController.addListener(() {
      if (_dataScrollController.hasClients &&
          _dateScrollController.hasClients &&
          _dataScrollController.offset != _dateScrollController.offset) {
        _dateScrollController.jumpTo(_dataScrollController.offset);
      }
    });

    // Sync horizontal scrolling between header and data
    _horizontalHeaderScrollController.addListener(() {
      if (_horizontalHeaderScrollController.hasClients &&
          _horizontalDataScrollController.hasClients &&
          _horizontalHeaderScrollController.offset !=
              _horizontalDataScrollController.offset) {
        _horizontalDataScrollController.jumpTo(
          _horizontalHeaderScrollController.offset,
        );
      }
    });

    _horizontalDataScrollController.addListener(() {
      if (_horizontalDataScrollController.hasClients &&
          _horizontalHeaderScrollController.hasClients &&
          _horizontalDataScrollController.offset !=
              _horizontalHeaderScrollController.offset) {
        _horizontalHeaderScrollController.jumpTo(
          _horizontalDataScrollController.offset,
        );
      }
    });
  }

  @override
  void dispose() {
    _isMounted = false;
    _dateScrollController.dispose();
    _dataScrollController.dispose();
    _horizontalHeaderScrollController.dispose();
    _horizontalDataScrollController.dispose();
    super.dispose();
  }

  // Safe setState method to prevent calling setState after dispose
  void _safeSetState(VoidCallback fn) {
    if (_isMounted) {
      setState(fn);
    }
  }

  // Safe method to get user ID from shared preferences
  Future<int> _getUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // First try to get from firstId
      final firstId = prefs.getInt('firstId');
      if (firstId != null) {
        return firstId;
      }

      // Then try from loginData
      final String userJsonData = prefs.getString('loginData') ?? "{}";
      final Map<String, dynamic> userData = jsonDecode(userJsonData);

      if (userData.isNotEmpty && userData.containsKey('LoginId')) {
        final loginId = userData['LoginId'];
        if (loginId is int) return loginId;
        if (loginId is String) return int.tryParse(loginId) ?? 0;
      }

      return 0;
    } catch (e) {
      print('Error getting user ID: $e');
      return 0;
    }
  }

  // Safe method to get auth token
  Future<String> _getAuthToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String userJsonData = prefs.getString('loginData') ?? "{}";
      final Map<String, dynamic> userData = jsonDecode(userJsonData);

      if (userData.isNotEmpty && userData.containsKey('UserAuthToken')) {
        return userData['UserAuthToken']?.toString() ?? '';
      }

      return '';
    } catch (e) {
      print('Error getting auth token: $e');
      return '';
    }
  }

  // Real API method for Imaging Statistics
  Future<void> _fetchImagingData() async {
    _safeSetState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final year = selectedYear;
      final month = selectedMonth;
      final locationCode = branchLocationMap[selectedLocation] ?? "300300";

      if (month.isEmpty) {
        throw Exception('Please select a month');
      }

      final userId = await _getUserId();
      final authToken = await _getAuthToken();

      final Map<String, String> queryParams = {
        "mm": month,
        "yy": year,
        "locationid": locationCode,
      };

      final Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      print("Fetching imaging data with params: $queryParams");

      final apiResponse = await ApiService()
          .get(ApiEndpoints.imaging, queryParams: queryParams, headers: headers)
          .timeout(const Duration(seconds: 30));

      print("API Response Status: ${apiResponse.statusCode}");

      if (apiResponse.statusCode == 200) {
        final List<dynamic> responseData = apiResponse.responce is List
            ? apiResponse.responce
            : [];

        print("Parsed response length: ${responseData.length}");

        final List<ImagingData> parsedData = _parseApiResponse(responseData);

        _safeSetState(() {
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
      _safeSetState(() {
        isLoading = false;
        errorMessage = 'Failed to load data. Please try again.';
        if (e is TimeoutException) {
          errorMessage = 'Request timeout. Please check your connection.';
        }
        imagingData = [];
      });
    }
  }

  List<ImagingData> _parseApiResponse(List<dynamic> apiData) {
    final List<ImagingData> data = [];
    print("Parsing API data, items count: ${apiData.length}");

    try {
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
                // Remove any time part if present
                if (repDate.contains(' ')) {
                  repDate = repDate.split(' ')[0];
                }
                // Remove leading zeros
                repDate = int.tryParse(repDate)?.toString() ?? repDate;
              }
            } else {
              repDate = fullDate;
            }
          }

          // Skip if we couldn't parse a valid day (1-31)
          if (repDate.isEmpty ||
              !RegExp(r'^\d{1,2}$').hasMatch(repDate) ||
              int.tryParse(repDate) == null ||
              int.parse(repDate) < 1 ||
              int.parse(repDate) > 31) {
            print("Skipping item with invalid date: ${item['RepDate']}");
            continue;
          }

          data.add(
            ImagingData(
              repDate: repDate,
              ctCount: _safeParseCount(item['CTCount']),
              ctAmount: _formatIndianCurrency(_parseAmount(item['CTAmount'])),
              usgCount: _safeParseCount(item['USGCount']),
              usgAmount: _formatIndianCurrency(_parseAmount(item['USGAmount'])),
              mriCount: _safeParseCount(item['MRICount']),
              mriAmount: _formatIndianCurrency(_parseAmount(item['MRIAmount'])),
              xrayCount: _safeParseCount(item['XRayCount']),
              xrayAmount: _formatIndianCurrency(
                _parseAmount(item['XRayAmount']),
              ),
              othersCount: _safeParseCount(item['ImageCount']),
              othersAmount: _formatIndianCurrency(
                _parseAmount(item['ImageAmount']),
              ),
              totalCount: _safeParseCount(item['TotalCount']),
              totalAmount: _formatIndianCurrency(
                _parseAmount(item['TotalAmount']),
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
      data.sort((a, b) {
        final aDate = int.tryParse(a.repDate) ?? 0;
        final bDate = int.tryParse(b.repDate) ?? 0;
        return aDate.compareTo(bDate);
      });

      // Add summary rows if we have data
      if (data.isNotEmpty) {
        data.addAll(_calculateSummaryRows(data));
      }

      print("Final parsed data count: ${data.length}");
      return data;
    } catch (e) {
      print('Error in parseApiResponse: $e');
      return [];
    }
  }

  String _safeParseCount(dynamic count) {
    try {
      if (count == null) return '0';
      if (count is int) return count.toString();
      if (count is String) {
        return int.tryParse(count)?.toString() ?? '0';
      }
      if (count is double) return count.toInt().toString();
      return '0';
    } catch (e) {
      return '0';
    }
  }

  List<ImagingData> _calculateSummaryRows(List<ImagingData> dailyData) {
    try {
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
          ctAmount: _formatIndianCurrency(totalCtAmount),
          usgCount: totalUsgCount.toString(),
          usgAmount: _formatIndianCurrency(totalUsgAmount),
          mriCount: totalMriCount.toString(),
          mriAmount: _formatIndianCurrency(totalMriAmount),
          xrayCount: totalXrayCount.toString(),
          xrayAmount: _formatIndianCurrency(totalXrayAmount),
          othersCount: totalOthersCount.toString(),
          othersAmount: _formatIndianCurrency(totalOthersAmount),
          totalCount: totalAllCount.toString(),
          totalAmount: _formatIndianCurrency(totalAllAmount),
          isSummary: true,
        ),
        // Average row
        ImagingData(
          repDate: "AVG",
          ctCount: daysCount > 0 ? (totalCtCount ~/ daysCount).toString() : "0",
          ctAmount: _formatIndianCurrency(
            daysCount > 0 ? totalCtAmount / daysCount : 0,
          ),
          usgCount: daysCount > 0
              ? (totalUsgCount ~/ daysCount).toString()
              : "0",
          usgAmount: _formatIndianCurrency(
            daysCount > 0 ? totalUsgAmount / daysCount : 0,
          ),
          mriCount: daysCount > 0
              ? (totalMriCount ~/ daysCount).toString()
              : "0",
          mriAmount: _formatIndianCurrency(
            daysCount > 0 ? totalMriAmount / daysCount : 0,
          ),
          xrayCount: daysCount > 0
              ? (totalXrayCount ~/ daysCount).toString()
              : "0",
          xrayAmount: _formatIndianCurrency(
            daysCount > 0 ? totalXrayAmount / daysCount : 0,
          ),
          othersCount: daysCount > 0
              ? (totalOthersCount ~/ daysCount).toString()
              : "0",
          othersAmount: _formatIndianCurrency(
            daysCount > 0 ? totalOthersAmount / daysCount : 0,
          ),
          totalCount: daysCount > 0
              ? (totalAllCount ~/ daysCount).toString()
              : "0",
          totalAmount: _formatIndianCurrency(
            daysCount > 0 ? totalAllAmount / daysCount : 0,
          ),
          isSummary: true,
        ),
      ];
    } catch (e) {
      print('Error calculating summary rows: $e');
      return [];
    }
  }

  double _parseAmount(dynamic amount) {
    try {
      if (amount == null) return 0.0;
      if (amount is String) {
        return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
      } else if (amount is int) {
        return amount.toDouble();
      } else if (amount is double) {
        return amount;
      }
      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  double _parseAmountFromFormatted(String formattedAmount) {
    try {
      if (formattedAmount == '-' || formattedAmount.isEmpty) return 0.0;
      final cleanAmount = formattedAmount
          .replaceAll('₹', '')
          .replaceAll(',', '');
      return double.tryParse(cleanAmount) ?? 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  String _formatIndianCurrency(double amount) {
    try {
      if (amount == 0) return '-';

      // Convert to string and split into integer and decimal parts
      String amountStr = amount.toStringAsFixed(0);

      // Handle negative numbers
      bool isNegative = false;
      if (amountStr.startsWith('-')) {
        isNegative = true;
        amountStr = amountStr.substring(1);
      }

      // Indian numbering system: 4,65,837 format
      String result = '';
      int len = amountStr.length;

      // Process last 3 digits
      if (len > 3) {
        result = ',${amountStr.substring(len - 3)}';
        len = len - 3;
      } else {
        result = amountStr;
        len = 0;
      }

      // Process remaining digits in pairs of 2
      while (len > 0) {
        if (len > 2) {
          result = ',${amountStr.substring(len - 2, len)}$result';
          len = len - 2;
        } else {
          result = amountStr.substring(0, len) + result;
          len = 0;
        }
      }

      // Add negative sign if needed
      if (isNegative) {
        result = '-$result';
      }

      return result;
    } catch (e) {
      return '-';
    }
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
                    Text(
                      'Filter',
                      style: GoogleFonts.poppins(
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
                        Text(
                          'Location',
                          style: GoogleFonts.poppins(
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
                                  style: GoogleFonts.poppins(fontSize: 14),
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
                        Text(
                          'Year',
                          style: GoogleFonts.poppins(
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
                                  style: GoogleFonts.poppins(fontSize: 14),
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
                        Text(
                          'Month',
                          style: GoogleFonts.poppins(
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
                            hint: Text(
                              'Select Month',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            items: months.map((Map<String, String> month) {
                              return DropdownMenuItem<String>(
                                value: month["number"],
                                child: Text(
                                  month["abbr"]!, // Use abbreviated month name
                                  style: GoogleFonts.poppins(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                final selectedMonthData = months.firstWhere(
                                  (month) => month["number"] == newValue,
                                  orElse: () => {"abbr": "", "number": ""},
                                );
                                setDialogState(() {
                                  _tempSelectedMonth = newValue;
                                  _tempSelectedMonthName =
                                      selectedMonthData["abbr"]!;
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
                            child: Text(
                              'Cancel',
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
                              if (_tempSelectedMonth.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please select a month'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                return;
                              }

                              _safeSetState(() {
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
                            child: Text(
                              'Apply',
                              style: GoogleFonts.poppins(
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

  // Handle modality cell tap with proper arguments
  void _onModalityTap(String modality, String date, BuildContext context) {
    print('Tapped on $modality for date $date');

    try {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ImagingListScreen(
            selectedDay: date,
            selectedLocation: selectedLocation,
            selectedCategory: modality,
            selectedYear: selectedYear,
            selectedMonth: selectedMonth,
            monthName: selectedMonthName,
          ),
        ),
      );
    } catch (e) {
      print('Error navigating to details: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening details: $e'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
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
          'Imaging Statistics',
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
                  _safeSetState(() => isHorizontalView = !isHorizontalView),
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
            : imagingData.isEmpty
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
                  'Loading..',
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
              onPressed: _fetchImagingData,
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
              'No imaging data available for selected period',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchImagingData,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
              ),
              child: Text('Refresh', style: GoogleFonts.poppins(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalView() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.all(12),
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
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$selectedMonthName - $selectedYear',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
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

            // Note
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                '*MHC investigations excluded',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.red.shade900,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Table
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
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
                child: RotatedBox(
                  quarterTurns: 1,
                  child: _buildHorizontalTable(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalTable() {
    final double dateColumnWidth = 90.0;
    final double modalityColumnWidth = 160.0;
    final double totalWidth = dateColumnWidth + (modalityColumnWidth * 6);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Date Column
        Container(
          width: dateColumnWidth,
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: Colors.grey.shade300, width: 1),
            ),
          ),
          child: _buildHorizontalDateColumn(dateColumnWidth),
        ),
        // Scrollable Modality Columns
        Expanded(
          child: Column(
            children: [
              // Fixed Header Row with horizontal scrolling
              Container(
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(8),
                  ),
                ),
                child: SingleChildScrollView(
                  controller: _horizontalHeaderScrollController,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: totalWidth - dateColumnWidth,
                    child: _buildHorizontalModalityHeaders(modalityColumnWidth),
                  ),
                ),
              ),
              // Scrollable Data Rows
              Expanded(
                child: SingleChildScrollView(
                  controller: _dataScrollController,
                  child: SingleChildScrollView(
                    controller: _horizontalDataScrollController,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: totalWidth - dateColumnWidth,
                      child: _buildHorizontalModalityContent(
                        modalityColumnWidth,
                      ),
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

  Widget _buildHorizontalDateColumn(double dateColumnWidth) {
    return Column(
      children: [
        // Date Header
        Container(
          height: 60,
          width: dateColumnWidth,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(8)),
          ),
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
        // Date Data Rows
        Expanded(
          child: SingleChildScrollView(
            controller: _dateScrollController,
            child: Column(
              children: imagingData.asMap().entries.map((entry) {
                final index = entry.key;
                final data = entry.value;
                final isSummaryRow = data.isSummary;
                final bool isEvenRow = index % 2 == 0;
                final backgroundColor = isEvenRow
                    ? Colors.white
                    : Colors.grey.shade50;

                return Container(
                  height: 50,
                  width: dateColumnWidth,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSummaryRow ? Colors.blue.shade50 : backgroundColor,
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.grey.shade200,
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      data.repDate,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        color: isSummaryRow
                            ? Colors.blue.shade800
                            : Colors.blue.shade700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalModalityHeaders(double modalityColumnWidth) {
    return Row(
      children: [
        // CT Header
        _buildHorizontalModalityHeader('CT', modalityColumnWidth),
        // USG Header
        _buildHorizontalModalityHeader('USG', modalityColumnWidth),
        // MRI Header
        _buildHorizontalModalityHeader('MRI', modalityColumnWidth),
        // X-Ray Header
        _buildHorizontalModalityHeader('X-RAY', modalityColumnWidth),
        // Others Header
        _buildHorizontalModalityHeader('OTHERS', modalityColumnWidth),
        // Total Header
        Container(
          width: modalityColumnWidth,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'TOTAL',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text(
                    'CNT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'AMT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalModalityHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Text(
                'CNT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 10,
                ),
              ),
              Text(
                'AMT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalModalityContent(double modalityColumnWidth) {
    return Column(
      children: imagingData.asMap().entries.map((entry) {
        final index = entry.key;
        final data = entry.value;
        final isSummaryRow = data.isSummary;
        final bool isEvenRow = index % 2 == 0;
        final backgroundColor = isEvenRow ? Colors.white : Colors.grey.shade50;
        final bool isClickable =
            !isSummaryRow && data.repDate != "TOT" && data.repDate != "AVG";

        return Container(
          height: 50,
          decoration: BoxDecoration(
            color: isSummaryRow ? Colors.blue.shade50 : backgroundColor,
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade200, width: 0.5),
            ),
          ),
          child: Row(
            children: [
              // CT Data
              _buildHorizontalModalityCell(
                data.ctCount,
                data.ctAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('CT', data.repDate, context)
                    : null,
              ),
              // USG Data
              _buildHorizontalModalityCell(
                data.usgCount,
                data.usgAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('USG', data.repDate, context)
                    : null,
              ),
              // MRI Data
              _buildHorizontalModalityCell(
                data.mriCount,
                data.mriAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('MRI', data.repDate, context)
                    : null,
              ),
              // X-Ray Data
              _buildHorizontalModalityCell(
                data.xrayCount,
                data.xrayAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('X-Ray', data.repDate, context)
                    : null,
              ),
              // Others Data
              _buildHorizontalModalityCell(
                data.othersCount,
                data.othersAmount,
                modalityColumnWidth,
                isSummaryRow,
                isClickable
                    ? () => _onModalityTap('OTHERS', data.repDate, context)
                    : null,
              ),
              // Total Data
              _buildHorizontalModalityCell(
                data.totalCount,
                data.totalAmount,
                modalityColumnWidth,
                isSummaryRow,
                null,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHorizontalModalityCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    VoidCallback? onTap,
  ) {
    final isClickable = onTap != null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            // CNT column
            GestureDetector(
              onTap: onTap,
              child: Container(
                width: width * 0.4,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isClickable
                      ? Colors.yellow.withOpacity(0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  count,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: isSummary
                        ? Colors.blue.shade800
                        : Colors.deepPurple.shade800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            // AMT column
            Container(
              width: width * 0.6,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                amount,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: isSummary
                      ? Colors.blue.shade800
                      : Colors.deepPurple.shade800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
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
                '$selectedMonthName - $selectedYear',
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
        const SizedBox(height: 8),
        // Note
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            '*MHC investigations excluded',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.red.shade900,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
        const SizedBox(height: 8),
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
            child: ImagingStyleTable(
              imagingData: imagingData,
              selectedYear: selectedYear,
              selectedLocation: selectedLocation,
              currentMonthName: selectedMonthName,
              isHorizontalView: false,
              dateScrollController: _dateScrollController,
              dataScrollController: _dataScrollController,
              onModalityTap: _onModalityTap,
            ),
          ),
        ),
      ],
    );
  }
}

class ImagingStyleTable extends StatelessWidget {
  final List<ImagingData> imagingData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final ScrollController dateScrollController;
  final ScrollController dataScrollController;
  final Function(String, String, BuildContext)? onModalityTap;

  const ImagingStyleTable({
    super.key,
    required this.imagingData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.dateScrollController,
    required this.dataScrollController,
    this.onModalityTap,
  });

  @override
  Widget build(BuildContext context) {
    final double dateColumnWidth = 80.0;
    final double modalityColumnWidth = 140.0;
    final double totalWidth = dateColumnWidth + (modalityColumnWidth * 6);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Date Column
        Container(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: Colors.grey.shade300, width: 1),
            ),
          ),
          child: _buildDateColumn(dateColumnWidth),
        ),
        // Scrollable Modality Columns
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: totalWidth - dateColumnWidth,
              child: Column(
                children: [
                  // Header
                  Container(
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(8),
                      ),
                    ),
                    child: _buildModalityHeaders(modalityColumnWidth),
                  ),
                  // Data Rows
                  _buildModalityDataRows(modalityColumnWidth, context),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDateColumn(double dateColumnWidth) {
    return SizedBox(
      width: dateColumnWidth,
      child: Column(
        children: [
          // Date Header
          Container(
            width: dateColumnWidth,
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: Text(
              'Date',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.black,
              ),
            ),
          ),
          // Date Data Rows
          Expanded(
            child: SingleChildScrollView(
              controller: dateScrollController,
              child: Column(
                children: imagingData.asMap().entries.map((entry) {
                  final index = entry.key;
                  final data = entry.value;
                  final isSummary = data.isSummary;
                  final bool isEvenRow = index % 2 == 0;
                  final Color backgroundColor = isEvenRow
                      ? Colors.white
                      : Colors.grey.shade50;

                  return Container(
                    height: 50,
                    width: dateColumnWidth,
                    color: isSummary ? Colors.blue.shade50 : backgroundColor,
                    child: Center(
                      child: Text(
                        data.repDate,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: isSummary
                              ? Colors.blue.shade800
                              : Colors.blue.shade700,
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
    );
  }

  Widget _buildModalityHeaders(double modalityColumnWidth) {
    return Row(
      children: [
        _buildModalityHeader('CT', modalityColumnWidth),
        _buildModalityHeader('USG', modalityColumnWidth),
        _buildModalityHeader('MRI', modalityColumnWidth),
        _buildModalityHeader('X-Ray', modalityColumnWidth),
        _buildModalityHeader('OTHERS', modalityColumnWidth),
        Container(
          width: modalityColumnWidth,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'TOT',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text(
                    'CNT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    'AMT',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                      color: Colors.black,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModalityHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.bold,
              fontSize: 11,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Text(
                'CNT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                  color: Colors.black,
                ),
              ),
              Text(
                'AMT',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                  color: Colors.black,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModalityDataRows(
    double modalityColumnWidth,
    BuildContext context,
  ) {
    return Expanded(
      child: SingleChildScrollView(
        controller: dataScrollController,
        child: Column(
          children: imagingData.asMap().entries.map((entry) {
            final index = entry.key;
            final data = entry.value;
            final isSummary = data.isSummary;
            final bool isEvenRow = index % 2 == 0;
            final Color backgroundColor = isEvenRow
                ? Colors.white
                : Colors.grey.shade50;
            final bool isClickable =
                !isSummary && data.repDate != "TOT" && data.repDate != "AVG";

            return Container(
              height: 50,
              color: isSummary ? Colors.blue.shade50 : backgroundColor,
              child: Row(
                children: [
                  _buildModalityDataCell(
                    data.ctCount,
                    data.ctAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () => onModalityTap?.call('CT', data.repDate, context)
                        : null,
                  ),
                  _buildModalityDataCell(
                    data.usgCount,
                    data.usgAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () =>
                              onModalityTap?.call('USG', data.repDate, context)
                        : null,
                  ),
                  _buildModalityDataCell(
                    data.mriCount,
                    data.mriAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () =>
                              onModalityTap?.call('MRI', data.repDate, context)
                        : null,
                  ),
                  _buildModalityDataCell(
                    data.xrayCount,
                    data.xrayAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () => onModalityTap?.call(
                            'X-Ray',
                            data.repDate,
                            context,
                          )
                        : null,
                  ),
                  _buildModalityDataCell(
                    data.othersCount,
                    data.othersAmount,
                    modalityColumnWidth,
                    isSummary,
                    isClickable
                        ? () => onModalityTap?.call(
                            'OTHERS',
                            data.repDate,
                            context,
                          )
                        : null,
                  ),
                  _buildModalityDataCell(
                    data.totalCount,
                    data.totalAmount,
                    modalityColumnWidth,
                    isSummary,
                    null,
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildModalityDataCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    VoidCallback? onTap,
  ) {
    final isClickable = onTap != null;

    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // CNT column - clickable
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: width * 0.4,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: isClickable
                    ? Colors.yellow.withOpacity(0.2)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                count,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  color: isSummary
                      ? Colors.blue.shade800
                      : Colors.deepPurple.shade800,
                ),
              ),
            ),
          ),
          // AMT column - not clickable
          Container(
            width: width * 0.6,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              amount,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                fontSize: 11,
                color: isSummary
                    ? Colors.blue.shade800
                    : Colors.deepPurple.shade800,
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
