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

  // Main data from API
  List<dynamic> apiData = [];
  List<BedData> bedData = [];
  List<ClientData> clientData = [];
  List<SpecialtyData> specialtyData = [];

  // Summary totals calculated from API
  int totalOccupied = 0;
  int totalVacant = 0;
  int totalBeds = 0;
  int cashCount = 0;
  int creditCount = 0;

  // Page controller for the tabbed reports
  final PageController _reportPageController = PageController();
  int _currentReportIndex = 0;

  // Report titles for each tab
  final List<String> _reportTitles = [
    'Occupancy & Vacant Rooms',
    'Room Type Analysis',
    'Client Analysis',
    'Specialty Analysis',
  ];

  // Pagination states for each tab
  Map<int, int> _visibleItemsCount = {
    0: 5, // Occupancy & Vacant Rooms
    1: 5, // Room Type Analysis
    2: 5, // Client Analysis
    3: 5, // Specialty Analysis
  };

  @override
  void initState() {
    super.initState();
    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[0];

    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri", "Medavakkam"];

    // Call the API when screen loads
    _fetchAdmissionsData();
  }

  Future<void> _fetchAdmissionsData() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    print("🟡 Starting bed occupancy data fetch...");

    try {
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
        final responseData = apiResponse.responce;
        print("📊 Response data type: ${responseData.runtimeType}");

        dynamic processedData;

        if (responseData is List) {
          // API returns array directly
          processedData = responseData;
        } else if (responseData is Map && responseData['data'] is List) {
          // API returns {data: [...]}
          processedData = responseData['data'];
        } else if (responseData is String) {
          // Try to decode JSON string
          try {
            final decodedData = jsonDecode(responseData);
            if (decodedData is List) {
              processedData = decodedData;
            } else if (decodedData is Map && decodedData['data'] is List) {
              processedData = decodedData['data'];
            } else {
              throw Exception('Unexpected data structure');
            }
          } catch (e) {
            throw Exception('Failed to parse JSON: $e');
          }
        } else {
          throw Exception('Unexpected response format');
        }

        _processApiData(processedData);
      } else {
        throw Exception('API Error: ${apiResponse.statusCode}');
      }
    } catch (e) {
      print("❌ Error fetching data: $e");
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load data: $e';
      });
    }
  }

  void _processApiData(dynamic data) {
    try {
      print("🔄 Processing API data...");

      if (data is List) {
        print("📊 Data is a List with ${data.length} items");
        apiData = data;

        // Reset all counters
        totalOccupied = 0;
        totalVacant = 0;
        totalBeds = data.length;
        cashCount = 0;
        creditCount = 0;

        // Debug: Print first 5 items to understand structure
        if (data.isNotEmpty) {
          print("🔍 Sample data structure:");
          for (int i = 0; i < (data.length > 5 ? 5 : data.length); i++) {
            print("Item $i:");
            print("  RoomStatus: ${data[i]['RoomStatus']}");
            print("  BillType: ${data[i]['BillType']}");
            print("  RoomType: ${data[i]['RoomType']}");
            print("  ClientName: ${data[i]['ClientName']}");
            print("  Specialty: ${data[i]['Specialty']}");
          }
        }

        // Calculate statistics from API data
        _calculateStatistics();

        // Process data for tabs
        _processTabData();

        setState(() {
          _isLoading = false;
        });
      } else {
        print("⚠️ Unexpected data structure: ${data.runtimeType}");
        setState(() {
          _isLoading = false;
          _errorMessage = 'Invalid data format received from API';
        });
      }
    } catch (e) {
      print("❌ Error processing data: $e");
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error processing data: $e';
      });
    }
  }

  void _calculateStatistics() {
    print("📊 Calculating statistics from ${apiData.length} items...");

    for (var item in apiData) {
      // Count RoomStatus (Occupied vs Vacant)
      if (item['RoomStatus'] != null) {
        String roomStatus = item['RoomStatus'].toString().toLowerCase().trim();

        // Normalize different spellings
        if (roomStatus == 'occupied' || roomStatus == 'booked') {
          totalOccupied++;
        } else if (roomStatus == 'vacant' || roomStatus == 'vaccant') {
          totalVacant++;
        } else {
          // For any other status, check if it's occupied-like or vacant-like
          if (roomStatus.contains('occ') || roomStatus.contains('book')) {
            totalOccupied++;
          } else {
            totalVacant++;
          }
        }
      } else {
        // If RoomStatus is null, count as vacant
        totalVacant++;
      }

      // Count BillType (Cash vs Credit)
      if (item['BillType'] != null) {
        String billType = item['BillType'].toString().toLowerCase().trim();
        if (billType == 'cash') {
          cashCount++;
        } else if (billType == 'credit') {
          creditCount++;
        }
      }
    }

    print("✅ Final Statistics:");
    print("   Total Beds: $totalBeds");
    print("   Occupied: $totalOccupied");
    print("   Vacant: $totalVacant");
    print("   Sum Check: ${totalOccupied + totalVacant} = $totalBeds");
    print("   Cash: $cashCount");
    print("   Credit: $creditCount");
  }

  void _processTabData() {
    print("🔄 Processing data for tabs...");

    // 1. Process Room Type Data for Occupancy & Vacant Rooms tab
    Map<String, RoomTypeStats> roomTypeMap = {};

    for (var item in apiData) {
      String roomType = item['RoomType']?.toString() ?? 'Unknown';
      String roomStatus =
          item['RoomStatus']?.toString().toLowerCase().trim() ?? '';

      if (!roomTypeMap.containsKey(roomType)) {
        roomTypeMap[roomType] = RoomTypeStats(occupied: 0, vacant: 0);
      }

      if (roomStatus == 'occupied' ||
          roomStatus == 'booked' ||
          roomStatus.contains('occ') ||
          roomStatus.contains('book')) {
        roomTypeMap[roomType]!.occupied++;
      } else {
        roomTypeMap[roomType]!.vacant++;
      }
    }

    // Convert to BedData list
    bedData = roomTypeMap.entries.map((entry) {
      String roomType = entry.key;
      int occupied = entry.value.occupied;
      int vacant = entry.value.vacant;
      int total = occupied + vacant;
      int occupancyRate = total > 0 ? ((occupied / total) * 100).round() : 0;

      return BedData(
        roomType: roomType,
        mainO: 0,
        mainV: 0,
        newO: occupied,
        newV: vacant,
        total: total,
        occupancyRate: occupancyRate,
      );
    }).toList();

    // Sort by occupied count (highest first)
    bedData.sort((a, b) => b.newO.compareTo(a.newO));

    print("📊 Bed Data processed: ${bedData.length} room types");

    // 2. Process Client Data
    Map<String, int> clientCounts = {};

    for (var item in apiData) {
      if (item['ClientName'] != null) {
        String clientName = item['ClientName'].toString();
        String roomStatus =
            item['RoomStatus']?.toString().toLowerCase().trim() ?? '';

        // Only count occupied rooms for clients
        if (roomStatus == 'occupied' ||
            roomStatus == 'booked' ||
            roomStatus.contains('occ') ||
            roomStatus.contains('book')) {
          clientCounts[clientName] = (clientCounts[clientName] ?? 0) + 1;
        }
      }
    }

    // Convert to ClientData list and sort by count
    clientData = clientCounts.entries.map((entry) {
      String name = entry.key;
      int count = entry.value;
      double contributionPercentage = totalOccupied > 0
          ? (count / totalOccupied * 100)
          : 0;

      return ClientData(
        name: name,
        count: count,
        contributionPercentage: double.parse(
          contributionPercentage.toStringAsFixed(2),
        ),
      );
    }).toList();

    clientData.sort((a, b) => b.count.compareTo(a.count));
    print("📊 Client Data processed: ${clientData.length} clients");

    // 3. Process Specialty Data
    Map<String, int> specialtyCounts = {};

    for (var item in apiData) {
      if (item['Specialty'] != null) {
        String specialty = item['Specialty'].toString();
        String roomStatus =
            item['RoomStatus']?.toString().toLowerCase().trim() ?? '';

        // Only count occupied rooms for specialties
        if ((roomStatus == 'occupied' ||
                roomStatus == 'booked' ||
                roomStatus.contains('occ') ||
                roomStatus.contains('book')) &&
            specialty.isNotEmpty &&
            specialty.toLowerCase() != 'null') {
          specialtyCounts[specialty] = (specialtyCounts[specialty] ?? 0) + 1;
        }
      }
    }

    // Convert to SpecialtyData list and sort by count
    specialtyData = specialtyCounts.entries.map((entry) {
      return SpecialtyData(name: entry.key, count: entry.value);
    }).toList();

    specialtyData.sort((a, b) => b.count.compareTo(a.count));
    print("📊 Specialty Data processed: ${specialtyData.length} specialties");
  }

  // Method to toggle show more/less for specific tab
  void _toggleShowMore(int tabIndex, int totalItems) {
    setState(() {
      if (_visibleItemsCount[tabIndex] == 5) {
        // Show all items
        _visibleItemsCount[tabIndex] = totalItems;
      } else {
        // Show only 5 items
        _visibleItemsCount[tabIndex] = 5;
      }
    });
  }

  // Method to get visible items for a specific tab
  List<dynamic> _getVisibleItems(int tabIndex, List<dynamic> allItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? 5;
    return allItems.take(visibleCount).toList();
  }

  // Check if there are more items to show
  bool _hasMoreItems(int tabIndex, int totalItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? 5;
    return totalItems > visibleCount;
  }

  // Check if showing all items
  bool _isShowingAll(int tabIndex, int totalItems) {
    final visibleCount = _visibleItemsCount[tabIndex] ?? 5;
    return visibleCount >= totalItems;
  }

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
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.deepPurple),
              ),
            )
          : _errorMessage.isNotEmpty && apiData.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage,
                    style: GoogleFonts.poppins(color: Colors.red, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _fetchAdmissionsData,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  // Header Card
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
                  _buildBedOccupancyWithTable(),
                ],
              ),
            ),
    );
  }

  Widget _buildBedOccupancyWithTable() {
    if (apiData.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.bed_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No bed occupancy data available',
              style: GoogleFonts.poppins(color: _textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchAdmissionsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
              child: Text(
                'Refresh Data',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Percentage Circle Chart
        _buildHalfPieChartWithCashCredit(),

        const SizedBox(height: 20),

        // Summary Cards with Percentages
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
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
        ),

        const SizedBox(height: 20),

        // Tabbed Reports Section
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildTabbedReportsSection(),
        ),

        const SizedBox(height: 20),

        // Dummy Data Table - As requested, only the table uses dummy data
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildDummyDataTable(),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildDummyDataTable() {
    // This table uses dummy data as requested
    List<Map<String, dynamic>> dummyTableData = [
      {
        'roomType': 'A/C',
        'mainO': 17,
        'mainV': 6,
        'newO': 72,
        'newV': 21,
        'total': 116,
        'occupancy': 77,
      },
      {
        'roomType': 'CTICU',
        'mainO': 0,
        'mainV': 2,
        'newO': 0,
        'newV': 0,
        'total': 2,
        'occupancy': 0,
      },
      {
        'roomType': 'DELUXE',
        'mainO': 1,
        'mainV': 0,
        'newO': 0,
        'newV': 0,
        'total': 1,
        'occupancy': 100,
      },
      {
        'roomType': 'GW A/C',
        'mainO': 0,
        'mainV': 8,
        'newO': 12,
        'newV': 7,
        'total': 27,
        'occupancy': 44,
      },
      {
        'roomType': 'ICU',
        'mainO': 0,
        'mainV': 0,
        'newO': 20,
        'newV': 0,
        'total': 20,
        'occupancy': 100,
      },
      {
        'roomType': 'ISOLATION ICU',
        'mainO': 0,
        'mainV': 0,
        'newO': 0,
        'newV': 1,
        'total': 1,
        'occupancy': 0,
      },
      {
        'roomType': 'ISOLATION WARD',
        'mainO': 0,
        'mainV': 0,
        'newO': 0,
        'newV': 1,
        'total': 1,
        'occupancy': 0,
      },
      {
        'roomType': 'NICU',
        'mainO': 0,
        'mainV': 0,
        'newO': 5,
        'newV': 8,
        'total': 13,
        'occupancy': 38,
      },
      {
        'roomType': 'NON A/C',
        'mainO': 6,
        'mainV': 1,
        'newO': 1,
        'newV': 0,
        'total': 8,
        'occupancy': 88,
      },
      {
        'roomType': 'OT RECOVERY',
        'mainO': 1,
        'mainV': 4,
        'newO': 0,
        'newV': 4,
        'total': 9,
        'occupancy': 11,
      },
      {
        'roomType': 'PICU',
        'mainO': 0,
        'mainV': 0,
        'newO': 5,
        'newV': 4,
        'total': 9,
        'occupancy': 56,
      },
      {
        'roomType': 'SD ICU',
        'mainO': 0,
        'mainV': 0,
        'newO': 11,
        'newV': 3,
        'total': 14,
        'occupancy': 79,
      },
      {
        'roomType': 'SUPER DELUXE',
        'mainO': 1,
        'mainV': 0,
        'newO': 7,
        'newV': 2,
        'total': 10,
        'occupancy': 80,
      },
      {
        'roomType': 'TRANSPLANT ICU',
        'mainO': 0,
        'mainV': 0,
        'newO': 0,
        'newV': 1,
        'total': 1,
        'occupancy': 0,
      },
    ];

    // Calculate totals for dummy data
    int dummyMainO = dummyTableData.fold(
      0,
      (sum, item) => sum + (item['mainO'] as int),
    );
    int dummyMainV = dummyTableData.fold(
      0,
      (sum, item) => sum + (item['mainV'] as int),
    );
    int dummyNewO = dummyTableData.fold(
      0,
      (sum, item) => sum + (item['newO'] as int),
    );
    int dummyNewV = dummyTableData.fold(
      0,
      (sum, item) => sum + (item['newV'] as int),
    );
    int dummyTotal = dummyTableData.fold(
      0,
      (sum, item) => sum + (item['total'] as int),
    );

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
                      border: Border(right: BorderSide(color: _borderColor)),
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
                      border: Border(right: BorderSide(color: _borderColor)),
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
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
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
                      border: Border(right: BorderSide(color: _borderColor)),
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
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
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

          // Table Rows (Dummy Data)
          ...dummyTableData.asMap().entries.map((entry) {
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
                        border: Border(right: BorderSide(color: _borderColor)),
                      ),
                      child: Text(
                        data['roomType'].toString(),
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
                        border: Border(right: BorderSide(color: _borderColor)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: Center(
                              child: Text(
                                data['mainO'].toString(),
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
                                data['mainV'].toString(),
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
                        border: Border(right: BorderSide(color: _borderColor)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: Center(
                              child: Text(
                                data['newO'].toString(),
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
                                data['newV'].toString(),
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
                        data['total'].toString(),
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

          // Grand Total Row (Dummy Data)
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
                      border: Border(right: BorderSide(color: _borderColor)),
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
                      border: Border(right: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: Center(
                            child: Text(
                              dummyMainO.toString(),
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
                              dummyMainV.toString(),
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
                      border: Border(right: BorderSide(color: _borderColor)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Expanded(
                          child: Center(
                            child: Text(
                              dummyNewO.toString(),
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
                              dummyNewV.toString(),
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
                      dummyTotal.toString(),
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

          // Additional Summary Rows (Using API data for Occupied and Vacant)
          _buildAdditionalSummaryRow(
            'OCCUPIED',
            totalOccupied.toString(),
            _occupiedColor,
          ),

          // CASH # Row (Using API data)
          Container(
            decoration: BoxDecoration(
              color: _cashColor.withOpacity(0.1),
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border(right: BorderSide(color: _borderColor)),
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

          // CREDIT # Row (Using API data)
          Container(
            decoration: BoxDecoration(
              color: _creditColor.withOpacity(0.1),
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border(right: BorderSide(color: _borderColor)),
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
    );
  }

  Widget _buildTabbedReportsSection() {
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
          // Tab Header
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
              ],
            ),
          ),

          // Swipeable Reports Container - RESPONSIVE HEIGHT
          Container(
            constraints: BoxConstraints(
              minHeight: 400, // Minimum height
              maxHeight:
                  MediaQuery.of(context).size.height *
                  0.6, // Maximum 60% of screen
            ),
            child: PageView(
              controller: _reportPageController,
              onPageChanged: (index) {
                setState(() {
                  _currentReportIndex = index;
                });
              },
              children: [
                _buildOccupancyVacantReport(),
                _buildRoomTypeAnalysisReport(),
                _buildClientAnalysisReport(),
                _buildSpecialtyAnalysisReport(),
              ],
            ),
          ),

          // Navigation Dots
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
                ...List.generate(4, (index) {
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
                  onPressed: _currentReportIndex < 3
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
                    color: _currentReportIndex < 3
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

  Widget _buildOccupancyVacantReport() {
    final visibleItems = _getVisibleItems(0, bedData);
    final totalItems = bedData.length;
    final hasMoreItems = _hasMoreItems(0, totalItems);
    final isShowingAll = _isShowingAll(0, totalItems);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Top Occupied Room Types',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final bedData = entry.value;
            final totalOccupied = bedData.newO;
            final totalVacant = bedData.newV;
            final total = bedData.total;
            final occupiedPercentage = bedData.occupancyRate;

            return Container(
              margin: const EdgeInsets.only(bottom: 8, left: 16, right: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                leading: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      '#${index + 1}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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
                        RichText(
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
                                  color: Colors.black,
                                ),
                              ),
                            ],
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
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${occupiedPercentage}%',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: _primaryColor,
                      ),
                    ),
                    Text(
                      'Contribution',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: _textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(0, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: _primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isShowingAll ? 'Show Less' : 'Show More',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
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
                        'Total Room',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '$totalItems',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Avg Vacancy',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '${totalBeds > 0 ? (totalVacant / totalBeds * 100).toStringAsFixed(1) : '0'}%',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _vacantColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildRoomTypeAnalysisReport() {
    // Sort by total beds (capacity)
    List<BedData> sortedByTotal = List.from(bedData)
      ..sort((a, b) => b.total.compareTo(a.total));

    final visibleItems = _getVisibleItems(1, sortedByTotal);
    final totalItems = sortedByTotal.length;
    final hasMoreItems = _hasMoreItems(1, totalItems);
    final isShowingAll = _isShowingAll(1, totalItems);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Room Types by Capacity',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final data = entry.value;
            final occupancyPercentage = data.occupancyRate;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        '#${index + 1}',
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
                                value:
                                    data.newO /
                                    (data.total > 0 ? data.total : 1),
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
                        '${data.newO}/${data.total}',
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

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(1, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: _primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isShowingAll ? 'Show Less' : 'Show More',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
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
                        'Total Room',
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
                    crossAxisAlignment: CrossAxisAlignment.center,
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Avg Vacancy',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '${totalBeds > 0 ? (totalVacant / totalBeds * 100).toStringAsFixed(1) : '0'}%',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _vacantColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildClientAnalysisReport() {
    // Calculate total client occupied beds
    int totalClientOccupied = clientData.fold(
      0,
      (sum, client) => sum + client.count,
    );

    final visibleItems = _getVisibleItems(2, clientData);
    final totalItems = clientData.length;
    final hasMoreItems = _hasMoreItems(2, totalItems);
    final isShowingAll = _isShowingAll(2, totalItems);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Top Clients by Bed Occupancy',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final client = entry.value;
            double clientOccupancyPercentage = totalBeds > 0
                ? (client.count / totalBeds * 100)
                : 0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: ListTile(
                leading: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      '#${index + 1}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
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
                    Container(
                      width: double.infinity,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          Container(
                            width: (clientOccupancyPercentage * 3).clamp(
                              20,
                              300,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.blue.shade400,
                                  Colors.blue.shade300,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          Center(
                            child: Text(
                              '${clientOccupancyPercentage.toStringAsFixed(1)}%',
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
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${client.count}',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.blue,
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
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(2, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: _primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isShowingAll ? 'Show Less' : 'Show More',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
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
                        'Total Clients',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '$totalItems',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Client Occupied',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '$totalClientOccupied',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Share of Total',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        totalBeds > 0
                            ? '${((totalClientOccupied / totalBeds) * 100).toStringAsFixed(1)}%'
                            : '0%',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.purple,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSpecialtyAnalysisReport() {
    int totalSpecialtyCount = specialtyData.fold(
      0,
      (sum, specialty) => sum + specialty.count,
    );

    final visibleItems = _getVisibleItems(3, specialtyData);
    final totalItems = specialtyData.length;
    final hasMoreItems = _hasMoreItems(3, totalItems);
    final isShowingAll = _isShowingAll(3, totalItems);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Specialties by Patient Count',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textSecondary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${visibleItems.length}/$totalItems',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...visibleItems.asMap().entries.map((entry) {
            final index = entry.key;
            final specialty = entry.value;
            double specialtyPercentage = totalBeds > 0
                ? (specialty.count / totalBeds * 100)
                : 0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10, left: 16, right: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderColor),
              ),
              child: ListTile(
                leading: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.teal.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      '#${index + 1}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.teal,
                      ),
                    ),
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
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
                    Container(
                      width: double.infinity,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          Container(
                            width: (specialtyPercentage * 3).clamp(20, 300),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.teal.shade400,
                                  Colors.teal.shade300,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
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
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${specialty.count}',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.teal,
                      ),
                    ),
                    Text(
                      'Patients',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: _textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Show More/Less Button
          if (hasMoreItems)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: GestureDetector(
                onTap: () => _toggleShowMore(3, totalItems),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isShowingAll ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: _primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isShowingAll ? 'Show Less' : 'Show More',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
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
                        'Total Specialties',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '$totalItems',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Total Patients',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Share of Total',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        totalBeds > 0
                            ? '${((totalSpecialtyCount / totalBeds) * 100).toStringAsFixed(1)}%'
                            : '0%',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.purple,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  String _getShortSpecialtyName(String fullName) {
    if (fullName.length <= 22) return fullName;
    return '${fullName.substring(0, 19)}...';
  }

  String _getShortClientName(String fullName) {
    if (fullName.length <= 20) return fullName;
    return '${fullName.substring(0, 17)}...';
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
    // Calculate percentages based on API data
    final cashPercentage = totalBeds > 0 ? (cashCount / totalBeds * 100) : 0;
    final creditPercentage = totalBeds > 0
        ? (creditCount / totalBeds * 100)
        : 0;
    final occupiedPercentage = totalBeds > 0
        ? (totalOccupied / totalBeds * 100)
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
                SizedBox(
                  height: 200,
                  width: 200,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 70,
                      startDegreeOffset: 180,
                      sections: [
                        PieChartSectionData(
                          color: _cashColor,
                          value: cashPercentage.toDouble(),
                          radius: 60,
                          title: '',
                          showTitle: false,
                        ),
                        PieChartSectionData(
                          color: _creditColor,
                          value: creditPercentage.toDouble(),
                          radius: 60,
                          title: '',
                          showTitle: false,
                        ),
                        PieChartSectionData(
                          color: _vacantColor,
                          value: vacantPercentage.toDouble(),
                          radius: 60,
                          title: '',
                          showTitle: false,
                        ),
                      ],
                    ),
                  ),
                ),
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
                      Text(
                        '${occupiedPercentage.toStringAsFixed(1)}% Occupied',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Summary Statistics Container moved here
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Key Statistics',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildStatItem(
                      'Cash Patients',
                      cashCount.toString(),
                      _cashColor,
                    ),
                    _buildStatItem(
                      'Credit Patients',
                      creditCount.toString(),
                      _creditColor,
                    ),
                    _buildStatItem(
                      'Vacant Beds',
                      totalVacant.toString(),
                      _vacantColor,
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
                          'Occupancy Rate',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${occupiedPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _occupiedColor,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Vacancy Rate',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          '${vacantPercentage.toStringAsFixed(1)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _vacantColor,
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
    );
  }

  Widget _buildStatItem(String title, String value, Color color) {
    return Column(
      children: [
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
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: _textTertiary,
          ),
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

class SpecialtyData {
  final String name;
  final int count;

  SpecialtyData({required this.name, required this.count});
}

class RoomTypeStats {
  int occupied;
  int vacant;

  RoomTypeStats({required this.occupied, required this.vacant});
}
