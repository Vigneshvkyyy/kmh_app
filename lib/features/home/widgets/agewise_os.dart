// ignore_for_file: unnecessary_null_comparison, unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print

import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../core/services/api_services.dart';
import 'dart:ui' as ui;



// ---------- UTILITY FUNCTIONS ----------
Map<String, dynamic> convertMapToStringKey(Map<dynamic, dynamic> dynamicMap) {
  final Map<String, dynamic> result = {};
  dynamicMap.forEach((key, value) {
    final String stringKey = key.toString();

    if (value is Map<dynamic, dynamic>) {
      result[stringKey] = convertMapToStringKey(value);
    } else if (value is List) {
      result[stringKey] = value.map((item) {
        if (item is Map<dynamic, dynamic>) {
          return convertMapToStringKey(item);
        }
        return item;
      }).toList();
    } else {
      result[stringKey] = value;
    }
  });
  return result;
}

List<dynamic> convertListToProperTypes(List<dynamic> list) {
  return list.map((item) {
    if (item is Map<dynamic, dynamic>) {
      return convertMapToStringKey(item);
    }
    return item;
  }).toList();
}

// Safe type conversion utilities
String safeString(dynamic value) {
  if (value == null) return '';
  if (value is String) return value;
  if (value is int) return value.toString();
  if (value is double) return value.toString();
  if (value is bool) return value.toString();
  return value.toString();
}

int safeInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is String) {
    try {
      return int.tryParse(value) ?? 0;
    } catch (e) {
      return 0;
    }
  }
  if (value is double) return value.toInt();
  return 0;
}

double safeDouble(dynamic value) {
  if (value == null) return 0.0;
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is String) {
    try {
      return double.tryParse(value) ?? 0.0;
    } catch (e) {
      return 0.0;
    }
  }
  return 0.0;
}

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
      companyType: safeString(json['CompanyType']),
      below30: safeDouble(json['Below30']),
      below60: safeDouble(json['Below60']),
      below90: safeDouble(json['Below90']),
      below120: safeDouble(json['Below120']),
      above120: safeDouble(json['Above120']),
      totalOs: safeDouble(json['TotalOs']),
      onAccount: safeDouble(json['OnAccount']),
      netOs: safeDouble(json['NetOs']),
    );
  }

  String formatCurrency(double value) {
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '', // Rupee symbol
      decimalDigits: 2, // Show two decimal places for currency
    );
    //final formatter = NumberFormat('#,##,###.##', 'en_IN');
    return formatter.format(value);
  }
}

// ---------- AGING ANALYSIS MODEL ----------
class AgingAnalysisData {
  final String rollNumber;
  final String companyName;
  final double outstandingAmount;
  final double contributionRatio;
  final int billCount;

  AgingAnalysisData({
    required this.rollNumber,
    required this.companyName,
    required this.outstandingAmount,
    required this.contributionRatio,
    required this.billCount,
  });

  factory AgingAnalysisData.fromJson(Map<String, dynamic> json) {
    return AgingAnalysisData(
      rollNumber: safeString(json['RowNumber'] ?? ''),
      companyName: safeString(json['TpaCorpName'] ?? ''),
      outstandingAmount: safeDouble(json['OutStandingAmount'] ?? 0),
      contributionRatio: safeDouble(json['ContributionRatio'] ?? 0),
      billCount: safeInt(json['BillCount'] ?? 0),
    );
  }

  @override
  String toString() {
    return 'AgingAnalysisData{companyName: $companyName, outstandingAmount: $outstandingAmount, contributionRatio: $contributionRatio, billCount: $billCount}';
  }
}

// ---------- API SERVICE ----------
class AgeWiseOsApiService {
  static Future<List<AgeWiseOsData>> getAgeWiseOsData(
    String locationCode,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId;
      dynamic firstId = prefs.get('firstId');

      if (firstId != null) {
        if (firstId is String) {
          userId = firstId;
        } else if (firstId is int) {
          userId = firstId.toString();
        } else {
          userId = safeString(firstId);
        }
      } else {
        userId = userData.isNotEmpty ? safeString(userData['LoginId']) : '';
      }

      String authToken = userData.isNotEmpty
          ? safeString(userData['UserAuthToken'])
          : '';

      Map<String, String> queryParams = {"locationid": locationCode};
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.ageWiseOS,
        queryParams: queryParams,
        headers: headers,
      );

      print("API Response: ${apiResponse.responce}");
      print("API Status Code: ${apiResponse.statusCode}");

