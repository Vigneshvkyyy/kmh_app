// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class BilledDischargedPage extends StatefulWidget {
  const BilledDischargedPage({super.key});

  @override
  State<BilledDischargedPage> createState() => _BilledDischargedPageState();
}

class _BilledDischargedPageState extends State<BilledDischargedPage> with TickerProviderStateMixin {
  int selectedIndex = 11;
  late List<String> years;
  bool isHorizontalView = false;
  String selectedLocation = "Pallikaranai";
  String selectedYear = "2025 - 2026";
  List<FinancialData> financialData = [];
  bool isLoading = true;
  String errorMessage = '';
  
  // Animation controllers
  late AnimationController _glowController;
  late AnimationController _slideController;
  late Animation<double> _glowAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    years = List.generate(12, (i) => '${2014 + i} - ${2015 + i}');
    selectedYear = years[selectedIndex];
    
    // Initialize animations
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    
    _glowAnimation = Tween<double>(
      begin: 0.3,
      end: 0.8,
    ).animate(CurvedAnimation(
      parent: _glowController,
      curve: Curves.easeInOut,
    ));
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.elasticOut,
    ));
    
    _slideController.forward();
    _fetchFinancialData();
  }

  @override
  void dispose() {
    _glowController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Future<void> _fetchFinancialData() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final year = selectedYear.split(' - ')[0];
      final url = Uri.parse('http://182.74.26.249/kmhinternalsapi/skyranger/v1/statics/dailysis/monthwise/2025/300300');
      
      final response = await http.get(
        url,
        headers: {
          'Authorization': 'Bearer your_token_here',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> responseData = json.decode(response.body);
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
        financialData = [];
      });
    }
  }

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

  String _formatCurrency(double amount) {
    return '₹${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}';
  }

  String _getMonthName(String reportPeriod) {
    if (reportPeriod.isEmpty) return 'UNKNOWN';
    final parts = reportPeriod.split(' ');
    if (parts.isNotEmpty) {
      return parts[0].toUpperCase();
    }
    return reportPeriod.toUpperCase();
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
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.deepPurple.shade50,
                    Colors.white,
                    Colors.deepPurple.shade50,
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.deepPurple.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Animated Title
                    SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(-0.5, 0),
                        end: Offset.zero,
                      ).animate(CurvedAnimation(
                        parent: ModalRoute.of(context)!.animation!,
                        curve: Curves.elasticOut,
                      )),
                      child: Row(
                        children: [
                          Icon(
                            Icons.filter_alt_rounded,
                            color: Colors.deepPurple,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Filter Data',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple,
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Dropdowns with advanced animations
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
                    
                    const SizedBox(height: 32),
                    
                    // Animated Buttons
                    Row(
                      children: [
                        Expanded(
                          child: _buildAnimatedButton(
                            text: 'Close',
                            isPrimary: false,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildAnimatedButton(
                            text: 'Apply',
                            isPrimary: true,
                            onPressed: () {
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                                selectedYear = tempSelectedYear;
                                selectedIndex = tempSelectedIndex;
                              });
                              Navigator.of(context).pop();
                              _fetchFinancialData();
                            },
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

  Widget _buildAnimatedDropdownCard({required String title, required Widget dropdown}) {
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              Colors.deepPurple.shade50,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: Colors.deepPurple.shade800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              dropdown,
            ],
          ),
        ),
      ),
    ).animate().scale(duration: 600.ms, curve: Curves.elasticOut);
  }

  Widget _buildAnimatedButton({required String text, required bool isPrimary, required VoidCallback onPressed}) {
    return MouseRegion(
      onEnter: (_) => _glowController.forward(),
      onExit: (_) => _glowController.reverse(),
      child: AnimatedBuilder(
        animation: _glowAnimation,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: isPrimary
                  ? [
                      BoxShadow(
                        color: Colors.deepPurple.withOpacity(_glowAnimation.value * 0.5),
                        blurRadius: 15,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: isPrimary ? Colors.deepPurple : Colors.transparent,
                foregroundColor: isPrimary ? Colors.white : Colors.deepPurple,
                elevation: isPrimary ? 8 : 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isPrimary ? Colors.transparent : Colors.deepPurple,
                    width: 2,
                  ),
                ),
              ),
              child: Text(
                text,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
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
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            // Enhanced AppBar with advanced animations
            SliverAppBar(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              centerTitle: true,
              elevation: 8,
              pinned: true,
              floating: true,
              expandedHeight: 140,
              flexibleSpace: FlexibleSpaceBar(
                centerTitle: true,
                title: SlideTransition(
                  position: _slideAnimation,
                  child: Text(
                    'Billing Summary',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Colors.deepPurple,
                      shadows: [
                        Shadow(
                          color: Colors.deepPurple.withOpacity(0.3),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),
                ),
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.deepPurple.shade50,
                        Colors.white,
                        Colors.deepPurple.shade50,
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                // Rotate View Button with animation
                Tooltip(
                  message: "Rotate View",
                  child: IconButton(
                    icon: AnimatedSwitcher(
                      duration: 500.ms,
                      child: Icon(
                        isHorizontalView
                            ? Icons.screen_rotation_alt
                            : Icons.screen_rotation,
                        key: ValueKey(isHorizontalView),
                        color: Colors.deepPurple,
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        isHorizontalView = !isHorizontalView;
                      });
                    },
                  ),
                ),
                
                // Animated Filter Button
                Tooltip(
                  message: "Filter Data",
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _showFilterDialog(context),
                      borderRadius: BorderRadius.circular(100),
                      child: AnimatedContainer(
                        duration: 300.ms,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.deepPurple.withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                          border: Border.all(
                            color: Colors.deepPurple.withOpacity(0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.filter_list_rounded,
                          size: 22,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ];
        },
        body: AnimatedSwitcher(
          duration: 800.ms,
          switchInCurve: Curves.elasticOut,
          switchOutCurve: Curves.elasticIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.1),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              )),
              child: child,
            ),
          ),
          child: isLoading
              ? _buildLoadingAnimation()
              : errorMessage.isNotEmpty
                  ? _buildErrorWidget()
                  : financialData.isEmpty
                      ? _buildEmptyState()
                      : isHorizontalView
                          ? _buildHorizontalView(screenSize)
                          : _buildVerticalView(screenSize),
        ),
      ),
    );
  }

  Widget _buildLoadingAnimation() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: 1000.ms,
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.deepPurple.shade300,
                  Colors.deepPurple,
                  Colors.deepPurple.shade700,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.deepPurple.withOpacity(0.5),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(
              Icons.analytics_rounded,
              color: Colors.white,
              size: 40,
            ),
          ).animate(onPlay: (controller) => controller.repeat(reverse: true))
         .scale(
  begin: const Offset(0.9, 0.9),
  end: const Offset(1.1, 1.1),
  duration: 1500.ms,
  curve: Curves.easeInOut,
)
           .then()
           .fade(duration: 500.ms),
          
          const SizedBox(height: 24),
          Text(
            'Loading Financial Data...',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Crunching numbers with style',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 80,
            color: Colors.deepPurple.shade300,
          ),
          const SizedBox(height: 20),
          Text(
            'Oops! Something went wrong',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              errorMessage,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          _buildAnimatedButton(
            text: 'Try Again',
            isPrimary: true,
            onPressed: _fetchFinancialData,
          ),
        ],
      ).animate().shake(duration: 600.ms),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inbox_rounded,
            size: 80,
            color: Colors.deepPurple.shade300,
          ),
          const SizedBox(height: 20),
          Text(
            'No Data Available',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try changing your filters or check back later',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalView(Size screenSize) {
    return SizedBox(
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
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalView(Size screenSize) {
    return SynchronizedScrollTable(
      key: ValueKey("vertical_${selectedLocation}_${selectedYear}_${DateTime.now().millisecondsSinceEpoch}"),
      financialData: financialData,
      selectedYear: selectedYear,
      selectedLocation: selectedLocation,
      isHorizontalView: false,
      screenSize: screenSize,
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
  late Animation<Color?> _borderColorAnimation;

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
      duration: const Duration(milliseconds: 400),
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

    _borderColorAnimation = ColorTween(
      begin: Colors.grey.shade300,
      end: Colors.deepPurple,
    ).animate(_controller);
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
            elevation: 12,
            borderRadius: BorderRadius.circular(16),
            color: Colors.white,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.deepPurple.withOpacity(0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _buildDropdownItems(),
              ),
            ),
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
    final itemHeight = 40.0;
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
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.deepPurple.withOpacity(0.1)),
          ),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: true),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: widget.items.map((item) {
                  final isSelected = item == _selected;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _select(item),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: 200.ms,
                        height: itemHeight,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.deepPurple.withOpacity(0.1) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item,
                                style: GoogleFonts.poppins(
                                  fontSize: 10, //=============================>
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  color: isSelected ? Colors.deepPurple : Colors.black87,
                                ),
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: Colors.deepPurple,
                              ).animate().scale(duration: 300.ms),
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
            child: AnimatedBuilder(
              animation: _borderColorAnimation,
              builder: (context, child) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _borderColorAnimation.value!,
                      width: _isExpanded ? 1.5 : 1,
                    ),
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(_isExpanded ? 0.1 : 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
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
                        duration: const Duration(milliseconds: 400),
                        turns: _isExpanded ? 0.5 : 0,
                        curve: Curves.easeInOutBack,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: _isExpanded ? Colors.deepPurple : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          
          if (widget.errorText != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 16),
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
  
  const SynchronizedScrollTable({
    super.key, 
    required this.financialData,
    required this.selectedYear,
    required this.selectedLocation,
    required this.isHorizontalView,
    required this.screenSize,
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
    final lightGrey = Colors.grey.shade100;
    final darkGrey = Colors.deepPurple;

    final totalTableWidth = widget.isHorizontalView 
        ? widget.screenSize.height
        : 100.0 + 120.0 + 120.0 + 120.0;

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        children: [
          // Enhanced Header with gradient
          Card(
            elevation: 12,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.deepPurple.shade600,
                      Colors.deepPurple.shade400,
                      Colors.deepPurple.shade600,
                    ],
                  ),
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
          ).animate().slideY(begin: -0.5, duration: 600.ms, curve: Curves.elasticOut),
          
          const SizedBox(height: 8),
          
          // Enhanced Body with animations
          Expanded(
            child: Card(
              elevation: 12,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white,
                        Colors.deepPurple.shade50,
                      ],
                    ),
                  ),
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
            ).animate().scale(duration: 800.ms, curve: Curves.elasticOut),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderTable() {
    return Table(
      border: TableBorder.all(color: Colors.deepPurple.shade300, width: 1),
      columnWidths: const {
        0: FixedColumnWidth(100),
        1: FixedColumnWidth(120),
        2: FixedColumnWidth(120),
        3: FixedColumnWidth(120),
      },
      children: [
        TableRow(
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
        height: 70,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              topText,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 12,
                shadows: [
                  Shadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 2,
                    offset: const Offset(1, 1),
                  ),
                ],
              ),
              overflow: TextOverflow.ellipsis,
            ),
            if (bottomText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                bottomText,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 10,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      );

  Widget _buildBodyTable(Color lightGrey, Color darkGrey) {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade300, width: 1),
      columnWidths: const {
        0: FixedColumnWidth(100),
        1: FixedColumnWidth(120),
        2: FixedColumnWidth(120),
        3: FixedColumnWidth(120),
      },
      children: widget.financialData.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        bool isBottomRow = ['TOTAL', 'AVERAGE', 'PROJECTION'].contains(item.period);
        Color rowColor = isBottomRow ? darkGrey : (index % 2 == 0 ? lightGrey : Colors.white);
        TextStyle textStyle = GoogleFonts.poppins(
          color: isBottomRow ? Colors.white : Colors.black,
          fontWeight: isBottomRow ? FontWeight.bold : FontWeight.w500,
          fontSize: 10,
        );

        return TableRow(
          decoration: BoxDecoration(color: rowColor),
          children: [
            _bodyCell(item.period, textStyle, index),
            _bodyCell(item.credit, textStyle, index),
            _bodyCell(item.cash, textStyle, index),
            _bodyCell(item.total, textStyle, index),
          ],
        );
      }).toList(),
    );
  }

  Widget _bodyCell(String text, TextStyle style, int index) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      child: Text(
        text, 
        style: style, 
        overflow: TextOverflow.ellipsis,
      ),
    ).animate()
     .fadeIn(delay: (index * 100).ms, duration: 400.ms)
     .slideX(begin: 0.1, curve: Curves.easeOut);
  }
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