// ignore_for_file: unused_element

import 'dart:ffi';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ImagingListScreen extends StatefulWidget {
  final String selectedDay;
  final String selectedLocation;
  final String selectedCategory;
  final String selectedYear;
  final String selectedMonth;
  final String monthName;

  const ImagingListScreen({
    super.key,
    required this.selectedDay,
    required this.selectedLocation,
    required this.selectedCategory,
    required this.selectedYear,
    required this.selectedMonth,
    required this.monthName,
  });

  @override
  State<ImagingListScreen> createState() => _ImagingListScreenState();
}

class _ImagingListScreenState extends State<ImagingListScreen> {
  List<Map<String, dynamic>> _imagingStudies = [];
  bool _isLoading = true;
  String _errorMessage = '';

  // Filter variables
  String _selectedLocation = "Pallikaranai";
  String _selectedYear = "2025";
  String _selectedMonth = "";
  String _selectedMonthName = "";
  String _selectedDay = "";
  String _selectedCategory = "CT";

  // Temporary variables for filter dialog
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025";
  String _tempSelectedMonth = "";
  String _tempSelectedMonthName = "";
  String _tempSelectedDay = "";
  String _tempSelectedCategory = "CT";

  // Location codes mapping
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Medavakkam": "500500",
  };

  // Categories
  final List<String> categories = ["CT", "USG", "MRI", "X-Ray", "OTHERS"];

  // Months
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

  // Generate years from 2025 down to 2014
  final List<String> years = List.generate(
    12,
    (i) => '${DateTime.now().year - i + 1}',
  );

  @override
  void initState() {
    super.initState();
    _fetchImagingStudies();
    print("mmmmmmmmmmmmmmmmmmmm${widget.selectedMonth}");
    print("mmmmmmmmmmmmmmmmmmmm${widget.selectedYear}");
    print("mmmmmmmmmmmmmmmmmmmm${widget.selectedYear}");

    // Initialize with widget values
    _selectedLocation = widget.selectedLocation;
    _selectedYear = widget.selectedYear;
    _selectedMonth = widget.selectedMonth;
    _selectedMonthName = widget.monthName;
    _selectedDay = widget.selectedDay;
    _selectedCategory = widget.selectedCategory;

    // Initialize temp variables
    _tempSelectedLocation = _selectedLocation;
    _tempSelectedYear = _selectedYear;
    _tempSelectedMonth = _selectedMonth;
    _tempSelectedMonthName = _selectedMonthName;
    _tempSelectedDay = _selectedDay;
    _tempSelectedCategory = _selectedCategory;
  }

  // Generate days based on selected month and year
  List<String> _getDaysForMonth() {
    if (_tempSelectedMonth.isEmpty || _tempSelectedYear.isEmpty) {
      return List.generate(
        31,
        (index) => (index + 1).toString().padLeft(2, '0'),
      );
    }

    try {
      final month = int.tryParse(_tempSelectedMonth);
      final year = int.tryParse(_tempSelectedYear);

      if (month == null || year == null) {
        return List.generate(
          31,
          (index) => (index + 1).toString().padLeft(2, '0'),
        );
      }

      // Get the number of days in the month
      final lastDay = DateTime(year, month + 1, 0).day;
      return List.generate(
        lastDay,
        (index) => (index + 1).toString().padLeft(2, '0'),
      );
    } catch (e) {
      return List.generate(
        31,
        (index) => (index + 1).toString().padLeft(2, '0'),
      );
    }
  }

  Future<void> _fetchImagingStudies() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final year = widget.selectedYear;
      final month = widget.selectedMonth.padLeft(2, '0');
      final day = widget.selectedDay.padLeft(2, '0');
      final locationCode = locationCodes[_selectedLocation] ?? "300300";
      final category = _selectedCategory;

      // Format date as YYYY-MM-DD for repdate parameter
      final repDate = '$year-$month-$day';

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      int userId =
          prefs.getInt('firstId') ??
          (userData.isNotEmpty ? userData['LoginId']?.toint() ?? '' : '');
      String authToken = userData.isNotEmpty
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      // Updated query parameters to match Postman screenshot
      Map<String, String> queryParams = {
        "repdate": repDate, // Format: YYYY-MM-DD
        "category": category,
        "locationId": locationCode,
      };

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.imageList,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print(
          "77777777777777777777777777777777777777777777777777777777777$responseData",
        );

        // Handle different response formats
        List<dynamic> studiesList = [];

        if (responseData is List) {
          studiesList = responseData;
        } else if (responseData is Map) {
          if (responseData.containsKey('data')) {
            studiesList = responseData['data'] is List
                ? responseData['data']
                : [];
          } else if (responseData.containsKey('studies')) {
            studiesList = responseData['studies'] is List
                ? responseData['studies']
                : [];
          } else if (responseData.containsKey('imagingList')) {
            studiesList = responseData['imagingList'] is List
                ? responseData['imagingList']
                : [];
          } else {
            responseData.forEach((key, value) {
              if (value is List) {
                studiesList = value;
              }
            });
          }
        }

        final List<Map<String, dynamic>> parsedData = _parseApiResponse(
          studiesList,
        );

        setState(() {
          _imagingStudies = parsedData;
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${apiResponse.statusCode}');
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error loading data: $e';
        _isLoading = false;
        _imagingStudies = [];
      });
    }
  }

  List<Map<String, dynamic>> _parseApiResponse(List<dynamic> apiData) {
    final List<Map<String, dynamic>> data = [];

    for (var item in apiData) {
      try {
        final study = {
          'patientName': item['PatientName']?.toString() ?? 'Unknown Patient',
          'doctorName':
              item['RefphysicianName']?.toString() ?? 'Unknown Doctor',
          'studyType': item['DeptName']?.toString() ?? _selectedCategory,
          'date': _formatDateForDisplay(item['BillDate'] ?? ''),
          'amount': item['BilledAmount']?.toString() ?? '0',
          // Store original data for details view
          'PatientName': item['PatientName']?.toString() ?? 'Unknown Patient',
          'ClientName':
              item['RefphysicianName']?.toString() ?? 'Unknown Doctor',
          'DeptName': item['DeptName']?.toString() ?? _selectedCategory,
          'BillDate': item['BillDate']?.toString() ?? '',
          'BilledAmount': item['BilledAmount']?.toString() ?? '0',
          'PatientId': item['PatientId']?.toString() ?? '',
          'BillNo': item['BillNo']?.toString() ?? '',
          'Age': item['Age']?.toString() ?? '',
          'Gender': item['Gender']?.toString() ?? '',
          'ReferredBy': item['ReferredBy']?.toString() ?? '',
          'StudyDescription': item['StudyDescription']?.toString() ?? '',
        };
        data.add(study);
      } catch (e) {
        continue;
      }
    }

    return data;
  }

  String _formatDateForDisplay(dynamic date) {
    if (date == null || date.toString().isEmpty) return 'Unknown Date';

    try {
      final dateStr = date.toString();

      // Handle the format "03.11.2025" (DD.MM.YYYY)
      if (dateStr.contains('.')) {
        final parts = dateStr.split('.');
        if (parts.length == 3) {
          final day = parts[0].padLeft(2, '0');
          final month = parts[1].padLeft(2, '0');
          final year = parts[2];

          // Create DateTime object and format for display
          final parsedDate = DateTime.parse('$year-$month-$day');
          return DateFormat('dd/MMM/yyyy').format(parsedDate);
        }
      }

      // Try parsing other common formats
      final formats = [
        DateFormat('yyyy-MM-dd'),
        DateFormat('dd/MM/yyyy'),
        DateFormat('MM/dd/yyyy'),
        DateFormat('dd-MM-yyyy'),
      ];

      for (var format in formats) {
        try {
          final parsedDate = format.parse(dateStr);
          return DateFormat('dd/MMM/yyyy').format(parsedDate);
        } catch (_) {
          continue;
        }
      }

      // If it's already in the correct format for display, return as is
      return dateStr;
    } catch (e) {
      return 'Invalid Date';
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
                maxHeight: MediaQuery.of(context).size.height * 0.8,
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Studies',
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
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setDialogState(() {
                                  _tempSelectedYear = newValue;
                                  // Update days when year changes
                                  _tempSelectedDay = _getDaysForMonth().first;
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
                          height: 50,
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
                                  // Update days when month changes
                                  _tempSelectedDay = _getDaysForMonth().first;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Day Dropdown
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Day',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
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
                            value: _tempSelectedDay.isEmpty
                                ? null
                                : _tempSelectedDay,
                            isExpanded: true,
                            underline: const SizedBox(),
                            hint: const Text(
                              'Select Day',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            items: _getDaysForMonth().map((String day) {
                              return DropdownMenuItem<String>(
                                value: day,
                                child: Text(
                                  day,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setDialogState(() {
                                  _tempSelectedDay = newValue;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Category Dropdown
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Category',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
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
                            value: _tempSelectedCategory,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: categories.map((String category) {
                              return DropdownMenuItem<String>(
                                value: category,
                                child: Text(
                                  category,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setDialogState(() {
                                  _tempSelectedCategory = newValue;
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
                              if (_tempSelectedMonth.isEmpty ||
                                  _tempSelectedDay.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Please select month and day',
                                    ),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                return;
                              }

                              setState(() {
                                _selectedLocation = _tempSelectedLocation;
                                _selectedYear = _tempSelectedYear;
                                _selectedMonth = _tempSelectedMonth;
                                _selectedMonthName = _tempSelectedMonthName;
                                _selectedDay = _tempSelectedDay;
                                _selectedCategory = _tempSelectedCategory;
                              });

                              Navigator.of(
                                context,
                              ).pop(); // Close filter dialog
                              _fetchImagingStudies(); // Fetch new data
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
    print("999999999999999999999999999999999========================");

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: false,
        elevation: 4,
        shadowColor: Colors.deepPurple.withOpacity(0.1),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Imaging Studies',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.deepPurple,
              ),
            ),
            Text(
              '$_selectedCategory - $_selectedDay $_selectedMonthName $_selectedYear',
              style: TextStyle(
                fontSize: 12,
                color: Colors.deepPurple.withOpacity(0.7),
              ),
            ),
          ],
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
                  Icons.filter_list_rounded,
                  color: Colors.deepPurple,
                  size: 18,
                ),
              ),
              onPressed: () => _showFilterDialog(context),
              tooltip: 'Filter',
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
        child: _isLoading
            ? _buildLoadingState()
            : _errorMessage.isNotEmpty
            ? _buildErrorState()
            : _imagingStudies.isEmpty
            ? _buildEmptyState()
            : _buildModernListView(),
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
                  style: TextStyle(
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
              _errorMessage,
              style: TextStyle(fontSize: 12, color: Colors.red.shade700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchImagingStudies,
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
            Icon(
              Icons.medical_services_outlined,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            const Text(
              'No imaging studies found',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'for the selected criteria',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernListView() {
    return Column(
      children: [
        // Header with gradient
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_selectedCategory Studies',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$_selectedDay $_selectedMonthName $_selectedYear',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.9),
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
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _selectedLocation,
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

        // Filter summary chip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.deepPurple.withOpacity(0.3)),
                ),
                child: Text(
                  '$_selectedLocation • $_selectedDay $_selectedMonthName $_selectedYear • $_selectedCategory',
                  style: TextStyle(
                    color: Colors.deepPurple,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Studies count
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Text(
                '${_imagingStudies.length} studies found',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Studies list
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: _imagingStudies.length,
            itemBuilder: (context, index) {
              final study = _imagingStudies[index];
              return _buildModernStudyTile(study, index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildModernStudyTile(Map<String, dynamic> study, int index) {
    return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(color: Colors.grey.shade200, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with serial number and category
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#${(index + 1).toString().padLeft(2, '0')}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.deepPurple.shade800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getCategoryColor(study['studyType']),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        study['studyType'],
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Patient Name
                Text(
                  study['patientName'],
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: Color(0xFF212121),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),

                // Patient Details Row
                Row(
                  children: [
                    // Age
                    if ((study['Age']?.toString().isNotEmpty ?? false) &&
                        study['Age'] != '0')
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.cake_outlined,
                              size: 12,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${study['Age']} yrs',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Gender
                    if ((study['Gender']?.toString().isNotEmpty ?? false) &&
                        study['Gender'] != 'null')
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.pink.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.pink.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 12,
                              color: Colors.pink.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              study['Gender'] ?? '',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.pink.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Patient ID
                    if ((study['PatientId']?.toString().isNotEmpty ?? false))
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.green.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.badge_outlined,
                              size: 12,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'ID: ${study['PatientId']}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Doctor and Referral Information
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      // Referring Doctor
                      Row(
                        children: [
                          Icon(
                            Icons.medical_services_outlined,
                            size: 14,
                            color: Colors.deepPurple.shade600,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Referring Doctor',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  study['doctorName'],
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Study Description (if available)
                      if ((study['StudyDescription']?.toString().isNotEmpty ??
                              false) &&
                          study['StudyDescription'] != 'null')
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 14,
                              color: Colors.orange.shade600,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Study Description',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    study['StudyDescription'],
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange.shade700,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Bottom section with Bill Info and Amount
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.deepPurple.shade100),
                  ),
                  child: Row(
                    children: [
                      // Bill Information
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bill Information',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.deepPurple.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  size: 12,
                                  color: Colors.deepPurple.shade600,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  study['date'],
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.deepPurple.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                if ((study['BillNo']?.toString().isNotEmpty ??
                                    false))
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.receipt_outlined,
                                        size: 12,
                                        color: Colors.deepPurple.shade600,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Bill: ${study['BillNo']}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.deepPurple.shade700,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Amount
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade600,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Amount',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '₹${study['amount']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        )
        .animate()
        .fadeIn(duration: 300.ms)
        .slideY(begin: 0.1, end: 0, duration: 300.ms);
  }

  Color _getCategoryColor(String category) {
    switch (category.toUpperCase()) {
      case 'CT':
        return Colors.blue.shade600;
      case 'USG':
        return Colors.green.shade600;
      case 'MRI':
        return Colors.orange.shade600;
      case 'X-RAY':
        return Colors.purple.shade600;
      case 'OTHERS':
        return Colors.red.shade600;
      default:
        return Colors.deepPurple.shade600;
    }
  }
}
