// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class PharmacyNextPage extends StatefulWidget {
  final String selectedLocation;
  final String selectedYear;
  final String selectedMonth;
  final String monthName;
  final String locationCode;
  final String locationRawData;

  const PharmacyNextPage({
    super.key,
    required this.selectedLocation,
    required this.selectedYear,
    required this.selectedMonth,
    required this.monthName,
    required this.locationCode,
    required this.locationRawData,
  });

  @override
  State<PharmacyNextPage> createState() => _PharmacyNextPageState();
}

class _PharmacyNextPageState extends State<PharmacyNextPage> {
  List<Map<String, String>> tableData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isHorizontalView = false;

  // Scroll controllers for synchronized scrolling
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();

  // Define column widths
  static const double dateColumnWidth = 100;
  static const double walkInColumnWidth = 80;
  static const double opColumnWidth = 80;
  static const double ipColumnWidth = 90;
  static const double daycareColumnWidth = 90;
  static const double totalColumnWidth = 90;

  @override
  void initState() {
    super.initState();
    _fetchPharmacyData();
    print(
      'Selected Parameters: ${widget.selectedLocation} - ${widget.selectedYear} - ${widget.selectedMonth} - ${widget.monthName} - ${widget.locationCode}',
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupScrollSync();
    });
  }

  void _setupScrollSync() {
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
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _dateScrollController.dispose();
    _dataScrollController.dispose();
    super.dispose();
  }

  String _formatLocationForApi(String location) {
    return location.toLowerCase().replaceAll(' ', '%20');
  }

  Future<void> _fetchPharmacyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final formattedLocation = _formatLocationForApi(widget.selectedLocation);

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> queryParams = {
        "mm": widget.selectedMonth,
        "yy": widget.selectedYear,
        "location": widget.selectedLocation,
        "locationid": widget.locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };
      final apiResponce = await ApiService().get(
        ApiEndpoints.pharmacyDayWise,
        queryParams: queryParams,
        headers: headers,
      );
      apiResponces resp = apiResponce;

      if (resp.statusCode == 200) {
        final List<Map<String, String>> parsedData = _parseApiResponse(
          resp.responce,
        );

        setState(() {
          tableData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${resp.statusCode}');
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
        tableData = [];
      });
    }
  }

  List<Map<String, String>> _parseApiResponse(List<dynamic> apiData) {
    final List<Map<String, String>> data = [];

    for (var item in apiData) {
      final date = item['RepDate']?.toString() ?? '';
      final walkIn = _formatAmount(item['WalkInAmt'] ?? 0);
      final op = _formatAmount(item['OPAmt'] ?? 0);
      final ip = _formatAmount(item['IPAmt'] ?? 0);
      final daycare = _formatAmount(item['DaycareAmt'] ?? 0);
      final total = _formatAmount(item['TotalAmt'] ?? 0);

      data.add({
        'date': date,
        'walkIn': walkIn,
        'op': op,
        'ip': ip,
        'daycare': daycare,
        'total': total,
      });
    }

    return data;
  }

  String _formatAmount(dynamic amount) {
    if (amount == null || amount == 0 || amount == '0') {
      return '-';
    }

    double numericAmount = 0.0;

    if (amount is String) {
      numericAmount = double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      numericAmount = amount.toDouble();
    } else if (amount is double) {
      numericAmount = amount;
    }

    if (numericAmount == 0) {
      return '-';
    }

    // Remove currency symbol and just show numbers with commas
    return numericAmount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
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
                  'Loading...',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700, // Increased boldness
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
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.red,
                fontWeight: FontWeight.w600, // Increased boldness
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchPharmacyData,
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
              child: Text(
                'Retry',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600, // Increased boldness
                ),
              ),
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
              'No data available',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey,
                fontWeight: FontWeight.w600, // Increased boldness
              ),
            ),
          ],
        ),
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
        shadowColor: Colors.deepPurple.withOpacity(0.1),
        title: Text(
          'Pharmacy - ${widget.selectedLocation}',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w800, // Increased boldness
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
            margin: const EdgeInsets.only(right: 12),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    isHorizontalView = !isHorizontalView;
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isHorizontalView
                        ? Icons.screen_rotation_outlined
                        : Icons.screen_rotation_outlined,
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
            : tableData.isEmpty
            ? _buildEmptyState()
            : isHorizontalView
            ? _buildHorizontalView()
            : _buildVerticalView(),
      ),
    );
  }

  Widget _buildVerticalView() {
    return Column(
      children: [
        // Header Section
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
                '${widget.selectedYear} - ${widget.monthName}',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w900, // Increased boldness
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
                  widget.selectedLocation,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w800, // Increased boldness
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Table Section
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
            child: _buildVerticalTable(),
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dateColumnWidth = constraints.maxWidth * 0.25;
        final dataColumnWidth = (constraints.maxWidth - dateColumnWidth) / 5;

        return Row(
          children: [
            // Fixed Date Column
            Container(
              width: dateColumnWidth,
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Column(
                children: [
                  // Date Header
                  Container(
                    height: 45,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
                      ),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'DATE',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800, // Increased boldness
                        fontSize: 11,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  // Date Data
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dateScrollController,
                      child: Column(
                        children: tableData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final backgroundColor = index % 2 == 0
                              ? Colors.white
                              : Colors.grey.shade100;
                          final bool isLastRow = index == tableData.length - 1;

                          return Container(
                            height: 50,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              border: Border(
                                bottom: isLastRow
                                    ? BorderSide.none
                                    : BorderSide(
                                        color: Colors.grey.shade200,
                                        width: 0.5,
                                      ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                data['date']!,
                                style: GoogleFonts.poppins(
                                  fontWeight:
                                      FontWeight.w600, // Increased boldness
                                  color: Colors.blue.shade700,
                                  fontSize: 10,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Scrollable Data Columns
            Expanded(
              child: Column(
                children: [
                  // Data Headers
                  Container(
                    height: 45,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
                      ),
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildHeaderCell('WALK-IN', dataColumnWidth),
                        _buildHeaderCell('OP', dataColumnWidth),
                        _buildHeaderCell('IP', dataColumnWidth),
                        _buildHeaderCell('DAYCARE', dataColumnWidth),
                        _buildHeaderCell('TOTAL', dataColumnWidth),
                      ],
                    ),
                  ),
                  // Data Rows
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      child: Column(
                        children: tableData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final backgroundColor = index % 2 == 0
                              ? Colors.white
                              : Colors.grey.shade100;
                          final bool isLastRow = index == tableData.length - 1;

                          return Container(
                            height: 50,
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              border: Border(
                                bottom: isLastRow
                                    ? BorderSide.none
                                    : BorderSide(
                                        color: Colors.grey.shade200,
                                        width: 0.5,
                                      ),
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildDataCell(
                                  data['walkIn']!,
                                  dataColumnWidth,
                                ),
                                _buildDataCell(data['op']!, dataColumnWidth),
                                _buildDataCell(data['ip']!, dataColumnWidth),
                                _buildDataCell(
                                  data['daycare']!,
                                  dataColumnWidth,
                                ),
                                _buildDataCell(data['total']!, dataColumnWidth),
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

  Widget _buildHorizontalView() {
    final screenSize = MediaQuery.of(context).size;

    return SizedBox(
      width: screenSize.width,
      height: screenSize.height,
      child: RotatedBox(
        quarterTurns: 1,
        child: SizedBox(
          width: screenSize.height,
          height: screenSize.width,
          child: Column(
            children: [
              // Header Section for Horizontal View
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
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
                      '${widget.selectedYear} - ${widget.monthName}',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w900, // Increased boldness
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
                        widget.selectedLocation,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w800, // Increased boldness
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Table for Horizontal View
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
                  child: Column(
                    children: [
                      // Table Header
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.deepPurple.shade600,
                              Colors.deepPurple.shade800,
                            ],
                          ),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: dateColumnWidth,
                              child: Center(
                                child: Text(
                                  'DATE',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w800, // Increased boldness
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: walkInColumnWidth,
                              child: Center(
                                child: Text(
                                  'WALK-IN',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w800, // Increased boldness
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: opColumnWidth,
                              child: Center(
                                child: Text(
                                  'OP',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w800, // Increased boldness
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: ipColumnWidth,
                              child: Center(
                                child: Text(
                                  'IP',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w800, // Increased boldness
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: daycareColumnWidth,
                              child: Center(
                                child: Text(
                                  'DAYCARE',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w800, // Increased boldness
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: totalColumnWidth,
                              child: Center(
                                child: Text(
                                  'TOTAL',
                                  style: GoogleFonts.poppins(
                                    fontWeight:
                                        FontWeight.w800, // Increased boldness
                                    fontSize: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Table Data
                      Expanded(
                        child: ListView.builder(
                          itemCount: tableData.length,
                          itemBuilder: (context, index) {
                            final data = tableData[index];
                            final backgroundColor = index % 2 == 0
                                ? Colors.white
                                : Colors.grey.shade100;
                            final bool isLastRow =
                                index == tableData.length - 1;

                            return Container(
                              height: 50,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: backgroundColor,
                                border: Border(
                                  bottom: isLastRow
                                      ? BorderSide.none
                                      : BorderSide(
                                          color: Colors.grey.shade200,
                                          width: 0.5,
                                        ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: dateColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['date']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Increased boldness
                                          color: Colors.blue.shade700,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: walkInColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['walkIn']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Increased boldness
                                          color: Colors.deepPurple.shade800,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: opColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['op']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Increased boldness
                                          color: Colors.deepPurple.shade800,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: ipColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['ip']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Increased boldness
                                          color: Colors.deepPurple.shade800,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: daycareColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['daycare']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Increased boldness
                                          color: Colors.deepPurple.shade800,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: totalColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['total']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight
                                              .w600, // Increased boldness
                                          color: Colors.deepPurple.shade800,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800, // Increased boldness
            fontSize: 10,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildDataCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600, // Increased boldness
            color: Colors.deepPurple.shade800,
            fontSize: 10,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
