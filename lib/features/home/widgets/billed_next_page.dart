// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class BilledNextPage extends StatefulWidget {
  
 final String selectedMonth;
  final String selectedYear;
  final String selectedLocation;
  // final FinancialData financialData;

  const BilledNextPage({
    super.key,
    required this.selectedMonth,
    required this.selectedYear,
    required this.selectedLocation,
    // required this.financialData,
  });
  @override
  State<BilledNextPage> createState() => _BilledNextPageState();
}

class _BilledNextPageState extends State<BilledNextPage> {
  int selectedIndex = 11;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025 - 2026"; // Default year
  List<FinancialData> financialData = [];
  bool isLoading = true;
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2014 + i} - ${2015 + i}');
    selectedYear = years[selectedIndex]; // Set initial selected year
    _fetchFinancialData();
  }

  // API call method to fetch financial data
  Future<void> _fetchFinancialData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // Extract year from selectedYear (e.g., "2025 - 2026" -> 2025)
      final year = selectedYear.split(' - ')[0];
      
      // Construct the API URL based on your image
      final url = Uri.parse('http://111.93.118.27/kmhinternalsapi/skyranger/v1/statics/dailysis/daywise/01/2025/300300');
      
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
        
        // Transform API data to FinancialData objects
        final List<FinancialData> parsedData = _parseApiResponse(responseData);
        
        setState(() {
          financialData = parsedData;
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
        financialData = [];
      });
    }
  }

  // Parse API response and convert to FinancialData objects
  List<FinancialData> _parseApiResponse(List<dynamic> apiData) {
    final List<FinancialData> data = [];
    double totalCredit = 0;
    double totalCash = 0;
    double totalAmount = 0;
    int monthCount = 0;

    for (var item in apiData) {
      final reportPeriod = item['ReportPeriod'] ?? '';
      final cashAmount = _parseAmount(item['CashAmount'] ?? 0);
      final creditAmount = _parseAmount(item['CreditAmount'] ?? 0);
      final total = _parseAmount(item['TotalAmount'] ?? 0);

      // Add monthly data
      data.add(FinancialData(
        period: _getMonthName(reportPeriod),
        credit: _formatCurrency(creditAmount),
        cash: _formatCurrency(cashAmount),
        total: _formatCurrency(total),
        rawCredit: creditAmount,
        rawCash: cashAmount,
        rawTotal: total,
      ));

      totalCredit += creditAmount;
      totalCash += cashAmount;
      totalAmount += total;
      monthCount++;
    }

    // Add summary rows only if we have data
    if (monthCount > 0) {
      final averageCredit = totalCredit / monthCount;
      final averageCash = totalCash / monthCount;
      final averageTotal = totalAmount / monthCount;

      data.add(FinancialData(
        period: 'TOTAL',
        credit: _formatCurrency(totalCredit),
        cash: _formatCurrency(totalCash),
        total: _formatCurrency(totalAmount),
        rawCredit: totalCredit,
        rawCash: totalCash,
        rawTotal: totalAmount,
      ));

      data.add(FinancialData(
        period: 'AVERAGE',
        credit: _formatCurrency(averageCredit),
        cash: _formatCurrency(averageCash),
        total: _formatCurrency(averageTotal),
        rawCredit: averageCredit,
        rawCash: averageCash,
        rawTotal: averageTotal,
      ));

      // Projection (assuming 10% growth)
      data.add(FinancialData(
        period: 'PROJECTION',
        credit: _formatCurrency(totalCredit * 1.1),
        cash: _formatCurrency(totalCash * 1.1),
        total: _formatCurrency(totalAmount * 1.1),
        rawCredit: totalCredit * 1.1,
        rawCash: totalCash * 1.1,
        rawTotal: totalAmount * 1.1,
      ));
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

  // Extract month name from ReportPeriod
  String _getMonthName(String reportPeriod) {
    if (reportPeriod.isEmpty) return 'UNKNOWN';
    
    final parts = reportPeriod.split(' ');
    if (parts.isNotEmpty) {
      return parts[0].toUpperCase();
    }
    return reportPeriod.toUpperCase();
  }

  // Handle month cell click
  void _onMonthCellClicked(String month, FinancialData data) {
    // Show a dialog or navigate to detailed view
    // showDialog(
    //   context: context,
    //   builder: (context) => AlertDialog(
    //     title: Text('$month Details'),
    //     content: Column(
    //       mainAxisSize: MainAxisSize.min,
    //       crossAxisAlignment: CrossAxisAlignment.start,
    //       children: [
    //         Text('Credit: ${data.credit}'),
    //         Text('Cash: ${data.cash}'),
    //         Text('Total: ${data.total}'),
    //       ],
    //     ),
    //     actions: [
    //       TextButton(
    //         onPressed: () => Navigator.of(context).pop(),
    //         child: const Text('Close'),
    //       ),
    //     ],
    //   ),
    // );
  //  Navigator.push(
  //   context,
  //   MaterialPageRoute<void>(
  //     builder: (context) => const SecondRoute(),
  //   ),
  // );
  }

  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;
    String tempSelectedYear = selectedYear;
    int tempSelectedIndex = selectedIndex;

    final GlobalKey<_AnimatedFancyDropdownState> yearDropdownKey = GlobalKey();
    final GlobalKey<_AnimatedFancyDropdownState> locationDropdownKey = GlobalKey();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.3,
                minHeight: 150,
                minWidth: MediaQuery.of(context).size.width,
                maxWidth: MediaQuery.of(context).size.width,
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),
                    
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
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedFancyDropdown(
                                key: locationDropdownKey,
                                selectedValue: tempSelectedLocation,
                                items: const [
                                  "Pallikaranai",
                                  "Adyar",
                                  "Medavakkam",
                                  "Siruseri",
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => tempSelectedLocation = value);
                                  }
                                },
                                isExpanded: false,
                                onExpand: () {
                                  yearDropdownKey.currentState?.collapse();
                                },
                                otherDropdownKeys: [yearDropdownKey],
                                maxDropdownHeight: 150,
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(width: 16),
                        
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
                                ),
                              ),
                              const SizedBox(height: 8),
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
                                maxDropdownHeight: 150,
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
                              side: BorderSide(color: Colors.deepPurple.shade200),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Close',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
                              _fetchFinancialData();
                            },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 4,
                              shadowColor: Colors.deepPurple.withOpacity(0.3),
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: Colors.deepPurple,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Container(
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: const Text(
                                  'Apply',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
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
        elevation: 4,
        title: const Text(
          'Billing (DV)',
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
        child: isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.deepPurple))
            : errorMessage.isNotEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          errorMessage,
                          style: const TextStyle(color: Colors.red),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _fetchFinancialData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : financialData.isEmpty
                    ? const Center(
                        child: Text(
                          'No data available',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      )
                    : isHorizontalView
                        ? SizedBox(
                            key: ValueKey("horizontal_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}"),
                            width: screenSize.width,
                            height: screenSize.height,
                            child: RotatedBox(
                              quarterTurns: 1,
                              child: SizedBox(
                                width: screenSize.height,
                                height: screenSize.width,
                                child: SynchronizedScrollTable(
                                  financialData: financialData,
                                  selectedYear: selectedYear,
                                  selectedLocation: selectedLocation,
                                  isHorizontalView: true,
                                  screenSize: screenSize,
                                  onMonthCellClicked: _onMonthCellClicked,
                                ),
                              ),
                            ),
                          )
                        : SynchronizedScrollTable(
                            key: ValueKey("vertical_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}"),
                            financialData: financialData,
                            selectedYear: selectedYear,
                            selectedLocation: selectedLocation,
                            isHorizontalView: false,
                            screenSize: screenSize,
                            onMonthCellClicked: _onMonthCellClicked,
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
    this.maxDropdownHeight = 200,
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
      duration: const Duration(milliseconds: 300),
    );

    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 1.0, curve: Curves.easeIn),
    ));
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
      builder: (context) => Positioned(
        left: offset.dx,
        top: offset.dy + size.height + 4,
        width: size.width,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: Offset(0, size.height + 4),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(14),
            child: _buildDropdownItems(),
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
    final itemHeight = 35.0;
    final maxVisibleItems = (widget.maxDropdownHeight / itemHeight).floor();
    final visibleItems = widget.items.length > maxVisibleItems 
        ? maxVisibleItems 
        : widget.items.length;
    final dropdownHeight = visibleItems * itemHeight;

    return SizeTransition(
      sizeFactor: _expandAnimation,
      axisAlignment: -1.0,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: Container(
          height: dropdownHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: true,
            ),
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
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  color: isSelected ? Colors.deepPurple : Colors.black87,
                                ),
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check,
                                size: 16,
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
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isExpanded ? Colors.deepPurple : Colors.grey.shade300,
                  width: _isExpanded ? 1.5 : 1,
                ),
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selected ?? 'Select...',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: hasValue ? Colors.black : Colors.grey,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 300),
                    turns: _isExpanded ? 0.5 : 0,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: _isExpanded ? Colors.deepPurple : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // Error text
          if (widget.errorText != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(
                widget.errorText!,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ====================== TABLE WIDGET ======================
class SynchronizedScrollTable extends StatefulWidget {
  final List<FinancialData> financialData;
  final String selectedYear;
  final String selectedLocation;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, FinancialData) onMonthCellClicked;
  
  const SynchronizedScrollTable({
    super.key, 
    required this.financialData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.isHorizontalView,
    required this.screenSize,
    required this.onMonthCellClicked,
  });

  @override
  State<SynchronizedScrollTable> createState() => _SynchronizedScrollTableState();
}

class _SynchronizedScrollTableState extends State<SynchronizedScrollTable> {
  final ScrollController _horizontalHeaderController = ScrollController();
  final ScrollController _horizontalBodyController = ScrollController();
  final ScrollController _verticalBodyController = ScrollController();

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

    // Calculate dynamic table width with reduced cell widths
    final totalTableWidth = widget.isHorizontalView 
        ? widget.screenSize.height
        : 100.0 + 120.0 + 120.0 + 120.0; // Reduced widths for better view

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
                height: 60,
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
        0: FixedColumnWidth(100),  // Reduced from 120
        1: FixedColumnWidth(120),  // Reduced from 140
        2: FixedColumnWidth(120),  // Reduced from 140
        3: FixedColumnWidth(120),  // Reduced from 140
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Colors.deepPurple),
          children: [
            _headerCell(widget.selectedYear, widget.selectedLocation),
            _headerCell('CREDIT', ''),
            _headerCell('CASH', ''),
            _headerCell('TOTAL', ''),
          ],
        ),
      ],
    );
  }

  Widget _headerCell(String topText, String bottomText) => Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6), // Reduced padding
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Top line - Year (e.g., "2025 - 2026")
            Text(
              topText,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 11, // Slightly smaller font
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            // Bottom line - Location (e.g., "Pallikaranai" or "Adyar")
            if (bottomText.isNotEmpty)
              Text(
                bottomText,
                style: const TextStyle(
                  fontWeight: FontWeight.normal,
                  color: Colors.white,
                  fontSize: 9, // Slightly smaller font
                ),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      );

  Widget _buildBodyTable(Color lightGrey, Color darkGrey) {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400, width: 1),
      columnWidths: const {
        0: FixedColumnWidth(100),  // Reduced from 120
        1: FixedColumnWidth(120),  // Reduced from 140
        2: FixedColumnWidth(120),  // Reduced from 140
        3: FixedColumnWidth(120),  // Reduced from 140
      },
      children: widget.financialData.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        bool isBottomRow = ['TOTAL', 'AVERAGE', 'PROJECTION'].contains(item.period);
        bool isMonthCell = !isBottomRow && index < widget.financialData.length - 3; // Exclude summary rows
        Color rowColor = isBottomRow ? darkGrey : lightGrey;
        TextStyle textStyle = TextStyle(
          color: isBottomRow ? Colors.white : Colors.black,
          fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w500,
          fontSize: 10, // Slightly smaller font
        );

        return TableRow(
          decoration: BoxDecoration(color: rowColor),
          children: [
            // Month cell - make it clickable if it's a month
            isMonthCell 
                ? _clickableMonthCell(item.period, textStyle, item)
                : _bodyCell(item.period, textStyle),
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
        padding: const EdgeInsets.symmetric(horizontal: 6), // Reduced padding
        alignment: Alignment.centerLeft,
        child: Text(
          text, 
          style: style, 
          overflow: TextOverflow.ellipsis,
        ),
      );

  Widget _clickableMonthCell(String month, TextStyle style, FinancialData data) => Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => widget.onMonthCellClicked(month, data),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            alignment: Alignment.centerLeft,
          ),
          child: Text(
            month,
            style: style.copyWith(
              fontWeight: FontWeight.bold, // Make month text bold
              decoration: TextDecoration.underline, // Optional: add underline to indicate clickable
              color: Colors.blue.shade800, // Optional: change color to indicate clickable
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
}

class FinancialData {
  final String period;
  final String credit;
  final String cash;
  final String total;
  final double rawCredit;
  final double rawCash;
  final double rawTotal;

  const FinancialData({
    required this.period,
    required this.credit,
    required this.cash,
    required this.total,
    this.rawCredit = 0,
    this.rawCash = 0,
    this.rawTotal = 0,
  });
}