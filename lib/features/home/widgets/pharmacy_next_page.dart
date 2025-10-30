// ignore_for_file: unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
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

  // Define column widths - increased for horizontal view
  static const double dateColumnWidth = 120; // Increased from 110
  static const double walkInColumnWidth = 90; // Increased from 80
  static const double opColumnWidth = 90; // Increased from 80
  static const double ipColumnWidth = 110; // Increased from 100
  static const double daycareColumnWidth = 100; // Increased from 90
  static const double totalColumnWidth = 110; // Increased from 100

  static const double totalTableWidth =
      dateColumnWidth +
      walkInColumnWidth +
      opColumnWidth +
      ipColumnWidth +
      daycareColumnWidth +
      totalColumnWidth;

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
    // Setup scroll synchronization after build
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

  // Function to convert location name to API format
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

      // final url = Uri.parse(
      //   'http://111.93.118.27/KmhInternalsApi/skyranger/v1/statics/pharmacy/daywise/${widget.selectedMonth}/${widget.selectedYear}/$formattedLocation/${widget.locationCode}',
      // );

      // print('API URL: $url');

      // final response = await http.get(
      //   url,
      //   headers: {
      //     'Authorization': 'Bearer your_token_here',
      //     'Content-Type': 'application/json',
      //   },
      // );

      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> _queryParams = {
        "mm": widget.selectedMonth,
        "yy": widget.selectedYear,
        "location": widget.selectedLocation,
        "locationid": widget.locationCode,
      };
      Map<String, String> _headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };
      final apiResponce = await ApiService().get(
        ApiEndpoints.pharmacyDayWise,
        queryParams: _queryParams,
        headers: _headers,
      );
      apiResponces resp = apiResponce;

      if (resp.statusCode == 200) {
        // final List<dynamic> responseData = json.decode(response.body);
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

    return '₹${numericAmount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  @override
  Widget build(BuildContext context) {
    print("0000000000000000000000000000000000000000000${widget.locationCode}");
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: true,
        elevation: 3,
        title: Text(
          'Pharmacy - ${widget.selectedLocation} ',
          style: const TextStyle(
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
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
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
                      onPressed: _fetchPharmacyData,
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
            : tableData.isEmpty
            ? const Center(
                child: Text(
                  'No data available',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              )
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
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple.shade600, Colors.deepPurple.shade800],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.selectedYear,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                widget.locationRawData,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        // Table Section
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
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
        // Calculate responsive column widths to fit screen
        final dateColumnWidth = constraints.maxWidth * 0.28;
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
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'DATE',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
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
                              ? Colors.grey.shade100
                              : Colors.grey.shade300;
                          return Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              border: Border(
                                bottom: BorderSide(
                                  color: Colors.grey.shade200,
                                  width: 0.5,
                                ),
                              ),
                            ),
                            child: Text(
                              data['date']!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                                fontSize: 11,
                              ),
                              textAlign: TextAlign.center,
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
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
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
                              ? Colors.grey.shade100
                              : Colors.grey.shade300;
                          return Container(
                            height: 40,
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              border: Border(
                                bottom: BorderSide(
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
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return RotatedBox(
      quarterTurns: 1,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Section for Horizontal View
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.deepPurple.shade600,
                      Colors.deepPurple.shade800,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      widget.selectedYear,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      widget.locationRawData,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              // Table for Horizontal View
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      // Table Header
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.deepPurple.shade600,
                              Colors.deepPurple.shade800,
                            ],
                          ),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: dateColumnWidth,
                              child: const Center(
                                child: Text(
                                  'DATE',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: walkInColumnWidth,
                              child: const Center(
                                child: Text(
                                  'WALK-IN',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: opColumnWidth,
                              child: const Center(
                                child: Text(
                                  'OP',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: ipColumnWidth,
                              child: const Center(
                                child: Text(
                                  'IP',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: daycareColumnWidth,
                              child: const Center(
                                child: Text(
                                  'DAYCARE',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: totalColumnWidth,
                              child: const Center(
                                child: Text(
                                  'TOTAL',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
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
                                ? Colors.grey.shade100
                                : Colors.grey.shade300;
                            return Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: backgroundColor,
                                border: Border(
                                  bottom: BorderSide(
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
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
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11,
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
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 11,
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
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.black87,
            fontSize: 11,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
