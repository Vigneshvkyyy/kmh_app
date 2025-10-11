// ignore_for_file: deprecated_member_use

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
  bool isHorizontalView = false;

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2014 + i} - ${2015 + i}');
  }

void _showFilterDialog(BuildContext context) {
  String selectedLocation = "Pallikaranai"; // default value

  showDialog(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        return AlertDialog(
          title: const Text('Filter'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
               Row(
                children: [
                  const Text('Year: '),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _showYearPickerDialog,
                      child: Text(
                        years[selectedIndex],
                        style: const TextStyle(color: Colors.deepPurple),
                      ),
                    ),
                  ),
                ],
              ),
               const SizedBox(height: 16),
              // === Location Dropdown
              Row(
                children: [
                  const Text('Location: '),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButton<String>(
                      value: selectedLocation,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: "Pallikaranai", child: Text("Pallikaranai")),
                        DropdownMenuItem(value: "Adyar", child: Text("Adyar")),
                        DropdownMenuItem(value: "Medavakkam", child: Text("Medavakkam")),
                        DropdownMenuItem(value: "Siruseri", child: Text("Siruseri")),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => selectedLocation = value);
                        }
                      },
                    ),
                  ),
                ],
              ),
             
              // === Year Picker
             
            ],
          ),
          actions: [
             Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.deepPurple,
                        side: BorderSide(color: Colors.deepPurple.shade200),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Close',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                      
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 6,
                        shadowColor: Colors.deepPurple.withOpacity(0.4),
                      ),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: Colors.deepPurple,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: const Text(
                            'Apply',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            // TextButton(
            //   onPressed: () => Navigator.pop(context),
            //   child: const Text('Close'),
            // ),
          ],
        );
      },
    ),
  );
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
    final screenSize = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        centerTitle: true,
        elevation: 4,
        title: const Text(
          'Billing Summary',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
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
            ),
            onPressed: () {
              setState(() {
                isHorizontalView = !isHorizontalView;
              });
            },
          ),
          // Filter Button
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showFilterDialog(context),
              borderRadius: BorderRadius.circular(100),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.deepPurple.withOpacity(0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                      border: Border.all(
                        color: Colors.deepPurple.withOpacity(0.3),
                      ),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 25,
                      color: Colors.deepPurple,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: AnimatedSwitcher(
        duration: 600.ms,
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
        child: isHorizontalView
            ? SizedBox(
                key: const ValueKey("horizontal"),
                width: screenSize.width,
                height: screenSize.height,
                child: RotatedBox(
                  quarterTurns: 1,
                  child: SizedBox(
                    width: screenSize.height,
                    height: screenSize.width,
                    child: SynchronizedScrollTable(selectedYear: selectedYear),
                  ),
                ),
              )
            : SynchronizedScrollTable(
                key: const ValueKey("vertical"),
                selectedYear: selectedYear,
              ),
      ),
    );
  }
}

// ====================== TABLE WIDGET ======================
class SynchronizedScrollTable extends StatefulWidget {
  final String selectedYear;
  const SynchronizedScrollTable({super.key, required this.selectedYear});

  @override
  State<SynchronizedScrollTable> createState() =>
      _SynchronizedScrollTableState();
}

class _SynchronizedScrollTableState extends State<SynchronizedScrollTable> {
  final ScrollController _horizontalHeaderController = ScrollController();
  final ScrollController _horizontalBodyController = ScrollController();
  final ScrollController _verticalBodyController = ScrollController();

