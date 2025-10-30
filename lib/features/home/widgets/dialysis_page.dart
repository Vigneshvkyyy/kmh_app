// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/home/widgets/dialysis_next_page.dart';

class DialysisPage extends StatefulWidget {
  const DialysisPage({super.key});

  @override
  State<DialysisPage> createState() => _DialysisPageState();
}

class _DialysisPageState extends State<DialysisPage> {
  int selectedIndex = 0;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025";
  List<FinancialData> financialData = [];
  bool isLoading = true;
  String errorMessage = '';

  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Adyar": "300301",
    "Medavakkam": "300302",
    "Siruseri": "900900",
  };

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2025 - i}');
    selectedYear = years[selectedIndex];
    _fetchFinancialData();
  }

  Future<void> _fetchFinancialData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final year = selectedYear;
      final locationCode = locationCodes[selectedLocation] ?? "300300";
      
      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> _queryParams = {
        "yy": year,
        "locationid": locationCode,
      };
      Map<String, String> _headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };
      final apiResponce = await ApiService().get(
        ApiEndpoints.dailysisMonthWise,
        queryParams: _queryParams,
        headers: _headers,
      );
      apiResponces resp = apiResponce;
      if (resp.statusCode == 200) {
        final List<FinancialData> parsedData = _parseApiResponse(resp.responce);

        setState(() {
          financialData = parsedData;
          isLoading = false;
        });
      } else {
        print("responce is empty!");
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error loading data: $e';
        isLoading = false;
        financialData = [];
      });
    }
  }

  List<FinancialData> _parseApiResponse(List<dynamic> apiData) {
    final List<FinancialData> data = [];

    for (var item in apiData) {
      final reportPeriod = item['ReportPeriod']?.toString() ?? '';
      final cashAmount = _parseAmount(item['CashAmount'] ?? 0);
      final creditAmount = _parseAmount(item['CreditAmount'] ?? 0);
      final totalAmount = _parseAmount(item['TotalAmount'] ?? 0);
      final cashCount = _parseInt(item['CashCnt'] ?? 0);

      final creditCount = _parseInt(item['CreditCnt'] ?? 0);
      final totalCount = _parseInt(item['Total'] ?? 0);

      final isSummary =
          reportPeriod.contains('Total') ||
          reportPeriod.contains('Average') ||
          reportPeriod.contains('Projection') ||
          reportPeriod.contains('Grand Total');

      data.add(
        FinancialData(
          period: reportPeriod.isEmpty ? "Unknown" : reportPeriod,
          creditAmount: _formatCurrencyWithCommas(creditAmount),
          cashAmount: _formatCurrencyWithCommas(cashAmount),
          totalAmount: _formatCurrencyWithCommas(totalAmount),
          rawCreditAmount: creditAmount,
          rawCashAmount: cashAmount,
          rawTotalAmount: totalAmount,
          cashCount: cashCount,
          creditCount: creditCount,
          totalCount: totalCount,
          isSummary: isSummary,
        ),
      );
    }

    return data;
  }

  double _parseAmount(dynamic amount) {
    if (amount is String) {
      return double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      return amount.toDouble();
    } else if (amount is double) {
      return amount;
    }
    return 0.0;
  }

  int _parseInt(dynamic value) {
    if (value is String) {
      return int.tryParse(value.replaceAll(',', '')) ?? 0;
    } else if (value is int) {
      return value;
    } else if (value is double) {
      return value.round();
    }
    return 0;
  }

  String _formatCurrencyWithCommas(double amount) {
    String amountStr = amount.toStringAsFixed(0);
    String result = '';
    int count = 0;

    for (int i = amountStr.length - 1; i >= 0; i--) {
      if (count == 3) {
        result = ',$result';
        count = 0;
      }
      result = amountStr[i] + result;
      count++;
    }

    return '₹$result';
  }

  void _onMonthCellClicked(String month, FinancialData data) {
    if (!data.isSummary) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => DialysisNextPage(
            selectedMonth: month,
            selectedYear: selectedYear,
            selectedLocation: selectedLocation,
          ),
        ),
      );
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
                    const Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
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
                                  "Medavakkam",
                                  "Siruseri",
                                ],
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
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedYear = tempSelectedYear;
                                selectedIndex = tempSelectedIndex;
                              });
                              Navigator.of(context).pop();
                              _fetchFinancialData();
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
          'Dialysis',
          style: TextStyle(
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
                      onPressed: _fetchFinancialData,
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
            : financialData.isEmpty
            ? const Center(
                child: Text(
                  'No data available',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              )
            : isHorizontalView
            ? _buildHorizontalView(screenSize)
            : _buildVerticalView(screenSize),
      ),
    );
  }

  Widget _buildHorizontalView(Size screenSize) {
    return Container(
      key: ValueKey(
        "horizontal_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}",
      ),
      width: screenSize.width,
      height: screenSize.height,
      padding: EdgeInsets.zero,
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: screenSize.width * 0.98,
            maxHeight: screenSize.height * 0.98,
          ),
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
          child: RotatedBox(
            quarterTurns: 1,
            child: CompactDialysisTable(
              financialData: financialData,
              selectedYear: selectedYear,
              selectedLocation: selectedLocation,
              isHorizontalView: true,
              screenSize: screenSize,
              onMonthCellClicked: _onMonthCellClicked,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalView(Size screenSize) {
    return Container(
      key: ValueKey(
        "vertical_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}",
      ),
      width: screenSize.width,
      height: screenSize.height,
      padding: const EdgeInsets.all(8),
      child: Container(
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
        child: CompactDialysisTable(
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
        _showOverlay(context);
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

  void _showOverlay(BuildContext context) {
    final overlay = Overlay.of(context);
    final renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        left: offset.dx,
        top: offset.dy + size.height + 3,
        width: size.width,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: Offset(0, size.height + 3),
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            child: _buildDropdownItems(context),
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

  Widget _buildDropdownItems(BuildContext context) {
    final itemHeight = 32.0;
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
                                overflow: TextOverflow.ellipsis,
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
                        fontSize: 9,
                        fontWeight: FontWeight.w500,
                        color: hasValue ? Colors.black : Colors.grey,
                      ),
                      overflow: TextOverflow.ellipsis,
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

class CompactDialysisTable extends StatelessWidget {
  final List<FinancialData> financialData;
  final String selectedYear;
  final String selectedLocation;
  final bool isHorizontalView;
  final Size screenSize;
  final Function(String, FinancialData) onMonthCellClicked;

  const CompactDialysisTable({
    super.key,
    required this.financialData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.isHorizontalView,
    required this.screenSize,
    required this.onMonthCellClicked,
  });

  String _getCurrentYear() {
    return selectedYear;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.deepPurple,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.deepPurple.withOpacity(0.2),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _getCurrentYear(),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  selectedLocation,
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),
          Expanded(
            child: Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300, width: 1),
              ),
              child: _buildResponsiveTable(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveTable(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final availableHeight = constraints.maxHeight;

        if (isHorizontalView) {
          return _buildHorizontalTable(
            availableWidth,
            availableHeight,
            context,
          );
        } else {
          return _buildVerticalTable(availableWidth, availableHeight, context);
        }
      },
    );
  }

  Widget _buildHorizontalTable(
    double availableWidth,
    double availableHeight,
    BuildContext context,
  ) {
    // FIXED: Use percentage-based widths that account for borders
    final borderWidth = 1.0;
    final totalVerticalBorders =
        6; // Number of vertical borders between columns

    // Calculate available width without borders
    final availableWidthWithoutBorders =
        availableWidth - (totalVerticalBorders * borderWidth);

    // Use percentage-based widths that total less than 100% to account for borders
    final monthColumnWidth = availableWidthWithoutBorders * 0.18; // 18%
    final countColumnWidth = availableWidthWithoutBorders * 0.12; // 12% each
    final amountColumnWidth = availableWidthWithoutBorders * 0.16; // 16% each

    // Calculate total width including borders
    final totalTableWidth =
        monthColumnWidth +
        (countColumnWidth * 3) +
        (amountColumnWidth * 3) +
        (totalVerticalBorders * borderWidth);

    return SizedBox(
      width: availableWidth,
      height: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalTableWidth,
          child: Column(
            children: [
              // Header row
              Container(
                width: totalTableWidth,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: Row(
                  children: [
                    _buildHeaderCell('MONTH', monthColumnWidth),
                    _buildHeaderCellWithSubtitle(
                      'CASH',
                      'CNT',
                      countColumnWidth,
                      true,
                    ),
                    _buildHeaderCellWithSubtitle(
                      'CASH',
                      'AMT',
                      amountColumnWidth,
                      false,
                    ),
                    _buildHeaderCellWithSubtitle(
                      'CREDIT',
                      'CNT',
                      countColumnWidth,
                      true,
                    ),
                    _buildHeaderCellWithSubtitle(
                      'CREDIT',
                      'AMT',
                      amountColumnWidth,
                      false,
                    ),
                    _buildHeaderCellWithSubtitle(
                      'TOTAL',
                      'CNT',
                      countColumnWidth,
                      true,
                    ),
                    _buildHeaderCellWithSubtitle(
                      'TOTAL',
                      'AMT',
                      amountColumnWidth,
                      false,
                    ),
                  ],
                ),
              ),
              // Data rows
              Expanded(
                child: SizedBox(
                  width: totalTableWidth,
                  child: SingleChildScrollView(
                    child: Column(
                      children: financialData.map((data) {
                        final isSummary = data.isSummary;
                        return _buildHorizontalDataRow(
                          data,
                          isSummary,
                          monthColumnWidth,
                          countColumnWidth,
                          amountColumnWidth,
                          context,
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String title, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w900,
          color: Colors.black,
          fontSize: 10,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildHeaderCellWithSubtitle(
    String mainTitle,
    String subTitle,
    double width,
    bool hasLeftBorder,
  ) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        border: hasLeftBorder
            ? Border(left: BorderSide(color: Colors.grey.shade400, width: 1.0))
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            mainTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Colors.black,
              fontSize: 10,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            subTitle,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalDataRow(
    FinancialData data,
    bool isSummary,
    double monthColumnWidth,
    double countColumnWidth,
    double amountColumnWidth,
    BuildContext context,
  ) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: isSummary ? Colors.blue.shade50 : Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Row(
        children: [
          // Month column
          Container(
            width: monthColumnWidth,
            height: 36,
            alignment: Alignment.center,
            child: _buildMonthCell(data, context),
          ),
          // Cash Count
          _buildDataCell(
            data.cashCount.toString(),
            countColumnWidth,
            isSummary,
            true,
          ),
          // Cash Amount
          _buildDataCell(
            data.cashAmount,
            amountColumnWidth,
            isSummary,
            false,
            tooltip: data.cashAmount,
          ),
          // Credit Count
          _buildDataCell(
            data.creditCount.toString(),
            countColumnWidth,
            isSummary,
            true,
          ),
          // Credit Amount
          _buildDataCell(
            data.creditAmount,
            amountColumnWidth,
            isSummary,
            false,
            tooltip: data.creditAmount,
          ),
          // Total Count
          _buildDataCell(
            data.totalCount.toString(),
            countColumnWidth,
            isSummary,
            true,
          ),
          // Total Amount
          _buildDataCell(
            data.totalAmount,
            amountColumnWidth,
            isSummary,
            false,
            tooltip: data.totalAmount,
          ),
        ],
      ),
    );
  }

  Widget _buildDataCell(
    String text,
    double width,
    bool isSummary,
    bool hasLeftBorder, {
    String? tooltip,
  }) {
    return Container(
      width: width,
      height: 36,
      decoration: BoxDecoration(
        border: hasLeftBorder
            ? Border(left: BorderSide(color: Colors.grey.shade300, width: 1.0))
            : null,
      ),
      child: Center(
        child: tooltip != null
            ? Tooltip(
                message: tooltip,
                child: Text(
                  text,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? Colors.blue.shade800 : Colors.black,
                    fontSize: 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              )
            : Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSummary ? Colors.blue.shade800 : Colors.black,
                  fontSize: 10,
                ),
              ),
      ),
    );
  }

  Widget _buildVerticalTable(
    double availableWidth,
    double availableHeight,
    BuildContext context,
  ) {
    // FIXED: Use percentage-based widths that account for borders
    final borderWidth = 1.0;
    final totalVerticalBorders = 6;

    final availableWidthWithoutBorders =
        availableWidth - (totalVerticalBorders * borderWidth);

    final monthColumnWidth = availableWidthWithoutBorders * 0.25;
    final countColumnWidth = availableWidthWithoutBorders * 0.125;
    final amountColumnWidth = availableWidthWithoutBorders * 0.208;

    final totalDataWidth =
        (countColumnWidth * 3) +
        (amountColumnWidth * 3) +
        (totalVerticalBorders * borderWidth);

    return Row(
      children: [
        // Month column
        SizedBox(
          width: monthColumnWidth,
          child: Column(
            children: [
              Container(
                height: 60,
                width: monthColumnWidth,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: const Text(
                  'MONTH',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                    fontSize: 10,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: financialData.map((data) {
                      return Container(
                        height: 36,
                        width: monthColumnWidth,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: data.isSummary
                              ? Colors.blue.shade50
                              : Colors.white,
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        child: _buildMonthCell(data, context),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Data columns
        Expanded(
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: totalDataWidth,
                child: Column(
                  children: [
                    // Header
                    Container(
                      height: 60,
                      width: totalDataWidth,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: Row(
                        children: [
                          _buildVerticalHeaderCell(
                            'CASH',
                            'CNT',
                            countColumnWidth,
                            true,
                          ),
                          _buildVerticalHeaderCell(
                            'CASH',
                            'AMT',
                            amountColumnWidth,
                            false,
                          ),
                          _buildVerticalHeaderCell(
                            'CREDIT',
                            'CNT',
                            countColumnWidth,
                            true,
                          ),
                          _buildVerticalHeaderCell(
                            'CREDIT',
                            'AMT',
                            amountColumnWidth,
                            false,
                          ),
                          _buildVerticalHeaderCell(
                            'TOTAL',
                            'CNT',
                            countColumnWidth,
                            true,
                          ),
                          _buildVerticalHeaderCell(
                            'TOTAL',
                            'AMT',
                            amountColumnWidth,
                            false,
                          ),
                        ],
                      ),
                    ),
                    // Data rows
                    SizedBox(
                      height: financialData.length * 36.0,
                      width: totalDataWidth,
                      child: ListView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: financialData.length,
                        itemBuilder: (context, index) {
                          final data = financialData[index];
                          final isSummary = data.isSummary;
                          return Container(
                            height: 36,
                            width: totalDataWidth,
                            decoration: BoxDecoration(
                              color: isSummary
                                  ? Colors.blue.shade50
                                  : Colors.white,
                              border: Border(
                                bottom: BorderSide(color: Colors.grey.shade300),
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildVerticalDataCell(
                                  data.cashCount.toString(),
                                  countColumnWidth,
                                  isSummary,
                                  true,
                                ),
                                _buildVerticalDataCell(
                                  data.cashAmount,
                                  amountColumnWidth,
                                  isSummary,
                                  false,
                                  tooltip: data.cashAmount,
                                ),
                                _buildVerticalDataCell(
                                  data.creditCount.toString(),
                                  countColumnWidth,
                                  isSummary,
                                  true,
                                ),
                                _buildVerticalDataCell(
                                  data.creditAmount,
                                  amountColumnWidth,
                                  isSummary,
                                  false,
                                  tooltip: data.creditAmount,
                                ),
                                _buildVerticalDataCell(
                                  data.totalCount.toString(),
                                  countColumnWidth,
                                  isSummary,
                                  true,
                                ),
                                _buildVerticalDataCell(
                                  data.totalAmount,
                                  amountColumnWidth,
                                  isSummary,
                                  false,
                                  tooltip: data.totalAmount,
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
          ),
        ),
      ],
    );
  }

  Widget _buildVerticalHeaderCell(
    String mainTitle,
    String subTitle,
    double width,
    bool hasLeftBorder,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: hasLeftBorder
            ? Border(left: BorderSide(color: Colors.grey.shade400, width: 1.0))
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            mainTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Colors.black,
              fontSize: 10,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subTitle,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalDataCell(
    String text,
    double width,
    bool isSummary,
    bool hasLeftBorder, {
    String? tooltip,
  }) {
    return Container(
      width: width,
      height: 36,
      decoration: BoxDecoration(
        border: hasLeftBorder
            ? Border(left: BorderSide(color: Colors.grey.shade300, width: 1.0))
            : null,
      ),
      child: Center(
        child: tooltip != null
            ? Tooltip(
                message: tooltip,
                child: Text(
                  text,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isSummary ? Colors.blue.shade800 : Colors.black,
                    fontSize: 10,
                  ),
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              )
            : Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isSummary ? Colors.blue.shade800 : Colors.black,
                  fontSize: 10,
                ),
                textAlign: TextAlign.center,
              ),
      ),
    );
  }

  Widget _buildMonthCell(FinancialData data, BuildContext context) {
    final isSummary = data.isSummary;

    if (isSummary) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Tooltip(
          message: data.period,
          child: Text(
            data.period,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.blue.shade800,
              fontSize: data.period.length > 10 ? 9 : 10,
            ),
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onMonthCellClicked(data.period, data),
          onLongPress: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${data.period} - ${data.totalAmount}'),
                duration: const Duration(seconds: 2),
              ),
            );
          },
          borderRadius: BorderRadius.circular(4),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            decoration: BoxDecoration(
              color: Colors.grey.shade700,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.grey.shade800, width: 1),
            ),
            child: Tooltip(
              message:
                  '${data.period}\nTap to view details\nLong press for amount',
              child: Text(
                data.period,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 10,
                ),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      );
    }
  }
}

class FinancialData {
  final String period;
  final String creditAmount;
  final String cashAmount;
  final String totalAmount;
  final double rawCreditAmount;
  final double rawCashAmount;
  final double rawTotalAmount;
  final int cashCount;
  final int creditCount;
  final int totalCount;
  final bool isSummary;

  const FinancialData({
    required this.period,
    required this.creditAmount,
    required this.cashAmount,
    required this.totalAmount,
    this.rawCreditAmount = 0,
    this.rawCashAmount = 0,
    this.rawTotalAmount = 0,
    this.cashCount = 0,
    this.creditCount = 0,
    this.totalCount = 0,
    this.isSummary = false,
  });
}