      if (apiResponse.statusCode == 200) {
        dynamic responseData = apiResponse.responce;
        List<AgeWiseOsData> ageWiseData = [];

        if (responseData is List) {
          print("Response is a List, length: ${responseData.length}");

          if (responseData.isEmpty) {
            throw Exception('No data received from API');
          }

          final convertedList = convertListToProperTypes(responseData);

          for (var item in convertedList) {
            if (item is Map<String, dynamic>) {
              try {
                ageWiseData.add(AgeWiseOsData.fromJson(item));
              } catch (e) {
                print("Error parsing item: $e");
                continue;
              }
            } else {
              print("Unexpected item type: ${item.runtimeType}");
            }
          }
        } else if (responseData is Map<dynamic, dynamic>) {
          print("Response is a Map<dynamic, dynamic>");
          try {
            final convertedMap = convertMapToStringKey(responseData);
            ageWiseData.add(AgeWiseOsData.fromJson(convertedMap));
          } catch (e) {
            print("Error parsing map response: $e");
          }
        } else if (responseData is Map<String, dynamic>) {
          print("Response is a Map<String, dynamic>");
          try {
            ageWiseData.add(AgeWiseOsData.fromJson(responseData));
          } catch (e) {
            print("Error parsing map response: $e");
          }
        } else {
          print("Unexpected response type: ${responseData.runtimeType}");
          throw Exception(
            'Unexpected response type: ${responseData.runtimeType}',
          );
        }

        print("Successfully parsed data count: ${ageWiseData.length}");
        return ageWiseData;
      } else {
        final errorMessage = _handleApiError(
          apiResponse.statusCode,
          apiResponse.responce,
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      print("Error in getAgeWiseOsData: $e");
      rethrow;
    }
  }

  // UPDATED METHOD: Get Aging Analysis Data from real API with dynamic osPeriod
  static Future<List<AgingAnalysisData>> getAgingAnalysisData(
    String locationCode,
    String osPeriod, // Changed to accept dynamic osPeriod
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      String userId;
      dynamic firstId = prefs.get('firstId');

      if (firstId != null) {
        if (firstId is String) {
          userId = firstId;
        } else if (firstId is int) {
          userId = firstId.toString();
        } else {
          userId = safeString(firstId);
        }
      } else {
        userId = userData.isNotEmpty ? safeString(userData['LoginId']) : '';
      }

      String authToken = userData.isNotEmpty
          ? safeString(userData['UserAuthToken'])
          : '';

      Map<String, String> queryParams = {
        "osPeriod": osPeriod, // Now dynamic based on selection
        "maxRowCount": '5',
        "locationId": locationCode,
      };
      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.patientOutstanding,
        queryParams: queryParams,
        headers: headers,
      );

      print("Aging Analysis API Response: ${apiResponse.responce}");
      print("Aging Analysis API Status Code: ${apiResponse.statusCode}");
      print("Aging Analysis API Query Params: $queryParams");

