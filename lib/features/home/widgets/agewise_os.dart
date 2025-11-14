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

import '../../../core/services/api_services.dart';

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
    // Safe parsing with type checking
    double safeParse(dynamic value) {
      if (value == null) return 0.0;
      if (value is double) return value;
      if (value is int) return value.toDouble();
      if (value is String) {
        try {
          return double.parse(value);
        } catch (e) {
          return 0.0;
        }
      }
      return 0.0;
    }

    String safeParseString(dynamic value) {
      if (value == null) return '';
      if (value is String) return value;
      if (value is int) return value.toString();
      if (value is double) return value.toString();
      return '';
    }

    return AgeWiseOsData(
      companyType: safeParseString(json['CompanyType']),
      below30: safeParse(json['Below30']),
      below60: safeParse(json['Below60']),
      below90: safeParse(json['Below90']),
      below120: safeParse(json['Below120']),
      above120: safeParse(json['Above120']),
      totalOs: safeParse(json['TotalOs']),
      onAccount: safeParse(json['OnAccount']),
      netOs: safeParse(json['NetOs']),
    );
  }

  String formatCurrency(double value) {
    final formatter = NumberFormat('#,##,###.##', 'en_IN');
    return formatter.format(value);
  }
}

// ---------- API SERVICE ----------
class AgeWiseOsApiService {
  static Future<List<AgeWiseOsData>> getAgeWiseOsData(
    String locationCode,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // FIXED: Safe retrieval of user data with type checking
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);

      // FIXED: Handle both String and int types for userId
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

      // FIXED: Safe retrieval of auth token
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
      print("API Response Type: ${apiResponse.responce.runtimeType}");

      if (apiResponse.statusCode == 200) {
        // Enhanced response parsing with type safety
        dynamic responseData = apiResponse.responce;

        List<AgeWiseOsData> ageWiseData = [];

        if (responseData is List) {
          print("Response is a List, length: ${responseData.length}");

          if (responseData.isEmpty) {
            throw Exception('No data received from API');
          }

          // Convert List<dynamic> with potential Map<dynamic, dynamic> to proper types
          final convertedList = convertListToProperTypes(responseData);

          for (var item in convertedList) {
            if (item is Map<String, dynamic>) {
              try {
                ageWiseData.add(AgeWiseOsData.fromJson(item));
              } catch (e) {
                print("Error parsing item: $e");
                print("Problematic item: $item");
                // Continue with next item instead of failing completely
                continue;
              }
            } else {
              print("Unexpected item type: ${item.runtimeType}");
              print("Item value: $item");
            }
          }
        } else if (responseData is Map<dynamic, dynamic>) {
          print(
            "Response is a Map<dynamic, dynamic>, converting to Map<String, dynamic>",
          );
          try {
            final convertedMap = convertMapToStringKey(responseData);
            ageWiseData.add(AgeWiseOsData.fromJson(convertedMap));
          } catch (e) {
            print("Error parsing map response: $e");
            print("Problematic map: $responseData");
          }
        } else if (responseData is Map<String, dynamic>) {
          print("Response is a Map<String, dynamic>");
          try {
            ageWiseData.add(AgeWiseOsData.fromJson(responseData));
          } catch (e) {
            print("Error parsing map response: $e");
            print("Problematic map: $responseData");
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
        throw Exception(
          'Failed to load data: ${apiResponse.statusCode} - ${apiResponse.responce}',
        );
      }
    } catch (e) {
      print("Error in getAgeWiseOsData: $e");
      print("Stack trace: ${StackTrace.current}");
      throw Exception("Error fetching data: $e");
    }
  }
}

// ---------- RESPONSIVE STOCK MARKET BANNER WIDGET ----------
class ResponsiveStockMarketBanner extends StatefulWidget {
  final AgeWiseOsData corporateData;
  final AgeWiseOsData insuranceData;
  final AgeWiseOsData totalData;

  const ResponsiveStockMarketBanner({
    super.key,
    required this.corporateData,
    required this.insuranceData,
    required this.totalData,
  });