  final List<FinancialData> data = const [
    FinancialData(
        period: 'JANUARY', credit: '₹12,54,88,410', cash: '₹9,82,13,200', total: '₹22,37,01,610'),
    FinancialData(
        period: 'FEBRUARY', credit: '₹13,67,45,225', cash: '₹10,11,54,770', total: '₹23,78,99,995'),
    FinancialData(
        period: 'MARCH', credit: '₹14,12,56,300', cash: '₹11,03,22,410', total: '₹25,15,78,710'),
    FinancialData(
        period: 'APRIL', credit: '₹13,89,10,512', cash: '₹9,75,30,224', total: '₹23,64,40,736'),
    FinancialData(
        period: 'MAY', credit: '₹12,34,55,980', cash: '₹8,95,40,110', total: '₹21,29,96,090'),
    FinancialData(
        period: 'JUNE', credit: '₹15,02,67,875', cash: '₹10,48,12,340', total: '₹25,50,80,215'),
    FinancialData(
        period: 'JULY', credit: '₹13,40,21,699', cash: '₹9,74,68,599', total: '₹23,14,90,298'),
    FinancialData(
        period: 'AUGUST', credit: '₹14,67,55,320', cash: '₹10,67,90,422', total: '₹25,35,45,742'),
    FinancialData(
        period: 'SEPTEMBER', credit: '₹14,83,36,487', cash: '₹10,46,69,390', total: '₹25,30,05,877'),
    FinancialData(
        period: 'OCTOBER', credit: '₹10,67,76,193', cash: '₹8,83,73,445', total: '₹19,51,49,638'),
    FinancialData(
        period: 'NOVEMBER', credit: '₹9,47,76,193', cash: '₹7,63,73,445', total: '₹17,11,49,638'),
    FinancialData(
        period: 'DECEMBER', credit: '₹11,02,76,193', cash: '₹8,73,73,445', total: '₹19,76,49,638'),
    FinancialData(
        period: 'TOTAL', credit: '₹1,60,70,00,487', cash: '₹1,16,25,06,300', total: '₹2,76,95,06,787'),
    FinancialData(
        period: 'AVERAGE', credit: '₹13,39,16,707', cash: '₹9,68,75,525', total: '₹23,07,92,232'),
    FinancialData(
        period: 'PROJECTION', credit: '₹1,75,00,00,000', cash: '₹1,25,00,00,000', total: '₹3,00,00,00,000'),
  ];

  @override
  void initState() {
    super.initState();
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
    final darkGrey = Colors.grey.shade500;

    final totalTableWidth = 120.0 + 140.0 + 140.0 + 140.0;

    return Padding(
      padding: const EdgeInsets.all(6.0),
      child: Column(
        children: [
          // Header
          Card(
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 42,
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
          const SizedBox(height: 4),
          // Body
          Expanded(
            child: Card(
              elevation: 6,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                      child: SingleChildScrollView(
                        controller: _verticalBodyController,
                        scrollDirection: Axis.vertical,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints.maxHeight),
                          child: SingleChildScrollView(
                            controller: _horizontalBodyController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: totalTableWidth,
                              child: _buildBodyTable(lightGrey, darkGrey),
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
        0: FixedColumnWidth(120),
        1: FixedColumnWidth(140),
        2: FixedColumnWidth(140),
        3: FixedColumnWidth(140),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Colors.deepPurple),
          children: [
            _headerCell(widget.selectedYear),
            _headerCell('Credit'),
            _headerCell('Cash'),
            _headerCell('Total'),
          ],
        ),
      ],
    );
  }

  Widget _headerCell(String text) => Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 12,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      );

  Widget _buildBodyTable(Color lightGrey, Color darkGrey) {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400, width: 1),
      columnWidths: const {
        0: FixedColumnWidth(120),
        1: FixedColumnWidth(140),
        2: FixedColumnWidth(140),
        3: FixedColumnWidth(140),
      },
      children: data.map((item) {
        bool isBottomRow = ['TOTAL', 'AVERAGE', 'PROJECTION'].contains(item.period);
        Color rowColor = isBottomRow ? darkGrey : lightGrey;
        TextStyle textStyle = TextStyle(
          color: isBottomRow ? Colors.white : Colors.black,
          fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w500,
          fontSize: 11,
        );

        return TableRow(
          decoration: BoxDecoration(color: rowColor),
          children: [
            _bodyCell(item.period, textStyle),
            _bodyCell(item.credit, textStyle),
            _bodyCell(item.cash, textStyle),
            _bodyCell(item.total, textStyle),
          ],
        );
      }).toList(),
    );
  }

  Widget _bodyCell(String text, TextStyle style) => Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        child: Text(text, style: style, overflow: TextOverflow.ellipsis),
      );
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
