import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';

class BedOccupancyScreen extends StatefulWidget {
  @override
  _BedOccupancyScreenState createState() => _BedOccupancyScreenState();
}

class _BedOccupancyScreenState extends State<BedOccupancyScreen> {
  // Enhanced Color Scheme
  final Color _primaryColor = Colors.deepPurple;
  final Color _headerBackgroundColor = Colors.deepPurple;
  final Color _headerTextColor = Colors.white;
  final Color _rowBackgroundEven = Colors.white;
  final Color _rowBackgroundOdd = Colors.grey.shade50;
  final Color _summaryBackgroundColor = Colors.deepPurple.withOpacity(0.08);
  final Color _borderColor = Colors.grey.shade300;
  final Color _tableHeaderBackground = Colors.grey.shade100;
  final Color _summaryCardColor = Colors.deepPurple;
  final Color _vacantCardColor = Colors.green;
  final Color _dataTextColor = Colors.black87;
  final Color _summaryTextColor = Colors.deepPurple;
  final Color _occupiedColor = Colors.orange;
  final Color _vacantColor = Colors.green;
  final Color _chartColor = Colors.blue;

  // Filter variables
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  List<String> years = [];
  late List<String> locations;

  // Filter dialog variables
  String _tempSelectedLocation = "Pallikaranai";
  String _tempSelectedYear = "2025";