      if (apiResponse.statusCode == 200) {
        return _parseAgingAnalysisResponse(apiResponse.responce);
      } else {
        final errorMessage = _handleApiError(
          apiResponse.statusCode,
          apiResponse.responce,
        );
        throw Exception(errorMessage);
      }
    } catch (e) {
      print("Error in getAgingAnalysisData: $e");
      rethrow;
    }
  }

  // UPDATED PARSING METHOD: Parse real API response for aging analysis
  static List<AgingAnalysisData> _parseAgingAnalysisResponse(dynamic response) {
    try {
      List<AgingAnalysisData> agingData = [];

      if (response is List) {
        print("Aging Analysis Response is a List, length: ${response.length}");

        if (response.isEmpty) {
          print("No aging analysis data received from API");
          return [];
        }

        final convertedList = convertListToProperTypes(response);

        for (var item in convertedList) {
          if (item is Map<String, dynamic>) {
            try {
              // Validate required fields
              if (item['TpaCorpName'] != null &&
                  item['OutStandingAmount'] != null &&
                  item['ContributionRatio'] != null) {
                final agingItem = AgingAnalysisData.fromJson(item);
                agingData.add(agingItem);
                print("Successfully parsed aging item: $agingItem");
              } else {
                print("Missing required fields in item: $item");
              }
            } catch (e) {
              print("Error parsing aging analysis item: $e");
              print("Problematic item: $item");
              continue;
            }
          } else {
            print(
              "Unexpected item type in aging analysis: ${item.runtimeType}",
            );
          }
        }
      } else if (response is Map) {
        print("Aging Analysis Response is a Map");
        try {
          final convertedMap = convertMapToStringKey(response);
          if (convertedMap['TpaCorpName'] != null &&
              convertedMap['OutStandingAmount'] != null) {
            final agingItem = AgingAnalysisData.fromJson(convertedMap);
            agingData.add(agingItem);
          }
        } catch (e) {
          print("Error parsing map response for aging analysis: $e");
        }
      } else {
        print(
          "Unexpected aging analysis response type: ${response.runtimeType}",
        );
      }

      print(
        "Successfully parsed aging analysis data count: ${agingData.length}",
      );

      // Sort by outstanding amount in descending order
      agingData.sort(
        (a, b) => b.outstandingAmount.compareTo(a.outstandingAmount),
      );

      return agingData;
    } catch (e) {
      print("Error in _parseAgingAnalysisResponse: $e");
      return [];
    }
  }

  static String _handleApiError(int statusCode, dynamic response) {
    switch (statusCode) {
      case 400:
        return 'Bad Request: Invalid parameters sent to server';
      case 401:
        return 'Unauthorized: User authentication failed';
      case 403:
        final responseBody = response.toString().toLowerCase();
        if (responseBody.contains('invalid application token') ||
            responseBody.contains('app token') ||
            responseBody.contains('application token')) {
          return 'APP_TOKEN_EXPIRED: Application token has expired';
        }
        return 'Forbidden: Access denied';
      case 404:
        return 'Not Found: Requested resource not found';
      case 500:
        return 'Internal Server Error: Please try again later';
      case 502:
        return 'Bad Gateway: Server is temporarily unavailable';
      case 503:
        return 'Service Unavailable: Server is under maintenance';
      default:
        return 'HTTP Error $statusCode: Failed to load data';
    }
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
          collapse();
        },
        child: Container(
          color: Colors.transparent,
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height,
          child: Stack(
            children: [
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
      onTap: () {},
      child: SizeTransition(
        sizeFactor: _expandAnimation,
        axisAlignment: -1.0,
        child: FadeTransition(
          opacity: _opacityAnimation,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.8 - 32,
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

// ---------- AGING BUCKET DATA CLASS ----------
class AgingBucketData {
  final String ageRange;
  final double corporateAmount;
  final double insuranceAmount;
  final double totalAmount;

  AgingBucketData({
    required this.ageRange,
    required this.corporateAmount,
    required this.insuranceAmount,
    required this.totalAmount,
  });

  double get total => corporateAmount + insuranceAmount;
}

// ---------- MARQUEE WIDGET FOR LONG TEXT ----------
class MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double velocity;

  const MarqueeText({
    super.key,
    required this.text,
    required this.style,
    this.velocity = 50.0,
  });

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: (widget.text.length * 0.1).toInt() + 2),
    );

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_controller)
      ..addListener(() {
        setState(() {});
      });

    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textWidth = _calculateTextWidth(widget.text, widget.style);
    final containerWidth = MediaQuery.of(context).size.width * 0.5;

    if (textWidth <= containerWidth) {
      return Text(
        widget.text,
        style: widget.style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return SizedBox(
      width: containerWidth,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -_animation.value * (textWidth - containerWidth + 20),
            child: Text(widget.text, style: widget.style, maxLines: 1),
          ),
        ],
      ),
    );
  }

 double _calculateTextWidth(String text, TextStyle style) {
  final textPainter = TextPainter(
    text: TextSpan(text: text, style: style),
    maxLines: 1,
    textDirection: ui.TextDirection.ltr, // Now valid
  )..layout(minWidth: 0, maxWidth: double.infinity);

  return textPainter.size.width;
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
  late Future<List<AgingAnalysisData>> _futureAgingAnalysisData;

  // Error handling states
  bool _isLoading = false;
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  String _apiResponse = '';
  Timer? _countdownTimer;
  int _countdown = 10;

  // Filter variables
  String selectedLocation = "Pallikaranai";

  // NEW: Selected aging period state
  String _selectedOsPeriod = '5'; // Default to 121+ days
  String _selectedAgeRange = '121 & Above'; // Default selection

  // NEW: Scroll controller for auto-scroll functionality
  final ScrollController _scrollController = ScrollController();

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Location mapping
  final Map<String, String> locationCodes = {
    "Pallikaranai": "300300",
    "Siruseri": "900900",
  };

  // Banner data
  AgeWiseOsData? _corporateData;
  AgeWiseOsData? _insuranceData;
  AgeWiseOsData? _totalData;

  // UPDATED: Color scheme matching DialysisPage
  final Color _primaryColor = Colors.deepPurple;
  final Color _accentColor = Colors.deepPurpleAccent;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Colors.black87;
  final Color _textSecondary = Colors.grey.shade700;
  final Color _textTertiary = Colors.grey.shade600;
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _headerTextColor = Colors.white;
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Colors.grey.shade50;
  final Color _summaryBackground = Colors.deepPurple.withOpacity(0.06);
  final Color _summaryText = Colors.deepPurple.shade800;
  final Color _clickableMonth = Colors.deepPurple;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _monthCellBg = Colors.deepPurple.withOpacity(0.08);

  // NEW: Improved colors for Top Outstanding Companies section
  final Color _topCompaniesHeaderBg = Colors.deepPurple.shade50;
  final Color _topCompaniesHeaderText = Colors.deepPurple.shade800;
  final Color _topCompaniesCardBg = Colors.white;
  final Color _topCompaniesBorder = Colors.grey.shade200;
  final Color _topCompaniesIndexBg = Colors.deepPurple;
  final Color _topCompaniesIndexText = Colors.white;
  final Color _topCompaniesTitle = Colors.black87;
  final Color _topCompaniesAmount = Colors.deepPurple.shade700;
  final Color _topCompaniesBillCount = Colors.blue.shade700;
  final Color _topCompaniesRatioBg = Colors.deepPurple.shade50;
  final Color _topCompaniesRatioText = Colors.deepPurple.shade800;

  // Pie chart colors
  final List<Color> _pieChartColors = [
    Colors.blue.shade600,
    Colors.green.shade600,
    Colors.orange.shade600,
    Colors.purple.shade600,
    Colors.red.shade600,
  ];

  // NEW: Mapping for age ranges to osPeriod values
  final Map<String, String> _ageRangeToOsPeriod = {
    '0 - 30': '1',
    '31 - 60': '2',
    '61 - 90': '3',
    '91 - 120': '4',
    '121 & Above': '5',
  };

  @override
  void initState() {
    super.initState();
    _initConnectivity();
    _loadAllData();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _scrollController.dispose(); // Dispose scroll controller
    super.dispose();
  }

  // NEW: Auto-scroll to bottom method
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  // -------------------- Connectivity Methods --------------------
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      print("Couldn't check connectivity status: $e");
    }
  }

  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    final previouslyConnected = _isConnected;

    final isConnected =
        results.isNotEmpty &&
        results.any((result) => result != ConnectivityResult.none);

    if (mounted) {
      setState(() {
        _isConnected = isConnected;
      });
    }

    if (!previouslyConnected && _isConnected && mounted) {
      setState(() {
        _apiResponse = '';
        _isLoading = true;
      });
      _loadAllData();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _isLoading = false;
      });
    }
  }

  // -------------------- Data Loading Methods --------------------
  void _loadAllData() {
    setState(() {
      _isLoading = true;
      _futureData = _fetchAgeWiseOsData();
      _futureAgingAnalysisData = _fetchAgingAnalysisData(_selectedOsPeriod);
    });
  }

  // NEW: Method to load aging analysis data with specific osPeriod and auto-scroll
  void _loadAgingAnalysisData(String osPeriod, String ageRange) {
    setState(() {
      _selectedOsPeriod = osPeriod;
      _selectedAgeRange = ageRange;
      _futureAgingAnalysisData = _fetchAgingAnalysisData(osPeriod);
    });

    // Auto-scroll to bottom after a short delay to ensure the data is loaded
    Future.delayed(const Duration(milliseconds: 300), () {
      _scrollToBottom();
    });
  }

  Future<List<AgeWiseOsData>> _fetchAgeWiseOsData() async {
    print(
      "Fetching AgeWiseOsData for location: ${locationCodes[selectedLocation]}",
    );
    try {
      final data = await AgeWiseOsApiService.getAgeWiseOsData(
        locationCodes[selectedLocation]!,
      );
      return data;
    } catch (e) {
      return _handleApiError(e);
    }
  }

  // UPDATED METHOD: Fetch Aging Analysis Data using real API with dynamic osPeriod
  Future<List<AgingAnalysisData>> _fetchAgingAnalysisData(
    String osPeriod,
  ) async {
    print(
      "Fetching AgingAnalysisData for location: ${locationCodes[selectedLocation]} with osPeriod: $osPeriod",
    );
    try {
      final data = await AgeWiseOsApiService.getAgingAnalysisData(
        locationCodes[selectedLocation]!,
        osPeriod, // Pass the dynamic osPeriod
      );
      return data;
    } catch (e) {
      print("Error in _fetchAgingAnalysisData: $e");
      // Return empty list on error instead of dummy data
      return [];
    }
  }

  List<AgeWiseOsData> _handleApiError(dynamic error) {
    final errorString = error.toString();

    // Check for app token expiration
    if (errorString.contains('APP_TOKEN_EXPIRED') ||
        errorString.toLowerCase().contains('invalid application token') ||
        errorString.toLowerCase().contains('app token') ||
        errorString.toLowerCase().contains('application token')) {
      if (mounted) {
        setState(() {
          _appTokenExpired = true;
          _isLoading = false;
          _apiResponse = 'Application token expired. Please update the app.';
        });
      }
    }
    // Check for user session expiration
    else if (errorString.contains('401') ||
        errorString.contains('Unauthorized') ||
        errorString.toLowerCase().contains('session') ||
        errorString.toLowerCase().contains('token expired')) {
      if (mounted) {
        setState(() {
          _sessionExpired = true;
          _isLoading = false;
          _apiResponse = 'Your session has ended. Please sign in again.';
          _countdown = 10;
        });
      }
      _startLogoutCountdown();
    }
    // Check for network connectivity issues
    else if (errorString.toLowerCase().contains('socket') ||
        errorString.toLowerCase().contains('connection') ||
        errorString.toLowerCase().contains('network')) {
      if (mounted) {
        setState(() {
          _isConnected = false;
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
      }
    }
    // Handle server errors
    else if (errorString.contains('500') ||
        errorString.contains('Internal Server Error')) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _apiResponse = 'Server error. Please try again later.';
        });
      }
    }
    // Handle other API errors
    else {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _apiResponse = 'Error: ${error.toString()}';
        });
      }
    }

    return [];
  }

  void _startLogoutCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 1) {
        if (mounted) {
          setState(() {
            _countdown--;
          });
        }
      } else {
        timer.cancel();
        _navigateToLogin();
      }
    });
  }

  void _navigateToLogin() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginPage()),
          (route) => false,
        );
      }
    } catch (e) {
      print("Error during logout: $e");
    }
  }

  void _refreshData() {
    _loadAllData();
  }

  // -------------------- UI Methods --------------------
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
                    Text(
                      'Filter Location',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedFancyDropdown(
                          key: locationDropdownKey,
                          selectedValue: tempSelectedLocation,
                          items: const ["Pallikaranai", "Siruseri"],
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
                            child: Text(
                              'Close',
                              style: GoogleFonts.poppins(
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
                              setState(() {
                                selectedLocation = tempSelectedLocation;
                              });
                              Navigator.of(context).pop();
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
                                child: Text(
                                  'Apply',
                                  style: GoogleFonts.poppins(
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

  // -------------------- UPDATED Pie Chart Section (Full Width) --------------------
  Widget _buildPieChartSection(AgeWiseOsData totalData) {
    // Create aging bucket data for pie chart
    List<AgingBucketData> agingBuckets = [
      AgingBucketData(
        ageRange: '0-30 Days',
        corporateAmount: _corporateData?.below30 ?? 0,
        insuranceAmount: _insuranceData?.below30 ?? 0,
        totalAmount: totalData.below30,
      ),
      AgingBucketData(
        ageRange: '31-60 Days',
        corporateAmount: _corporateData?.below60 ?? 0,
        insuranceAmount: _insuranceData?.below60 ?? 0,
        totalAmount: totalData.below60,
      ),
      AgingBucketData(
        ageRange: '61-90 Days',
        corporateAmount: _corporateData?.below90 ?? 0,
        insuranceAmount: _insuranceData?.below90 ?? 0,
        totalAmount: totalData.below90,
      ),
      AgingBucketData(
        ageRange: '91-120 Days',
        corporateAmount: _corporateData?.below120 ?? 0,
        insuranceAmount: _insuranceData?.below120 ?? 0,
        totalAmount: totalData.below120,
      ),
      AgingBucketData(
        ageRange: '121+ Days',
        corporateAmount: _corporateData?.above120 ?? 0,
        insuranceAmount: _insuranceData?.above120 ?? 0,
        totalAmount: totalData.above120,
      ),
    ];

    // Calculate total for percentages
    final double totalAmount = agingBuckets.fold(
      0,
      (sum, bucket) => sum + bucket.totalAmount,
    );

    return Container(
      width: double.infinity, // Full width
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'AgeWise OS Analysis - Amounts',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 30),
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Pie chart - Full width implementation
                SizedBox(
                  height: 200,
                  width: 200, // Fixed size but centered in full width container
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 70,
                      sections: agingBuckets.asMap().entries.map((entry) {
                        final index = entry.key;
                        final bucket = entry.value;
                        final percentage = totalAmount > 0
                            ? (bucket.totalAmount / totalAmount * 100)
                            : 0;

                        return PieChartSectionData(
                          color:
                              _pieChartColors[index % _pieChartColors.length],
                          value: bucket.totalAmount,
                          radius: 60,
                          title: '',
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

                // Center text
                Positioned(
                  bottom: 60,
                  child: Column(
                    children: [
                      Text(
                        'TOTAL OS',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _textSecondary,
                        ),
                      ),
                      Text(
                        '${_formatCompactCurrency(totalAmount)}',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          // Enhanced Legend - Full width
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: agingBuckets.asMap().entries.map((entry) {
              final index = entry.key;
              final bucket = entry.value;
              final percentage = totalAmount > 0
                  ? (bucket.totalAmount / totalAmount * 100)
                  : 0;

              return _buildLegendItem(
                _pieChartColors[index % _pieChartColors.length],
                bucket.ageRange,
                '${_formatCompactCurrency(bucket.totalAmount)}',
                '${percentage.toStringAsFixed(1)}%',
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(
    Color color,
    String title,
    String value,
    String percentage,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _textSecondary,
                ),
              ),
              Text(
                '$value ($percentage)',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // -------------------- UPDATED Aging Analysis Section with Improved Colors --------------------
  Widget _buildAgingAnalysisSection() {
    return FutureBuilder<List<AgingAnalysisData>>(
      future: _futureAgingAnalysisData,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildAgingAnalysisLoading();
        }

        if (snapshot.hasError) {
          print("Error in aging analysis future: ${snapshot.error}");
          return _buildAgingAnalysisError(snapshot.error.toString());
        }

        final agingData = snapshot.data ?? [];

        print("Aging analysis data received: ${agingData.length} items");
        for (var item in agingData) {
          print("Aging item: $item");
        }

        if (agingData.isEmpty) {
          return _buildAgingAnalysisEmpty();
        }

        return Container(
          width: double.infinity, // Full width
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: _topCompaniesCardBg,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with improved colors
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _topCompaniesHeaderBg,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                  border: Border(
                    bottom: BorderSide(color: _topCompaniesBorder),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Top Outstanding Companies',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: _topCompaniesHeaderText,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Period: $_selectedAgeRange',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: _textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _topCompaniesHeaderText,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${agingData.length}',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Companies List with improved colors and marquee text
              ...agingData.asMap().entries.map((entry) {
                final index = entry.key;
                final company = entry.value;
                final isLast = index == agingData.length - 1;

                return Container(
                  decoration: BoxDecoration(
                    border: isLast
                        ? null
                        : Border(
                            bottom: BorderSide(color: _topCompaniesBorder),
                          ),
                    color: index.isEven ? _rowEven : _rowOdd,
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _topCompaniesIndexBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          company.rollNumber,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: _topCompaniesIndexText,
                          ),
                        ),
                      ),
                    ),
                    title: MarqueeText(
                      text: company.companyName,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _topCompaniesTitle,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Outstanding: ',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: _textTertiary,
                                ),
                              ),
                              Text(
                                '${_formatCompactCurrency(company.outstandingAmount)}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                'Bill Count ',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: _textTertiary,
                                ),
                              ),
                              Text(
                                '      :${company.billCount}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    trailing: Container(
                      width: 50,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _topCompaniesRatioBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _topCompaniesRatioBg.withOpacity(0.5),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          // FIXED: Remove decimal point and show integer percentage
                          '${company.contributionRatio.toInt()}%',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _topCompaniesRatioText,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAgingAnalysisLoading() {
    return Container(
      width: double.infinity, // Full width
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _topCompaniesCardBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _topCompaniesHeaderBg,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Top Outstanding Companies',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _topCompaniesHeaderText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Period: $_selectedAgeRange',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _topCompaniesHeaderText,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '0',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(color: Colors.deepPurple),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgingAnalysisError(String error) {
    return Container(
      width: double.infinity, // Full width
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _topCompaniesCardBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Top Outstanding Companies',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.red,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Period: $_selectedAgeRange',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '0',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
                const SizedBox(height: 12),
                Text(
                  'Failed to load aging analysis data',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: _textTertiary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgingAnalysisEmpty() {
    return Container(
      width: double.infinity, // Full width
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _topCompaniesCardBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _topCompaniesHeaderBg,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Top Outstanding Companies',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _topCompaniesHeaderText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Period: $_selectedAgeRange',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _topCompaniesHeaderText,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '0',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.business_center, size: 48, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'No outstanding company data available',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'There are currently no outstanding amounts from companies',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatCompactCurrency(double value) {
    if (value >= 10000000) {
      return '${(value / 10000000).toStringAsFixed(1)}Cr';
    } else if (value >= 100000) {
      return '${(value / 100000).toStringAsFixed(1)}L';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    } else {
      return value.toStringAsFixed(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (_sessionExpired || _appTokenExpired) {
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: _surfaceColor,
        appBar: AppBar(
          backgroundColor: _backgroundColor,
          foregroundColor: _textPrimary,
          centerTitle: true,
          elevation: 0,
          title: Text(
            "Age Wise OS Report",
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.arrow_back, color: _primaryColor, size: 18),
            ),
            onPressed: _sessionExpired || _appTokenExpired
                ? null
                : () => Navigator.of(context).pop(),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _sessionExpired || _appTokenExpired
                      ? null
                      : () => _showFilterDialog(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 18,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: _appTokenExpired
            ? TokenExpiredScreen(
                message:
                    'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
                title: 'App Update Required',
              )
            : _sessionExpired
            ? _buildSessionExpiredUI()
            : !_isConnected
            ? _buildNoInternetUI()
            : FutureBuilder<List<AgeWiseOsData>>(
                future: _futureData,
                builder: (context, snapshot) {
                  // Show loading for both pie chart and table
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildLoadingUI();
                  }

                  if (snapshot.hasError || _apiResponse.isNotEmpty) {
                    return _buildErrorUI(snapshot);
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return _buildEmptyUI();
                  }

                  final data = snapshot.data!;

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

                  // Store data for pie chart
                  if (_corporateData == null ||
                      _insuranceData == null ||
                      _totalData == null) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() {
                          _corporateData = corporateData;
                          _insuranceData = insuranceData;
                          _totalData = totalData;
                        });
                      }
                    });
                  }

                  return _buildContentUI(
                    corporateData,
                    insuranceData,
                    totalData,
                  );
                },
              ),
      ),
    );
  }

  Widget _buildLoadingUI() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _backgroundColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.1),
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
                    fontWeight: FontWeight.w600,
                    color: _primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorUI(AsyncSnapshot<List<AgeWiseOsData>> snapshot) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _backgroundColor,
              borderRadius: BorderRadius.circular(12),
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
                  _apiResponse.isNotEmpty
                      ? _apiResponse
                      : 'Error: ${snapshot.error}',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.red),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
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
                    style: GoogleFonts.poppins(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyUI() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _backgroundColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline, size: 48, color: Colors.blue),
                const SizedBox(height: 16),
                Text(
                  'No data available',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: _textTertiary,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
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
                    style: GoogleFonts.poppins(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContentUI(
    AgeWiseOsData corporate,
    AgeWiseOsData insurance,
    AgeWiseOsData total,
  ) {
    return SingleChildScrollView(
      controller: _scrollController, // NEW: Added scroll controller
      child: Column(
        children: [
          // Header with Location
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _headerBackground,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  selectedLocation,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Age Wise OS',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // PIE CHART SECTION - NOW FULL WIDTH
          if (_totalData != null) _buildPieChartSection(_totalData!),

          const SizedBox(height: 16),

          // TABLE SECTION
          _buildTableWithBlueContainer(corporate, insurance, total),

          const SizedBox(height: 16),

          // AGING ANALYSIS SECTION WITH REAL API DATA
          _buildAgingAnalysisSection(),

          // NEW: Extra padding at the bottom to ensure content is fully visible
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ---------- UPDATED TABLE BUILDING METHODS ----------
  Widget _buildTableWithBlueContainer(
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

    final double screenWidth = MediaQuery.of(context).size.width;
    final double ageColumnWidth = screenWidth * 0.35;
    final double dataColumnWidth = 100.0;
    final double headerRowHeight = 52.0;
    final double dataRowHeight = 52.0;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AGE COLUMN - NOW WITH BUTTON-STYLE SELECTABLE ROWS (TICK ICON REMOVED)
          Container(
            width: ageColumnWidth,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: _borderColor, width: 1)),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                bottomLeft: Radius.circular(12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header for Age column
                Container(
                  width: ageColumnWidth,
                  height: headerRowHeight,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: _tableHeaderBg,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                    ),
                    border: Border.all(color: _borderColor),
                  ),
                  child: const Align(
                    alignment: Alignment.center,
                    child: Text(
                      'Aging',
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
                // Age rows - NOW BUTTON-STYLE SELECTABLE (TICK ICON REMOVED)
                ...rows.asMap().entries.map((entry) {
                  final index = entry.key;
                  final row = entry.value;
                  final isLastRow = index == rows.length - 1;
                  final isSelectable =
                      index <
                      5; // Only first 5 rows are selectable (0-30 to 121 & Above)
                  final isSelected = _selectedAgeRange == row[0];
                  final bool isEvenRow = index % 2 == 0;
                  final backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                  return GestureDetector(
                    onTap: isSelectable
                        ? () {
                            // Handle selection of age range
                            final ageRange = row[0] as String;
                            final osPeriod = _ageRangeToOsPeriod[ageRange];
                            if (osPeriod != null) {
                              _loadAgingAnalysisData(osPeriod, ageRange);
                            }
                          }
                        : null,
                    child: Container(
                      width: ageColumnWidth,
                      height: dataRowHeight,
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: isLastRow
                              ? BorderSide.none
                              : BorderSide(color: _borderColor),
                          right: BorderSide(color: _borderColor),
                        ),
                        color: isSelected && isSelectable
                            ? _primaryColor.withOpacity(0.15) // Selected state
                            : (row[0] == 'Net OS'
                                  ? _summaryBackground
                                  : (row[0] == 'GT' || row[0] == 'On Account'
                                        ? _tableHeaderBg
                                        : backgroundColor)),
                        borderRadius: isLastRow
                            ? const BorderRadius.only(
                                bottomLeft: Radius.circular(12),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: isSelectable
                                  ? Alignment.centerLeft
                                  : Alignment.center,
                              child: !isSelectable
                                  ? Text(
                                      row[0] as String,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontWeight: row[0] == 'Net OS'
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        fontSize: 10,
                                        color: row[0] == 'Net OS'
                                            ? _summaryText
                                            : _textPrimary,
                                      ),
                                      overflow: TextOverflow.visible,
                                    )
                                  : Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6,
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _monthCellBg
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: isSelected
                                              ? _primaryColor
                                              : _primaryColor.withOpacity(0.2),
                                          width: isSelected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Text(
                                        row[0] as String,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 10,
                                          color: isSelected
                                              ? _clickableMonth
                                              : _textPrimary,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          // TICK ICON REMOVED FROM HERE - Only showing deep purple color for selection
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          // SCROLLABLE DATA COLUMNS
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: dataColumnWidth * 3,
                child: Column(
                  children: [
                    // Header Row
                    Container(
                      height: headerRowHeight,
                      decoration: BoxDecoration(
                        color: _tableHeaderBg,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(12),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildHeaderCell(
                            'Corporate',
                            width: dataColumnWidth,
                            height: headerRowHeight,
                          ),
                          _buildHeaderCell(
                            'Insurance',
                            width: dataColumnWidth,
                            height: headerRowHeight,
                          ),
                          _buildHeaderCell(
                            'Total',
                            width: dataColumnWidth,
                            height: headerRowHeight,
                            isLastColumn: true,
                          ),
                        ],
                      ),
                    ),
                    // Data Rows
                    ...rows.asMap().entries.map((entry) {
                      final index = entry.key;
                      final row = entry.value;
                      final isLastRow = index == rows.length - 1;
                      final bool isEvenRow = index % 2 == 0;
                      final backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                      return Container(
                        height: dataRowHeight,
                        decoration: BoxDecoration(
                          color: row[0] == 'Net OS'
                              ? _summaryBackground
                              : (row[0] == 'GT' || row[0] == 'On Account'
                                    ? _tableHeaderBg
                                    : backgroundColor),
                          borderRadius: isLastRow
                              ? const BorderRadius.only(
                                  bottomRight: Radius.circular(12),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            _buildDataCell(
                              corporate.formatCurrency(row[1] as double),
                              width: dataColumnWidth,
                              height: dataRowHeight,
                              isBold: row[0] == 'Net OS',
                            ),
                            _buildDataCell(
                              insurance.formatCurrency(row[2] as double),
                              width: dataColumnWidth,
                              height: dataRowHeight,
                              isBold: row[0] == 'Net OS',
                            ),
                            _buildDataCell(
                              total.formatCurrency(row[3] as double),
                              width: dataColumnWidth,
                              height: dataRowHeight,
                              isBold: row[0] == 'Net OS',
                              isLastColumn: true,
                              isLastRow: isLastRow,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- CELL WIDGETS ----------
  Widget _buildHeaderCell(
    String text, {
    double width = 100,
    double height = 50,
    bool isLastColumn = false,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        border: Border(
          right: isLastColumn
              ? BorderSide.none
              : BorderSide(color: _borderColor),
          bottom: BorderSide(color: _borderColor),
        ),
      ),
      child: Align(
        alignment: Alignment.center,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            color: _textPrimary,
            fontSize: 11,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildDataCell(
    String text, {
    double width = 100,
    double height = 45,
    bool isBold = false,
    bool isLastColumn = false,
    bool isLastRow = false,
  }) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        border: Border(
          right: isLastColumn
              ? BorderSide.none
              : BorderSide(color: _borderColor),
          bottom: isLastRow
              ? BorderSide.none
              : BorderSide(color: _borderColor, width: 0.5),
        ),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          text.isEmpty ? '0' : text,
          textAlign: TextAlign.right,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: isBold ? _summaryText : _textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  // ---------- ERROR UI WIDGETS ----------
  Widget _buildSessionExpiredUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildReLoginImage(),
            const SizedBox(height: 12),
            Text(
              "Your session has ended. Please sign in again to continue using the app.",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 20),
            RichText(
              text: TextSpan(
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
                children: [
                  const TextSpan(
                    text: "Automatically redirecting to login page in ",
                  ),
                  TextSpan(
                    text: "$_countdown seconds..",
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoInternetUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildNoInternetImage(),
            const SizedBox(height: 12),
            Text(
              "No internet connection",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Please check your connection and try again",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _refreshData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 2,
              ),
              child: Text(
                "Retry",
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg"),
    );
  }

  Widget _buildNoInternetImage() {
    return Center(
      child: SizedBox(
        child: Image.asset(
          "assets/images/no-internet.jpg",
          height: 200,
          width: 200,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
