// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:kmh_my_app/features/home/widgets/imaging_page.dart';
import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';

class LaboratoryPage extends StatefulWidget {
  const LaboratoryPage({super.key});

  @override
  State<LaboratoryPage> createState() => _LaboratoryPageState();
}

class _LaboratoryPageState extends State<LaboratoryPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  String selectedMonth = "";
  String selectedMonthName = "";
  List<LaboratoryData> laboratoryData = [];
  bool isLoading = true;
  String errorMessage = '';

  // Temporary variables for filter dialog
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025";
  String _tempSelectedMonth = "";
  String _tempSelectedMonthName = "";

  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Siruseri": "900900",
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
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[selectedIndex];
    selectedMonth = currentMonth;
    selectedMonthName = currentMonthName;

    // Initialize temp variables
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;
    _tempSelectedMonth = selectedMonth;
    _tempSelectedMonthName = selectedMonthName;

    _fetchLaboratoryData();
  }

  // API method for Laboratory Statistics
  Future<void> _fetchLaboratoryData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final year = selectedYear;
      final month = selectedMonth;
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> _queryParams = {
        "mm": month,
        "yy": year,
        "locationid": locationCode,
      };
      Map<String, String> _headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponce = await ApiService().get(
        ApiEndpoints.laboratory,
        queryParams: _queryParams,
        headers: _headers,
      );

      apiResponces resp = apiResponce;

      // Handle the API response
      if (resp.statusCode == 200) {
        final responseData = resp.responce ?? [];
        print("Laboratory API Response: $responseData");

        final List<LaboratoryData> parsedData = _parseApiResponse(responseData);

        setState(() {
          laboratoryData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${resp.statusCode}');
      }
    } catch (e) {
      // For demo purposes, using sample data
      print('API Error: $e');
      _loadSampleData();
    }
  }

  // Sample data method for demonstration
  void _loadSampleData() {
    final sampleData = [
      LaboratoryData(
        day: "01",
        routineCount: "156",
        routineAmount: "₹1,45,680",
        specialCount: "34",
        specialAmount: "₹89,500",
        profileCount: "28",
        profileAmount: "₹67,200",
        emergencyCount: "12",
        emergencyAmount: "₹24,800",
        otCount: "8",
        otAmount: "₹18,400",
        isSummary: false,
      ),
      LaboratoryData(
        day: "02",
        routineCount: "142",
        routineAmount: "₹1,32,450",
        specialCount: "29",
        specialAmount: "₹76,800",
        profileCount: "31",
        profileAmount: "₹74,300",
        emergencyCount: "15",
        emergencyAmount: "₹31,200",
        otCount: "6",
        otAmount: "₹13,800",
        isSummary: false,
      ),
      LaboratoryData(
        day: "03",
        routineCount: "168",
        routineAmount: "₹1,58,900",
        specialCount: "41",
        specialAmount: "₹1,08,600",
        profileCount: "35",
        profileAmount: "₹84,000",
        emergencyCount: "9",
        emergencyAmount: "₹18,600",
        otCount: "11",
        otAmount: "₹25,300",
        isSummary: false,
      ),
      LaboratoryData(
        day: "04",
        routineCount: "134",
        routineAmount: "₹1,25,200",
        specialCount: "26",
        specialAmount: "₹68,400",
        profileCount: "22",
        profileAmount: "₹52,800",
        emergencyCount: "18",
        emergencyAmount: "₹37,200",
        otCount: "7",
        otAmount: "₹16,100",
        isSummary: false,
      ),
      LaboratoryData(
        day: "05",
        routineCount: "178",
        routineAmount: "₹1,67,800",
        specialCount: "38",
        specialAmount: "₹99,900",
        profileCount: "40",
        profileAmount: "₹96,000",
        emergencyCount: "14",
        emergencyAmount: "₹28,900",
        otCount: "9",
        otAmount: "₹20,700",
        isSummary: false,
      ),
      LaboratoryData(
        day: "TOT",
        routineCount: "4,856",
        routineAmount: "₹45,67,890",
        specialCount: "1,134",
        specialAmount: "₹29,87,600",
        profileCount: "892",
        profileAmount: "₹21,40,800",
        emergencyCount: "428",
        emergencyAmount: "₹8,84,500",
        otCount: "245",
        otAmount: "₹5,63,500",
        isSummary: true,
      ),
      LaboratoryData(
        day: "AVG",
        routineCount: "157",
        routineAmount: "₹1,47,350",
        specialCount: "37",
        specialAmount: "₹96,375",
        profileCount: "29",
        profileAmount: "₹69,058",
        emergencyCount: "14",
        emergencyAmount: "₹28,532",
        otCount: "8",
        otAmount: "₹18,177",
        isSummary: true,
      ),
    ];

    setState(() {
      laboratoryData = sampleData;
      isLoading = false;
    });
  }

  List<LaboratoryData> _parseApiResponse(List<dynamic> apiData) {
    final List<LaboratoryData> data = [];

    for (var item in apiData) {
      // Parse your API response here and convert to LaboratoryData
      // Adjust according to your actual API structure
      data.add(
        LaboratoryData(
          day: item['Day']?.toString() ?? '',
          routineCount: item['RoutineCount']?.toString() ?? '0',
          routineAmount: _formatCurrency(
            _parseAmount(item['RoutineAmount'] ?? 0),
          ),
          specialCount: item['SpecialCount']?.toString() ?? '0',
          specialAmount: _formatCurrency(
            _parseAmount(item['SpecialAmount'] ?? 0),
          ),
          profileCount: item['ProfileCount']?.toString() ?? '0',
          profileAmount: _formatCurrency(
            _parseAmount(item['ProfileAmount'] ?? 0),
          ),
          emergencyCount: item['EmergencyCount']?.toString() ?? '0',
          emergencyAmount: _formatCurrency(
            _parseAmount(item['EmergencyAmount'] ?? 0),
          ),
          otCount: item['OTCount']?.toString() ?? '0',
          otAmount: _formatCurrency(_parseAmount(item['OTAmount'] ?? 0)),
          isSummary: item['Day']?.toString().contains('TOTAL') ?? false,
        ),
      );
    }

    return data;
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

  String _formatCurrency(double amount) {
    if (amount == 0) return '-';
    return '₹${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  void _showMonthPickerDialog(BuildContext context) {
    String tempMonth = _tempSelectedMonth;
    String tempMonthName = _tempSelectedMonthName;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.6,
                minHeight: 400,
                minWidth: MediaQuery.of(context).size.width * 0.8,
                maxWidth: MediaQuery.of(context).size.width * 0.8,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Month',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Year: $_tempSelectedYear',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Expanded(
                      child: GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 1.5,
                            ),
                        itemCount: months.length,
                        itemBuilder: (context, index) {
                          final monthData = months[index];
                          final isSelected = tempMonth == monthData["number"];

                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                tempMonth = monthData["number"]!;
                                tempMonthName = monthData["name"]!;
                              });

                              // Update the temp variables immediately when month is selected
                              _tempSelectedMonth = tempMonth;
                              _tempSelectedMonthName = tempMonthName;

                              Navigator.of(context).pop();
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.deepPurple
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.deepPurple
                                      : Colors.grey.shade300,
                                  width: isSelected ? 2 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  monthData["name"]!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 16),

                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.deepPurple,
                          side: BorderSide(color: Colors.deepPurple.shade200),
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
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showFilterDialog(BuildContext context) {
    // Initialize temp variables with current selected values
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;
    _tempSelectedMonth = selectedMonth;
    _tempSelectedMonthName = selectedMonthName;

    final GlobalKey<AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
    final GlobalKey<AnimatedFancyDropdownState> locationDropdownKey =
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
                maxHeight: MediaQuery.of(context).size.height * 0.7,
                minHeight: 320,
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
                        SizedBox(
                          width: double.infinity,
                          child: AnimatedFancyDropdown(
                            key: locationDropdownKey,
                            selectedValue: _tempSelectedLocation,
                            items: const ["Pallikaranai", "Adyar", "Siruseri"],
                            onChanged: (value) {
                              setState(() => _tempSelectedLocation = value);
                            },
                            isExpanded: false,
                            onExpand: () {
                              yearDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [yearDropdownKey],
                            maxDropdownHeight: 120,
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
                        SizedBox(
                          width: double.infinity,
                          child: AnimatedFancyDropdown(
                            key: yearDropdownKey,
                            selectedValue: _tempSelectedYear,
                            items: years,
                            onChanged: (value) {
                              setState(() {
                                _tempSelectedYear = value;
                              });
                            },
                            isExpanded: false,
                            onExpand: () {
                              locationDropdownKey.currentState?.collapse();
                            },
                            otherDropdownKeys: [locationDropdownKey],
                            maxDropdownHeight: 120,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Month Selection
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
                        GestureDetector(
                          onTap: () {
                            _showMonthPickerDialog(context);
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.shade400,
                                width: 1,
                              ),
                              color: Colors.white,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _tempSelectedMonthName.isEmpty
                                        ? 'Select Month'
                                        : _tempSelectedMonthName,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: _tempSelectedMonthName.isEmpty
                                          ? FontWeight.normal
                                          : FontWeight.w600,
                                      color: _tempSelectedMonthName.isEmpty
                                          ? Colors.grey
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.calendar_month,
                                  size: 20,
                                  color: Colors.grey.shade600,
                                ),
                              ],
                            ),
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
                                width: 1.5,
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
                              // Update the main state variables with temp values
                              setState(() {
                                selectedLocation = _tempSelectedLocation;
                                selectedYear = _tempSelectedYear;
                                selectedMonth = _tempSelectedMonth;
                                selectedMonthName = _tempSelectedMonthName;
                              });
                              Navigator.of(context).pop();
                              // Fetch new data with updated filters
                              _fetchLaboratoryData();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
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
          'Laboratory Statistics',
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
                      onPressed: _fetchLaboratoryData,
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
            : laboratoryData.isEmpty
            ? const Center(
                child: Text(
                  'No data available',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              )
            : isHorizontalView
            ? SizedBox(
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
                    child: LaboratoryStyleTable(
                      laboratoryData: laboratoryData,
                      selectedYear: selectedYear,
                      selectedLocation: selectedLocation,
                      currentMonthName: selectedMonthName,
                      isHorizontalView: true,
                      screenSize: screenSize,
                    ),
                  ),
                ),
              )
            : LaboratoryStyleTable(
                key: ValueKey(
                  "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                ),
                laboratoryData: laboratoryData,
                selectedYear: selectedYear,
                selectedLocation: selectedLocation,
                currentMonthName: selectedMonthName,
                isHorizontalView: false,
                screenSize: screenSize,
              ),
      ),
    );
  }
}

