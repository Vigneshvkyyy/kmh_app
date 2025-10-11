// ignore_for_file: deprecated_member_use

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart'; // For animation

class BilledPage extends StatefulWidget {
  const BilledPage({super.key});

  @override
  State<BilledPage> createState() => _BilledPageState();
}

class _BilledPageState extends State<BilledPage> {
  int selectedIndex = 11;
  late List<String> years;

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2014 + i} - ${2015 + i}');
  }

  void _showYearPickerDialog() async {
    int tempIndex = selectedIndex;

    await showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 8,
          child: Container(
            padding: const EdgeInsets.all(16),
            child: StatefulBuilder(
              builder: (context, setDialogState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Select Year',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_left, size: 32, color: Colors.deepPurple),
                          onPressed: () {
                            if (tempIndex > 0) setDialogState(() => tempIndex--);
                          },
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              years[tempIndex],
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_right, size: 32, color: Colors.deepPurple),
                          onPressed: () {
                            if (tempIndex < years.length - 1) setDialogState(() => tempIndex++);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            setState(() => selectedIndex = tempIndex);
                            Navigator.pop(context);
                          },
                          child: const Text('Set', style: TextStyle(color: Colors.white)),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey.shade400,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel', style: TextStyle(color: Colors.black)),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedYear = years[selectedIndex];

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('Billed', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 4,
        actions: [
          TextButton(
            onPressed: _showYearPickerDialog,
            child: Text(
              selectedYear,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ],
      ),
      body: SynchronizedScrollTable(selectedYear: selectedYear),
    );
  }
}

class SynchronizedScrollTable extends StatefulWidget {
  final String selectedYear;
  const SynchronizedScrollTable({super.key, required this.selectedYear});

  @override
  State<SynchronizedScrollTable> createState() => _SynchronizedScrollTableState();
}

class _SynchronizedScrollTableState extends State<SynchronizedScrollTable> {
  final ScrollController _horizontalHeaderController = ScrollController();
  final ScrollController _horizontalBodyController = ScrollController();
  final ScrollController _verticalBodyController = ScrollController();

  final List<FinancialData> data = const [
    FinancialData(period: 'JANUARY', credit: '₹12,54,88,410', cash: '₹9,82,13,200', total: '₹22,37,01,610'),
    FinancialData(period: 'FEBRUARY', credit: '₹13,67,45,225', cash: '₹10,11,54,770', total: '₹23,78,99,995'),
    FinancialData(period: 'MARCH', credit: '₹14,12,56,300', cash: '₹11,03,22,410', total: '₹25,15,78,710'),
    FinancialData(period: 'APRIL', credit: '₹13,89,10,512', cash: '₹9,75,30,224', total: '₹23,64,40,736'),
    FinancialData(period: 'MAY', credit: '₹12,34,55,980', cash: '₹8,95,40,110', total: '₹21,29,96,090'),
    FinancialData(period: 'JUNE', credit: '₹15,02,67,875', cash: '₹10,48,12,340', total: '₹25,50,80,215'),
    FinancialData(period: 'JULY', credit: '₹13,40,21,699', cash: '₹9,74,68,599', total: '₹23,14,90,298'),
    FinancialData(period: 'AUGUST', credit: '₹14,67,55,320', cash: '₹10,67,90,422', total: '₹25,35,45,742'),
    FinancialData(period: 'SEPTEMBER', credit: '₹14,83,36,487', cash: '₹10,46,69,390', total: '₹25,30,05,877'),
    FinancialData(period: 'OCTOBER', credit: '₹10,67,76,193', cash: '₹8,83,73,445', total: '₹19,51,49,638'),
    FinancialData(period: 'NOVEMBER', credit: '₹9,47,76,193', cash: '₹7,63,73,445', total: '₹17,11,49,638'),
    FinancialData(period: 'DECEMBER', credit: '₹11,02,76,193', cash: '₹8,73,73,445', total: '₹19,76,49,638'),
    FinancialData(period: 'TOTAL', credit: '₹1,60,70,00,487', cash: '₹1,16,25,06,300', total: '₹2,76,95,06,787'),
    FinancialData(period: 'AVERAGE', credit: '₹13,39,16,707', cash: '₹9,68,75,525', total: '₹23,07,92,232'),
    FinancialData(period: 'PROJECTION', credit: '₹1,75,00,00,000', cash: '₹1,25,00,00,000', total: '₹3,00,00,00,000'),
  ];

  @override
  void initState() {
    super.initState();
    // Synchronize horizontal scrolling
    _horizontalHeaderController.addListener(_syncHeaderScroll);
    _horizontalBodyController.addListener(_syncBodyScroll);
  }

  void _syncHeaderScroll() {
    if (_horizontalHeaderController.offset != _horizontalBodyController.offset) {
      _horizontalBodyController.jumpTo(_horizontalHeaderController.offset);
    }
  }

  void _syncBodyScroll() {
    if (_horizontalBodyController.offset != _horizontalHeaderController.offset) {
      _horizontalHeaderController.jumpTo(_horizontalBodyController.offset);
    }
  }

  @override
  void dispose() {
    _horizontalHeaderController.dispose();
    _horizontalBodyController.dispose();
    _verticalBodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lightGrey = Colors.grey.shade200;
    final mediumGrey = Colors.grey.shade300;
    final darkGrey = Colors.grey.shade700;

    // Reduced column widths for more compact table
    final totalTableWidth = 140.0 + 160.0 + 160.0 + 160.0; // Reduced column widths

    return Padding(
      padding: const EdgeInsets.all(8.0), // Reduced padding
      child: Column(
        children: [
          // Sticky Header - Reduced height
          Card(
            elevation: 6,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 44, // Reduced height
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                    },
                  ),
                  child: SingleChildScrollView(
                    controller: _horizontalHeaderController,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: SizedBox(
                      width: totalTableWidth,
                      child: _buildHeaderTable(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6), // Reduced spacing
          // Scrollable Table Content
          Expanded(
            child: Card(
              elevation: 6,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                        },
                      ),
                      child: Scrollbar(
                        controller: _verticalBodyController,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _verticalBodyController,
                          scrollDirection: Axis.vertical,
                          physics: const ClampingScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Scrollbar(
                              controller: _horizontalBodyController,
                              thumbVisibility: true,
                              notificationPredicate: (notification) => notification.depth == 0,
                              child: SingleChildScrollView(
                                controller: _horizontalBodyController,
                                scrollDirection: Axis.horizontal,
                                physics: const ClampingScrollPhysics(),
                                child: SizedBox(
                                  width: totalTableWidth,
                                  child: _buildBodyTable(lightGrey, mediumGrey, darkGrey),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          
        ],
      ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.1, curve: Curves.easeOut),
    );
  }

  Widget _buildHeaderTable() {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400, width: 1),
      columnWidths: const {
        0: FixedColumnWidth(140), // Reduced width
        1: FixedColumnWidth(160), // Reduced width
        2: FixedColumnWidth(160), // Reduced width
        3: FixedColumnWidth(160), // Reduced width
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: Colors.deepPurple),
          children: [
            Container(
              height: 44, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: Text(
                widget.selectedYear,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 13, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 44, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: const Text(
                'Credit',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 13, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 44, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: const Text(
                'Cash',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 13, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 44, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: const Text(
                'Total',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 13, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBodyTable(Color lightGrey, Color mediumGrey, Color darkGrey) {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400, width: 1),
      columnWidths: const {
        0: FixedColumnWidth(140), // Reduced width
        1: FixedColumnWidth(160), // Reduced width
        2: FixedColumnWidth(160), // Reduced width
        3: FixedColumnWidth(160), // Reduced width
      },
      children: data.asMap().entries.map((entry) {
        int index = entry.key;
        FinancialData item = entry.value;
        bool isBottomRow = ['TOTAL', 'AVERAGE', 'PROJECTION'].contains(item.period);

        Color rowColor;
        if (isBottomRow) {
          rowColor = darkGrey;
        } else {
          rowColor = index % 2 == 0 ? lightGrey : mediumGrey;
        }

        return TableRow(
          decoration: BoxDecoration(color: rowColor),
          children: [
            Container(
              height: 42, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: Text(
                item.period,
                style: TextStyle(
                  color: isBottomRow ? Colors.white : Colors.black,
                  fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w600,
                  fontSize: 12, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 42, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: Text(
                item.credit,
                style: TextStyle(
                  color: isBottomRow ? Colors.white : Colors.black,
                  fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 42, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: Text(
                item.cash,
                style: TextStyle(
                  color: isBottomRow ? Colors.white : Colors.black,
                  fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              height: 42, // Reduced height
              padding: const EdgeInsets.symmetric(horizontal: 12), // Reduced padding
              alignment: Alignment.centerLeft,
              child: Text(
                item.total,
                style: TextStyle(
                  color: isBottomRow ? Colors.white : Colors.black,
                  fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12, // Reduced font size
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }
}

class FinancialData {
  final String period;
  final String credit;
  final String cash;
  final String total;

  const FinancialData({
    required this.period,
    required this.credit,
    required this.cash,
    required this.total,
  });
}