  // Sample data - replace with your API data
  List<BedData> bedData = [
    BedData(
      roomType: 'A/C',
      mainO: 22,
      mainV: 1,
      newO: 90,
      newV: 3,
      total: 116,
      occupancyRate: 94,
    ),
    BedData(
      roomType: 'CTICU',
      mainO: 1,
      mainV: 1,
      newO: 0,
      newV: 0,
      total: 2,
      occupancyRate: 100,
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
      mainO: 4,
      mainV: 4,
      newO: 15,
      newV: 4,
      total: 27,
      occupancyRate: 81,
    ),
    BedData(
      roomType: 'ICU',
      mainO: 0,
      mainV: 0,
      newO: 17,
      newV: 3,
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
      mainO: 7,
      mainV: 0,
      newO: 1,
      newV: 0,
      total: 8,
      occupancyRate: 100,
    ),
    BedData(
      roomType: 'OT RECOVERY',
      mainO: 1,
      mainV: 4,
      newO: 3,
      newV: 1,
      total: 9,
      occupancyRate: 44,
    ),
    BedData(
      roomType: 'PICU',
      mainO: 0,
      mainV: 0,
      newO: 3,
      newV: 6,
      total: 9,
      occupancyRate: 33,
    ),
    BedData(
      roomType: 'SD ICU',
      mainO: 0,
      mainV: 0,
      newO: 13,
      newV: 1,
      total: 14,
      occupancyRate: 93,
    ),
    BedData(
      roomType: 'SUPER DELUXE',
      mainO: 1,
      mainV: 0,
      newO: 6,
      newV: 2,
      total: 9,
      occupancyRate: 78,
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

  // Training Load Data for different time periods
  final Map<String, List<TrainingData>> trainingData = {
    'Weekly': [
      TrainingData(
        date: '17/10',
        load: 1200,
        total: 100,
        occupied: 76,
        vacant: 24,
      ),
      TrainingData(
        date: '23/10',
        load: 1400,
        total: 105,
        occupied: 80,
        vacant: 25,
      ),
      TrainingData(
        date: '30/10',
        load: 1100,
        total: 95,
        occupied: 70,
        vacant: 25,
      ),
      TrainingData(
        date: '06/11',
        load: 1800,
        total: 120,
        occupied: 95,
        vacant: 25,
      ),
      TrainingData(
        date: '13/11',
        load: 1598,
        total: 100,
        occupied: 76,
        vacant: 24,
      ),
    ],
    '1 Month': [
      TrainingData(
        date: '01/10',
        load: 1000,
        total: 90,
        occupied: 65,
        vacant: 25,
      ),
      TrainingData(
        date: '08/10',
        load: 1300,
        total: 95,
        occupied: 70,
        vacant: 25,
      ),
      TrainingData(
        date: '15/10',
        load: 1200,
        total: 100,
        occupied: 75,
        vacant: 25,
      ),
      TrainingData(
        date: '22/10',
        load: 1400,
        total: 105,
        occupied: 80,
        vacant: 25,
      ),
      TrainingData(
        date: '29/10',
        load: 1100,
        total: 95,
        occupied: 70,
        vacant: 25,
      ),
      TrainingData(
        date: '05/11',
        load: 1800,
        total: 120,
        occupied: 95,
        vacant: 25,
      ),
      TrainingData(
        date: '13/11',
        load: 1598,
        total: 100,
        occupied: 76,
        vacant: 24,
      ),
    ],
    '3 Months': [
      TrainingData(
        date: '01/08',
        load: 900,
        total: 80,
        occupied: 55,
        vacant: 25,
      ),
      TrainingData(
        date: '15/08',
        load: 1100,
        total: 85,
        occupied: 60,
        vacant: 25,
      ),
      TrainingData(
        date: '01/09',
        load: 1000,
        total: 90,
        occupied: 65,
        vacant: 25,
      ),
      TrainingData(
        date: '15/09',
        load: 1300,
        total: 95,
        occupied: 70,
        vacant: 25,
      ),
      TrainingData(
        date: '01/10',
        load: 1200,
        total: 100,
        occupied: 75,
        vacant: 25,
      ),
      TrainingData(
        date: '15/10',
        load: 1400,
        total: 105,
        occupied: 80,
        vacant: 25,
      ),
      TrainingData(
        date: '01/11',
        load: 1800,
        total: 120,
        occupied: 95,
        vacant: 25,
      ),
      TrainingData(
        date: '13/11',
        load: 1598,
        total: 100,
        occupied: 76,
        vacant: 24,
      ),
    ],
  };

  int _selectedTab = 0;
  String _selectedTrainingPeriod = 'Weekly';

  @override
  void initState() {
    super.initState();
    // Generate years from 2025 down to 2014
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[0];

    // Initialize locations
    locations = ["Pallikaranai", "Adyar", "Siruseri", "Medavakkam"];
  }

  void _showFilterDialog(BuildContext context) {
    _tempSelectedLocation = selectedLocation;
    _tempSelectedYear = selectedYear;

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
                maxHeight: MediaQuery.of(context).size.height * 0.4,
                minHeight: 200,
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
                            items: locations.map((String location) {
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
                                setState(() {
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
                                  style: GoogleFonts.poppins(fontSize: 14),
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setState(() {
                                  _tempSelectedYear = newValue;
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
                              foregroundColor: _primaryColor,
                              side: BorderSide(
                                color: _primaryColor.withOpacity(0.5),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Close',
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
                              setState(() {
                                selectedLocation = _tempSelectedLocation;
                                selectedYear = _tempSelectedYear;
                              });
                              Navigator.of(context).pop();
                              // Here you would typically fetch new data based on filters
                              // _fetchBedOccupancyData();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primaryColor,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 3,
                              shadowColor: _primaryColor.withOpacity(0.2),
                            ),
                            child: Text(
                              'Apply',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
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
        centerTitle: true,
        elevation: 4,
        shadowColor: _primaryColor.withOpacity(0.1),
        title: Text(
          _selectedTab == 0 ? 'Bed Occupancy' : 'Training Load',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: _primaryColor,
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
      body: Column(
        children: [
          // Tab Bar
          Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(child: _buildTabButton('Bed Occupancy', 0)),
                Expanded(child: _buildTabButton('Training Load', 1)),
              ],
            ),
          ),
          // Filter Info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    selectedLocation,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    selectedYear,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _selectedTab == 0
                ? _buildBedOccupancyWithTable()
                : _buildTrainingLoad(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(String title, int index) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedTab = index;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: _selectedTab == index ? _primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _selectedTab == index
                  ? Colors.white
                  : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBedOccupancyWithTable() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Header with Time
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'BED OCCUPANCY STATUS',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _primaryColor,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '13 Nov 2025',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Summary Cards
            Row(
              children: [
                Expanded(
                  child: _buildSummaryCard(
                    title: 'TOTAL',
                    value: '100',
                    color: Colors.blueAccent,
                  ),
                ),
                const SizedBox(width: 12),

                Expanded(
                  child: _buildSummaryCard(
                    title: 'OCCUPIED',
                    value: '76',
                    color: _summaryCardColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSummaryCard(
                    title: 'VOCANT',
                    value: '24',
                    color: _vacantCardColor,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Room Type Cards (Similar to image)
            _buildRoomTypeCards(),

            const SizedBox(height: 20),

            // Main Table Container
            Container(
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
                children: [
                  // Table Header
                  Container(
                    decoration: BoxDecoration(
                      color: _tableHeaderBackground,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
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
                                fontWeight: FontWeight.w900,
                                color: Colors.black87,
                                fontSize: 12,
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
                                    fontWeight: FontWeight.w900,
                                    color: Colors.black87,
                                    fontSize: 12,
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
                                            fontWeight: FontWeight.w900,
                                            color: Colors.black87,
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
                                            fontWeight: FontWeight.w900,
                                            color: Colors.black87,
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
                                    fontWeight: FontWeight.w900,
                                    color: Colors.black87,
                                    fontSize: 12,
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
                                            fontWeight: FontWeight.w900,
                                            color: Colors.black87,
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
                                            fontWeight: FontWeight.w900,
                                            color: Colors.black87,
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
                                fontWeight: FontWeight.w900,
                                color: Colors.black87,
                                fontSize: 12,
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
                    final Color rowColor = isEvenRow
                        ? _rowBackgroundEven
                        : _rowBackgroundOdd;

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
                                  color: _dataTextColor,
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
                                          color: _dataTextColor,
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
                                          color: _dataTextColor,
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
                                          color: _dataTextColor,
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
                                          color: _dataTextColor,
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
                                  color: _dataTextColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),

                  // Grand Total Row
                  Container(
                    decoration: BoxDecoration(
                      color: _summaryBackgroundColor,
                      border: Border(top: BorderSide(color: _borderColor)),
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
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
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: _summaryTextColor,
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
                                      '37',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: _summaryTextColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '10',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: _summaryTextColor,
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
                                      '153',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: _summaryTextColor,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '31',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: _summaryTextColor,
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
                              '231',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: _summaryTextColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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

  Widget _buildRoomTypeCards() {
    // Get the first few room types for the cards (similar to the image)
    final List<BedData> cardData = bedData.take(4).toList();

    return Column(
      children: [
        // First Row of Cards
        Row(
          children: [
            Expanded(child: _buildRoomTypeCard(cardData[0])),
            const SizedBox(width: 12),
            Expanded(child: _buildRoomTypeCard(cardData[1])),
          ],
        ),
        const SizedBox(height: 12),
        // Second Row of Cards
        Row(
          children: [
            Expanded(child: _buildRoomTypeCard(cardData[2])),
            const SizedBox(width: 12),
            Expanded(child: _buildRoomTypeCard(cardData[3])),
          ],
        ),
      ],
    );
  }

  Widget _buildRoomTypeCard(BedData data) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Room Type Title
            Text(
              data.roomType,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _primaryColor,
              ),
            ),
            const SizedBox(height: 8),

            // Occupancy Rate
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Occupancy: ${data.occupancyRate}%',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _primaryColor,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Data Table
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(color: _borderColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  // Header Row
                  Container(
                    decoration: BoxDecoration(
                      color: _tableHeaderBackground,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(8),
                        topRight: Radius.circular(8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Occupied',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: _borderColor),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'New',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Center(
                              child: Text(
                                'Vacant',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Data Row
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(color: _borderColor),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '${data.mainO + data.newO}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: _occupiedColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(color: _borderColor),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '${data.newO}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: Text(
                              '${data.mainV + data.newV}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: _vacantColor,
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

            const SizedBox(height: 8),

            // Total Beds
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _summaryBackgroundColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Center(
                child: Text(
                  'Total Beds: ${data.total}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _summaryTextColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, color.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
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
        ],
      ),
    );
  }

  Widget _buildTrainingLoad() {
    final currentData = trainingData[_selectedTrainingPeriod]!;
    final currentTrainingData = currentData.last; // Get latest data for gauge
    final minLoad = currentData
        .map((e) => e.load)
        .reduce((a, b) => a < b ? a : b);
    final maxLoad = currentData
        .map((e) => e.load)
        .reduce((a, b) => a > b ? a : b);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Header
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_primaryColor, _primaryColor.withOpacity(0.8)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TRAINING LOAD',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '13 November 2025',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withOpacity(0.9),
                    ),
                  ),
                ],
              ),
            ),

            // Enhanced Gauge Chart with three segments
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(20),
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
                children: [
                  SizedBox(
                    height: 250,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Enhanced Gauge Background with three segments
                        CustomPaint(
                          size: Size(200, 200),
                          painter: EnhancedGaugePainter(
                            total: currentTrainingData.total,
                            occupied: currentTrainingData.occupied,
                            vacant: currentTrainingData.vacant,
                            primaryColor: _primaryColor,
                            occupiedColor: _occupiedColor,
                            vacantColor: _vacantColor,
                          ),
                        ),
                        // Center Value
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${currentTrainingData.load}',
                              style: GoogleFonts.poppins(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                color: _primaryColor,
                              ),
                            ),
                            Text(
                              'EPOC',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _buildGaugeStatus(currentTrainingData.load),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Gauge Legend
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildLegendItem(
                        'Total: ${currentTrainingData.total}',
                        Colors.blue,
                      ),
                      _buildLegendItem(
                        'Occupied: ${currentTrainingData.occupied}',
                        _occupiedColor,
                      ),
                      _buildLegendItem(
                        'Vacant: ${currentTrainingData.vacant}',
                        _vacantColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Time Period Selector
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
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
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildTimePeriodButton('Weekly', 'Weekly'),
                  _buildTimePeriodButton('1 Month', '1 Month'),
                  _buildTimePeriodButton('3 Months', '3 Months'),
                ],
              ),
            ),

            // Chart Container
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(20),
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
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _getDateRangeText(),
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Too high - 26 Oct',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 200,
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: true,
                          horizontalInterval: (maxLoad - minLoad) / 4,
                          verticalInterval: 1,
                          getDrawingHorizontalLine: (value) {
                            return FlLine(
                              color: Colors.grey.shade200,
                              strokeWidth: 1,
                            );
                          },
                          getDrawingVerticalLine: (value) {
                            return FlLine(
                              color: Colors.grey.shade200,
                              strokeWidth: 1,
                            );
                          },
                        ),
                        titlesData: FlTitlesData(
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: (maxLoad - minLoad) / 4,
                              reservedSize: 40,
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 32,
                              getTitlesWidget: (value, meta) {
                                if (value.toInt() < currentData.length) {
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Text(
                                      currentData[value.toInt()].date,
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  );
                                }
                                return const Text('');
                              },
                            ),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        borderData: FlBorderData(
                          show: true,
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 1,
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: currentData.asMap().entries.map((entry) {
                              return FlSpot(
                                entry.key.toDouble(),
                                entry.value.load.toDouble(),
                              );
                            }).toList(),
                            isCurved: true,
                            color: _chartColor,
                            barWidth: 4,
                            isStrokeCapRound: true,
                            belowBarData: BarAreaData(
                              show: true,
                              color: _chartColor.withOpacity(0.1),
                            ),
                            dotData: FlDotData(
                              show: true,
                              getDotPainter: (spot, percent, barData, index) {
                                return FlDotCirclePainter(
                                  radius: 4,
                                  color: _chartColor,
                                  strokeWidth: 2,
                                  strokeColor: Colors.white,
                                );
                              },
                            ),
                          ),
                        ],
                        minY: minLoad * 0.9,
                        maxY: maxLoad * 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimePeriodButton(String text, String period) {
    final isSelected = _selectedTrainingPeriod == period;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedTrainingPeriod = period;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? _primaryColor : Colors.grey.shade300,
          ),
        ),
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }

  Widget _buildGaugeStatus(int load) {
    String status;
    Color color;

    if (load < 1000) {
      status = 'Low';
      color = Colors.green;
    } else if (load < 1500) {
      status = 'Medium';
      color = Colors.orange;
    } else {
      status = 'High';
      color = Colors.red;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildLegendItem(String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  String _getDateRangeText() {
    final data = trainingData[_selectedTrainingPeriod]!;
    if (data.isEmpty) return '';
    return '${data.first.date}–${data.last.date}';
  }
}

class EnhancedGaugePainter extends CustomPainter {
  final int total;
  final int occupied;
  final int vacant;
  final Color primaryColor;
  final Color occupiedColor;
  final Color vacantColor;

  EnhancedGaugePainter({
    required this.total,
    required this.occupied,
    required this.vacant,
    required this.primaryColor,
    required this.occupiedColor,
    required this.vacantColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    final paint = Paint()
      ..color = Colors.grey.shade200
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    // Draw background arc
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, -pi, pi, false, paint);

    // Calculate proportions
    final double totalValue = total.toDouble();
    final double occupiedRatio = occupied / totalValue;
    final double vacantRatio = vacant / totalValue;

    // Draw occupied segment
    final occupiedPaint = Paint()
      ..color = occupiedColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    final occupiedSweep = pi * occupiedRatio;
    canvas.drawArc(rect, -pi, occupiedSweep, false, occupiedPaint);

    // Draw vacant segment
    final vacantPaint = Paint()
      ..color = vacantColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    final vacantStart = -pi + occupiedSweep;
    final vacantSweep = pi * vacantRatio;
    canvas.drawArc(rect, vacantStart, vacantSweep, false, vacantPaint);

    // Draw markers
    final markerPaint = Paint()
      ..color = Colors.grey.shade400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (int i = 0; i <= 4; i++) {
      final angle = -pi + (pi * i / 4);
      final start = Offset(
        center.dx + (radius - 20) * cos(angle),
        center.dy + (radius - 20) * sin(angle),
      );
      final end = Offset(
        center.dx + (radius - 8) * cos(angle),
        center.dy + (radius - 8) * sin(angle),
      );
      canvas.drawLine(start, end, markerPaint);
    }

    // Draw value labels around the gauge
    _drawGaugeLabels(canvas, center, radius);
  }

  void _drawGaugeLabels(Canvas canvas, Offset center, double radius) {
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Draw total label
    textPainter.text = TextSpan(
      text: 'Total\n$total',
      style: const TextStyle(
        color: Colors.blue,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - radius - 25),
    );

    // Draw occupied label
    textPainter.text = TextSpan(
      text: 'Occupied\n$occupied',
      style: TextStyle(
        color: occupiedColor,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx + radius - 15, center.dy - textPainter.height / 2),
    );

    // Draw vacant label
    textPainter.text = TextSpan(
      text: 'Vacant\n$vacant',
      style: TextStyle(
        color: vacantColor,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - radius - 15, center.dy - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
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

class TrainingData {
  final String date;
  final int load;
  final int total;
  final int occupied;
  final int vacant;

  TrainingData({
    required this.date,
    required this.load,
    required this.total,
    required this.occupied,
    required this.vacant,
  });
}