  @override
  _ResponsiveStockMarketBannerState createState() =>
      _ResponsiveStockMarketBannerState();
}

class _ResponsiveStockMarketBannerState
    extends State<ResponsiveStockMarketBanner> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final List<Map<String, dynamic>> _bannerItems = [];
  Timer? _autoScrollTimer;

  @override
  void initState() {
    super.initState();
    _initializeBannerItems();
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(ResponsiveStockMarketBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.corporateData != oldWidget.corporateData ||
        widget.insuranceData != oldWidget.insuranceData ||
        widget.totalData != oldWidget.totalData) {
      _initializeBannerItems();
    }
  }

  void _startAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted && _bannerItems.length > 1) {
        final nextPage = (_currentPage + 1) % _bannerItems.length;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _initializeBannerItems() {
    _bannerItems.clear();

    final corporate = widget.corporateData;
    final insurance = widget.insuranceData;
    final total = widget.totalData;

    final corporateAmounts = [
      {'age': '0-30 Days', 'value': corporate.below30, 'key': 'below30'},
      {'age': '31-60 Days', 'value': corporate.below60, 'key': 'below60'},
      {'age': '61-90 Days', 'value': corporate.below90, 'key': 'below90'},
      {'age': '91-120 Days', 'value': corporate.below120, 'key': 'below120'},
      {'age': '121+ Days', 'value': corporate.above120, 'key': 'above120'},
    ];

    final insuranceAmounts = [
      {'age': '0-30 Days', 'value': insurance.below30, 'key': 'below30'},
      {'age': '31-60 Days', 'value': insurance.below60, 'key': 'below60'},
      {'age': '61-90 Days', 'value': insurance.below90, 'key': 'below90'},
      {'age': '91-120 Days', 'value': insurance.below120, 'key': 'below120'},
      {'age': '121+ Days', 'value': insurance.above120, 'key': 'above120'},
    ];

    final totalAmounts = [
      {'age': '0-30 Days', 'value': total.below30, 'key': 'below30'},
      {'age': '31-60 Days', 'value': total.below60, 'key': 'below60'},
      {'age': '61-90 Days', 'value': total.below90, 'key': 'below90'},
      {'age': '91-120 Days', 'value': total.below120, 'key': 'below120'},
      {'age': '121+ Days', 'value': total.above120, 'key': 'above120'},
    ];

    corporateAmounts.sort(
      (a, b) => (b['value'] as double).compareTo(a['value'] as double),
    );
    insuranceAmounts.sort(
      (a, b) => (b['value'] as double).compareTo(a['value'] as double),
    );
    totalAmounts.sort(
      (a, b) => (b['value'] as double).compareTo(a['value'] as double),
    );

    _bannerItems.addAll([
      {
        'type': 'grand_summary',
        'title': '💰 GRAND SUMMARY',
        'totalOs': total.totalOs,
        'netOs': total.netOs,
        'onAccount': total.onAccount,
        'color': Colors.deepPurple,
        'icon': Icons.account_balance,
      },
      {
        'type': 'corporate_analysis',
        'title': '💼 CORPORATE ANALYSIS',
        'highest': corporateAmounts.first,
        'lowest': corporateAmounts.last,
        'total': corporate.totalOs,
        'net': corporate.netOs,
        'onAccount': corporate.onAccount,
        'color': Colors.blue,
        'icon': Icons.business,
      },
      {
        'type': 'insurance_analysis',
        'title': '🛡️ INSURANCE ANALYSIS',
        'highest': insuranceAmounts.first,
        'lowest': insuranceAmounts.last,
        'total': insurance.totalOs,
        'net': insurance.netOs,
        'onAccount': insurance.onAccount,
        'color': Colors.green,
        'icon': Icons.security,
      },
      {
        'type': 'total_analysis',
        'title': '📊 TOTAL ANALYSIS',
        'highest': totalAmounts.first,
        'lowest': totalAmounts.last,
        'total': total.totalOs,
        'net': total.netOs,
        'onAccount': total.onAccount,
        'color': Colors.orange,
        'icon': Icons.analytics,
      },
      {
        'type': 'age_performance',
        'title': '📈 AGE-WISE PERFORMANCE',
        'corporate': corporate,
        'insurance': insurance,
        'total': total,
        'color': Colors.purple,
        'icon': Icons.timeline,
      },
    ]);
  }

  String _formatCurrency(double value) {
    final formatter = NumberFormat('#,##,###.##', 'en_IN');
    return formatter.format(value);
  }

  String _formatCompactCurrency(double value) {
    if (value >= 10000000) {
      return '${(value / 10000000).toStringAsFixed(1)}Cr';
    } else if (value >= 100000) {
      return '${(value / 100000).toStringAsFixed(1)}L';
    } else {
      return _formatCurrency(value);
    }
  }

  Widget _buildGrandSummaryCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;

    return Container(
      height: isSmallScreen ? 130 : 140, // INCREASED HEIGHT
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 14 : 18), // INCREASED PADDING
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            item['color'] as Color,
            (item['color'] as Color).withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: (item['color'] as Color).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: Colors.white,
                size: isSmallScreen ? 18 : 20, // INCREASED ICON SIZE
              ),
              SizedBox(width: isSmallScreen ? 8 : 10), // INCREASED SPACING
              Text(
                item['title'] as String,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 14 : 16, // INCREASED FONT SIZE
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 12 : 16), // INCREASED SPACING
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Total OS',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(item['totalOs'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 13
                              : 14, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Net OS',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(item['netOs'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 13
                              : 14, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'On Account',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(item['onAccount'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 13
                              : 14, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisCard(
    Map<String, dynamic> item,
    double screenWidth,
    String type,
  ) {
    final isSmallScreen = screenWidth < 400;
    final highest = item['highest'] as Map<String, dynamic>;
    final lowest = item['lowest'] as Map<String, dynamic>;

    return Container(
      height: isSmallScreen ? 130 : 140, // INCREASED HEIGHT
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 14 : 18), // INCREASED PADDING
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            item['color'] as Color,
            (item['color'] as Color).withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: (item['color'] as Color).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: Colors.white,
                size: isSmallScreen ? 18 : 20, // INCREASED ICON SIZE
              ),
              SizedBox(width: isSmallScreen ? 8 : 10), // INCREASED SPACING
              Text(
                item['title'] as String,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 14 : 16, // INCREASED FONT SIZE
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 10 : 12), // INCREASED SPACING
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Highest',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen
                              ? 10
                              : 11, // INCREASED FONT SIZE
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        highest['age'] as String,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 2), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(highest['value'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Lowest',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen
                              ? 10
                              : 11, // INCREASED FONT SIZE
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        lowest['age'] as String,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 2), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(lowest['value'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Total',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen
                              ? 10
                              : 11, // INCREASED FONT SIZE
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(item['total'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgePerformanceCard(
    Map<String, dynamic> item,
    double screenWidth,
  ) {
    final isSmallScreen = screenWidth < 400;
    final corporate = item['corporate'] as AgeWiseOsData;
    final insurance = item['insurance'] as AgeWiseOsData;
    final total = item['total'] as AgeWiseOsData;

    final ageBuckets = [
      {
        'label': '0-30',
        'corporate': corporate.below30,
        'insurance': insurance.below30,
        'total': total.below30,
      },
      {
        'label': '31-60',
        'corporate': corporate.below60,
        'insurance': insurance.below60,
        'total': total.below60,
      },
      {
        'label': '61-90',
        'corporate': corporate.below90,
        'insurance': insurance.below90,
        'total': total.below90,
      },
      {
        'label': '91-120',
        'corporate': corporate.below120,
        'insurance': insurance.below120,
        'total': total.below120,
      },
      {
        'label': '121+',
        'corporate': corporate.above120,
        'insurance': insurance.above120,
        'total': total.above120,
      },
    ];

    return Container(
      height: isSmallScreen ? 130 : 140, // INCREASED HEIGHT
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 14 : 18), // INCREASED PADDING
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            item['color'] as Color,
            (item['color'] as Color).withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: (item['color'] as Color).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: Colors.white,
                size: isSmallScreen ? 18 : 20, // INCREASED ICON SIZE
              ),
              SizedBox(width: isSmallScreen ? 8 : 10), // INCREASED SPACING
              Text(
                item['title'] as String,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 14 : 16, // INCREASED FONT SIZE
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 10 : 12), // INCREASED SPACING
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: ageBuckets.length,
              itemBuilder: (context, index) {
                final bucket = ageBuckets[index];
                return Container(
                  width: isSmallScreen ? 75 : 85, // INCREASED WIDTH
                  margin: EdgeInsets.only(
                    right: isSmallScreen ? 8 : 10,
                  ), // INCREASED MARGIN
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        bucket['label'] as String,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 11
                              : 12, // INCREASED FONT SIZE
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4), // ADDED SPACING
                      Text(
                        '₹ ${_formatCompactCurrency(bucket['total'] as double)}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: isSmallScreen
                              ? 10
                              : 11, // INCREASED FONT SIZE
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBannerItem(Map<String, dynamic> item, double screenWidth) {
    switch (item['type']) {
      case 'grand_summary':
        return _buildGrandSummaryCard(item, screenWidth);
      case 'corporate_analysis':
      case 'insurance_analysis':
      case 'total_analysis':
        return _buildAnalysisCard(item, screenWidth, item['type']);
      case 'age_performance':
        return _buildAgePerformanceCard(item, screenWidth);
      default:
        return Container();
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    if (_bannerItems.isEmpty) {
      return _buildFallbackBanner(screenWidth);
    }

    return Container(
      height: screenWidth < 400 ? 150 : 160, // INCREASED CONTAINER HEIGHT
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _bannerItems.length,
              onPageChanged: (int page) {
                setState(() {
                  _currentPage = page;
                });
              },
              itemBuilder: (context, index) {
                return _buildBannerItem(_bannerItems[index], screenWidth);
              },
            ),
          ),
          SizedBox(height: screenWidth < 400 ? 6 : 8), // INCREASED SPACING
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_bannerItems.length, (index) {
              return Container(
                width: screenWidth < 400 ? 6 : 7, // INCREASED DOT SIZE
                height: screenWidth < 400 ? 6 : 7, // INCREASED DOT SIZE
                margin: EdgeInsets.symmetric(
                  horizontal: screenWidth < 400 ? 3 : 4, // INCREASED MARGIN
                ),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _currentPage == index
                      ? (_bannerItems[index]['color'] as Color)
                      : Colors.grey.shade300,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackBanner(double screenWidth) {
    final isSmallScreen = screenWidth < 400;

    return Container(
      height: isSmallScreen ? 150 : 160, // INCREASED HEIGHT
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.analytics,
              color: Colors.grey,
              size: isSmallScreen ? 32 : 36, // INCREASED ICON SIZE
            ),
            SizedBox(height: isSmallScreen ? 6 : 8), // INCREASED SPACING
            Text(
              'Analyzing Data...',
              style: GoogleFonts.poppins(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
                fontSize: isSmallScreen ? 14 : 16, // INCREASED FONT SIZE
              ),
            ),
          ],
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

// ---------- MAIN WIDGET ----------
class AgeWiseOsTable extends StatefulWidget {
  const AgeWiseOsTable({super.key});

  @override
  _AgeWiseOsTableState createState() => _AgeWiseOsTableState();
}

class _AgeWiseOsTableState extends State<AgeWiseOsTable> {
  late Future<List<AgeWiseOsData>> _futureData;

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
  bool _showBanner = false;

  @override
  void initState() {
    super.initState();
    _initConnectivity();
    _loadData();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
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
      _loadData();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _isLoading = false;
      });
    }
  }

  // -------------------- Data Loading Methods --------------------
  void _loadData() {
    setState(() {
      _futureData = _fetchDataWithErrorHandling();
      _showBanner = false;
    });
  }

  Future<List<AgeWiseOsData>> _fetchDataWithErrorHandling() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _sessionExpired = false;
        _appTokenExpired = false;
        _apiResponse = '';
      });
    }

    try {
      final data = await AgeWiseOsApiService.getAgeWiseOsData(
        locationCodes[selectedLocation]!,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return data;
    } catch (e) {
      return _handleApiError(e);
    }
  }

  List<AgeWiseOsData> _handleApiError(dynamic error) {
    final errorString = error.toString().toLowerCase();

    if (errorString.contains('invalid application token') ||
        errorString.contains('app token') ||
        errorString.contains('application token')) {
      if (mounted) {
        setState(() {
          _appTokenExpired = true;
          _isLoading = false;
          _apiResponse = 'Application token expired. Please update the app.';
        });
      }
    } else if (errorString.contains('unauthorized') ||
        errorString.contains('session') ||
        errorString.contains('token')) {
      if (mounted) {
        setState(() {
          _sessionExpired = true;
          _isLoading = false;
          _apiResponse = 'Your session has ended. Please sign in again.';
          _countdown = 10;
        });
      }
      _startLogoutCountdown();
    } else if (errorString.contains('socket') ||
        errorString.contains('connection') ||
        errorString.contains('network')) {
      if (mounted) {
        setState(() {
          _isConnected = false;
          _isLoading = false;
          _apiResponse = 'No internet connection.';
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
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => LoginPage()),
            (route) => false,
          );
        }
      }
    });
  }

  void _refreshData() {
    _loadData();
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
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          centerTitle: true,
          elevation: 4,
          shadowColor: Colors.deepPurple.withOpacity(0.1),
          title: Text(
            "Age Wise OS Report",
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.deepPurple,
            ),
          ),
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.arrow_back, color: Colors.deepPurple, size: 18),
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
                      color: Colors.deepPurple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.filter_list_rounded,
                      size: 18,
                      color: Colors.deepPurple,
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
                title: '',
              )
            : _sessionExpired
            ? _buildSessionExpiredUI()
            : !_isConnected
            ? _buildNoInternetUI()
            : Column(
                children: [
                  // Header with Location
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.deepPurple.shade600,
                          Colors.deepPurple.shade800,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.deepPurple.withOpacity(0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    margin: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Text(
                          selectedLocation,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // BANNER - MOVED UP
                  if (_showBanner &&
                      _corporateData != null &&
                      _insuranceData != null &&
                      _totalData != null)
                    ResponsiveStockMarketBanner(
                      corporateData: _corporateData!,
                      insuranceData: _insuranceData!,
                      totalData: _totalData!,
                    ),

                  // REDUCED SPACER TO PUSH TABLE UP
                  const SizedBox(height: 8), // REDUCED FROM Expanded SizedBox
                  // TABLE - MOVED UP
                  Expanded(child: _buildTableSection()),
                ],
              ),
      ),
    );
  }

  // UPDATED METHOD: Build table section with proper positioning
  Widget _buildTableSection() {
    return FutureBuilder<List<AgeWiseOsData>>(
      future: _futureData,
      builder: (context, snapshot) {
        if (_isLoading) {
          return Container(
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.deepPurple.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        color: Colors.deepPurple,
                        strokeWidth: 3,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Loading...',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.deepPurple,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        if (snapshot.hasError || _apiResponse.isNotEmpty) {
          return Container(
            alignment: Alignment.center,
            child: Center(
              child: Container(
                margin: const EdgeInsets.all(20),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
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
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Colors.red.shade400,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _apiResponse.isNotEmpty
                          ? _apiResponse
                          : 'Error: ${snapshot.error}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.red,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _refreshData,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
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
          );
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Container(
            alignment: Alignment.center,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.info_outline, size: 48, color: Colors.blue),
                    const SizedBox(height: 16),
                    Text(
                      'No data available',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _refreshData,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.deepPurple,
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
          );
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

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_showBanner) {
            setState(() {
              _corporateData = corporateData;
              _insuranceData = insuranceData;
              _totalData = totalData;
              _showBanner = true;
            });
          }
        });

        return _buildTableWithBlueContainer(
          corporateData,
          insuranceData,
          totalData,
        );
      },
    );
  }

  // COMPLETELY FIXED METHOD: Build table with proper Aging column width and layout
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

    // FIXED: PERFECTLY SIZED aging column - 35% of screen width
    final double ageColumnWidth = screenWidth * 0.35;

    // FIXED: Adjusted data column width to compensate
    final double dataColumnWidth = 100.0;

    // FIXED: Reduced row heights for more compact table
    final double headerRowHeight = 42.0;
    final double dataRowHeight = 36.0;

    // FIXED: Calculate exact table height without extra space
    final double totalTableHeight =
        headerRowHeight + (dataRowHeight * rows.length);

    return Column(
      children: [
        // Table Container
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          height: totalTableHeight,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // FIXED AGE COLUMN - PERFECTLY SIZED width to 35%
              Container(
                width: ageColumnWidth,
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade400, width: 2),
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header for Age column - FIXED with proper alignment
                    Container(
                      width: ageColumnWidth,
                      height: headerRowHeight,
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16, // PERFECT padding
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                        ),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Aging',
                          textAlign: TextAlign.left,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    // Age rows
                    ...rows.asMap().entries.map((entry) {
                      final index = entry.key;
                      final row = entry.value;
                      final isLastRow = index == rows.length - 1;

                      return Container(
                        width: ageColumnWidth,
                        height: dataRowHeight,
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 16, // PERFECT padding for data rows
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: isLastRow
                                ? BorderSide.none
                                : BorderSide(color: Colors.grey.shade300),
                            right: BorderSide(color: Colors.grey.shade300),
                          ),
                          color: row[0] == 'Net OS'
                              ? Colors.green.shade100
                              : (row[0] == 'GT' || row[0] == 'On Account'
                                    ? Colors.grey.shade50
                                    : Colors.white),
                          borderRadius: isLastRow
                              ? const BorderRadius.only(
                                  bottomLeft: Radius.circular(16),
                                )
                              : null,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            row[0] as String,
                            textAlign: TextAlign.left,
                            style: GoogleFonts.poppins(
                              fontWeight: row[0] == 'Net OS'
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              fontSize: 12,
                              color: row[0] == 'Net OS'
                                  ? Colors.green.shade900
                                  : Colors.black87,
                            ),
                            overflow: TextOverflow
                                .visible, // CHANGED from ellipsis to visible
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // SCROLLABLE DATA COLUMNS - Adjusted width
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
                            color: Colors.grey.shade100,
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

                          return Container(
                            height: dataRowHeight,
                            decoration: BoxDecoration(
                              color: row[0] == 'Net OS'
                                  ? Colors.green.shade50
                                  : (row[0] == 'GT' || row[0] == 'On Account'
                                        ? Colors.grey.shade50
                                        : Colors.white),
                              borderRadius: isLastRow
                                  ? const BorderRadius.only(
                                      bottomRight: Radius.circular(16),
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
        ),
      ],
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
              : BorderSide(color: Colors.grey.shade300),
          bottom: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Align(
        alignment: Alignment.center,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: Colors.black87,
            fontSize: 14,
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
              : BorderSide(color: Colors.grey.shade300),
          bottom: isLastRow
              ? BorderSide.none
              : BorderSide(color: Colors.grey.shade300, width: 0.5),
        ),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(
          text.isEmpty ? '0' : text,
          textAlign: TextAlign.right,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: isBold ? Colors.green.shade900 : Colors.black87,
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
            const Text(
              "Your session has ended. Please sign in again to continue using the app.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 20),
            RichText(
              text: TextSpan(
                style: const TextStyle(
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
            const Text(
              "No internet connection",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Please check your connection and try again",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _refreshData,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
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
              child: const Text(
                "Retry",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
