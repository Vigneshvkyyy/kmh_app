import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

// ---------- MODEL CLASS ----------
class AgeWiseOsData {
  final String companyType;
  final double below30;
  final double below60;
  final double below90;
  final double below120;
  final double above120;
  final double totalOs;
  final double onAccount;
  final double netOs;

  AgeWiseOsData({
    required this.companyType,
    required this.below30,
    required this.below60,
    required this.below90,
    required this.below120,
    required this.above120,
    required this.totalOs,
    required this.onAccount,
    required this.netOs,
  });

  factory AgeWiseOsData.fromJson(Map<String, dynamic> json) {
    return AgeWiseOsData(
      companyType: json['CompanyType'] ?? '',
      below30: (json['Below30'] ?? 0).toDouble(),
      below60: (json['Below60'] ?? 0).toDouble(),
      below90: (json['Below90'] ?? 0).toDouble(),
      below120: (json['Below120'] ?? 0).toDouble(),
      above120: (json['Above120'] ?? 0).toDouble(),
      totalOs: (json['TotalOs'] ?? 0).toDouble(),
      onAccount: (json['OnAccount'] ?? 0).toDouble(),
      netOs: (json['NetOs'] ?? 0).toDouble(),
    );
  }

  String formatCurrency(double value) {
    // Remove currency symbol and format with commas
    final formatter = NumberFormat('#,##,###.##', 'en_IN');
    return formatter.format(value);
  }
}

// ---------- API SERVICE ----------
class ApiService {
  static Future<List<AgeWiseOsData>> getAgeWiseOsData(
    String locationCode,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              'http://111.93.118.27/KmhInternalsApi/skyranger/v1/statics/agewiseos/$locationCode',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> jsonData = json.decode(response.body);

        if (jsonData.isEmpty) {
          throw Exception('No data received from API');
        }

        return jsonData.map((e) => AgeWiseOsData.fromJson(e)).toList();
      } else {
        throw Exception(
          'Failed to load data: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      throw Exception("Error fetching data: $e");
    }
  }
}

// ---------- MAIN WIDGET ----------
class AgeWiseOsTable extends StatefulWidget {
  const AgeWiseOsTable({super.key});

  @override
  _AgeWiseOsTableState createState() => _AgeWiseOsTableState();
}

class _AgeWiseOsTableState extends State<AgeWiseOsTable> {
  late Future<List<AgeWiseOsData>> _futureData;

  // Filter variables
  String selectedLocation = "Pallikaranai";

