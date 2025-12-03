// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BedOccupancyScreen extends StatefulWidget {
  const BedOccupancyScreen({super.key});

  @override
  _BedOccupancyScreenState createState() => _BedOccupancyScreenState();
}

class _BedOccupancyScreenState extends State<BedOccupancyScreen> {
  // Enhanced Color Scheme - Professional & Minimal (matching Dialysis page)
  final Color _primaryColor = Colors.deepPurple;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Colors.black87;
  final Color _textSecondary = Colors.grey.shade700;
  final Color _textTertiary = Colors.grey.shade600;
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Colors.grey.shade50;
  final Color _summaryBackground = Colors.deepPurple.withOpacity(0.06);
  final Color _summaryText = Colors.deepPurple.shade800;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _vacantCardColor = Colors.blue;
  final Color _occupiedColor = Colors.orange;
  final Color _vacantColor = Colors.blue;
  final Color _cashColor = Colors.green;
  final Color _creditColor = Colors.orange;

  // Filter variables
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  List<String> years = [];
  late List<String> locations;

  // Loading state
  bool _isLoading = false;
  String _errorMessage = '';

  // Sample data - will be replaced by API data
  List<BedData> bedData = [];

  // Summary totals
  int totalOccupied = 0;
  int totalVacant = 0;
  int totalBeds = 0;
  int cashCount = 0;
  int creditCount = 0;

  // Client data from the image
  List<ClientData> clientData = [];

  // Specialty data
  List<SpecialtyData> specialtyData = [];

  // Page controller for the tabbed reports
  final PageController _reportPageController = PageController();
  int _currentReportIndex = 0;

  // Report titles for each tab - UPDATED with 5th tab
  final List<String> _reportTitles = [
    'Occupancy & Vacant Rooms',
    'Room Type Analysis',
    'Summary Statistics',
    'Client Analysis',
    'Specialty Analysis', // NEW TAB ADDED
  ];

  @override
  void initState() {
    super.initState();
    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[0];

    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri", "Medavakkam"];

    // Initialize client data from the image
    _initializeClientData();

    // Call the API when screen loads
    _fetchAdmissionsData();
  }

  void _initializeClientData() {
    clientData = [
      ClientData(name: 'GENERAL', count: 56, contributionPercentage: 36.60),
      ClientData(
        name: 'MEDIASSIST TPA SERVICES',
        count: 28,
        contributionPercentage: 18.30,
      ),
      ClientData(name: 'CGHS-RETIRED', count: 8, contributionPercentage: 5.23),
      ClientData(
        name: 'ANYWHERE - VIDAL HEALTH TPA SERVICES',
        count: 7,
        contributionPercentage: 4.58,
      ),
      ClientData(
        name: 'ICICI LOMBARD HEALTH INSURANCE',
        count: 7,
        contributionPercentage: 4.58,
      ),
      ClientData(
        name: 'VIDAL HEALTH TPA SERVICES',
        count: 5,
        contributionPercentage: 3.27,
      ),
      ClientData(
        name: 'FUTURE GENERALI',
        count: 5,
        contributionPercentage: 3.27,
      ),
      ClientData(
        name: 'Health Insurance TPA of India Ltd',
        count: 4,
        contributionPercentage: 2.61,
      ),
      ClientData(name: 'MD INDIA-TN', count: 4, contributionPercentage: 2.61),
      ClientData(
        name: 'AIRPORT AUTHORITY OF INDIA',
        count: 4,
        contributionPercentage: 2.61,
      ),
    ];
  }

  //=======================================================================================
  Future<void> _fetchAdmissionsData() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      print("🟡 Starting bed occupancy data fetch...");

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      Object userId =
          prefs.getInt('firstId') ??
          ((userData.isNotEmpty) ? userData['LoginId']?.toString() ?? '' : '');

