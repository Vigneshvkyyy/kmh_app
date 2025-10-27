// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class PharmacyPage extends StatefulWidget {
  const PharmacyPage({super.key});

  @override
  State<PharmacyPage> createState() => _PharmacyPageState();
}

class _PharmacyPageState extends State<PharmacyPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025 - 2026"; // Default year
  List<PharmacyData> pharmacyData = [];
  bool isLoading = true;
  String errorMessage = '';

  // Location mapping - Removed Medavakkam
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Siruseri": "900900",
  };

  @override
  void initState() {
    super.initState();
    // Generate years in reverse order (2025-2026 to 2014-2015)
    years = List.generate(12, (i) => '${2025 - i} - ${2026 - i}');
    selectedYear = years[selectedIndex]; // Set initial selected year
    _fetchPharmacyData();
  }

  // API call method to fetch pharmacy data
  Future<void> _fetchPharmacyData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // Extract year and month from selectedYear (e.g., "2025 - 2026" -> 2025)
      final year = selectedYear.split(' - ')[0];
      final month = "10"; // You can make this dynamic based on your needs

      // Get location code from mapping
      final locationCode = locationCodes[selectedLocation] ?? "300300";

      // Construct the API URL - using the pharmacy API endpoint
      final url = Uri.parse(
        'http://182.74.26.249/kmhinternalsapi/skyranger/v1/statics/pharmacy/monthsummary/$month/$year/$locationCode',
      );

      // Make the GET request
      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer your_token_here', // Add your auth token
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        // Parse the JSON response
        final List<dynamic> responseData = json.decode(response.body);

        // Transform API data to PharmacyData objects
        final List<PharmacyData> parsedData = _parseApiResponse(responseData);

        setState(() {
          pharmacyData = parsedData;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
        // Fallback to empty data if API fails
        pharmacyData = [];
      });
    }
  }

  // Parse API response and convert to PharmacyData objects
  List<PharmacyData> _parseApiResponse(List<dynamic> apiData) {
    final List<PharmacyData> data = [];

    // Process ALL data from API
    for (var item in apiData) {
      final location = item['Location']?.toString() ?? '';
      final walkInAmt = _parseAmount(item['WalkInAmt'] ?? 0);
      final opAmt = _parseAmount(item['OPAmt'] ?? 0);
      final ipAmt = _parseAmount(item['IPAmt'] ?? 0);
      final daycareAmt = _parseAmount(item['DaycareAmt'] ?? 0);
      final totalAmt = _parseAmount(item['TotalAmt'] ?? 0);

      // Determine if this is a summary row based on Location content
      final isSummary =
          location.contains('TOTAL') ||
          location.contains('AVERAGE') ||
          location.contains('Projection') ||
          location.contains('Grand Total');

      data.add(
        PharmacyData(
          location: location.isEmpty ? "Unknown" : location,
          walkInAmt: _formatCurrency(walkInAmt),
          opAmt: _formatCurrency(opAmt),
          ipAmt: _formatCurrency(ipAmt),
          daycareAmt: _formatCurrency(daycareAmt),
          totalAmt: _formatCurrency(totalAmt),
          rawWalkInAmt: walkInAmt,
          rawOpAmt: opAmt,
          rawIpAmt: ipAmt,
          rawDaycareAmt: daycareAmt,
          rawTotalAmt: totalAmt,
          isSummary: isSummary,
        ),
      );
    }

    return data;
  }

  // Helper method to parse amount (handles both string and number formats)
  double _parseAmount(dynamic amount) {
    if (amount is String) {
      // Remove commas and convert to double
      return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

  // Format currency with Indian numbering system
  String _formatCurrency(double amount) {
    // Show full number with commas (Indian numbering system)
    return '₹${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  // Handle location cell click
  void _onLocationCellClicked(String location, PharmacyData data) {
    if (!data.isSummary) {
      // Navigate to detailed page if needed
      // Navigator.push(
      //   context,
      //   MaterialPageRoute(
      //     builder: (context) => PharmacyDetailPage(
      //       selectedLocation: location,
      //       selectedYear: selectedYear,
      //     ),
      //   ),
      // );
    }
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    int tempSelectedIndex = selectedIndex;

    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey =
        GlobalKey();

    showDialog(
      context: context,
      barrierDismissible: true, // Allow closing by tapping outside
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.25,
                minHeight: 140,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // === DROPDOWNS ROW ===
                    Row(
                      children: [
                        // Location Dropdown - Left Side
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Location',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AnimatedFancyDropdown(
                                key: locationDropdownKey,
                                selectedValue: tempSelectedLocation,
                                items: const [
                                  "Pallikaranai",
                                  "Adyar",
                                  "Siruseri",
                                ], // Removed Medavakkam
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(
                                      () => tempSelectedLocation = value,
                                    );
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  yearDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [yearDropdownKey],
                                maxDropdownHeight: 120,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 12),

                        // Year Dropdown - Right Side
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Year',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 6),
                              AnimatedFancyDropdown(
                                key: yearDropdownKey,
                                selectedValue: tempSelectedYear,
                                items: years,
                                onChanged: (value) {
                                  final newIndex = years.indexOf(value);
                                  if (newIndex != -1) {
                                    setState(() {
                                      tempSelectedYear = value;
                                      tempSelectedIndex = newIndex;
                                    });
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  locationDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [locationDropdownKey],
                                maxDropdownHeight: 120,
                              ),
                            ],
                          ),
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
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: const Text(
                              'Close',
                              style: TextStyle(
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
                              // Update the main state with selected values
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedYear = tempSelectedYear;
                                selectedIndex = tempSelectedIndex;
                              });
                              Navigator.of(context).pop();
                              // Fetch new data when filters are applied
                              _fetchPharmacyData();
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
                                  vertical: 10,
                                ),
                                child: const Text(
                                  'Apply',
                                  style: TextStyle(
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
          'Pharmacy',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Colors.black,
          ),
        ),
        actions: [
          // Rotate View Button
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
            : pharmacyData.isEmpty
            ? const Center(
                child: Text(
                  'No data available',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              )
            : isHorizontalView
            ? SizedBox(
                key: ValueKey(
                  "horizontal_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}",
                ),
                width: screenSize.width,
                height: screenSize.height,
                child: RotatedBox(
                  quarterTurns: 1,
                  child: SizedBox(
                    width: screenSize.height,
                    height: screenSize.width,
                    child: PharmacyStyleTable(
                      pharmacyData: pharmacyData,
                      selectedYear: selectedYear,
                      selectedLocation: selectedLocation,
                      isHorizontalView: true,
                      screenSize: screenSize,
                      onLocationCellClicked: _onLocationCellClicked,
                    ),
                  ),
                ),
              )
            : PharmacyStyleTable(
                key: ValueKey(
                  "vertical_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}",
                ),
                pharmacyData: pharmacyData,
                selectedYear: selectedYear,
                selectedLocation: selectedLocation,
                isHorizontalView: false,
                screenSize: screenSize,
                onLocationCellClicked: _onLocationCellClicked,
              ),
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
            width:
                MediaQuery.of(context).size.width *
                0.4, // Fixed width for dropdown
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
                      style: GoogleFonts.poppins(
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
                style: GoogleFonts.poppins(fontSize: 10, color: Colors.red),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ====================== PHARMACY STYLE TABLE ======================
class PharmacyStyleTable extends StatelessWidget {
  final List<PharmacyData> pharmacyData;
  final String selectedYear;
  final String selectedLocation;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, PharmacyData) onLocationCellClicked;

  const PharmacyStyleTable({
    super.key,
    required this.pharmacyData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.isHorizontalView,
    required this.screenSize,
    required this.onLocationCellClicked,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Year and Location - FIXED with white text and same size
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.deepPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  selectedYear,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white, // Changed to white
                  ),
                ),
                Text(
                  selectedLocation,
                  style: const TextStyle(
                    fontSize: 16, // Same size as year text
                    fontWeight: FontWeight.bold, // Same bold weight
                    color: Colors.white, // Changed to white
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        physics: const BouncingScrollPhysics(),
        child: _buildTableContent(),
      ),
    );
  }

  Widget _buildTableContent() {
    // Calculate column widths based on content and orientation
    final double locationColumnWidth = isHorizontalView
        ? _calculateMaxLocationWidth() +
              40 // Increased for horizontal
        : _calculateMaxLocationWidth() + 15; // Decreased for vertical

    final double amountColumnWidth = isHorizontalView
        ? _calculateMaxAmountWidth() +
              30 // Increased for horizontal
        : _calculateMaxAmountWidth() + 12; // Decreased for vertical

    return DataTable(
      columnSpacing: 0,
      horizontalMargin: 0,
      dividerThickness: 1.5,
      dataRowMaxHeight: isHorizontalView ? 70 : 50, // Adjusted row height
      headingRowHeight: isHorizontalView ? 60 : 45, // Adjusted heading height
      headingTextStyle: TextStyle(
        fontWeight: FontWeight.bold,
        color: Colors.grey.shade800,
        fontSize: isHorizontalView ? 14 : 11, // Adjusted font size
      ),
      dataTextStyle: TextStyle(
        fontSize: isHorizontalView ? 13 : 10, // Adjusted font size
        color: Colors.black87,
        fontWeight: FontWeight.bold, // Added bold for all text
      ),
      columns: [
        DataColumn(
          label: Container(
            width: locationColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: const Text(
              'LOCATION',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        DataColumn(
          label: Container(
            width: amountColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: const Text(
              'WALK-IN',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        DataColumn(
          label: Container(
            width: amountColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: const Text(
              'OP',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        DataColumn(
          label: Container(
            width: amountColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: const Text(
              'IP',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        DataColumn(
          label: Container(
            width: amountColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: const Text(
              'DAYCARE',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        DataColumn(
          label: Container(
            width: amountColumnWidth,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: const Text(
              'TOTAL',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
      rows: pharmacyData.map((data) {
        final isSummary = data.isSummary;

        return DataRow(
          color: MaterialStateProperty.resolveWith<Color?>((
            Set<MaterialState> states,
          ) {
            if (isSummary) {
              return Colors.blue.shade50; // Summary row background
            }
            return Colors.white; // Default background
          }),
          cells: [
            DataCell(
              Container(
                width: locationColumnWidth,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: isSummary
                    ? Text(
                        data.location,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade800,
                          fontSize: isHorizontalView ? 13 : 10, // Adjusted size
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.deepPurple.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          data.location,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.bold, // Added bold
                            color: Colors.deepPurple,
                            fontSize: isHorizontalView
                                ? 12
                                : 9, // Adjusted size
                          ),
                        ),
                      ),
              ),
            ),
            DataCell(
              Container(
                width: amountColumnWidth,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  data.walkInAmt,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold, // Added bold
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isHorizontalView ? 13 : 10, // Adjusted size
                  ),
                ),
              ),
            ),
            DataCell(
              Container(
                width: amountColumnWidth,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  data.opAmt,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold, // Added bold
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isHorizontalView ? 13 : 10, // Adjusted size
                  ),
                ),
              ),
            ),
            DataCell(
              Container(
                width: amountColumnWidth,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  data.ipAmt,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold, // Added bold
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isHorizontalView ? 13 : 10, // Adjusted size
                  ),
                ),
              ),
            ),
            DataCell(
              Container(
                width: amountColumnWidth,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  data.daycareAmt,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold, // Added bold
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isHorizontalView ? 13 : 10, // Adjusted size
                  ),
                ),
              ),
            ),
            DataCell(
              Container(
                width: amountColumnWidth,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  data.totalAmt,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold, // Added bold
                    color: isSummary ? Colors.blue.shade800 : Colors.black87,
                    fontSize: isHorizontalView ? 13 : 10, // Adjusted size
                  ),
                ),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  // Calculate maximum width needed for location column
  double _calculateMaxLocationWidth() {
    double maxWidth = isHorizontalView ? 100.0 : 80.0; // Adjusted min width
    final textStyle = TextStyle(fontSize: isHorizontalView ? 13 : 10);
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (var data in pharmacyData) {
      textPainter.text = TextSpan(text: data.location, style: textStyle);
      textPainter.layout();
      maxWidth = Math.max(maxWidth, textPainter.width + 20); // Add padding
    }

    return maxWidth;
  }

  // Calculate maximum width needed for amount columns
  double _calculateMaxAmountWidth() {
    double maxWidth = isHorizontalView ? 85.0 : 65.0; // Adjusted min width
    final textStyle = TextStyle(fontSize: isHorizontalView ? 13 : 10);
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Check all amount fields
    for (var data in pharmacyData) {
      final amounts = [
        data.walkInAmt,
        data.opAmt,
        data.ipAmt,
        data.daycareAmt,
        data.totalAmt,
      ];

      for (var amount in amounts) {
        textPainter.text = TextSpan(text: amount, style: textStyle);
        textPainter.layout();
        maxWidth = Math.max(maxWidth, textPainter.width + 16); // Add padding
      }
    }

    return maxWidth;
  }
}

class PharmacyData {
  final String location;
  final String walkInAmt;
  final String opAmt;
  final String ipAmt;
  final String daycareAmt;
  final String totalAmt;
  final double rawWalkInAmt;
  final double rawOpAmt;
  final double rawIpAmt;
  final double rawDaycareAmt;
  final double rawTotalAmt;
  final bool isSummary;

  const PharmacyData({
    required this.location,
    required this.walkInAmt,
    required this.opAmt,
    required this.ipAmt,
    required this.daycareAmt,
    required this.totalAmt,
    this.rawWalkInAmt = 0,
    this.rawOpAmt = 0,
    this.rawIpAmt = 0,
    this.rawDaycareAmt = 0,
    this.rawTotalAmt = 0,
    this.isSummary = false,
  });
}

// Math utility class since we can't import 'dart:math' in this context
class Math {
  static double max(double a, double b) => a > b ? a : b;
}
