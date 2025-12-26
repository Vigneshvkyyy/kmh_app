// ignore_for_file: unnecessary_null_comparison, unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_string_interpolations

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
import 'package:kmh_my_app/core/services/api_services.dart';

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
  final double unknown; // Added Unknown field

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
    required this.unknown, // Added Unknown field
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
      unknown: safeDouble(
        json['Unknown'] ?? 0,
      ), // Added Unknown field with default 0
    );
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

  static Future<List<AgingAnalysisData>> getAgingAnalysisData(
    String locationCode,
    String osPeriod,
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
        "osPeriod": osPeriod,
        "maxRowCount": "63",
        "locationId": locationCode,
      };

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };
      print("666666666666666666666666666666666666${headers}");

      print("Aging Analysis API Headers: $headers");
      print("Aging Analysis API Query Params: $queryParams");

      final apiResponse = await ApiService().get(
        ApiEndpoints.patientOutstanding,
        queryParams: queryParams,
        headers: headers,
      );

      print("Aging Analysis API Response1: ${apiResponse.responce}");
      print("Aging Analysis API Status Code1: ${apiResponse.statusCode}");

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
              // Check for required fields in the new API format
              if (item.containsKey('TpaCorpName') ||
                  item.containsKey('CompanyName') ||
                  item.containsKey('OutStandingAmount') ||
                  item.containsKey('TotalOutstanding')) {
                final companyName = safeString(
                  item['TpaCorpName'] ?? item['CompanyName'] ?? 'Unknown',
                );

                final outstandingAmount = safeDouble(
                  item['OutStandingAmount'] ?? item['TotalOutstanding'] ?? 0,
                );

                final contributionRatio = safeDouble(
                  item['ContributionRatio'] ?? item['Contribution'] ?? 0,
                );

                final billCount = safeInt(
                  item['BillCount'] ?? item['TotalBills'] ?? 0,
                );

                final rollNumber = safeString(
                  item['RowNumber'] ?? item['RollNumber'] ?? '',
                );

                final agingItem = AgingAnalysisData(
                  rollNumber: rollNumber,
                  companyName: companyName,
                  outstandingAmount: outstandingAmount,
                  contributionRatio: contributionRatio,
                  billCount: billCount,
                );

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
          if (convertedMap.containsKey('TpaCorpName') ||
              convertedMap.containsKey('OutStandingAmount')) {
            final companyName = safeString(
              convertedMap['TpaCorpName'] ??
                  convertedMap['CompanyName'] ??
                  'Unknown',
            );

            final outstandingAmount = safeDouble(
              convertedMap['OutStandingAmount'] ??
                  convertedMap['TotalOutstanding'] ??
                  0,
            );

            final contributionRatio = safeDouble(
              convertedMap['ContributionRatio'] ??
                  convertedMap['Contribution'] ??
                  0,
            );

            final billCount = safeInt(
              convertedMap['BillCount'] ?? convertedMap['TotalBills'] ?? 0,
            );

            final rollNumber = safeString(
              convertedMap['RowNumber'] ?? convertedMap['RollNumber'] ?? '',
            );

            final agingItem = AgingAnalysisData(
              rollNumber: rollNumber,
              companyName: companyName,
              outstandingAmount: outstandingAmount,
              contributionRatio: contributionRatio,
              billCount: billCount,
            );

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

// ---------- ANIMATED DROPDOWN ----------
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

// ---------- IMPROVED DROPDOWN (From AdmissionsDischargePage) ----------
class ImprovedDropdown extends StatefulWidget {
  final String? selectedValue;
  final List<String> items;
  final Function(String) onChanged;
  final List<GlobalKey<ImprovedDropdownState>> otherDropdownKeys;

  const ImprovedDropdown({
    Key? key,
    required this.selectedValue,
    required this.items,
    required this.onChanged,
    required this.otherDropdownKeys,
  }) : super(key: key);

  @override
  ImprovedDropdownState createState() => ImprovedDropdownState();
}

class ImprovedDropdownState extends State<ImprovedDropdown> {
  bool _isExpanded = false;
  OverlayEntry? _overlayEntry;
  final GlobalKey _buttonKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Add this dropdown to the list of other dropdowns
    widget.otherDropdownKeys.add(GlobalKey<ImprovedDropdownState>());
  }

  @override
  void dispose() {
    _removeOverlay();
    _scrollController.dispose();
    widget.otherDropdownKeys.removeWhere((key) => key == widget.key);
    super.dispose();
  }

  void _toggleDropdown() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _showOverlay();
        // Close all other dropdowns
        for (var key in widget.otherDropdownKeys) {
          if (key.currentState != null && key != widget.key) {
            key.currentState!._closeDropdown();
          }
        }
      } else {
        _removeOverlay();
      }
    });
  }

  void _closeDropdown() {
    if (_isExpanded) {
      setState(() {
        _isExpanded = false;
        _removeOverlay();
      });
    }
  }

  void _showOverlay() {
    final renderBox =
        _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    _overlayEntry = OverlayEntry(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _closeDropdown,
        child: Stack(
          children: [
            Positioned(
              left: offset.dx,
              top: offset.dy + size.height + 4,
              width: size.width,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    interactive: true,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: widget.items.map((item) {
                          final isSelected = item == widget.selectedValue;
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                widget.onChanged(item);
                                _closeDropdown();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.deepPurple.withOpacity(0.1)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item,
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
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
            ),
          ],
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggleDropdown,
      child: Container(
        key: _buttonKey,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _isExpanded ? Colors.deepPurple : Colors.grey.shade300,
            width: _isExpanded ? 1.5 : 1,
          ),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.selectedValue ?? 'Select...',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: widget.selectedValue != null
                      ? Colors.black
                      : Colors.grey.shade600,
                ),
              ),
            ),
            AnimatedRotation(
              duration: const Duration(milliseconds: 200),
              turns: _isExpanded ? 0.5 : 0,
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: _isExpanded ? Colors.deepPurple : Colors.grey.shade600,
              ),
            ),
          ],
        ),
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