      String authToken = (userData.isNotEmpty)
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId.toString(),
      };

      final apiResponse = await ApiService()
          .get(ApiEndpoints.bedOccupancy, headers: headers)
          .timeout(const Duration(seconds: 30));

      print("✅ API Response Status: ${apiResponse.statusCode}");

      if (apiResponse.statusCode == 200) {
        final responseData = jsonDecode(apiResponse.responce);

        // Check if response has data
        if (responseData['success'] == true || responseData['data'] != null) {
          final data = responseData['data'] ?? responseData;
          _processApiData(data);
        } else {
          throw Exception('API returned unsuccessful response');
        }
      } else {
        throw Exception(
          'API request failed with status: ${apiResponse.statusCode}',
        );
      }
    } catch (e) {
      print("❌ Error fetching bed occupancy data: $e");
      setState(() {
        _errorMessage = 'Failed to load data: $e';
        // Fallback to sample data if API fails
        if (bedData.isEmpty) {
          _loadSampleData();
        }
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _processApiData(dynamic data) {
    try {
      print("🔄 Processing API data...");

      List<BedData> newBedData = [];
      List<SpecialtyData> newSpecialtyData = [];

      // Reset totals
      int occupiedSum = 0;
      int vacantSum = 0;
      int bedsSum = 0;
      int cashSum = 0;
      int creditSum = 0;

      // Check if data is a list
      if (data is List) {
        print("📊 Data is a List with ${data.length} items");

        // Process for specialty analysis
        Map<String, int> specialtyCounts = {};
        for (var item in data) {
          try {
            // Parse bed data
            final bedItem = _parseBedData(item);
            newBedData.add(bedItem);

            // Update totals
            occupiedSum += (bedItem.mainO + bedItem.newO);
            vacantSum += (bedItem.mainV + bedItem.newV);
            bedsSum += bedItem.total;

            // Add cash/credit if available in data
            if (item['BillType'] == 'Cash') {
              cashSum++;
            } else if (item['BillType'] == 'Credit') {
              creditSum++;
            }

            // Process specialty data
            if (item['Specialty'] != null &&
                item['Specialty'].toString().isNotEmpty) {
              String specialty = item['Specialty'].toString();
              specialtyCounts[specialty] =
                  (specialtyCounts[specialty] ?? 0) + 1;
            }
          } catch (e) {
            print("⚠️ Error parsing item: $e");
          }
        }

        // Convert specialty counts to SpecialtyData list
        specialtyCounts.forEach((specialty, count) {
          newSpecialtyData.add(SpecialtyData(name: specialty, count: count));
        });

        // Sort specialty data by count (highest first)
        newSpecialtyData.sort((a, b) => b.count.compareTo(a.count));
      }
      // Check if data is a map with a list
      else if (data is Map && data.containsKey('bedList')) {
        final bedList = data['bedList'] as List;
        print("📊 Data has bedList with ${bedList.length} items");

        for (var item in bedList) {
          try {
            final bedItem = _parseBedData(item);
            newBedData.add(bedItem);

            occupiedSum += (bedItem.mainO + bedItem.newO);
            vacantSum += (bedItem.mainV + bedItem.newV);
            bedsSum += bedItem.total;
          } catch (e) {
            print("⚠️ Error parsing bedList item: $e");
          }
        }

        // Check for cash and credit data
        if (data.containsKey('cashCount')) {
          cashSum = data['cashCount'] ?? 0;
        }
        if (data.containsKey('creditCount')) {
          creditSum = data['creditCount'] ?? 0;
        }
      }
      // If data is empty or invalid structure, use sample data
      else {
        print("⚠️ Unexpected data structure, using sample data");
        _loadSampleData();
        return;
      }

      // If no data was parsed, use sample data
      if (newBedData.isEmpty) {
        print("⚠️ No valid data parsed, using sample data");
        _loadSampleData();
        return;
      }

      setState(() {
        bedData = newBedData;
        specialtyData = newSpecialtyData;
        totalOccupied = occupiedSum;
        totalVacant = vacantSum;
        totalBeds = bedsSum;
        cashCount = cashSum;
        creditCount = creditSum;
      });

      print("✅ Data processed successfully!");
      print("✅ Total beds: $totalBeds");
      print("✅ Occupied: $totalOccupied");
      print("✅ Vacant: $totalVacant");
      print("✅ Cash: $cashCount");
      print("✅ Credit: $creditCount");
      print("✅ Specialties: ${specialtyData.length}");
    } catch (e) {
      print("❌ Error processing data: $e");
      _loadSampleData();
    }
  }

  BedData _parseBedData(dynamic item) {
    // Adjust these field names based on your actual API response
    return BedData(
      roomType:
          item['roomType']?.toString() ??
          item['room_type']?.toString() ??
          'N/A',
      mainO:
          int.tryParse(
            item['mainO']?.toString() ?? item['main_o']?.toString() ?? '0',
          ) ??
          0,
      mainV:
          int.tryParse(
            item['mainV']?.toString() ?? item['main_v']?.toString() ?? '0',
          ) ??
          0,
      newO:
          int.tryParse(
            item['newO']?.toString() ?? item['new_o']?.toString() ?? '0',
          ) ??
          0,
      newV:
          int.tryParse(
            item['newV']?.toString() ?? item['new_v']?.toString() ?? '0',
          ) ??
          0,
      total: int.tryParse(item['total']?.toString() ?? '0') ?? 0,
      occupancyRate:
          int.tryParse(
            item['occupancyRate']?.toString() ??
                item['occupancy_rate']?.toString() ??
                '0',
          ) ??
          0,
    );
  }

  void _loadSampleData() {
    print("📋 Loading sample data...");

    setState(() {
      bedData = [
        BedData(
          roomType: 'A/C',
          mainO: 17,
          mainV: 6,
          newO: 72,
          newV: 21,
          total: 116,
          occupancyRate: 77,
        ),
        BedData(
          roomType: 'CTICU',
          mainO: 0,
          mainV: 2,
          newO: 0,
          newV: 0,
          total: 2,
          occupancyRate: 0,
        ),
        BedData(
          roomType: 'DELUXE',
          mainO: 1,
          mainV: 0,
          newO: 0,
          newV: 0,
          total: 1,
          occupancyRate: 100,
        ),
        BedData(
          roomType: 'GW A/C',
          mainO: 0,
          mainV: 8,
          newO: 12,
          newV: 7,
          total: 27,
          occupancyRate: 44,
        ),
        BedData(
          roomType: 'ICU',
          mainO: 0,
          mainV: 0,
          newO: 20,
          newV: 0,
          total: 20,
          occupancyRate: 100,
        ),
        BedData(
          roomType: 'ISOLATION ICU',
          mainO: 0,
          mainV: 0,
          newO: 0,
          newV: 1,
          total: 1,
          occupancyRate: 0,
        ),
        BedData(
          roomType: 'ISOLATION WARD',
          mainO: 0,
          mainV: 0,
          newO: 0,
          newV: 1,
          total: 1,
          occupancyRate: 0,
        ),
        BedData(
          roomType: 'NICU',
          mainO: 0,
          mainV: 0,
          newO: 5,
          newV: 8,
          total: 13,
          occupancyRate: 38,
        ),
        BedData(
          roomType: 'NON A/C',
          mainO: 6,
          mainV: 1,
          newO: 1,
          newV: 0,
          total: 8,
          occupancyRate: 88,
        ),
        BedData(
          roomType: 'OT RECOVERY',
          mainO: 1,
          mainV: 4,
          newO: 0,
          newV: 4,
          total: 9,
          occupancyRate: 11,
        ),
        BedData(
          roomType: 'PICU',
          mainO: 0,
          mainV: 0,
          newO: 5,
          newV: 4,
          total: 9,
          occupancyRate: 56,
        ),
        BedData(
          roomType: 'SD ICU',
          mainO: 0,
          mainV: 0,
          newO: 11,
          newV: 3,
          total: 14,
          occupancyRate: 79,
        ),
        BedData(
          roomType: 'SUPER DELUXE',
          mainO: 1,
          mainV: 0,
          newO: 7,
          newV: 2,
          total: 10,
          occupancyRate: 80,
        ),
        BedData(
          roomType: 'TRANSPLANT ICU',
          mainO: 0,
          mainV: 0,
          newO: 0,
          newV: 1,
          total: 1,
          occupancyRate: 0,
        ),
      ];

      // Calculate totals from sample data
      totalOccupied = 159;
      totalVacant = 73;
      totalBeds = 232;
      cashCount = 53;
      creditCount = 106;

      // Create sample specialty data
      specialtyData = [
        SpecialtyData(name: 'Intensivist', count: 25),
        SpecialtyData(name: 'General Medicine', count: 18),
        SpecialtyData(name: 'Obstetrics and Gynaecology', count: 15),
        SpecialtyData(name: 'Cardiology', count: 12),
        SpecialtyData(name: 'Paediatrics', count: 10),
        SpecialtyData(name: 'Neurology', count: 8),
        SpecialtyData(name: 'Orthopaedics', count: 7),
        SpecialtyData(name: 'Medical Oncology', count: 6),
        SpecialtyData(name: 'Neonatology', count: 5),
        SpecialtyData(name: 'Surgical Gastroenterology', count: 4),
      ];
    });

    print("✅ Sample data loaded");
  }
  //=======================================================================================

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;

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
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.33,
                minHeight: 180,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filter',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Location',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: _textPrimary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: locationDropdownKey,
                            selectedValue: tempSelectedLocation,
                            items: locations,
                            onChanged: (value) =>
                                setState(() => tempSelectedLocation = value),
                            isExpanded: false,
                            onExpand: () =>
                                yearDropdownKey.currentState?.collapse(),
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
                          Text(
                            'Year',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: _textPrimary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          AnimatedFancyDropdown(
                            key: yearDropdownKey,
                            selectedValue: tempSelectedYear,
                            items: years,
                            onChanged: (value) {
                              setState(() {
                                tempSelectedYear = value;
                              });
                            },
                            isExpanded: false,
                            onExpand: () =>
                                locationDropdownKey.currentState?.collapse(),
                            otherDropdownKeys: [locationDropdownKey],
                            maxDropdownHeight: 120,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primaryColor,
                              side: BorderSide(
                                color: _primaryColor.withOpacity(0.5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: Text(
                              'Close',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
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
                                // Refresh data when filters change
                                _fetchAdmissionsData();
                              });
                              Navigator.of(context).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 3,
                              shadowColor: _primaryColor.withOpacity(0.2),
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: _primaryColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Text(
                                  'Apply',
                                  style: GoogleFonts.poppins(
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
    ).then((_) {
      // This ensures the UI updates when the dialog closes
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surfaceColor,
      appBar: AppBar(
        backgroundColor: _backgroundColor,
        foregroundColor: _textPrimary,
        centerTitle: true,
        elevation: 0,
        title: Text(
          'Bed Occupancy',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: _textPrimary,
          ),
        ),
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.arrow_back, color: _primaryColor, size: 18),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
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
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.filter_list_rounded,
                    size: 18,
                    color: _primaryColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty && bedData.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _errorMessage,
                    style: GoogleFonts.poppins(color: Colors.red),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _fetchAdmissionsData,
                    child: Text('Retry'),
                  ),
                ],
              ),
            )
          : AnimatedSwitcher(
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
              child: Column(
                children: [
                  // Header Card (matching Dialysis page style)
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _headerBackground,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: _primaryColor.withOpacity(0.15),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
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
                              selectedYear,
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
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
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            selectedLocation,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: _buildBedOccupancyWithTable()),
                ],
              ),
            ),
    );
  }

  Widget _buildBedOccupancyWithTable() {
    if (bedData.isEmpty) {
      return Center(
        child: Text(
          'No data available',
          style: GoogleFonts.poppins(color: _textSecondary),
        ),
      );
    }

    // Sort bed data by occupied count (highest first) and take top 5
    List<BedData> sortedByOccupied = List.from(bedData)
      ..sort((a, b) {
        final totalOccupiedA = a.mainO + a.newO;
        final totalOccupiedB = b.mainO + b.newO;
        return totalOccupiedB.compareTo(totalOccupiedA);
      });

    List<BedData> topOccupancy = sortedByOccupied.take(5).toList();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Percentage Circle Chart
            _buildHalfPieChartWithCashCredit(),

            const SizedBox(height: 20),

            // Summary Cards with Percentages
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCardWithPercentage(
                    title: 'OCCUPIED',
                    value: totalOccupied.toString(),
                    percentage: totalBeds > 0
                        ? '${(totalOccupied / totalBeds * 100).toStringAsFixed(1)}%'
                        : '0%',
                    color: _occupiedColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCardWithPercentage(
                    title: 'VACANT',
                    value: totalVacant.toString(),
                    percentage: totalBeds > 0
                        ? '${(totalVacant / totalBeds * 100).toStringAsFixed(1)}%'
                        : '0%',
                    color: _vacantCardColor,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Tabbed Reports Section - Modified with PageView (NOW 5 TABS)
            _buildTabbedReportsSection(topOccupancy),

            const SizedBox(height: 20),

            // Main Table Container
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Table Header
                  Container(
                    decoration: BoxDecoration(
                      color: _tableHeaderBg,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        topRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Room Type Column
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Text(
                              'ROOM TYPE',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                                fontSize: 12,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                        // Main Section
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'MAIN',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    color: _textPrimary,
                                    fontSize: 12,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          'O',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            color: _textSecondary,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          'V',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            color: _textSecondary,
                                            fontSize: 11,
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
                        // New Section
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'NEW',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    color: _textPrimary,
                                    fontSize: 12,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          'O',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            color: _textSecondary,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          'V',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                            color: _textSecondary,
                                            fontSize: 11,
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
                        // Total Column
                        Expanded(
                          flex: 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 12,
                            ),
                            child: Text(
                              'TOTAL',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                color: _textPrimary,
                                fontSize: 12,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Table Rows
                  ...bedData.asMap().entries.map((entry) {
                    final index = entry.key;
                    final data = entry.value;
                    final bool isEvenRow = index % 2 == 0;
                    final Color rowColor = isEvenRow ? _rowEven : _rowOdd;

                    return Container(
                      decoration: BoxDecoration(
                        color: rowColor,
                        border: Border(top: BorderSide(color: _borderColor)),
                      ),
                      child: Row(
                        children: [
                          // Room Type
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  right: BorderSide(color: _borderColor),
                                ),
                              ),
                              child: Text(
                                data.roomType,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                          ),
                          // Main Section Data
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                border: Border(
                                  right: BorderSide(color: _borderColor),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        data.mainO.toString(),
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        data.mainV.toString(),
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // New Section Data
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                border: Border(
                                  right: BorderSide(color: _borderColor),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        data.newO.toString(),
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        data.newV.toString(),
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Total
                          Expanded(
                            flex: 1,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                                horizontal: 12,
                              ),
                              child: Text(
                                data.total.toString(),
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // Grand Total Row - DYNAMIC VALUES
                  Container(
                    decoration: BoxDecoration(
                      color: _summaryBackground,
                      border: Border(top: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Text(
                              'GRAND TOTAL',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: _summaryText,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      _calculateMainO().toString(),
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: _summaryText,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      _calculateMainV().toString(),
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: _summaryText,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      _calculateNewO().toString(),
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: _summaryText,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      _calculateNewV().toString(),
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: _summaryText,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 16,
                              horizontal: 12,
                            ),
                            child: Text(
                              totalBeds.toString(),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: _summaryText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Additional Summary Rows - DYNAMIC VALUES
                  _buildAdditionalSummaryRow(
                    'OCCUPIED',
                    totalOccupied.toString(),
                    _occupiedColor,
                  ),

                  // CASH # Row - DYNAMIC VALUES
                  Container(
                    decoration: BoxDecoration(
                      color: _cashColor.withOpacity(0.1),
                      border: Border(top: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Text(
                              'CASH #',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _cashColor,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      cashCount > 0 ? cashCount.toString() : '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _cashColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _cashColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _cashColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _cashColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 12,
                            ),
                            child: Text(
                              cashCount.toString(),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _cashColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // CREDIT # Row - DYNAMIC VALUES
                  Container(
                    decoration: BoxDecoration(
                      color: _creditColor.withOpacity(0.1),
                      border: Border(top: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Text(
                              'CREDIT #',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _creditColor,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      creditCount > 0
                                          ? creditCount.toString()
                                          : '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _creditColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _creditColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _creditColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _creditColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 12,
                            ),
                            child: Text(
                              creditCount.toString(),
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _creditColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  _buildAdditionalSummaryRow(
                    'VACANT',
                    totalVacant.toString(),
                    _vacantColor,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildTabbedReportsSection(List<BedData> occupancyData) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Tab Header - UPDATED with dynamic title (NOW 5 TABS)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _primaryColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _reportTitles[_currentReportIndex],
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: _primaryColor,
                  ),
                ),
                // Removed the three dots indicators
              ],
            ),
          ),

          // Swipeable Reports Container - DECREASED HEIGHT
          SizedBox(
            height:
                280, // DECREASED from 450 to 280 to show only 3 items initially
            child: PageView(
              controller: _reportPageController,
              onPageChanged: (index) {
                setState(() {
                  _currentReportIndex = index;
                });
              },
              children: [
                // Report 1: Occupancy & Vacant Rooms
                _buildOccupancyVacantReport(occupancyData),

                // Report 2: Room Type Analysis
                _buildRoomTypeAnalysisReport(),

                // Report 3: Summary Statistics
                _buildSummaryStatisticsReport(),

                // Report 4: Client Name Analysis
                _buildClientAnalysisReport(),

                // Report 5: NEW - Specialty Analysis
                _buildSpecialtyAnalysisReport(),
              ],
            ),
          ),

          // Navigation Dots - UPDATED for 5 tabs
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _currentReportIndex > 0
                      ? () {
                          _reportPageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      : null,
                  icon: Icon(
                    Icons.arrow_back_ios,
                    size: 16,
                    color: _currentReportIndex > 0
                        ? _primaryColor
                        : Colors.grey,
                  ),
                ),
                const SizedBox(width: 20),
                ...List.generate(5, (index) {
                  // CHANGED from 4 to 5
                  return GestureDetector(
                    onTap: () {
                      _reportPageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _currentReportIndex == index ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _currentReportIndex == index
                            ? _primaryColor
                            : Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 20),
                IconButton(
                  onPressed:
                      _currentReportIndex <
                          4 // CHANGED from 3 to 4
                      ? () {
                          _reportPageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      : null,
                  icon: Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color:
                        _currentReportIndex <
                            4 // CHANGED from 3 to 4
                        ? _primaryColor
                        : Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOccupancyVacantReport(List<BedData> occupancyData) {
    // Take all 5 occupancy data items for this report
    return Scrollbar(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top 5 Occupied Rooms',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              ...occupancyData.asMap().entries.map((entry) {
                final index = entry.key + 1; // Start from 1 instead of 0
                final bedData = entry.value;
                final totalOccupied = bedData.mainO + bedData.newO;
                final totalVacant = bedData.mainV + bedData.newV;
                final total = totalOccupied + totalVacant;
                final occupiedPercentage = total > 0
                    ? (totalOccupied / total * 100).toInt()
                    : 0;
                final vacantPercentage = total > 0
                    ? (totalVacant / total * 100).toInt()
                    : 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 35,
                      height: 35,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '#$index',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                    title: Text(
                      bedData.roomType,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        // Progress Bar
                        Container(
                          width: double.infinity,
                          height: 6,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: totalOccupied,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.red,
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(4),
                                      bottomLeft: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: totalVacant,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.green,
                                    borderRadius: const BorderRadius.only(
                                      topRight: Radius.circular(4),
                                      bottomRight: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: RichText(
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'Occupied: ',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '$totalOccupied',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            Colors.black, // Change as you want
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Vacant: ',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  TextSpan(
                                    text: '$totalVacant',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black, // Value color
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    trailing: Container(
                      width: 35,
                      height: 35,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '$vacantPercentage%',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoomTypeAnalysisReport() {
    // Sort by total beds
    List<BedData> sortedByTotal = List.from(bedData)
      ..sort((a, b) => b.total.compareTo(a.total));

    List<BedData> topByTotal = sortedByTotal.take(6).toList();

    return Scrollbar(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top 6 Room Types by Capacity',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              ...topByTotal.asMap().entries.map((entry) {
                final index = entry.key + 1;
                final data = entry.value;
                final totalOccupied = data.mainO + data.newO;
                final occupancyPercentage = data.total > 0
                    ? (totalOccupied / data.total * 100).toInt()
                    : 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(
                          child: Text(
                            '#$index',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _primaryColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              data.roomType,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: totalOccupied / data.total,
                                    backgroundColor: Colors.grey.shade200,
                                    color: Colors.green,
                                    borderRadius: BorderRadius.circular(4),
                                    minHeight: 6,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$occupancyPercentage%',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${totalOccupied}/${data.total}',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                          Text(
                            'Beds',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: _textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _summaryBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Room Types',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${bedData.length}',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _primaryColor,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Avg Occupancy',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${totalBeds > 0 ? (totalOccupied / totalBeds * 100).toStringAsFixed(1) : '0'}%',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _primaryColor,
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
    );
  }

  Widget _buildSummaryStatisticsReport() {
    // Calculate some statistics
    double avgOccupancy = totalBeds > 0 ? (totalOccupied / totalBeds * 100) : 0;
    double cashPercentage = totalBeds > 0 ? (cashCount / totalBeds * 100) : 0;
    double creditPercentage = totalBeds > 0
        ? (creditCount / totalBeds * 100)
        : 0;

    // Find room type with highest occupancy
    BedData? highestOccupancyRoom;
    double highestOccupancyRate = 0;
    for (var data in bedData) {
      if (data.total > 0) {
        double rate = ((data.mainO + data.newO) / data.total * 100);
        if (rate > highestOccupancyRate) {
          highestOccupancyRate = rate;
          highestOccupancyRoom = data;
        }
      }
    }

    // Find room type with lowest occupancy
    BedData? lowestOccupancyRoom;
    double lowestOccupancyRate = 100;
    for (var data in bedData) {
      if (data.total > 0) {
        double rate = ((data.mainO + data.newO) / data.total * 100);
        if (rate < lowestOccupancyRate) {
          lowestOccupancyRate = rate;
          lowestOccupancyRoom = data;
        }
      }
    }

    return Scrollbar(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Key Statistics',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // Key Statistics Grid
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.3,
                children: [
                  _buildStatCard(
                    'Total Beds',
                    totalBeds.toString(),
                    Icons.bed,
                    _primaryColor,
                  ),
                  _buildStatCard(
                    'Occupancy Rate',
                    '${avgOccupancy.toStringAsFixed(1)}%',
                    Icons.trending_up,
                    _occupiedColor,
                  ),
                  _buildStatCard(
                    'Vacant Beds',
                    totalVacant.toString(),
                    Icons.event_available,
                    _vacantColor,
                  ),
                  _buildStatCard(
                    'Cash Patients',
                    cashCount.toString(),
                    Icons.monetization_on,
                    _cashColor,
                  ),
                  _buildStatCard(
                    'Credit Patients',
                    creditCount.toString(),
                    Icons.credit_card,
                    _creditColor,
                  ),
                  _buildStatCard(
                    'Room Types',
                    bedData.length.toString(),
                    Icons.meeting_room,
                    Colors.deepOrange,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Highlights Section
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Highlights',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (highestOccupancyRoom != null)
                      _buildHighlightItem(
                        'Highest Occupancy',
                        '${highestOccupancyRoom.roomType} (${highestOccupancyRate.toStringAsFixed(1)}%)',
                        Icons.arrow_upward,
                        Colors.green,
                      ),
                    if (lowestOccupancyRoom != null)
                      _buildHighlightItem(
                        'Lowest Occupancy',
                        '${lowestOccupancyRoom.roomType} (${lowestOccupancyRate.toStringAsFixed(1)}%)',
                        Icons.arrow_downward,
                        Colors.orange,
                      ),
                    _buildHighlightItem(
                      'Cash vs Credit',
                      '${cashPercentage.toStringAsFixed(1)}% vs ${creditPercentage.toStringAsFixed(1)}%',
                      Icons.compare_arrows,
                      Colors.purple,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClientAnalysisReport() {
    // Calculate total count for all clients
    int totalClientCount = clientData.fold(
      0,
      (sum, client) => sum + client.count,
    );

    return Scrollbar(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top 10 Clients by Bed Occupancy',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // Client List - All 10 clients with scroll
              ...clientData.asMap().entries.map((entry) {
                final index = entry.key + 1;
                final client = entry.value;

                // Calculate the percentage of occupied beds this client represents
                double clientOccupancyPercentage = totalOccupied > 0
                    ? (client.count / totalOccupied * 100)
                    : 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 35,
                      height: 35,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '#$index',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),

                    title: Text(
                      _getShortClientName(client.name),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),

                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),

                        // ======== PROGRESS BAR WITH CENTERED PERCENT TEXT =========
                        Container(
                          width: double.infinity,
                          height: 22,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Stack(
                            children: [
                              // Grey background
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),

                              // Filled purple section
                              Container(
                                width: (clientOccupancyPercentage * 3).clamp(
                                  20,
                                  300,
                                ),
                                // Min width 20 for visibility
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.deepPurple.shade400,
                                      Colors.deepPurple.shade300,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),

                              // Centered percentage text (white color)
                              Center(
                                child: Text(
                                  '${clientOccupancyPercentage.toStringAsFixed(1)}%',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black, // white text on bar
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),

                    // ===== TRAILING COUNT BOX =====
                    trailing: Container(
                      width: 35,
                      height: 35,
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '${client.count}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),

              const SizedBox(height: 16),

              // Summary Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _summaryBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Clients',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              '${clientData.length}',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Total Occupied',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              '$totalOccupied',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.deepOrange,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: _borderColor, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Top Contributor',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              clientData.isNotEmpty
                                  ? _getShortClientName(clientData[0].name)
                                  : 'N/A',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Beds',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              clientData.isNotEmpty
                                  ? '${clientData[0].count}'
                                  : '0',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: _borderColor, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Share of Total',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              totalOccupied > 0 && clientData.isNotEmpty
                                  ? '${((clientData[0].count / totalOccupied) * 100).toStringAsFixed(1)}%'
                                  : '0%',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.purple,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Total Client Beds',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              '$totalClientCount',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.blue,
                              ),
                            ),
                          ],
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
    );
  }

  Widget _buildSpecialtyAnalysisReport() {
    // Calculate total specialty count
    int totalSpecialtyCount = specialtyData.fold(
      0,
      (sum, specialty) => sum + specialty.count,
    );

    // Take top 10 specialties for display
    List<SpecialtyData> topSpecialties = specialtyData.take(10).toList();

    return Scrollbar(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top 10 Specialties by Patient Count',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(height: 16),

              // Specialty List - Top 10 specialties with scroll
              ...topSpecialties.asMap().entries.map((entry) {
                final index = entry.key + 1;
                final specialty = entry.value;

                // Calculate the percentage of total occupied beds this specialty represents
                double specialtyPercentage = totalOccupied > 0
                    ? (specialty.count / totalOccupied * 100)
                    : 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 35,
                      height: 35,
                      decoration: BoxDecoration(
                        color: _getSpecialtyColor(index),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          '#$index',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),

                    title: Text(
                      _getShortSpecialtyName(specialty.name),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textPrimary,
                      ),
                    ),

                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),

                        // ======== PROGRESS BAR WITH CENTERED PERCENT TEXT =========
                        Container(
                          width: double.infinity,
                          height: 22,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Stack(
                            children: [
                              // Grey background
                              Positioned.fill(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),

                              // Filled colored section based on index
                              Container(
                                width: (specialtyPercentage * 3).clamp(20, 300),
                                // Min width 20 for visibility
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      _getSpecialtyColor(index),
                                      _getSpecialtyColor(
                                        index,
                                      ).withOpacity(0.7),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),

                              // Centered percentage text (white color)
                              Center(
                                child: Text(
                                  '${specialtyPercentage.toStringAsFixed(1)}%',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),

                    // ===== TRAILING COUNT BOX =====
                    trailing: Container(
                      width: 35,
                      height: 35,
                      decoration: BoxDecoration(
                        color: _getSpecialtyColor(index).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '${specialty.count}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: _getSpecialtyColor(index),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),

              const SizedBox(height: 16),

              // Summary Card for Specialty Analysis
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _summaryBackground,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Specialties',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              '${specialtyData.length}',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Total Patients',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              '$totalSpecialtyCount',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.deepOrange,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: _borderColor, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Top Specialty',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              specialtyData.isNotEmpty
                                  ? _getShortSpecialtyName(
                                      specialtyData[0].name,
                                    )
                                  : 'N/A',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _primaryColor,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Patients',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              specialtyData.isNotEmpty
                                  ? '${specialtyData[0].count}'
                                  : '0',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: _borderColor, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Share of Total',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              totalOccupied > 0 && specialtyData.isNotEmpty
                                  ? '${((specialtyData[0].count / totalOccupied) * 100).toStringAsFixed(1)}%'
                                  : '0%',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.purple,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Unique Specialties',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              '${specialtyData.length}',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(color: _borderColor, height: 1),
                    const SizedBox(height: 12),
                    // Additional Stats
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Avg Patients/Specialty',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              specialtyData.isNotEmpty
                                  ? '${(totalSpecialtyCount / specialtyData.length).toStringAsFixed(1)}'
                                  : '0',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.teal,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Top 3 Share',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _textSecondary,
                              ),
                            ),
                            Text(
                              totalOccupied > 0 && specialtyData.length >= 3
                                  ? '${((specialtyData.take(3).fold(0, (sum, spec) => sum + spec.count) / totalOccupied) * 100).toStringAsFixed(1)}%'
                                  : '0%',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.amber,
                              ),
                            ),
                          ],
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
    );
  }

  // Helper method to get specialty color based on index
  Color _getSpecialtyColor(int index) {
    List<Color> colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
      Colors.cyan,
      Colors.amber,
    ];
    return colors[(index - 1) % colors.length];
  }

  String _getShortSpecialtyName(String fullName) {
    if (fullName.length <= 22) return fullName;
    return '${fullName.substring(0, 19)}...';
  }

  String _getShortClientName(String fullName) {
    if (fullName.length <= 20) return fullName;
    return '${fullName.substring(0, 17)}...';
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 24, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: _textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightItem(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper methods to calculate totals
  int _calculateMainO() {
    return bedData.fold(0, (sum, data) => sum + data.mainO);
  }

  int _calculateMainV() {
    return bedData.fold(0, (sum, data) => sum + data.mainV);
  }

  int _calculateNewO() {
    return bedData.fold(0, (sum, data) => sum + data.newO);
  }

  int _calculateNewV() {
    return bedData.fold(0, (sum, data) => sum + data.newV);
  }

  Widget _buildAdditionalSummaryRow(String title, String value, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border(top: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: _borderColor)),
              ),
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              child: Text(
                value,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHalfPieChartWithCashCredit() {
    final cashPercentage = totalBeds > 0 ? (cashCount / totalBeds * 100) : 0;
    final creditPercentage = totalBeds > 0
        ? (creditCount / totalBeds * 100)
        : 0;
    final vacantPercentage = totalBeds > 0
        ? (totalVacant / totalBeds * 100)
        : 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'Bed Occupancy Overview',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _primaryColor,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Half pie chart (180 degrees) with 3 sections
                SizedBox(
                  height: 200,
                  width: 200,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 1,
                      centerSpaceRadius: 70,
                      startDegreeOffset: 180,
                      sections: [
                        // Cash - Green
                        PieChartSectionData(
                          color: _cashColor,
                          value: cashPercentage.toDouble(),
                          radius: 60,
                          title: '',
                        ),
                        // Credit - Orange
                        PieChartSectionData(
                          color: _creditColor,
                          value: creditPercentage.toDouble(),
                          radius: 60,
                          title: '',
                        ),
                        // Vacant - Blue
                        PieChartSectionData(
                          color: _vacantColor,
                          value: vacantPercentage.toDouble(),
                          radius: 60,
                          title: '',
                        ),
                      ],
                    ),
                  ),
                ),
                // Center text
                Positioned(
                  bottom: 60,
                  child: Column(
                    children: [
                      Text(
                        'TOTAL',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _textTertiary,
                        ),
                      ),
                      Text(
                        totalBeds.toString(),
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Enhanced Legend with Cash and Credit
          Column(
            children: [
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildLegendItem(_cashColor, 'CASH #', cashCount.toString()),
                  _buildLegendItem(
                    _creditColor,
                    'CREDIT #',
                    creditCount.toString(),
                  ),
                  _buildLegendItem(
                    _vacantColor,
                    'VACANT',
                    totalVacant.toString(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String title, String value) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _textTertiary,
              ),
            ),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryCardWithPercentage({
    required String title,
    required String value,
    required String percentage,
    required Color color,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, color.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Column(
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              percentage,
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ====================== ANIMATED FANCY DROPDOWN ======================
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
        onTap: () => collapse(),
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
                            horizontal: 12,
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
                        fontSize: 12,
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
          if (widget.errorText != null) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                widget.errorText!,
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.red),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class BedData {
  final String roomType;
  final int mainO;
  final int mainV;
  final int newO;
  final int newV;
  final int total;
  final int occupancyRate;

  BedData({
    required this.roomType,
    required this.mainO,
    required this.mainV,
    required this.newO,
    required this.newV,
    required this.total,
    required this.occupancyRate,
  });
}

class ClientData {
  final String name;
  final int count;
  final double contributionPercentage;

  ClientData({
    required this.name,
    required this.count,
    required this.contributionPercentage,
  });
}

// NEW: Specialty Data class
class SpecialtyData {
  final String name;
  final int count;

  SpecialtyData({required this.name, required this.count});
}
