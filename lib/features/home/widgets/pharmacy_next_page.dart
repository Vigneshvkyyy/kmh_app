import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class PharmacyNextPage extends StatefulWidget {
  final String selectedLocation;
  final String selectedYear;
  final String selectedMonth;
  final String monthName;
  final String locationCode;

  const PharmacyNextPage({
    super.key,
    required this.selectedLocation,
    required this.selectedYear,
    required this.selectedMonth,
    required this.monthName,
    required this.locationCode,
  });

  @override
  State<PharmacyNextPage> createState() => _PharmacyNextPageState();
}

class _PharmacyNextPageState extends State<PharmacyNextPage> {
  List<Map<String, String>> tableData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isHorizontalView = false;

  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _horizontalHeaderScrollController = ScrollController();
  final ScrollController _dateColumnScrollController = ScrollController();
  final ScrollController _dataColumnScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchPharmacyData();
    print(
      'Selected Parameters: ${widget.selectedLocation} - ${widget.selectedYear} - ${widget.selectedMonth} - ${widget.monthName} - ${widget.locationCode}',
    );

    // Sync horizontal scrolling between header and data
    _horizontalScrollController.addListener(() {
      _horizontalHeaderScrollController.jumpTo(
        _horizontalScrollController.offset,
      );
    });

    // Sync vertical scrolling between date column and data columns
    _dateColumnScrollController.addListener(() {
      _dataColumnScrollController.jumpTo(_dateColumnScrollController.offset);
    });

    _dataColumnScrollController.addListener(() {
      _dateColumnScrollController.jumpTo(_dataColumnScrollController.offset);
    });
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    _horizontalHeaderScrollController.dispose();
    _dateColumnScrollController.dispose();
    _dataColumnScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchPharmacyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final url = Uri.parse(
        'http://111.93.118.27/KmhInternalsApi/skyranger/v1/statics/pharmacy/daywise/${widget.selectedMonth}/${widget.selectedYear}/nb%20ot_/${widget.locationCode}',
      );

      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer your_token_here',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> responseData = json.decode(response.body);
        final List<Map<String, String>> parsedData = _parseApiResponse(
          responseData,
        );

        setState(() {
          tableData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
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
    final screenSize = MediaQuery.of(context).size;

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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Date Column with vertical scrolling
        Container(
          width: 110,
          margin: const EdgeInsets.only(left: 12.0, top: 12.0, bottom: 12.0),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              bottomLeft: Radius.circular(4),
            ),
          ),
          child: SingleChildScrollView(
            controller: _dateColumnScrollController,
            physics: const BouncingScrollPhysics(),
            child: Table(
              border: TableBorder.all(color: Colors.grey.shade400, width: 1.0),
              columnWidths: const {0: FixedColumnWidth(110)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                // Header for Date Column
                TableRow(
                  decoration: BoxDecoration(color: Colors.grey.shade200),
                  children: [_buildHeaderCell('DATE')],
                ),
                // Data Rows for Date Column with alternating colors
                for (int i = 0; i < tableData.length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: i.isEven
                          ? Colors.grey.shade50
                          : Colors.grey.shade100,
                    ),
                    children: [_buildDataCell(tableData[i]['date']!)],
                  ),
              ],
            ),
          ),
        ),
        // Scrollable Data Columns with both vertical and horizontal scrolling
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 12.0, top: 12.0, bottom: 12.0),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(4),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: SingleChildScrollView(
                controller: _dataColumnScrollController,
                scrollDirection: Axis.vertical,
                physics: const BouncingScrollPhysics(),
                child: Table(
                  border: TableBorder.all(
                    color: Colors.grey.shade400,
                    width: 1.0,
                  ),
                  columnWidths: const {
                    0: FixedColumnWidth(80),
                    1: FixedColumnWidth(80),
                    2: FixedColumnWidth(100),
                    3: FixedColumnWidth(90),
                    4: FixedColumnWidth(100),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    // Header Row for Data Columns
                    TableRow(
                      decoration: BoxDecoration(color: Colors.grey.shade200),
                      children: [
                        _buildHeaderCell('WALK-IN'),
                        _buildHeaderCell('OP'),
                        _buildHeaderCell('IP'),
                        _buildHeaderCell('DAYCARE'),
                        _buildHeaderCell('TOTAL'),
                      ],
                    ),
                    // Data Rows for Data Columns with alternating colors
                    for (int i = 0; i < tableData.length; i++)
                      TableRow(
                        decoration: BoxDecoration(
                          color: i.isEven
                              ? Colors.grey.shade50
                              : Colors.grey.shade100,
                        ),
                        children: [
                          _buildDataCell(tableData[i]['walkIn']!),
                          _buildDataCell(tableData[i]['op']!),
                          _buildDataCell(tableData[i]['ip']!),
                          _buildDataCell(tableData[i]['daycare']!),
                          _buildDataCell(tableData[i]['total']!),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalView() {
    return Container(
      width: MediaQuery.of(context).size.width,
      height: MediaQuery.of(context).size.height,
      padding: const EdgeInsets.all(12.0),
      child: RotatedBox(
        quarterTurns: 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Fixed Header Row
            Container(
              height: 50,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                controller: _horizontalHeaderScrollController,
                physics: const NeverScrollableScrollPhysics(),
                child: Container(
                  width: 110 + 80 + 80 + 100 + 90 + 100, // Total columns width
                  child: Table(
                    border: TableBorder.all(
                      color: Colors.grey.shade400,
                      width: 1.0,
                    ),
                    columnWidths: const {
                      0: FixedColumnWidth(110),
                      1: FixedColumnWidth(80),
                      2: FixedColumnWidth(80),
                      3: FixedColumnWidth(100),
                      4: FixedColumnWidth(90),
                      5: FixedColumnWidth(100),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: Colors.grey.shade200),
                        children: [
                          _buildHeaderCell('DATE'),
                          _buildHeaderCell('WALK-IN'),
                          _buildHeaderCell('OP'),
                          _buildHeaderCell('IP'),
                          _buildHeaderCell('DAYCARE'),
                          _buildHeaderCell('TOTAL'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Scrollable Data Rows
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(4),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  physics: const BouncingScrollPhysics(),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    controller: _horizontalScrollController,
                    physics: const BouncingScrollPhysics(),
                    child: Container(
                      width:
                          110 + 80 + 80 + 100 + 90 + 100, // Total columns width
                      child: Table(
                        border: TableBorder.all(
                          color: Colors.grey.shade400,
                          width: 1.0,
                        ),
                        columnWidths: const {
                          0: FixedColumnWidth(110),
                          1: FixedColumnWidth(80),
                          2: FixedColumnWidth(80),
                          3: FixedColumnWidth(100),
                          4: FixedColumnWidth(90),
                          5: FixedColumnWidth(100),
                        },
                        defaultVerticalAlignment:
                            TableCellVerticalAlignment.middle,
                        children: [
                          for (int i = 0; i < tableData.length; i++)
                            TableRow(
                              decoration: BoxDecoration(
                                color: i.isEven
                                    ? Colors.grey.shade50
                                    : Colors.grey.shade100,
                              ),
                              children: [
                                _buildDataCell(tableData[i]['date']!),
                                _buildDataCell(tableData[i]['walkIn']!),
                                _buildDataCell(tableData[i]['op']!),
                                _buildDataCell(tableData[i]['ip']!),
                                _buildDataCell(tableData[i]['daycare']!),
                                _buildDataCell(tableData[i]['total']!),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14,
          color: Colors.black87,
        ),
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildDataCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 6.0),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, color: Colors.black87),
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
