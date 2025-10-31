import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/api_services.dart';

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
class ApiServices {
  static Future<List<AgeWiseOsData>> getAgeWiseOsData(
    String locationCode,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String userJsonData = prefs.getString('loginData') ?? "{}";
      Map<String, dynamic> userData = jsonDecode(userJsonData);
      String userId =
          prefs.getString('firstId') ??
          ((userData != null) ? userData['LoginId'] : '');
      String authToken = (userData != null) ? userData['UserAuthToken'] : '';

      Map<String, String> _queryParams = {"locationid": locationCode};
      Map<String, String> _headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.ageWiseOS,
        queryParams: _queryParams,
        headers: _headers,
      );

      print("API Response: ${apiResponse.responce}");
      print("API Status Code: ${apiResponse.statusCode}");

      if (apiResponse.statusCode == 200) {
        // FIXED: The response is already parsed, no need for json.decode
        final List<dynamic> responseData = apiResponse.responce;

        print("Response data type: ${responseData.runtimeType}");
        print("Response data length: ${responseData.length}");

        if (responseData.isEmpty) {
          throw Exception('No data received from API');
        }

        // Convert each item in the list to AgeWiseOsData
        List<AgeWiseOsData> ageWiseData = [];
        for (var item in responseData) {
          if (item is Map<String, dynamic>) {
            ageWiseData.add(AgeWiseOsData.fromJson(item));
          } else {
            print("Unexpected item type: ${item.runtimeType}");
          }
        }

        print("Parsed data count: ${ageWiseData.length}");
        return ageWiseData;
      } else {
        throw Exception(
          'Failed to load data: ${apiResponse.statusCode} - ${apiResponse.responce}',
        );
      }
    } catch (e) {
      print("Error in getAgeWiseOsData: $e");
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
    extends State<ResponsiveStockMarketBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _currentIndex = 0;
  final List<Map<String, dynamic>> _bannerItems = [];

  @override
  void initState() {
    super.initState();
    _initializeBannerItems();

    _controller = AnimationController(
      duration: const Duration(seconds: 30),
      vsync: this,
    )..repeat();

    _controller.addListener(() {
      final currentTime = _controller.value * 30;
      final newIndex = (currentTime ~/ 5) % _bannerItems.length;
      if (newIndex != _currentIndex && mounted) {
        setState(() {
          _currentIndex = newIndex;
        });
      }
    });
  }

  void _initializeBannerItems() {
    final corporate = widget.corporateData;
    final insurance = widget.insuranceData;
    final total = widget.totalData;

    // Corporate Analysis
    final corporateAmounts = [
      {'age': '0-30 Days', 'value': corporate.below30, 'key': 'below30'},
      {'age': '31-60 Days', 'value': corporate.below60, 'key': 'below60'},
      {'age': '61-90 Days', 'value': corporate.below90, 'key': 'below90'},
      {'age': '91-120 Days', 'value': corporate.below120, 'key': 'below120'},
      {'age': '121+ Days', 'value': corporate.above120, 'key': 'above120'},
    ];
    corporateAmounts.sort(
      (a, b) => (b['value'] as double).compareTo(a['value'] as double),
    );

    // Insurance Analysis
    final insuranceAmounts = [
      {'age': '0-30 Days', 'value': insurance.below30, 'key': 'below30'},
      {'age': '31-60 Days', 'value': insurance.below60, 'key': 'below60'},
      {'age': '61-90 Days', 'value': insurance.below90, 'key': 'below90'},
      {'age': '91-120 Days', 'value': insurance.below120, 'key': 'below120'},
      {'age': '121+ Days', 'value': insurance.above120, 'key': 'above120'},
    ];
    insuranceAmounts.sort(
      (a, b) => (b['value'] as double).compareTo(a['value'] as double),
    );

    // Add comprehensive data items
    _bannerItems.addAll([
      // Corporate Highlights
      {
        'type': 'corporate_highlight',
        'title': '🏆 CORPORATE LEADER',
        'subtitle': corporateAmounts[0]['age'] as String,
        'value': corporateAmounts[0]['value'] as double,
        'percentage': _calculatePercentage(
          corporateAmounts[0]['value'] as double,
          corporate.totalOs,
        ),
        'trend': 'TOP PERFORMER',
        'color': Colors.red,
        'icon': Icons.emoji_events,
        'additionalData': {
          'total': corporate.totalOs,
          'net': corporate.netOs,
          'onAccount': corporate.onAccount,
        },
      },
      {
        'type': 'corporate_ranking',
        'title': '📊 CORPORATE RANKINGS',
        'rankings': corporateAmounts.sublist(0, 3),
        'total': corporate.totalOs,
        'color': Colors.blue,
        'icon': Icons.leaderboard,
      },

      // Insurance Highlights
      {
        'type': 'insurance_highlight',
        'title': '🛡️ INSURANCE CHAMPION',
        'subtitle': insuranceAmounts[0]['age'] as String,
        'value': insuranceAmounts[0]['value'] as double,
        'percentage': _calculatePercentage(
          insuranceAmounts[0]['value'] as double,
          insurance.totalOs,
        ),
        'trend': 'DOMINANT SECTOR',
        'color': Colors.green,
        'icon': Icons.trending_up,
        'additionalData': {
          'total': insurance.totalOs,
          'net': insurance.netOs,
          'onAccount': insurance.onAccount,
        },
      },
      {
        'type': 'insurance_ranking',
        'title': '📈 INSURANCE RANKINGS',
        'rankings': insuranceAmounts.sublist(0, 3),
        'total': insurance.totalOs,
        'color': Colors.purple,
        'icon': Icons.assessment,
      },

      // Comparative Analysis
      {
        'type': 'comparative',
        'title': '⚖️ COMPARATIVE ANALYSIS',
        'corporate': corporate,
        'insurance': insurance,
        'color': Colors.orange,
        'icon': Icons.compare_arrows,
      },

      // Total Summary
      {
        'type': 'total_summary',
        'title': '💰 GRAND SUMMARY',
        'corporateTotal': corporate.totalOs,
        'insuranceTotal': insurance.totalOs,
        'grandTotal': total.totalOs,
        'netOs': total.netOs,
        'onAccount': total.onAccount,
        'color': Colors.deepPurple,
        'icon': Icons.account_balance,
      },

      // Key Metrics
      {
        'type': 'key_metrics',
        'title': '📋 KEY METRICS',
        'metrics': [
          {
            'label': 'Highest Single Amount',
            'value': insurance.below30,
            'type': 'insurance',
            'trend': '📈',
          },
          {
            'label': 'Corporate Net OS',
            'value': corporate.netOs,
            'type': 'corporate',
            'trend': '💼',
          },
          {
            'label': 'Insurance Net OS',
            'value': insurance.netOs,
            'type': 'insurance',
            'trend': '🛡️',
          },
          {
            'label': 'On Account Total',
            'value': total.onAccount,
            'type': 'total',
            'trend': '💰',
          },
          {
            'label': 'Corporate 0-30 Days',
            'value': corporate.below30,
            'type': 'corporate',
            'trend': '🚀',
          },
          {
            'label': 'Insurance 121+ Days',
            'value': insurance.above120,
            'type': 'insurance',
            'trend': '⚠️',
          },
        ],
        'color': Colors.teal,
        'icon': Icons.analytics,
      },

      // Performance Insights
      {
        'type': 'insights',
        'title': '💡 PERFORMANCE INSIGHTS',
        'insights': [
          'Insurance leads in 0-30 days bracket',
          'Corporate strongest in 31-60 days',
          '121+ days requires attention',
          'Total OS: ₹${_formatCurrency(total.totalOs)}',
        ],
        'color': Colors.indigo,
        'icon': Icons.lightbulb,
      },
    ]);
  }

  double _calculatePercentage(double value, double total) {
    return (value / total) * 100;
  }

  String _formatCurrency(double value) {
    final formatter = NumberFormat('#,##,###.##', 'en_IN');
    return formatter.format(value);
  }

  String _formatPercentage(double percentage) {
    return '${percentage.toStringAsFixed(1)}%';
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildHighlightCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;

    return Container(
      height: isSmallScreen ? 110 : 120,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: Colors.white,
                size: isSmallScreen ? 16 : 18,
              ),
              SizedBox(width: isSmallScreen ? 6 : 8),
              Expanded(
                child: Text(
                  item['title'] as String,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isSmallScreen ? 12 : 14,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 4 : 6),
          Text(
            item['subtitle'] as String,
            style: TextStyle(
              color: Colors.white,
              fontSize: isSmallScreen ? 10 : 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: isSmallScreen ? 2 : 4),
          Text(
            '₹ ${_formatCurrency(item['value'] as double)}',
            style: TextStyle(
              color: Colors.white,
              fontSize: isSmallScreen ? 14 : 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: isSmallScreen ? 2 : 4),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item['trend'] as String,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isSmallScreen ? 8 : 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              SizedBox(width: isSmallScreen ? 4 : 6),
              Text(
                _formatPercentage(item['percentage'] as double),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 8 : 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRankingCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;
    final rankings = item['rankings'] as List;

    return Container(
      height: isSmallScreen ? 110 : 120,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (item['color'] as Color).withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: item['color'] as Color,
                size: isSmallScreen ? 16 : 18,
              ),
              SizedBox(width: isSmallScreen ? 6 : 8),
              Text(
                item['title'] as String,
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: isSmallScreen ? 12 : 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 4 : 8),
          Expanded(
            child: Row(
              children: rankings.asMap().entries.map((entry) {
                final index = entry.key;
                final rank = entry.value;
                final colors = [Colors.red, Colors.orange, Colors.amber];

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: isSmallScreen ? 18 : 20,
                        height: isSmallScreen ? 18 : 20,
                        decoration: BoxDecoration(
                          color: colors[index],
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            (index + 1).toString(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: isSmallScreen ? 9 : 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        rank['age'] as String,
                        style: TextStyle(
                          fontSize: isSmallScreen ? 8 : 9,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                      ),
                      SizedBox(height: 2),
                      Text(
                        '₹ ${_formatCompactCurrency(rank['value'] as double)}',
                        style: TextStyle(
                          fontSize: isSmallScreen ? 9 : 10,
                          fontWeight: FontWeight.bold,
                          color: colors[index],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparativeCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;
    final corporate = item['corporate'] as AgeWiseOsData;
    final insurance = item['insurance'] as AgeWiseOsData;

    return Container(
      height: isSmallScreen ? 110 : 120,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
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
                size: isSmallScreen ? 16 : 18,
              ),
              SizedBox(width: isSmallScreen ? 6 : 8),
              Text(
                item['title'] as String,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 12 : 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 4 : 8),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Corporate',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen ? 10 : 12,
                        ),
                      ),
                      Text(
                        '₹ ${_formatCompactCurrency(corporate.totalOs)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '${_calculatePercentage(corporate.totalOs, corporate.totalOs + insurance.totalOs).toStringAsFixed(1)}%',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: isSmallScreen ? 8 : 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 30,
                  color: Colors.white.withOpacity(0.3),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Insurance',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen ? 10 : 12,
                        ),
                      ),
                      Text(
                        '₹ ${_formatCompactCurrency(insurance.totalOs)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '${_calculatePercentage(insurance.totalOs, corporate.totalOs + insurance.totalOs).toStringAsFixed(1)}%',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: isSmallScreen ? 8 : 10,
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

  Widget _buildTotalSummaryCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;

    return Container(
      height: isSmallScreen ? 110 : 120,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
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
                size: isSmallScreen ? 16 : 18,
              ),
              SizedBox(width: isSmallScreen ? 6 : 8),
              Text(
                item['title'] as String,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 12 : 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 4 : 8),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Total OS',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen ? 9 : 10,
                        ),
                      ),
                      Text(
                        '₹ ${_formatCompactCurrency(item['grandTotal'] as double)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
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
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen ? 9 : 10,
                        ),
                      ),
                      Text(
                        '₹ ${_formatCompactCurrency(item['netOs'] as double)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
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
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: isSmallScreen ? 9 : 10,
                        ),
                      ),
                      Text(
                        '₹ ${_formatCompactCurrency(item['onAccount'] as double)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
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

  Widget _buildKeyMetricsCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;
    final metrics = item['metrics'] as List;
    final visibleMetrics = isSmallScreen ? metrics.sublist(0, 4) : metrics;

    return Container(
      height: isSmallScreen ? 110 : 120,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (item['color'] as Color).withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: item['color'] as Color,
                size: isSmallScreen ? 16 : 18,
              ),
              SizedBox(width: isSmallScreen ? 6 : 8),
              Text(
                item['title'] as String,
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: isSmallScreen ? 12 : 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 4 : 8),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isSmallScreen ? 2 : 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 4,
                childAspectRatio: isSmallScreen ? 2.5 : 2,
              ),
              itemCount: visibleMetrics.length,
              itemBuilder: (context, index) {
                final metric = visibleMetrics[index];
                final typeColors = {
                  'corporate': Colors.blue,
                  'insurance': Colors.green,
                  'total': Colors.orange,
                };

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: typeColors[metric['type']]!.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: typeColors[metric['type']]!.withOpacity(0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Text(
                            metric['trend'] as String,
                            style: TextStyle(fontSize: isSmallScreen ? 8 : 9),
                          ),
                          SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              metric['label'] as String,
                              style: TextStyle(
                                fontSize: isSmallScreen ? 7 : 8,
                                color: Colors.black87,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '₹ ${_formatCompactCurrency(metric['value'] as double)}',
                        style: TextStyle(
                          fontSize: isSmallScreen ? 8 : 9,
                          color: typeColors[metric['type']],
                          fontWeight: FontWeight.bold,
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

  Widget _buildInsightsCard(Map<String, dynamic> item, double screenWidth) {
    final isSmallScreen = screenWidth < 400;
    final insights = item['insights'] as List;

    return Container(
      height: isSmallScreen ? 110 : 120,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                item['icon'] as IconData,
                color: Colors.white,
                size: isSmallScreen ? 16 : 18,
              ),
              SizedBox(width: isSmallScreen ? 6 : 8),
              Text(
                item['title'] as String,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSmallScreen ? 12 : 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: isSmallScreen ? 4 : 6),
          Expanded(
            child: ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: insights.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '• ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isSmallScreen ? 10 : 12,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          insights[index],
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isSmallScreen ? 9 : 11,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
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
      case 'corporate_highlight':
      case 'insurance_highlight':
        return _buildHighlightCard(item, screenWidth);
      case 'corporate_ranking':
      case 'insurance_ranking':
        return _buildRankingCard(item, screenWidth);
      case 'comparative':
        return _buildComparativeCard(item, screenWidth);
      case 'total_summary':
        return _buildTotalSummaryCard(item, screenWidth);
      case 'key_metrics':
        return _buildKeyMetricsCard(item, screenWidth);
      case 'insights':
        return _buildInsightsCard(item, screenWidth);
      default:
        return Container();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 400;

    if (_bannerItems.isEmpty) {
      return _buildFallbackBanner(screenWidth);
    }

    final currentItem = _bannerItems[_currentIndex];

    return Container(
      height: isSmallScreen ? 130 : 140,
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Column(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return SlideTransition(
                  position:
                      Tween<Offset>(
                        begin: const Offset(0.0, 0.3),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                  child: FadeTransition(opacity: animation, child: child),
                );
              },
              child: Container(
                key: ValueKey<int>(_currentIndex),
                child: _buildBannerItem(currentItem, screenWidth),
              ),
            ),
          ),

          SizedBox(height: isSmallScreen ? 4 : 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_bannerItems.length, (index) {
              return Container(
                width: isSmallScreen ? 5 : 6,
                height: isSmallScreen ? 5 : 6,
                margin: EdgeInsets.symmetric(horizontal: isSmallScreen ? 2 : 3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _currentIndex == index
                      ? (currentItem['color'] as Color)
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
      height: isSmallScreen ? 130 : 140,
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
              size: isSmallScreen ? 28 : 32,
            ),
            SizedBox(height: isSmallScreen ? 4 : 6),
            Text(
              'Analyzing Data...',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
                fontSize: isSmallScreen ? 12 : 14,
              ),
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

class _AgeWiseOsTableState extends State<AgeWiseOsTable> {
  late Future<List<AgeWiseOsData>> _futureData;

  // Filter variables
  String selectedLocation = "Pallikaranai";

  // Location mapping - Only Pallikaranai and Siruseri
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
    _loadData();
  }

  void _loadData() {
    setState(() {
      _futureData = ApiServices.getAgeWiseOsData(
        locationCodes[selectedLocation]!,
      );
      _showBanner = false;
    });
  }

  void _refreshData() {
    _loadData();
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

                // Store data for banner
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

                return _buildFixedColumnTable(
                  corporateData,
                  insuranceData,
                  totalData,
                );
              },
            ),
          ),

          // Add the banner at the bottom
          if (_showBanner &&
              _corporateData != null &&
              _insuranceData != null &&
              _totalData != null)
            ResponsiveStockMarketBanner(
              corporateData: _corporateData!,
              insuranceData: _insuranceData!,
              totalData: _totalData!,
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
                  offset: const Offset(0, 3),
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