// ---------- SIMPLE MARQUEE TEXT WIDGET ----------
class MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final double scrollSpeed;

  const MarqueeText({
    super.key,
    required this.text,
    required this.style,
    this.scrollSpeed = 30.0,
  });

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  late ScrollController _scrollController;
  Timer? _scrollTimer;
  bool _needsScrolling = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();

    // Start scrolling after widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startScrolling();
    });
  }

  void _startScrolling() {
    if (!mounted) return;

    // Only scroll if text is long (more than 25 characters)
    // You can adjust this number based on your needs
    if (widget.text.length < 25) {
      _needsScrolling = false;
      return;
    }

    _needsScrolling = true;

    const Duration interval = Duration(milliseconds: 50);
    const double scrollAmount = 2.0;

    _scrollTimer = Timer.periodic(interval, (timer) {
      if (!mounted || !_scrollController.hasClients) {
        timer.cancel();
        return;
      }

      try {
        final maxScroll = _scrollController.position.maxScrollExtent;
        final currentPosition = _scrollController.position.pixels;

        if (currentPosition >= maxScroll) {
          // Reset to start after a brief pause (2 seconds)
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted && _scrollController.hasClients) {
              _scrollController.jumpTo(0);
            }
          });
        } else {
          // Scroll forward
          _scrollController.position.moveTo(currentPosition + scrollAmount);
        }
      } catch (e) {
        // If there's an error, cancel the timer
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _scrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_needsScrolling) {
      // For short text, just show it normally
      return Container(
        height: widget.style.fontSize! * 1.5,
        child: Text(
          widget.text,
          style: widget.style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    // For long text, show marquee effect
    return Container(
      height: widget.style.fontSize! * 1.5,
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            Text(widget.text, style: widget.style, maxLines: 1),
            // Add duplicate text for seamless scrolling effect
            Padding(
              padding: const EdgeInsets.only(left: 100.0),
              child: Text(widget.text, style: widget.style),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- MAIN WIDGET ----------
class AgeWiseOsTable extends StatefulWidget {
  const AgeWiseOsTable({super.key});

  @override
  _AgeWiseOsTableState createState() => _AgeWiseOsTableState();
}

class _AgeWiseOsTableState extends State<AgeWiseOsTable>
    with SingleTickerProviderStateMixin {
  // Data futures
  Future<List<AgeWiseOsData>>? _futureData;
  Future<List<AgingAnalysisData>>? _futureAgingAnalysisData;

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

  // Selected aging period state
  String _selectedOsPeriod = '5';
  String _selectedAgeRange = '121 & Above';

  // Scroll controller for main content
  final ScrollController _mainScrollController = ScrollController();
  // Scroll controller for aging analysis section
  final ScrollController _agingAnalysisScrollController = ScrollController();

  // Pagination for top companies section
  bool _showAllCompanies = false;
  int _visibleCompaniesCount = 5; // Default show 5 companies
  final int _maxDefaultCompanies = 5;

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

  // IMPROVED Color scheme - Use deep purple minimally
  final Color _primaryColor = Color(0xFF4A6FA5); // Soft blue as primary
  final Color _primaryLight = Color(0xFF6B8CBC);
  final Color _backgroundColor = Color(0xFFF8F9FA);
  final Color _surfaceColor = Colors.white;
  final Color _textPrimary = Color(0xFF2C3E50);
  final Color _textSecondary = Color(0xFF546E7A);
  final Color _textTertiary = Color(0xFF78909C);
  final Color _borderColor = Color(0xFFE0E0E0);
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Color(0xFFF5F7FA);
  final Color _summaryBackground = Color(0xFFE8F5E9);
  final Color _summaryText = Color(0xFF2E7D32);
  final Color _tableHeaderBg = Color(0xFFF1F5F9);
  final Color _monthCellBg = Color(0xFFE3F2FD);
  final Color _selectedColor = Color(0xFF1976D2);

  // Use deep purple only for specific elements
  final Color _deepPurpleAccent = Colors.deepPurple;
  final Color _deepPurpleLight = Colors.deepPurple.shade100;

  // Enhanced colors for Top Outstanding Companies section
  final Color _topCompaniesHeaderBg = Color(0xFFF1F5F9);
  final Color _topCompaniesHeaderText = Color(0xFF2C3E50);
  final Color _topCompaniesCardBg = Colors.white;
  final Color _topCompaniesBorder = Color(0xFFE8EAED);
  final Color _topCompaniesIndexBg = Color(0xFF4A6FA5);
  final Color _topCompaniesIndexText = Colors.white;
  final Color _topCompaniesAmount = Color(0xFF2E7D32);
  final Color _topCompaniesBillCount = Color(0xFF0288D1);
  final Color _topCompaniesRatioBg = Color(0xFFE3F2FD);
  final Color _topCompaniesRatioText = Color(0xFF1565C0);

  // Pie chart colors - UPDATED: Match first page colors
  final List<Color> _pieChartColors = [
    Color(0xFF6CA0DC), // Cash Color from first page
    Color(0xFFF08080), // Credit Color from first page
    Colors.green.shade600, // Vacant Color from first page
    Colors.deepPurple, // Physician Color from first page
    Color(0xFFD32F2F),
    Color(0xFF607D8B),
  ];

  // Mapping for age ranges to osPeriod values
  final Map<String, String> _ageRangeToOsPeriod = {
    'Unknown': '0', // Added Unknown
    '0 - 30': '1',
    '31 - 60': '2',
    '61 - 90': '3',
    '91 - 120': '4',
    '121 & Above': '5',
  };

  // Key Statistics variables
  double _totalOutstanding = 0.0;
  double _corporateOutstanding = 0.0;
  double _insuranceOutstanding = 0.0;
  double _onAccountAmount = 0.0;
  double _netOsAmount = 0.0;
  int _totalCompanies = 0;
  int _totalBills = 0;

  // Pie chart age bucket data
  List<AgingBucketData> _agingBuckets = [];

  // Auto-scroll tracking
  final GlobalKey _agingAnalysisSectionKey = GlobalKey();
  bool _shouldAutoScroll = false;

  // ============ ADDED FROM FIRST PAGE: ANIMATION CONTROLLERS ============
  late AnimationController _animationController;
  late Animation<double> _animation;
  int? _touchedIndex; // Track which section is selected/touched

  @override
  void initState() {
    super.initState();

    // ============ ADDED FROM FIRST PAGE: Initialize animation controller ============
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOutBack,
    );

    _initConnectivity();
    _loadAllData();

    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _mainScrollController.dispose();
    _agingAnalysisScrollController.dispose();
    _animationController.dispose(); // ADDED: Dispose animation controller
    super.dispose();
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
    print("Loading data for location: $selectedLocation");
    print("Location code: ${locationCodes[selectedLocation]}");

    setState(() {
      _corporateData = null;
      _insuranceData = null;
      _totalData = null;
      _isLoading = true;
      _totalOutstanding = 0.0;
      _corporateOutstanding = 0.0;
      _insuranceOutstanding = 0.0;
      _onAccountAmount = 0.0;
      _netOsAmount = 0.0;
      _totalCompanies = 0;
      _totalBills = 0;
      _agingBuckets = [];
      _showAllCompanies = false;
      _visibleCompaniesCount = _maxDefaultCompanies;

      // Load both data sources for the selected location
      _futureData = _fetchAgeWiseOsData();
      _futureAgingAnalysisData = _fetchAgingAnalysisData(_selectedOsPeriod);
    });
  }

  void _loadAgingAnalysisData(String osPeriod, String ageRange) {
    setState(() {
      _selectedOsPeriod = osPeriod;
      _selectedAgeRange = ageRange;
      _shouldAutoScroll = true; // Set flag for auto-scroll
      _futureAgingAnalysisData = _fetchAgingAnalysisData(osPeriod);
    });

    // Auto-scroll to bottom after data loads
    Future.delayed(const Duration(milliseconds: 300), () {
      _executeAutoScroll();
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

  Future<List<AgingAnalysisData>> _fetchAgingAnalysisData(
    String osPeriod,
  ) async {
    print(
      "Fetching AgingAnalysisData with osPeriod: $osPeriod for location: ${locationCodes[selectedLocation]}",
    );
    try {
      final data = await AgeWiseOsApiService.getAgingAnalysisData(
        locationCodes[selectedLocation]!,
        osPeriod,
      );
      return data;
    } catch (e) {
      print("Error in _fetchAgingAnalysisData: $e");
      return [];
    }
  }

  List<AgeWiseOsData> _handleApiError(dynamic error) {
    final errorString = error.toString();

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
    } else if (errorString.contains('401') ||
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
    } else if (errorString.toLowerCase().contains('socket') ||
        errorString.toLowerCase().contains('connection') ||
        errorString.toLowerCase().contains('network')) {
      if (mounted) {
        setState(() {
          _isConnected = false;
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
      }
    } else if (errorString.contains('500') ||
        errorString.contains('Internal Server Error')) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _apiResponse = 'Server error. Please try again later.';
        });
      }
    } else {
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

  // -------------------- Calculate Key Statistics --------------------
  void _calculateKeyStatistics(
    AgeWiseOsData corporate,
    AgeWiseOsData insurance,
    AgeWiseOsData total,
  ) {
    _totalOutstanding = total.totalOs;
    _corporateOutstanding = corporate.totalOs;
    _insuranceOutstanding = insurance.totalOs;
    _onAccountAmount = total.onAccount;
    _netOsAmount = total.netOs;

    // Calculate aging buckets for pie chart bottom data (including Unknown)
    _agingBuckets = [
      AgingBucketData(
        ageRange: '0-30 Days',
        corporateAmount: corporate.below30,
        insuranceAmount: insurance.below30,
        totalAmount: total.below30,
      ),
      AgingBucketData(
        ageRange: '31-60 Days',
        corporateAmount: corporate.below60,
        insuranceAmount: insurance.below60,
        totalAmount: total.below60,
      ),
      AgingBucketData(
        ageRange: '61-90 Days',
        corporateAmount: corporate.below90,
        insuranceAmount: insurance.below90,
        totalAmount: total.below90,
      ),
      AgingBucketData(
        ageRange: '91-120 Days',
        corporateAmount: corporate.below120,
        insuranceAmount: insurance.below120,
        totalAmount: total.below120,
      ),
      AgingBucketData(
        ageRange: '121+ Days',
        corporateAmount: corporate.above120,
        insuranceAmount: insurance.above120,
        totalAmount: total.above120,
      ),
    ];

    // ADDED: Start animation when data is loaded
    _animationController.reset();
    _animationController.forward();
  }

  void _updateAgingAnalysisStats(List<AgingAnalysisData> agingData) {
    _totalCompanies = agingData.length;
    _totalBills = agingData.fold(0, (sum, item) => sum + item.billCount);
  }

  // -------------------- Fixed Auto-Scroll Logic --------------------
  void _executeAutoScroll() {
    if (!_shouldAutoScroll) return;

    // Reset the flag first
    _shouldAutoScroll = false;

    // Wait for the build to complete and then scroll to bottom
    Future.delayed(Duration(milliseconds: 300), () {
      if (!mounted) return;

      // Get the current scroll position
      final currentPosition = _mainScrollController.position.pixels;
      final maxScroll = _mainScrollController.position.maxScrollExtent;

      // Scroll to the very bottom of the page
      _mainScrollController.animateTo(
        maxScroll,
        duration: Duration(milliseconds: 800),
        curve: Curves.easeInOut,
      );
    });
  }

  // -------------------- Pagination Logic --------------------
  void _toggleShowAllCompanies() {
    setState(() {
      _showAllCompanies = !_showAllCompanies;
    });

    // Scroll to bottom when showing all companies, scroll to top when showing less
    Future.delayed(Duration(milliseconds: 100), () {
      if (_agingAnalysisScrollController.hasClients) {
        if (_showAllCompanies) {
          _agingAnalysisScrollController.animateTo(
            _agingAnalysisScrollController.position.maxScrollExtent,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        } else {
          _agingAnalysisScrollController.animateTo(
            0,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      }
    });
  }

  // -------------------- UI Methods --------------------
  void _showFilterDialog(BuildContext context) {
    String tempSelectedLocation = selectedLocation;

    // Create a list of dropdown keys
    List<GlobalKey<ImprovedDropdownState>> dropdownKeys = [
      GlobalKey<ImprovedDropdownState>(),
    ];

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding: EdgeInsets.symmetric(
              horizontal: MediaQuery.of(context).size.width * 0.05,
              vertical: MediaQuery.of(context).size.height * 0.05,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.3,
                minHeight: 200,
                minWidth: MediaQuery.of(context).size.width * 0.9,
                maxWidth: MediaQuery.of(context).size.width * 0.9,
              ),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Filter Header with Icon
                      Row(
                        children: [
                          Icon(
                            Icons.filter_alt,
                            color: _deepPurpleAccent,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Filter Options',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: _textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Location Selection
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Location',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ImprovedDropdown(
                            key: dropdownKeys[0],
                            selectedValue: tempSelectedLocation,
                            items: locationCodes.keys.toList(),
                            onChanged: (value) =>
                                setState(() => tempSelectedLocation = value),
                            otherDropdownKeys: dropdownKeys,
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _deepPurpleAccent,
                                side: BorderSide(
                                  color: _deepPurpleAccent.withOpacity(0.5),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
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
                          const SizedBox(width: 12),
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
                                backgroundColor: _deepPurpleAccent,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                elevation: 3,
                              ),
                              child: Text(
                                'Apply',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // -------------------- UPDATED Pie Chart Section with Animation --------------------
  Widget _buildPieChartSection(AgeWiseOsData totalData) {
    final double totalAmount = _agingBuckets.fold(
      0,
      (sum, bucket) => sum + bucket.totalAmount,
    );

    // Prepare pie chart sections with animation (FROM FIRST PAGE)
    final List<PieChartSectionData> pieChartSections = _agingBuckets
        .asMap()
        .entries
        .map((entry) {
          final index = entry.key;
          final bucket = entry.value;
          final percentage = totalAmount > 0
              ? (bucket.totalAmount / totalAmount * 100)
              : 0;

          return PieChartSectionData(
            color: _pieChartColors[index % _pieChartColors.length],
            value: bucket.totalAmount > 0 ? bucket.totalAmount : 0.1,
            radius: _touchedIndex == index ? 85.0 : 62.0, // Animated radius
            title: '',
            titleStyle: GoogleFonts.poppins(
              fontSize: _touchedIndex == index ? 16 : 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
            titlePositionPercentageOffset: 0.6,
            borderSide: _touchedIndex == index
                ? const BorderSide(color: Colors.white, width: 3)
                : BorderSide.none,
            showTitle: _touchedIndex == index,
            badgeWidget: _touchedIndex != index
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          '${percentage.toStringAsFixed(0)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color:
                                _pieChartColors[index % _pieChartColors.length],
                          ),
                        ),
                      ),
                    ],
                  )
                : null,
            badgePositionPercentageOffset: 0.95,
          );
        })
        .toList();

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 15,
                spreadRadius: 1,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: _borderColor, width: 1),
          ),
          padding: const EdgeInsets.fromLTRB(24, 45, 24, 24),
          margin: EdgeInsets.all(16),
          child: Column(
            children: [
              // Pie Chart - Animated (FROM FIRST PAGE)
              AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: 0.95 + (_animation.value * 0.05),
                    child: Opacity(
                      opacity: _animation.value.clamp(0.0, 1.0),
                      child: SizedBox(
                        height: 240,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              height: 200,
                              width: 200,
                              child: totalAmount > 0
                                  ? PieChart(
                                      PieChartData(
                                        sectionsSpace: 2,
                                        centerSpaceRadius: 75,
                                        sections: pieChartSections,
                                        pieTouchData: PieTouchData(
                                          touchCallback:
                                              (
                                                FlTouchEvent event,
                                                pieTouchResponse,
                                              ) {
                                                setState(() {
                                                  if (!event
                                                          .isInterestedForInteractions ||
                                                      pieTouchResponse ==
                                                          null ||
                                                      pieTouchResponse
                                                              .touchedSection ==
                                                          null) {
                                                    _touchedIndex = null;
                                                    return;
                                                  }
                                                  _touchedIndex =
                                                      pieTouchResponse
                                                          .touchedSection!
                                                          .touchedSectionIndex;
                                                });
                                              },
                                        ),
                                      ),
                                    )
                                  : Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.pie_chart_outline,
                                            size: 60,
                                            color: _textTertiary.withOpacity(
                                              0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'No Data',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: _textTertiary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                            Positioned(
                              bottom: 70,
                              child: Column(
                                children: [
                                  Text(
                                    'TOTAL OS',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _textSecondary,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatCompactCurrency(totalAmount),
                                    style: GoogleFonts.poppins(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: _deepPurpleAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 40),
              // Pie Chart Bottom Data - Age Bucket Details (with enhanced touch feedback)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _deepPurpleLight.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _deepPurpleLight, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.timeline,
                          color: _deepPurpleAccent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Age Bucket Details',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _deepPurpleAccent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._agingBuckets.asMap().entries.map((entry) {
                      final index = entry.key;
                      final bucket = entry.value;
                      final percentage = totalAmount > 0
                          ? (bucket.totalAmount / totalAmount * 100)
                          : 0;
                      final isTouched = _touchedIndex == index;

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (_touchedIndex == index) {
                              _touchedIndex = null;
                            } else {
                              _touchedIndex = index;
                            }
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isTouched
                                ? _pieChartColors[index %
                                          _pieChartColors.length]
                                      .withOpacity(0.1)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isTouched
                                  ? _pieChartColors[index %
                                        _pieChartColors.length]
                                  : Colors.transparent,
                              width: isTouched ? 2 : 0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color:
                                      _pieChartColors[index %
                                          _pieChartColors.length],
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isTouched
                                        ? Colors.white
                                        : Colors.transparent,
                                    width: isTouched ? 2 : 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  bucket.ageRange,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: isTouched
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isTouched
                                        ? _pieChartColors[index %
                                              _pieChartColors.length]
                                        : _textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                _formatNumberWithoutDecimal(bucket.totalAmount),
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: isTouched
                                      ? FontWeight.w900
                                      : FontWeight.w700,
                                  color: isTouched
                                      ? _pieChartColors[index %
                                            _pieChartColors.length]
                                      : _textPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isTouched
                                      ? Colors.white
                                      : _deepPurpleLight.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: isTouched
                                        ? _pieChartColors[index %
                                              _pieChartColors.length]
                                        : Colors.transparent,
                                    width: isTouched ? 1 : 0,
                                  ),
                                  boxShadow: isTouched
                                      ? [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.1,
                                            ),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : [],
                                ),
                                child: Text(
                                  '${percentage.toStringAsFixed(1)}%',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: isTouched
                                        ? FontWeight.w900
                                        : FontWeight.w700,
                                    color: isTouched
                                        ? _pieChartColors[index %
                                              _pieChartColors.length]
                                        : _deepPurpleAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // -------------------- Key Statistics Section --------------------
  Widget _buildKeyStatisticsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.analytics, color: _deepPurpleAccent, size: 22),
              const SizedBox(width: 10),
              Text(
                'Key Statistics',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildStatItem(
                      'Total OS',
                      _formatCompactCurrency(_totalOutstanding),
                      _deepPurpleAccent,
                    ),
                    _buildStatItem(
                      'Corporate OS',
                      _formatCompactCurrency(_corporateOutstanding),
                      Color(0xFF2E7D32),
                    ),
                    _buildStatItem(
                      'Insurance OS',
                      _formatCompactCurrency(_insuranceOutstanding),
                      Color(0xFF0288D1),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: _borderColor, height: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'On Account',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          _formatNumberWithoutDecimal(_onAccountAmount),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Net OS',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: _textSecondary,
                          ),
                        ),
                        Text(
                          _formatNumberWithoutDecimal(_netOsAmount),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String title, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: GoogleFonts.poppins(fontSize: 11, color: _textTertiary),
        ),
      ],
    );
  }

  // -------------------- Aging Analysis Section --------------------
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

        if (agingData.isEmpty) {
          return _buildAgingAnalysisEmpty();
        }

        // Update stats
        _updateAgingAnalysisStats(agingData);

        // Execute auto-scroll if needed
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _executeAutoScroll();
        });

        return Container(
          key: _agingAnalysisSectionKey,
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _deepPurpleAccent,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _deepPurpleAccent.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.business,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Top Outstanding Companies',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Age Range: $_selectedAgeRange',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withOpacity(0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        '${agingData.length}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _deepPurpleAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Companies list with scrollable container - FIXED: Better height management
              Container(
                decoration: BoxDecoration(
                  color: _topCompaniesCardBg,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                constraints: BoxConstraints(
                  minHeight: 300,
                  maxHeight: _showAllCompanies
                      ? 600
                      : 350, // Dynamic height based on showAll state
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Scrollbar(
                        controller: _agingAnalysisScrollController,
                        thumbVisibility: true,
                        thickness: 6,
                        radius: const Radius.circular(3),
                        interactive: true,
                        child: ListView.builder(
                          controller: _agingAnalysisScrollController,
                          physics: const BouncingScrollPhysics(),
                          shrinkWrap: true,
                          itemCount: _showAllCompanies
                              ? agingData.length
                              : (_visibleCompaniesCount < agingData.length
                                    ? _visibleCompaniesCount
                                    : agingData.length),
                          itemBuilder: (context, index) {
                            final company = agingData[index];
                            final isLast = !_showAllCompanies
                                ? index == _visibleCompaniesCount - 1
                                : index == agingData.length - 1;
                            final companyName = company.companyName;

                            return Container(
                              decoration: BoxDecoration(
                                border: isLast
                                    ? null
                                    : Border(
                                        bottom: BorderSide(
                                          color: _topCompaniesBorder,
                                          width: 1.5,
                                        ),
                                      ),
                                color: index.isEven ? _rowEven : _rowOdd,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: _deepPurpleAccent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Center(
                                      child: Text(
                                        (index + 1).toString(),
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // Company name with Tooltip
                                        Container(
                                          height: 20,
                                          child: GestureDetector(
                                            onTap: () {
                                              // Optional: You can add a long press action here
                                            },
                                            child: Tooltip(
                                              message: companyName,
                                              waitDuration: const Duration(
                                                milliseconds: 500,
                                              ),
                                              showDuration: const Duration(
                                                seconds: 4,
                                              ),
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: _deepPurpleAccent
                                                    .withOpacity(0.95),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black
                                                        .withOpacity(0.2),
                                                    blurRadius: 8,
                                                    offset: const Offset(0, 4),
                                                  ),
                                                ],
                                              ),
                                              textStyle: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                              ),
                                              child: Container(
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  companyName,
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: _textPrimary,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.monetization_on,
                                              size: 13,
                                              color: _topCompaniesAmount,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'OS: ',
                                              style: GoogleFonts.poppins(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: _textSecondary,
                                              ),
                                            ),
                                            Text(
                                              _formatNumberWithoutDecimal(
                                                company.outstandingAmount,
                                              ),
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: _topCompaniesAmount,
                                              ),
                                            ),
                                            const SizedBox(width: 16),
                                            Icon(
                                              Icons.receipt,
                                              size: 13,
                                              color: _topCompaniesBillCount,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Bills: ',
                                              style: GoogleFonts.poppins(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: _textSecondary,
                                              ),
                                            ),
                                            Text(
                                              '${company.billCount}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: _topCompaniesBillCount,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 48,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: _topCompaniesRatioBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: _topCompaniesRatioBg.withOpacity(
                                          0.5,
                                        ),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${company.contributionRatio.toInt()}%',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: _topCompaniesRatioText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    // Show More/Less button when there are more than 5 companies
                    if (agingData.length > _maxDefaultCompanies)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: _borderColor, width: 1.5),
                          ),
                          color: _rowEven,
                        ),
                        child: GestureDetector(
                          onTap: _toggleShowAllCompanies,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 16,
                            ),
                            decoration: BoxDecoration(
                              color: _deepPurpleAccent.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _deepPurpleAccent.withOpacity(0.3),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _showAllCompanies
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 18,
                                  color: _deepPurpleAccent,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _showAllCompanies
                                      ? 'Show Less'
                                      : 'Show More (${agingData.length - _visibleCompaniesCount} more)',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _deepPurpleAccent,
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
            ],
          ),
        );
      },
    );
  }

  Widget _buildAgingAnalysisLoading() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _topCompaniesCardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _deepPurpleAccent,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.business,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Top Outstanding Companies',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '0',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _deepPurpleAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Column(
                children: [
                  CircularProgressIndicator(
                    color: Colors.deepPurple,
                    strokeWidth: 3,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading companies...',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgingAnalysisError(String error) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _topCompaniesCardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.error, color: Colors.red, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Top Outstanding Companies',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.red,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.error_outline, size: 60, color: Colors.red.shade400),
                const SizedBox(height: 16),
                Text(
                  'Failed to load data',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  error.length > 100 ? '${error.substring(0, 100)}...' : error,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _textTertiary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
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
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _topCompaniesCardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _deepPurpleAccent,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.business,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Top Outstanding Companies',
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '0',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _deepPurpleAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(
                  Icons.business_center,
                  size: 60,
                  color: _textTertiary.withOpacity(0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No outstanding company data',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: _textTertiary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Try selecting a different age range or location',
                  style: TextStyle(fontSize: 12, color: _textTertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Number Formatting Methods (without rupee symbol and decimal points)
  String _formatNumberWithoutDecimal(double value) {
    if (value == 0) return '0';

    // Format with Indian numbering system without rupee symbol and decimal points
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '',
      decimalDigits: 0, // Changed from 2 to 0
    );

    String formatted = formatter.format(value);

    // Remove any extra spaces
    formatted = formatted.trim();

    // Remove trailing decimal points if any
    if (formatted.endsWith('.00')) {
      formatted = formatted.substring(0, formatted.length - 3);
    } else if (formatted.endsWith('.0')) {
      formatted = formatted.substring(0, formatted.length - 2);
    }

    return formatted;
  }

  String _formatCompactCurrency(double value) {
    if (value >= 10000000) {
      return '${(value / 10000000).toStringAsFixed(1)}Cr';
    } else if (value >= 100000) {
      return '${(value / 100000).toStringAsFixed(1)}L';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    } else {
      return '${value.toStringAsFixed(0)}';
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
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          backgroundColor: _surfaceColor,
          foregroundColor: _textPrimary,
          centerTitle: true,
          elevation: 1,
          shadowColor: Colors.black.withOpacity(0.1),
          title: Text(
            "Age Wise OS Report",
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _deepPurpleAccent,
                size: 18,
              ),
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
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 20,
                      color: _deepPurpleAccent,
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
                      unknown: 0, // Added unknown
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
                      unknown: 0, // Added unknown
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
                      unknown: 0, // Added unknown
                    ),
                  );

                  // Calculate key statistics
                  _calculateKeyStatistics(
                    corporateData,
                    insuranceData,
                    totalData,
                  );

                  // Store data for pie chart
                  _corporateData = corporateData;
                  _insuranceData = insuranceData;
                  _totalData = totalData;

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
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _deepPurpleAccent.withOpacity(0.15),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                ),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  color: _deepPurpleAccent,
                  strokeWidth: 3.5,
                ),
                const SizedBox(height: 20),
                Text(
                  'Loading...',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _deepPurpleAccent,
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
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.red.withOpacity(0.15),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                ),
              ],
              border: Border.all(color: Colors.red.withOpacity(0.2), width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 60, color: Colors.red.shade400),
                const SizedBox(height: 20),
                Text(
                  'Oops! Something went wrong',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _apiResponse.isNotEmpty
                        ? _apiResponse
                        : 'Error: ${snapshot.error}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.red.shade700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _deepPurpleAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 3,
                  ),
                  child: Text(
                    'Try Again',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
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
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inbox_outlined,
                  size: 70,
                  color: _textTertiary.withOpacity(0.5),
                ),
                const SizedBox(height: 20),
                Text(
                  'No Data Available',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'There is no data to display for the selected location.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _textTertiary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _deepPurpleAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Refresh',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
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
    return Scrollbar(
      controller: _mainScrollController,
      thumbVisibility: true,
      thickness: 8,
      radius: const Radius.circular(4),
      interactive: true, // Enable interactive scrollbar
      child: SingleChildScrollView(
        controller: _mainScrollController,
        child: Column(
          children: [
            // Header with Location - Only the button is clickable
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_deepPurpleAccent, Colors.deepPurple.shade700],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: _deepPurpleAccent.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.analytics, color: Colors.white, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Age Wise Outstanding',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Location button - Only this is clickable, not the entire container
                  GestureDetector(
                    onTap: () => _showFilterDialog(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            selectedLocation,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // PIE CHART SECTION (Now with animation)
            if (_totalData != null) _buildPieChartSection(_totalData!),
            const SizedBox(height: 20),
            // KEY STATISTICS SECTION
            _buildKeyStatisticsSection(),
            const SizedBox(height: 20),
            // TABLE SECTION
            _buildTableWithBlueContainer(corporate, insurance, total),
            const SizedBox(height: 24),
            // AGING ANALYSIS SECTION
            _buildAgingAnalysisSection(),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  // ---------- TABLE BUILDING METHODS ----------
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
    final double dataColumnWidth = 130.0;
    final double headerRowHeight = 54.0;
    final double dataRowHeight = 54.0;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AGE COLUMN
          Container(
            width: ageColumnWidth,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: _borderColor, width: 1.5),
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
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
                    horizontal: 18,
                  ),
                  decoration: BoxDecoration(
                    color: _tableHeaderBg,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                    ),
                    border: Border(
                      bottom: BorderSide(color: _borderColor, width: 1.5),
                      right: BorderSide(color: _borderColor, width: 1.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today, size: 16, color: _textPrimary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Aging',
                          textAlign: TextAlign.left,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w800,
                            color: _textPrimary,
                            fontSize: 12,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Age rows
                ...rows.asMap().entries.map((entry) {
                  final index = entry.key;
                  final row = entry.value;
                  final isLastRow = index == rows.length - 1;
                  final isSelectable = index < 5; // Age range rows (0-4)
                  final isSelected = _selectedAgeRange == row[0];
                  final bool isEvenRow = index % 2 == 0;
                  final backgroundColor = isEvenRow ? _rowEven : _rowOdd;

                  return GestureDetector(
                    onTap: isSelectable
                        ? () {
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
                        horizontal: 18,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: isLastRow
                              ? BorderSide.none
                              : BorderSide(color: _borderColor, width: 1),
                          right: BorderSide(color: _borderColor, width: 1.5),
                        ),
                        color: isSelected && isSelectable
                            ? _selectedColor.withOpacity(0.15)
                            : (row[0] == 'Net OS'
                                  ? _summaryBackground
                                  : (row[0] == 'GT' || row[0] == 'On Account'
                                        ? _tableHeaderBg
                                        : backgroundColor)),
                        borderRadius: isLastRow
                            ? const BorderRadius.only(
                                bottomLeft: Radius.circular(16),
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
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        fontSize: 11,
                                        color: row[0] == 'Net OS'
                                            ? _summaryText
                                            : _textPrimary,
                                      ),
                                    )
                                  : Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? _deepPurpleLight
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: isSelected
                                              ? _deepPurpleAccent
                                              : _deepPurpleAccent.withOpacity(
                                                  0.3,
                                                ),
                                          width: isSelected ? 2 : 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        row[0] as String,
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
                                          color: isSelected
                                              ? _deepPurpleAccent
                                              : _textPrimary,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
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
                          topRight: Radius.circular(16),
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
                                  bottomRight: Radius.circular(16),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            _buildDataCell(
                              _formatNumberWithoutDecimal(row[1] as double),
                              width: dataColumnWidth,
                              height: dataRowHeight,
                              isBold: row[0] == 'Net OS',
                            ),
                            _buildDataCell(
                              _formatNumberWithoutDecimal(row[2] as double),
                              width: dataColumnWidth,
                              height: dataRowHeight,
                              isBold: row[0] == 'Net OS',
                            ),
                            _buildDataCell(
                              _formatNumberWithoutDecimal(row[3] as double),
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

  Widget _buildHeaderCell(
    String text, {
    double width = 130,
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
              : BorderSide(color: _borderColor, width: 1.5),
          bottom: BorderSide(color: _borderColor, width: 1.5),
        ),
      ),
      child: Align(
        alignment: Alignment.center,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            color: _textPrimary,
            fontSize: 13,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  Widget _buildDataCell(
    String text, {
    double width = 130,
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
              : BorderSide(color: _borderColor, width: 1),
          bottom: isLastRow
              ? BorderSide.none
              : BorderSide(color: _borderColor, width: 1),
        ),
      ),
      child: Align(
        alignment: Alignment.center, // Changed to center for text alignment
        child: Text(
          text.isEmpty ? '0' : text,
          textAlign: TextAlign.center, // Changed to center for text alignment
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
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
            const SizedBox(height: 20),
            Text(
              "Session Expired",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                "Your session has ended. Please sign in again to continue using the app.",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 15, color: _textSecondary),
              ),
            ),
            const SizedBox(height: 25),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: RichText(
                text: TextSpan(
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.red,
                  ),
                  children: [
                    const TextSpan(text: "Redirecting in "),
                    TextSpan(
                      text: "$_countdown seconds...",
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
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
            const SizedBox(height: 20),
            Text(
              "No Internet Connection",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                "Please check your connection and try again",
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 15, color: _textSecondary),
              ),
            ),
            const SizedBox(height: 25),
            ElevatedButton(
              onPressed: _refreshData,
              style: ElevatedButton.styleFrom(
                backgroundColor: _deepPurpleAccent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 3,
                shadowColor: _deepPurpleAccent.withOpacity(0.3),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    "Retry Connection",
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.3,
      width: MediaQuery.of(context).size.width,
      child: Image.asset("assets/images/re-login.jpg"),
    );
  }

  Widget _buildNoInternetImage() {
    return Center(
      child: SizedBox(
        child: Image.asset(
          "assets/images/no-internet.jpg",
          height: 220,
          width: 220,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
