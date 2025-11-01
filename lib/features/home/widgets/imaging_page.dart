// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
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

    _fetchImagingData();
  }

  // Sample API method for Imaging Statistics
  Future<void> _fetchImagingData() async {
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
        ApiEndpoints.imaging,
        queryParams: _queryParams,
        headers: _headers,
      );

      apiResponces resp = apiResponce;

      // Handle the API response - FIXED: Use proper response handling
      if (resp.statusCode == 200) {
        // FIX: Use the correct property name from your ApiService response
        // Adjust this based on your actual ApiService implementation
        final responseData = resp.responce ?? []; // Use the correct property
        print("API Response Data: ${responseData}");

        final List<ImagingData> parsedData = _parseApiResponse(responseData);

        setState(() {
          imagingData = parsedData;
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
      ImagingData(
        repDate: "01",
        ctCount: "34",
        ctAmount: "₹2,01,100",
        usgCount: "59",
        usgAmount: "₹1,67,688",
        mriCount: "7",
        mriAmount: "₹58,200",
        xrayCount: "51",
        xrayAmount: "₹52,847",
        otCount: "-",
        otAmount: "-",
        isSummary: false,
      ),
      ImagingData(
        repDate: "02",
        ctCount: "29",
        ctAmount: "₹1,79,100",
        usgCount: "71",
        usgAmount: "₹1,96,158",
        mriCount: "11",
        mriAmount: "₹96,000",
        xrayCount: "67",
        xrayAmount: "₹72,205",
        otCount: "-",
        otAmount: "-",
        isSummary: false,
      ),
      ImagingData(
        repDate: "03",
        ctCount: "32",
        ctAmount: "₹1,80,450",
        usgCount: "52",
        usgAmount: "₹1,49,930",
        mriCount: "3",
        mriAmount: "₹26,200",
        xrayCount: "62",
        xrayAmount: "₹63,904",
        otCount: "3",
        otAmount: "₹31,700",
        isSummary: false,
      ),
      ImagingData(
        repDate: "04",
        ctCount: "42",
        ctAmount: "₹2,44,181",
        usgCount: "60",
        usgAmount: "₹1,58,629",
        mriCount: "5",
        mriAmount: "₹45,800",
        xrayCount: "70",
        xrayAmount: "₹81,561",
        otCount: "-",
        otAmount: "-",
        isSummary: false,
      ),
      ImagingData(
        repDate: "05",
        ctCount: "18",
        ctAmount: "₹1,16,450",
        usgCount: "38",
        usgAmount: "₹59,900",
        mriCount: "9",
        mriAmount: "₹98,480",
        xrayCount: "42",
        xrayAmount: "₹26,011",
        otCount: "-",
        otAmount: "-",
        isSummary: false,
      ),
      ImagingData(
        repDate: "TOT",
        ctCount: "908",
        ctAmount: "₹55,76,650",
        usgCount: "1861",
        usgAmount: "₹50,12,715",
        mriCount: "116",
        mriAmount: "₹12,43,880",
        xrayCount: "1709",
        xrayAmount: "₹18,50,583",
        otCount: "10",
        otAmount: "₹1,05,430",
        isSummary: true,
      ),
      ImagingData(
        repDate: "AVG",
        ctCount: "29",
        ctAmount: "₹1,79,892",
        usgCount: "60",
        usgAmount: "₹1,61,700",
        mriCount: "3",
        mriAmount: "₹40,125",
        xrayCount: "55",
        xrayAmount: "₹59,696",
        otCount: "-",
        otAmount: "-",
        isSummary: true,
      ),
    ];

    setState(() {
      imagingData = sampleData;
      isLoading = false;
    });
  }

  List<ImagingData> _parseApiResponse(List<dynamic> apiData) {
    final List<ImagingData> data = [];

    for (var item in apiData) {
      // Parse your API response here and convert to ImagingData
      // FIXED: Using RepDate instead of Day
      data.add(
        ImagingData(
          repDate: item['RepDate']?.toString() ?? item['Day']?.toString() ?? '',
          ctCount: item['CTCount']?.toString() ?? '0',
          ctAmount: _formatCurrency(_parseAmount(item['CTAmount'] ?? 0)),
          usgCount: item['USGCount']?.toString() ?? '0',
          usgAmount: _formatCurrency(_parseAmount(item['USGAmount'] ?? 0)),
          mriCount: item['MRICount']?.toString() ?? '0',
          mriAmount: _formatCurrency(_parseAmount(item['MRIAmount'] ?? 0)),
          xrayCount: item['XRayCount']?.toString() ?? '0',
          xrayAmount: _formatCurrency(_parseAmount(item['XRayAmount'] ?? 0)),
          otCount: item['OTCount']?.toString() ?? '0',
          otAmount: _formatCurrency(_parseAmount(item['OTAmount'] ?? 0)),
          isSummary:
              (item['RepDate']?.toString().contains('TOT') ?? false) ||
              (item['RepDate']?.toString().contains('AVG') ?? false) ||
              (item['Day']?.toString().contains('TOT') ?? false) ||
              (item['Day']?.toString().contains('AVG') ?? false),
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
        builder: (context, setDialogState) {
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
                              setDialogState(() {
                                tempMonth = monthData["number"]!;
                                tempMonthName = monthData["name"]!;
                              });

                              // Update the temp variables immediately when month is selected
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                setState(() {
                                  _tempSelectedMonth = tempMonth;
                                  _tempSelectedMonthName = tempMonthName;
                                });
                              });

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
        builder: (context, setDialogState) {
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
                              setDialogState(
                                () => _tempSelectedLocation = value,
                              );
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
                              setDialogState(() {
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
                              _fetchImagingData();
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
              )
            : ImagingStyleTable(
                key: ValueKey(
                  "vertical_${selectedLocation}_${selectedYear}_${selectedMonth}_${DateTime.now().millisecondsSinceEpoch}",
                ),
                imagingData: imagingData,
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
              '*MHC investigations excluded',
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
    final double dayColumnWidth = 80.0; // Increased width
    final double modalityColumnWidth = _calculateModalityColumnWidth();
    final double totalWidth = dayColumnWidth + (modalityColumnWidth * 5);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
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
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalHeader(
    double dayColumnWidth,
    double modalityColumnWidth,
  ) {
    return Container(
      child: Row(
        children: [
          // Day Column
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: const Text(
              'OCT',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 12,
              ),
            ),
          ),
          // Modality Columns
          _buildHorizontalModalityHeader('CT', modalityColumnWidth),
          _buildHorizontalModalityHeader('USG', modalityColumnWidth),
          _buildHorizontalModalityHeader('MRI', modalityColumnWidth),
          _buildHorizontalModalityHeader('X-Ray', modalityColumnWidth),
          Container(
            width: modalityColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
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
                fontSize: 12,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(color: Colors.grey.shade300),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text(
                'CNT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 10,
                ),
              ),
              Text(
                'AMT',
                style: TextStyle(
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

  Widget _buildHorizontalDataRow(
    ImagingData data,
    double dayColumnWidth,
    double modalityColumnWidth,
  ) {
    final isSummary = data.isSummary;
    final bool isEvenRow = imagingData.indexOf(data) % 2 == 0;
    final Color rowColor = isEvenRow ? Colors.white : Colors.grey.shade100;

    return Container(
      color: isSummary ? Colors.blue.shade50 : rowColor,
      child: Row(
        children: [
          // Day Cell - FIXED: Using repDate instead of day
          Container(
            width: dayColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Text(
              data.repDate,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: isSummary ? FontWeight.bold : FontWeight.normal,
                color: isSummary ? Colors.blue.shade800 : Colors.blue.shade700,
                fontSize: 11,
              ),
            ),
          ),
          // Modality Cells
          _buildHorizontalModalityCell(
            data.ctCount,
            data.ctAmount,
            modalityColumnWidth,
            isSummary,
          ),
          _buildHorizontalModalityCell(
            data.usgCount,
            data.usgAmount,
            modalityColumnWidth,
            isSummary,
          ),
          _buildHorizontalModalityCell(
            data.mriCount,
            data.mriAmount,
            modalityColumnWidth,
            isSummary,
          ),
          _buildHorizontalModalityCell(
            data.xrayCount,
            data.xrayAmount,
            modalityColumnWidth,
            isSummary,
          ),
          _buildHorizontalModalityCell(
            data.otCount,
            data.otAmount,
            modalityColumnWidth,
            isSummary,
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
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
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
                fontSize: 11,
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
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalTable() {
    final double dayColumnWidth = 80.0; // Increased width
    final double modalityColumnWidth = _calculateModalityColumnWidth();
    final double totalTableWidth = dayColumnWidth + (modalityColumnWidth * 5);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: SizedBox(
        width: totalTableWidth,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Day Column
            _buildDayColumn(dayColumnWidth),
            // Modality Columns
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Headers
                  Container(
                    height: 55,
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
                    (data) => _buildModalityDataRow(data, modalityColumnWidth),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
            height: 55,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
            ),
            child: const Text(
              'OCT',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black,
                fontSize: 12,
              ),
            ),
          ),
          // Data Cells - FIXED: Using repDate instead of day
          ...imagingData.map((data) {
            final isSummary = data.isSummary;
            final bool isEvenRow = imagingData.indexOf(data) % 2 == 0;
            final Color rowColor = isEvenRow
                ? Colors.white
                : Colors.grey.shade100;
            final bool isLastRow =
                imagingData.indexOf(data) == imagingData.length - 1;

            return Container(
              height: 55,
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

  Widget _buildModalityHeaders(double modalityColumnWidth) {
    return Row(
      children: [
        _buildModalityHeaderCell('CT', modalityColumnWidth),
        _buildModalityHeaderCell('USG', modalityColumnWidth),
        _buildModalityHeaderCell('MRI', modalityColumnWidth),
        _buildModalityHeaderCell('X-Ray', modalityColumnWidth),
        _buildModalityHeaderCell('OT', modalityColumnWidth),
      ],
    );
  }

  Widget _buildModalityHeaderCell(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text(
                'CNT',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  fontSize: 10,
                ),
              ),
              Text(
                'AMT',
                style: TextStyle(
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

  Widget _buildModalityDataRow(ImagingData data, double modalityColumnWidth) {
    final isSummary = data.isSummary;
    final bool isEvenRow = imagingData.indexOf(data) % 2 == 0;
    final Color rowColor = isEvenRow ? Colors.white : Colors.grey.shade100;
    final bool isLastRow = imagingData.indexOf(data) == imagingData.length - 1;

    return Container(
      height: 55,
      color: isSummary ? Colors.blue.shade50 : rowColor,
      child: Row(
        children: [
          _buildModalityDataCell(
            data.ctCount,
            data.ctAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildModalityDataCell(
            data.usgCount,
            data.usgAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildModalityDataCell(
            data.mriCount,
            data.mriAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildModalityDataCell(
            data.xrayCount,
            data.xrayAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
          ),
          _buildModalityDataCell(
            data.otCount,
            data.otAmount,
            modalityColumnWidth,
            isSummary,
            isLastRow,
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
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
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
                fontSize: 11,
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
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _calculateModalityColumnWidth() {
    return isHorizontalView ? 150.0 : 130.0; // Increased widths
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
  final String otCount;
  final String otAmount;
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
    required this.otCount,
    required this.otAmount,
    this.isSummary = false,
  });
}

// AnimatedFancyDropdown Widget
class AnimatedFancyDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final Function(String) onChanged;
  final String? errorText;
  final bool isExpanded;
  final VoidCallback onExpand;
  final List<GlobalKey<AnimatedFancyDropdownState>> otherDropdownKeys;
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
  State<AnimatedFancyDropdown> createState() => AnimatedFancyDropdownState();
}

class AnimatedFancyDropdownState extends State<AnimatedFancyDropdown>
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
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          collapse();
        },
        child: Container(
          color: Colors.transparent,
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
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
            ],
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

    return GestureDetector(
      onTap: () {},
      child: SizeTransition(
        sizeFactor: _expandAnimation,
        axisAlignment: -1.0,
        child: FadeTransition(
          opacity: _opacityAnimation,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.7,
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
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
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
                                  size: 16,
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isExpanded ? Colors.deepPurple : Colors.grey.shade400,
                  width: _isExpanded ? 1.5 : 1,
                ),
                color: Colors.white,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selected ?? 'Select...',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: hasValue
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: hasValue ? Colors.black87 : Colors.grey,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 250),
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
              padding: const EdgeInsets.only(left: 16),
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