  // Location mapping - Only Pallikaranai and Siruseri
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Siruseri": "900900",
  };

  @override
  void initState() {
    super.initState();
    _futureData = ApiService.getAgeWiseOsData(locationCodes[selectedLocation]!);
  }

  void _refreshData() {
    setState(() {
      _futureData = ApiService.getAgeWiseOsData(
        locationCodes[selectedLocation]!,
      );
    });
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;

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
                maxHeight: MediaQuery.of(context).size.height * 0.25,
                minHeight: 180,
                minWidth: MediaQuery.of(context).size.width * 0.8,
                maxWidth: MediaQuery.of(context).size.width * 0.8,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    const Text(
                      'Filter Location',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Location Dropdown Only
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // const Text(
                        //   'Location',
                        //   style: TextStyle(
                        //     fontWeight: FontWeight.w500,
                        //     color: Colors.black87,
                        //     fontSize: 14,
                        //   ),
                        // ),
                        // const SizedBox(height: 8),
                        AnimatedFancyDropdown(
                          key: locationDropdownKey,
                          selectedValue: tempSelectedLocation,
                          items: const [
                            "Pallikaranai",
                            "Siruseri",
                          ], // Only two locations
                          onChanged: (value) {
                            setState(() => tempSelectedLocation = value);
                          },
                          isExpanded: false,
                          onExpand: () {},
                          otherDropdownKeys: [],
                          maxDropdownHeight: 100,
                        ),
                      ],
                    ),

                    const Spacer(),

                    // Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.deepPurple,
                              side: BorderSide(
                                color: Colors.deepPurple.shade200,
                              ),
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
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Update the main state with selected location
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                              });
                              Navigator.of(context).pop();
                              // Fetch new data when filter is applied
                              _refreshData();
                            },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 3,
                              shadowColor: Colors.deepPurple.withOpacity(0.2),
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Colors.deepPurple,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: const Text(
                                  'Apply',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 14,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Age Wise OS Report"),
        backgroundColor: Colors.white,
        centerTitle: true,
        elevation: 2,
        actions: [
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
      body: Column(
        children: [
          // Header with Location
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.deepPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_on, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(
                  selectedLocation,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AgeWiseOsData>>(
              future: _futureData,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Loading ...'),
                      ],
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 64,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error: ${snapshot.error}',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _refreshData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Colors.blue,
                          size: 64,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No data available',
                          style: TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _refreshData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }

                final data = snapshot.data!;

                // Find data for each company type
                final corporateData = data.firstWhere(
                  (e) => e.companyType == 'Corporate',
                  orElse: () => AgeWiseOsData(
                    companyType: 'Corporate',
                    below30: 0,
                    below60: 0,
                    below90: 0,
                    below120: 0,
                    above120: 0,
                    totalOs: 0,
                    onAccount: 0,
                    netOs: 0,
                  ),
                );

                final insuranceData = data.firstWhere(
                  (e) => e.companyType == 'Insurance',
                  orElse: () => AgeWiseOsData(
                    companyType: 'Insurance',
                    below30: 0,
                    below60: 0,
                    below90: 0,
                    below120: 0,
                    above120: 0,
                    totalOs: 0,
                    onAccount: 0,
                    netOs: 0,
                  ),
                );

                final totalData = data.firstWhere(
                  (e) => e.companyType == 'Total',
                  orElse: () => AgeWiseOsData(
                    companyType: 'Total',
                    below30: 0,
                    below60: 0,
                    below90: 0,
                    below120: 0,
                    above120: 0,
                    totalOs: 0,
                    onAccount: 0,
                    netOs: 0,
                  ),
                );

                return _buildFixedColumnTable(
                  corporateData,
                  insuranceData,
                  totalData,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ---------- BUILD FIXED COLUMN TABLE ----------
  Widget _buildFixedColumnTable(
    AgeWiseOsData corporate,
    AgeWiseOsData insurance,
    AgeWiseOsData total,
  ) {
    final rows = [
      ['0 - 30', corporate.below30, insurance.below30, total.below30],
      ['31 - 60', corporate.below60, insurance.below60, total.below60],
      ['61 - 90', corporate.below90, insurance.below90, total.below90],
      ['91 - 120', corporate.below120, insurance.below120, total.below120],
      ['121 & Above', corporate.above120, insurance.above120, total.above120],
      ['GT', corporate.totalOs, insurance.totalOs, total.totalOs],
      ['On Account', corporate.onAccount, insurance.onAccount, total.onAccount],
      ['Net OS', corporate.netOs, insurance.netOs, total.netOs],
    ];

    // ✅ INCREASED WIDTHS for better display
    final double screenWidth = MediaQuery.of(context).size.width;
    final double ageColumnWidth =
        screenWidth * 0.35; // 35% of screen width for Age column
    final double dataColumnWidth =
        screenWidth * 0.35; // 35% of screen width for data columns

    return SafeArea(
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ✅ FIXED AGE COLUMN (Increased width - NOT SCROLLABLE)
            Container(
              width: ageColumnWidth,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: Colors.grey.shade400, width: 2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header for Age column
                  Container(
                    width: ageColumnWidth,
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade100,
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: const Text(
                      'Age',
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  // Age rows
                  ...rows.map(
                    (row) => Container(
                      width: ageColumnWidth,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        color: row[0] == 'Net OS'
                            ? Colors.green.shade100
                            : Colors.transparent,
                      ),
                      child: Text(
                        row[0] as String,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontWeight: row[0] == 'Net OS'
                              ? FontWeight.bold
                              : FontWeight.w500,
                          fontSize: 15,
                          color: row[0] == 'Net OS'
                              ? Colors.green.shade900
                              : Colors.black87,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ✅ SCROLLABLE DATA COLUMNS (Corporate, Insurance, Total)
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: dataColumnWidth * 3, // Total width for 3 columns
                  child: Table(
                    border: TableBorder.all(
                      color: Colors.grey.shade300,
                      width: 1,
                    ),
                    defaultColumnWidth: FixedColumnWidth(dataColumnWidth),
                    children: [
                      // Header Row
                      TableRow(
                        decoration: BoxDecoration(color: Colors.blue.shade100),
                        children: [
                          _buildHeaderCell('Corporate', width: dataColumnWidth),
                          _buildHeaderCell('Insurance', width: dataColumnWidth),
                          _buildHeaderCell('Total', width: dataColumnWidth),
                        ],
                      ),
                      // Data Rows
                      ...rows.map(
                        (row) => TableRow(
                          decoration: BoxDecoration(
                            color: row[0] == 'Net OS'
                                ? Colors.green.shade50
                                : (row[0] == 'GT' || row[0] == 'On Account'
                                      ? Colors.grey.shade50
                                      : Colors.white),
                          ),
                          children: [
                            _buildDataCell(
                              corporate.formatCurrency(row[1] as double),
                              width: dataColumnWidth,
                              isBold: row[0] == 'Net OS',
                            ),
                            _buildDataCell(
                              insurance.formatCurrency(row[2] as double),
                              width: dataColumnWidth,
                              isBold: row[0] == 'Net OS',
                            ),
                            _buildDataCell(
                              total.formatCurrency(row[3] as double),
                              width: dataColumnWidth,
                              isBold: row[0] == 'Net OS',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- CELL WIDGETS ----------
  Widget _buildHeaderCell(String text, {double width = 150}) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.blue.shade100,
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.black87,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildDataCell(
    String text, {
    double width = 150,
    bool isBold = false,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        text.isEmpty ? '0' : text, // Show '0' if empty
        textAlign: TextAlign.right,
        style: TextStyle(
          fontSize: 15,
          fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
          color: isBold ? Colors.green.shade900 : Colors.black87,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

// ====================== ANIMATED DROPDOWN ======================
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
        // Close other dropdowns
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
          // Close dropdown when tapping outside
          collapse();
        },
        child: Container(
          color: Colors.transparent,
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height,
          child: Stack(
            children: [
              // Dropdown content positioned using CompositedTransformFollower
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
      onTap: () {}, // Prevent closing when tapping on dropdown content
      child: SizeTransition(
        sizeFactor: _expandAnimation,
        axisAlignment: -1.0,
        child: FadeTransition(
          opacity: _opacityAnimation,
          child: Container(
            // ✅ FIXED: Changed from 40% to 100% of parent container width
            width:
                MediaQuery.of(context).size.width * 0.8 -
                32, // Account for dialog padding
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
                                  style: TextStyle(
                                    fontSize: 10,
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
          // Dropdown box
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
                      style: TextStyle(
                        fontSize: 9,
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

          // Error text
          if (widget.errorText != null) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                widget.errorText!,
                style: TextStyle(fontSize: 10, color: Colors.red),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