class LaboratoryStyleTable extends StatelessWidget {
  final List<LaboratoryData> laboratoryData;
  final String selectedYear;
  final String selectedLocation;
  final String currentMonthName;
  final bool isHorizontalView;
  final Size screenSize;

  const LaboratoryStyleTable({
    super.key,
    required this.laboratoryData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.currentMonthName,
    required this.isHorizontalView,
    required this.screenSize,
  });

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
                Text(
                  '$selectedYear - $currentMonthName',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  selectedLocation,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Note
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              '*All laboratory investigations included',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade600,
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
              child: _buildTable(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable() {
    if (isHorizontalView) {
      return _buildHorizontalTable();
    } else {
      return _buildVerticalTable();
    }
  }

  Widget _buildHorizontalTable() {
    final double dayColumnWidth = 60.0;
    final double testTypeColumnWidth = _calculateTestTypeColumnWidth();
    final double totalWidth = dayColumnWidth + (testTypeColumnWidth * 5);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: totalWidth,
            child: _buildHorizontalHeader(dayColumnWidth, testTypeColumnWidth),
          ),
          SizedBox(
            width: totalWidth,
            child: Column(
              children: laboratoryData.map((data) {
                return _buildHorizontalDataRow(
                  data,
                  dayColumnWidth,
                  testTypeColumnWidth,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalHeader(
    double dayColumnWidth,
    double testTypeColumnWidth,
  ) {
    return Container(
      child: Row(
        children: [
          // Day Column
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: const Text(
              'DAY',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 11,
              ),
            ),
          ),
          // Test Type Columns
          _buildHorizontalTestTypeHeader('ROUTINE', testTypeColumnWidth),
          _buildHorizontalTestTypeHeader('SPECIAL', testTypeColumnWidth),
          _buildHorizontalTestTypeHeader('PROFILE', testTypeColumnWidth),
          _buildHorizontalTestTypeHeader('EMERGENCY', testTypeColumnWidth),
          Container(
            width: testTypeColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8),
              ),
            ),
            child: const Text(
              'OT',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalTestTypeHeader(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(color: Colors.grey.shade300),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text(
                'CNT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 9,
                ),
              ),
              Text(
                'AMT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalDataRow(
    LaboratoryData data,
    double dayColumnWidth,
    double testTypeColumnWidth,
  ) {
    final isSummary = data.isSummary;
    final bool isEvenRow = laboratoryData.indexOf(data) % 2 == 0;
    final Color rowColor = isEvenRow ? Colors.white : Colors.grey.shade100;

    return Container(
      color: isSummary ? Colors.blue.shade50 : rowColor,
      child: Row(
        children: [
          // Day Cell
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            child: Text(
              data.day,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                color: isSummary ? Colors.blue.shade800 : Colors.blue.shade700,
                fontSize: 11,
              ),
            ),
          ),
          // Test Type Cells
          _buildHorizontalTestTypeCell(
            data.routineCount,
            data.routineAmount,
            testTypeColumnWidth,
            isSummary,
          ),
          _buildHorizontalTestTypeCell(
            data.specialCount,
            data.specialAmount,
            testTypeColumnWidth,
            isSummary,
          ),
          _buildHorizontalTestTypeCell(
            data.profileCount,
            data.profileAmount,
            testTypeColumnWidth,
            isSummary,
          ),
          _buildHorizontalTestTypeCell(
            data.emergencyCount,
            data.emergencyAmount,
            testTypeColumnWidth,
            isSummary,
          ),
          _buildHorizontalTestTypeCell(
            data.otCount,
            data.otAmount,
            testTypeColumnWidth,
            isSummary,
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalTestTypeCell(
    String count,
    String amount,
    double width,
    bool isSummary,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          SizedBox(
            width: width * 0.4,
            child: Text(
              count,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                color: isSummary
                    ? Colors.blue.shade800
                    : Colors.deepPurple.shade800,
                fontSize: 10,
              ),
            ),
          ),
          SizedBox(
            width: width * 0.6,
            child: Text(
              amount,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                color: isSummary
                    ? Colors.blue.shade800
                    : Colors.deepPurple.shade800,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalTable() {
    final double dayColumnWidth = 60.0;
    final double testTypeColumnWidth = _calculateTestTypeColumnWidth();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Day Column
        _buildDayColumn(dayColumnWidth),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Headers
                Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(8),
                    ),
                  ),
                  child: _buildTestTypeHeaders(testTypeColumnWidth),
                ),
                // Data Rows
                ...laboratoryData.map(
                  (data) => _buildTestTypeDataRow(data, testTypeColumnWidth),
                ),
              ],
            ),
          ),
        ),
      ],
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
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: const Text(
              'DAY',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 11,
              ),
            ),
          ),
          // Data Cells
          ...laboratoryData.map((data) {
            final isSummary = data.isSummary;
            final bool isEvenRow = laboratoryData.indexOf(data) % 2 == 0;
            final Color rowColor = isEvenRow
                ? Colors.white
                : Colors.grey.shade100;
            final bool isLastRow =
                laboratoryData.indexOf(data) == laboratoryData.length - 1;

            return Container(
              height: 50,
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
                  data.day,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                    color: isSummary
                        ? Colors.blue.shade800
                        : Colors.blue.shade700,
                    fontSize: 11,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTestTypeHeaders(double testTypeColumnWidth) {
    return Row(
      children: [
        _buildTestTypeHeaderCell('ROUTINE', testTypeColumnWidth),
        _buildTestTypeHeaderCell('SPECIAL', testTypeColumnWidth),
        _buildTestTypeHeaderCell('PROFILE', testTypeColumnWidth),
        _buildTestTypeHeaderCell('EMERGENCY', testTypeColumnWidth),
        _buildTestTypeHeaderCell('OT', testTypeColumnWidth),
      ],
    );
  }

  Widget _buildTestTypeHeaderCell(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text(
                'CNT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 9,
                ),
              ),
              Text(
                'AMT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTestTypeDataRow(
    LaboratoryData data,
    double testTypeColumnWidth,
  ) {
    final isSummary = data.isSummary;
    final bool isEvenRow = laboratoryData.indexOf(data) % 2 == 0;
    final Color rowColor = isEvenRow ? Colors.white : Colors.grey.shade100;
    final bool isLastRow =
        laboratoryData.indexOf(data) == laboratoryData.length - 1;

    return Container(
      height: 50,
      color: isSummary ? Colors.blue.shade50 : rowColor,
      child: Row(
        children: [
          _buildTestTypeDataCell(
            data.routineCount,
            data.routineAmount,
            testTypeColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildTestTypeDataCell(
            data.specialCount,
            data.specialAmount,
            testTypeColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildTestTypeDataCell(
            data.profileCount,
            data.profileAmount,
            testTypeColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildTestTypeDataCell(
            data.emergencyCount,
            data.emergencyAmount,
            testTypeColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildTestTypeDataCell(
            data.otCount,
            data.otAmount,
            testTypeColumnWidth,
            isSummary,
            isLastRow,
          ),
        ],
      ),
    );
  }

  Widget _buildTestTypeDataCell(
    String count,
    String amount,
    double width,
    bool isSummary,
    bool isLastRow,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: Colors.grey.shade300, width: 1),
          bottom: isLastRow
              ? BorderSide.none
              : BorderSide(color: Colors.grey.shade300, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          SizedBox(
            width: width * 0.4,
            child: Text(
              count,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                color: isSummary
                    ? Colors.blue.shade800
                    : Colors.deepPurple.shade800,
                fontSize: 10,
              ),
            ),
          ),
          SizedBox(
            width: width * 0.6,
            child: Text(
              amount,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                color: isSummary
                    ? Colors.blue.shade800
                    : Colors.deepPurple.shade800,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _calculateTestTypeColumnWidth() {
    return isHorizontalView ? 120.0 : 100.0;
  }
}

class LaboratoryData {
  final String day;
  final String routineCount;
  final String routineAmount;
  final String specialCount;
  final String specialAmount;
  final String profileCount;
  final String profileAmount;
  final String emergencyCount;
  final String emergencyAmount;
  final String otCount;
  final String otAmount;
  final bool isSummary;

  const LaboratoryData({
    required this.day,
    required this.routineCount,
    required this.routineAmount,
    required this.specialCount,
    required this.specialAmount,
    required this.profileCount,
    required this.profileAmount,
    required this.emergencyCount,
    required this.emergencyAmount,
    required this.otCount,
    required this.otAmount,
    this.isSummary = false,
  });
}

// Note: The AnimatedFancyDropdown class remains the same as in your Imaging page
// Make sure to include it in the same file or import it
