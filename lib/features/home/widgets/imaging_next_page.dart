// ignore_for_file: unused_element

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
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
    _initializeFilters();
    _fetchImagingStudies();
  }

  void _initializeFilters() {
    try {
      // Initialize with widget values with fallbacks
      _selectedLocation = widget.selectedLocation.isNotEmpty
          ? widget.selectedLocation
          : "Pallikaranai";
      _selectedYear = widget.selectedYear.isNotEmpty
          ? widget.selectedYear
          : DateTime.now().year.toString();
      _selectedMonth = widget.selectedMonth.isNotEmpty
          ? widget.selectedMonth
          : DateTime.now().month.toString().padLeft(2, '0');
      _selectedMonthName = widget.monthName.isNotEmpty
          ? widget.monthName
          : _getMonthName(_selectedMonth);
      _selectedDay = widget.selectedDay.isNotEmpty
          ? widget.selectedDay
          : DateTime.now().day.toString().padLeft(2, '0');
      _selectedCategory = widget.selectedCategory.isNotEmpty
          ? widget.selectedCategory
          : "CT";

      // Initialize temp variables
      _tempSelectedLocation = _selectedLocation;
      _tempSelectedYear = _selectedYear;
      _tempSelectedMonth = _selectedMonth;
      _tempSelectedMonthName = _selectedMonthName;
      _tempSelectedDay = _selectedDay;
      _tempSelectedCategory = _selectedCategory;

      print("Initialized filters:");
      print("Month: $_selectedMonth");
      print("Year: $_selectedYear");
      print("Day: $_selectedDay");
      print("Location: $_selectedLocation");
      print("Category: $_selectedCategory");
    } catch (e) {
      print("Error initializing filters: $e");
      // Set default values if initialization fails
      _setDefaultFilters();
    }
  }

  void _setDefaultFilters() {
    final now = DateTime.now();
    _selectedLocation = "Pallikaranai";
    _selectedYear = now.year.toString();
    _selectedMonth = now.month.toString().padLeft(2, '0');
    _selectedMonthName = _getMonthName(_selectedMonth);
    _selectedDay = now.day.toString().padLeft(2, '0');
    _selectedCategory = "CT";

    _tempSelectedLocation = _selectedLocation;
    _tempSelectedYear = _selectedYear;
    _tempSelectedMonth = _selectedMonth;
    _tempSelectedMonthName = _selectedMonthName;
    _tempSelectedDay = _selectedDay;
    _tempSelectedCategory = _selectedCategory;
  }

  String _getMonthName(String monthNumber) {
    try {
      final month = months.firstWhere(
        (m) => m["number"] == monthNumber,
        orElse: () => {"name": "Unknown", "number": monthNumber},
      );
      return month["name"]!;
    } catch (e) {
      return "Unknown";
    }
  }

  // Generate days based on selected month and year - FIXED: Ensure unique values
  List<String> _getDaysForMonth() {
    try {
      if (_tempSelectedMonth.isEmpty || _tempSelectedYear.isEmpty) {
        return List.generate(
          31,
          (index) => (index + 1).toString().padLeft(2, '0'),
        );
      }

      final month = int.tryParse(_tempSelectedMonth);
      final year = int.tryParse(_tempSelectedYear);

      if (month == null || year == null) {
        return List.generate(
          31,
          (index) => (index + 1).toString().padLeft(2, '0'),
        );
      }

      // Validate month range
      if (month < 1 || month > 12) {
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
      print("Error generating days: $e");
      return List.generate(
        31,
        (index) => (index + 1).toString().padLeft(2, '0'),
      );
    }
  }

  Future<void> _fetchImagingStudies() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
    }

    try {
      // Validate required parameters
      if (_selectedYear.isEmpty ||
          _selectedMonth.isEmpty ||
          _selectedDay.isEmpty) {
        throw Exception('Please select year, month, and day');
      }

      final year = _selectedYear;
      final month = _selectedMonth.padLeft(2, '0');
      final day = _selectedDay.padLeft(2, '0');
      final locationCode = locationCodes[_selectedLocation] ?? "300300";
      final category = _selectedCategory;

      // Validate date
      final repDate = '$year-$month-$day';
      final parsedDate = DateTime.tryParse(repDate);
      if (parsedDate == null) {
        throw Exception('Invalid date selected');
      }

      // Format date as YYYY-MM-DD for repdate parameter
      final formattedRepDate = DateFormat('yyyy-MM-dd').format(parsedDate);

      final prefs = await SharedPreferences.getInstance();

      // Safely get user data
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = {};

      try {
        userData = jsonDecode(userJsonData);
      } catch (e) {
        print("Error parsing user data: $e");
        userData = {};
      }

      // Safely get user ID with proper error handling
      int userId = 0;
      try {
        // Try to get from prefs first
        userId = prefs.getInt('firstId') ?? 0;

        // If not found in prefs, try from userData
        if (userId == 0 && userData.isNotEmpty) {
          final loginId = userData['LoginId'];
          if (loginId != null) {
            if (loginId is int) {
              userId = loginId;
            } else if (loginId is String) {
              userId = int.tryParse(loginId) ?? 0;
            } else if (loginId is double) {
              userId = loginId.toInt();
            }
          }
        }

        // If still 0, set a default or throw error
        if (userId == 0) {
          print("Warning: User ID not found, using default");
          userId = 1; // Default fallback
        }
      } catch (e) {
        print("Error getting user ID: $e");
        userId = 1; // Default fallback
      }

      // Safely get auth token
      String authToken = "";
      try {
        final token = userData['UserAuthToken'];
        if (token != null) {
          authToken = token.toString();
        }
      } catch (e) {
        print("Error getting auth token: $e");
      }

      // Updated query parameters to match Postman screenshot
      Map<String, String> queryParams = {
        "repdate": formattedRepDate, // Format: YYYY-MM-DD
        "category": category,
        "locationId": locationCode,
      };

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        if (authToken.isNotEmpty) 'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      print("API Request:");
      print("Endpoint: ${ApiEndpoints.imageList}");
      print("Query Params: $queryParams");
      print("Headers: $headers");

      final apiResponse = await ApiService()
          .get(
            ApiEndpoints.imageList,
            queryParams: queryParams,
            headers: headers,
          )
          .timeout(const Duration(seconds: 30));

      if (apiResponse.statusCode == 200) {
        final responseData = apiResponse.responce;
        print("API Response: $responseData");

        // Handle different response formats
        List<dynamic> studiesList = [];

        try {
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
              // Try to find any list in the response
              responseData.forEach((key, value) {
                if (value is List && studiesList.isEmpty) {
                  studiesList = value;
                }
              });
            }
          }
        } catch (e) {
          print("Error parsing response data: $e");
          studiesList = [];
        }

        final List<Map<String, dynamic>> parsedData = _parseApiResponse(
          studiesList,
        );

        if (mounted) {
          setState(() {
            _imagingStudies = parsedData;
            _isLoading = false;
          });
        }
      } else {
        throw Exception('Failed to load data: ${apiResponse.statusCode}');
      }
    } catch (e) {
      print("Error fetching imaging studies: $e");
      if (mounted) {
        setState(() {
          _errorMessage = 'Error loading data: ${e.toString()}';
          _isLoading = false;
          _imagingStudies = [];
        });
      }
    }
  }

  List<Map<String, dynamic>> _parseApiResponse(List<dynamic> apiData) {
    final List<Map<String, dynamic>> data = [];

    try {
      for (var item in apiData) {
        try {
          if (item is Map<String, dynamic>) {
            final study = {
              'patientName': _safeString(
                item['PatientName'],
                'Unknown Patient',
              ),
              'doctorName': _safeString(
                item['RefphysicianName'],
                'Unknown Doctor',
              ),
              'studyType': _safeString(item['DeptName'], _selectedCategory),
              'date': _formatDateForDisplay(item['BillDate'] ?? ''),
              'amount': _safeString(item['BilledAmount'], '0'),
              // Store original data for details view
              'PatientName': _safeString(
                item['PatientName'],
                'Unknown Patient',
              ),
              'ClientName': _safeString(
                item['RefphysicianName'],
                'Unknown Doctor',
              ),
              'DeptName': _safeString(item['DeptName'], _selectedCategory),
              'BillDate': _safeString(item['BillDate'], ''),
              'BilledAmount': _safeString(item['BilledAmount'], '0'),
              'PatientId': _safeString(item['PatientId'], ''),
              'BillNo': _safeString(item['BillNo'], ''),
              'Age': _safeString(item['Age'], ''),
              'Gender': _safeString(item['Gender'], ''),
              'ReferredBy': _safeString(item['ReferredBy'], ''),
              'StudyDescription': _safeString(item['StudyDescription'], ''),
            };
            data.add(study);
          }
        } catch (e) {
          print("Error parsing study item: $e");
          continue;
        }
      }
    } catch (e) {
      print("Error parsing API response: $e");
    }

    return data;
  }

  String _safeString(dynamic value, String defaultValue) {
    try {
      if (value == null) return defaultValue;
      if (value.toString().trim().isEmpty) return defaultValue;
      if (value.toString().toLowerCase() == 'null') return defaultValue;
      return value.toString().trim();
    } catch (e) {
      return defaultValue;
    }
  }

  String _formatDateForDisplay(dynamic date) {
    if (date == null || date.toString().isEmpty) return 'Unknown Date';

    try {
      final dateStr = date.toString().trim();
      if (dateStr.isEmpty) return 'Unknown Date';

      // Handle the format "03.11.2025" (DD.MM.YYYY)
      if (dateStr.contains('.')) {
        final parts = dateStr.split('.');
        if (parts.length == 3) {
          final day = parts[0].padLeft(2, '0');
          final month = parts[1].padLeft(2, '0');
          final year = parts[2];

          // Create DateTime object and format for display
          final parsedDate = DateTime.tryParse('$year-$month-$day');
          if (parsedDate != null) {
            return DateFormat('dd/MMM/yyyy').format(parsedDate);
          }
        }
      }

      // Try parsing other common formats
      final formats = [
        DateFormat('yyyy-MM-dd'),
        DateFormat('dd/MM/yyyy'),
        DateFormat('MM/dd/yyyy'),
        DateFormat('dd-MM-yyyy'),
        DateFormat('yyyy/MM/dd'),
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
      print("Error formatting date: $e");
      return 'Invalid Date';
    }
  }

  void _showFilterDialog(BuildContext context) {
    // Initialize temp variables with current values
    _tempSelectedLocation = _selectedLocation;
    _tempSelectedYear = _selectedYear;
    _tempSelectedMonth = _selectedMonth;
    _tempSelectedMonthName = _selectedMonthName;
    _tempSelectedDay = _selectedDay;
    _tempSelectedCategory = _selectedCategory;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final days = _getDaysForMonth();

          // FIXED: Ensure selected day exists in the current month
          if (!days.contains(_tempSelectedDay)) {
            _tempSelectedDay = days.isNotEmpty ? days.first : '01';
          }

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
                                  final updatedDays = _getDaysForMonth();
                                  if (!updatedDays.contains(_tempSelectedDay)) {
                                    _tempSelectedDay = updatedDays.isNotEmpty
                                        ? updatedDays.first
                                        : '01';
                                  }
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
                                  final updatedDays = _getDaysForMonth();
                                  if (!updatedDays.contains(_tempSelectedDay)) {
                                    _tempSelectedDay = updatedDays.isNotEmpty
                                        ? updatedDays.first
                                        : '01';
                                  }
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Day Dropdown - FIXED: Proper value handling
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
                            value:
                                _tempSelectedDay.isEmpty ||
                                    !days.contains(_tempSelectedDay)
                                ? (days.isNotEmpty ? days.first : null)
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
                            items: days.map((String day) {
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
            padding: const EdgeInsets.all(14), // Reduced padding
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
                const SizedBox(height: 10), // Reduced spacing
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
                const SizedBox(height: 6), // Reduced spacing
                // Patient Details Row - Made more compact
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    // Age
                    if ((study['Age']?.toString().isNotEmpty ?? false) &&
                        study['Age'] != '0')
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cake_outlined,
                              size: 10,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${study['Age']} yrs',
                              style: TextStyle(
                                fontSize: 10,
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.pink.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.pink.shade100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 10,
                              color: Colors.pink.shade700,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              study['Gender'] ?? '',
                              style: TextStyle(
                                fontSize: 10,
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.green.shade100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.badge_outlined,
                              size: 10,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'ID: ${study['PatientId']}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10), // Reduced spacing
                // Doctor and Referral Information - Made more compact
                Container(
                  padding: const EdgeInsets.all(10), // Reduced padding
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      // Referring Doctor
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.medical_services_outlined,
                            size: 12, // Smaller icon
                            color: Colors.deepPurple.shade600,
                          ),
                          const SizedBox(width: 6), // Reduced spacing
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Referring Doctor',
                                  style: TextStyle(
                                    fontSize: 10, // Smaller font
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  study['doctorName'],
                                  style: const TextStyle(
                                    fontSize: 12, // Smaller font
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
                      const SizedBox(height: 6), // Reduced spacing
                      // Study Description (if available)
                      if ((study['StudyDescription']?.toString().isNotEmpty ??
                              false) &&
                          study['StudyDescription'] != 'null')
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 12, // Smaller icon
                              color: Colors.orange.shade600,
                            ),
                            const SizedBox(width: 6), // Reduced spacing
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Study Description',
                                    style: TextStyle(
                                      fontSize: 10, // Smaller font
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    study['StudyDescription'],
                                    style: TextStyle(
                                      fontSize: 11, // Smaller font
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange.shade700,
                                    ),
                                    maxLines: 1, // Reduced to single line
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
                const SizedBox(height: 10), // Reduced spacing
                // Bottom section with Bill Info and Amount - Made more compact
                Container(
                  padding: const EdgeInsets.all(10), // Reduced padding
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
                                fontSize: 10, // Smaller font
                                color: Colors.deepPurple.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.calendar_today,
                                      size: 10, // Smaller icon
                                      color: Colors.deepPurple.shade600,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      study['date'],
                                      style: TextStyle(
                                        fontSize: 10, // Smaller font
                                        color: Colors.deepPurple.shade700,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                if ((study['BillNo']?.toString().isNotEmpty ??
                                    false))
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.receipt_outlined,
                                        size: 10, // Smaller icon
                                        color: Colors.deepPurple.shade600,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        'Bill: ${study['BillNo']}',
                                        style: TextStyle(
                                          fontSize: 10, // Smaller font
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

                      // Amount - Made more compact
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10, // Reduced padding
                          vertical: 6, // Reduced padding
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
                                fontSize: 9, // Smaller font
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              '₹${study['amount']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14, // Slightly smaller font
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
