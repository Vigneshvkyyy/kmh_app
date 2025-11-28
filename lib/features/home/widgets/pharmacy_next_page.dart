// ignore_for_file: deprecated_member_use, unnecessary_null_comparison

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/services/api_services.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';

class PharmacyNextPage extends StatefulWidget {
  final String selectedLocation;
  final String selectedYear;
  final String selectedMonth;
  final String monthName;
  final String locationCode;
  final String locationRawData;

  const PharmacyNextPage({
    super.key,
    required this.selectedLocation,
    required this.selectedYear,
    required this.selectedMonth,
    required this.monthName,
    required this.locationCode,
    required this.locationRawData,
  });

  @override
  State<PharmacyNextPage> createState() => _PharmacyNextPageState();
}

class _PharmacyNextPageState extends State<PharmacyNextPage> {
  List<Map<String, String>> tableData = [];
  bool isLoading = true;
  String errorMessage = '';
  bool isHorizontalView = false;
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;

  // Enhanced Color Scheme - Matching DialysisPage
  final Color _primaryColor = Colors.deepPurple;
  final Color _backgroundColor = Colors.white;
  final Color _surfaceColor = Colors.grey.shade50;
  final Color _textPrimary = Colors.black87;
  final Color _borderColor = Colors.grey.shade300;
  final Color _headerBackground = Colors.deepPurple;
  final Color _rowEven = Colors.white;
  final Color _rowOdd = Colors.grey.shade50;
  final Color _summaryBackground = Colors.deepPurple.withOpacity(0.06);
  final Color _summaryText = Colors.deepPurple.shade800;
  final Color _tableHeaderBg = Colors.grey.shade100;
  final Color _dateColumnTextColor = Colors.grey.shade700;
  final Color _dataTextColor = Colors.black87;

  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _dateScrollController = ScrollController();
  final ScrollController _dataScrollController = ScrollController();

  int _countdown = 5;
  Timer? _countdownTimer;

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  static const double dateColumnWidth = 100;
  static const double walkInColumnWidth = 80;
  static const double opColumnWidth = 80;
  static const double ipColumnWidth = 90;
  static const double daycareColumnWidth = 90;
  static const double totalColumnWidth = 90;

  @override
  void initState() {
    super.initState();
    _initConnectivity();
    _fetchPharmacyData();
    print('PharmacyNextPage Received Parameters:');
    print('  - Sub Location: ${widget.selectedLocation}');
    print('  - Main Location: ${widget.locationRawData}');
    print('  - Location Code: ${widget.locationCode}');
    print('  - Year: ${widget.selectedYear}');
    print('  - Month: ${widget.selectedMonth}');
    print('  - Month Name: ${widget.monthName}');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupScrollSync();
    });
  }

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
        errorMessage = '';
        isLoading = true;
      });
      _fetchPharmacyData();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        errorMessage = 'No internet connection.';
        isLoading = false;
      });
    }
  }

  void _setupScrollSync() {
    _dateScrollController.addListener(() {
      if (_dateScrollController.hasClients &&
          _dataScrollController.hasClients &&
          _dateScrollController.offset != _dataScrollController.offset) {
        _dataScrollController.jumpTo(_dateScrollController.offset);
      }
    });

    _dataScrollController.addListener(() {
      if (_dataScrollController.hasClients &&
          _dateScrollController.hasClients &&
          _dataScrollController.offset != _dateScrollController.offset) {
        _dateScrollController.jumpTo(_dataScrollController.offset);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _verticalScrollController.dispose();
    _dateScrollController.dispose();
    _dataScrollController.dispose();
    super.dispose();
  }

  String _formatLocationForApi(String location) {
    return location.toLowerCase().replaceAll(' ', '%20');
  }

  String _getShortMonthName(String fullMonthName) {
    final monthMap = {
      'January': 'Jan',
      'February': 'Feb',
      'March': 'Mar',
      'April': 'Apr',
      'May': 'May',
      'June': 'Jun',
      'July': 'Jul',
      'August': 'Aug',
      'September': 'Sep',
      'October': 'Oct',
      'November': 'Nov',
      'December': 'Dec',
    };

    return monthMap[fullMonthName] ?? fullMonthName.substring(0, 3);
  }

  String _formatIndianCurrency(double amount) {
    if (amount == 0) return '0';

    String amountStr = amount.toStringAsFixed(0);
    bool isNegative = false;
    if (amountStr.startsWith('-')) {
      isNegative = true;
      amountStr = amountStr.substring(1);
    }

    String result = '';
    int length = amountStr.length;

    if (length <= 3) {
      result = amountStr;
    } else {
      result = amountStr.substring(length - 3);
      String remaining = amountStr.substring(0, length - 3);

      while (remaining.isNotEmpty) {
        if (remaining.length > 2) {
          result = '${remaining.substring(remaining.length - 2)},$result';
          remaining = remaining.substring(0, remaining.length - 2);
        } else {
          result = '$remaining,$result';
          remaining = '';
        }
      }
    }

    return isNegative ? '-$result' : result;
  }

  Future<void> _fetchPharmacyData() async {
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    if (mounted) {
      setState(() {
        _isConnected = currentlyConnected;
      });
    }

    if (!_isConnected && mounted) {
      setState(() {
        isLoading = false;
        errorMessage = 'No internet connection.';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = '';
      _sessionExpired = false;
      _appTokenExpired = false;
    });

    try {
      final formattedLocation = _formatLocationForApi(widget.selectedLocation);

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
          userId = firstId.toString();
        }
      } else {
        userId = userData.isNotEmpty
            ? userData['LoginId']?.toString() ?? ''
            : '';
      }

      String authToken = userData.isNotEmpty
          ? userData['UserAuthToken']?.toString() ?? ''
          : '';

      Map<String, String> queryParams = {
        "mm": widget.selectedMonth,
        "yy": widget.selectedYear,
        "location": widget.selectedLocation,
        "locationid": widget.locationCode,
      };

      print("API Query Parameters: $queryParams");

      Map<String, String> headers = {
        'AppAuthToken': AppConstants.appAuthToken,
        'AuthToken': authToken,
        'registeredBy': userId,
      };

      final apiResponse = await ApiService().get(
        ApiEndpoints.pharmacyDayWise,
        queryParams: queryParams,
        headers: headers,
      );

      if (apiResponse.statusCode == 200) {
        final List<Map<String, String>> parsedData = _parseApiResponse(
          apiResponse.responce,
        );

        if (mounted) {
          setState(() {
            tableData = parsedData;
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
          });
        }
      } else if (apiResponse.statusCode == 204) {
        if (mounted) {
          setState(() {
            tableData = [];
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'No data available for the selected period.';
          });
        }
      } else if (apiResponse.statusCode == 500) {
        if (mounted) {
          setState(() {
            tableData = [];
            isLoading = false;
            _sessionExpired = false;
            _appTokenExpired = false;
            errorMessage = 'Server error. Please try again later.';
          });
        }
      } else {
        final isAuthError =
            apiResponse.statusCode == 401 || apiResponse.statusCode == 403;

        if (isAuthError) {
          final responseBody = apiResponse.responce?.toString() ?? '';
          var errorMessage = responseBody.toLowerCase();

          if (errorMessage.contains('invalid application token') ||
              errorMessage.contains('app token') ||
              errorMessage.contains('application token')) {
            if (mounted) {
              setState(() {
                tableData = [];
                isLoading = false;
                _appTokenExpired = true;
                _sessionExpired = false;
                errorMessage =
                    'Application token expired. Please update the app.';
              });
            }
          } else {
            if (mounted) {
              setState(() {
                tableData = [];
                isLoading = false;
                _sessionExpired = true;
                _appTokenExpired = false;
                errorMessage =
                    'Your session has ended. Please sign in again to continue using the app.';
                _countdown = 10;
              });
            }

            _countdownTimer?.cancel();
            _countdownTimer = Timer.periodic(const Duration(seconds: 1), (
              timer,
            ) {
              if (_countdown > 1) {
                if (mounted) {
                  setState(() {
                    _countdown--;
                  });
                }
              } else {
                timer.cancel();
                if (mounted) {
                  _navigateToLogin();
                }
              }
            });
          }
        } else {
          if (mounted) {
            setState(() {
              tableData = [];
              isLoading = false;
              _sessionExpired = false;
              _appTokenExpired = false;
              errorMessage =
                  'Error: ${apiResponse.statusCode}. Please try again.';
            });
          }
        }
      }
    } on SocketException catch (_) {
      if (mounted) {
        setState(() {
          _isConnected = false;
          isLoading = false;
          errorMessage = 'No internet connection.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoading = false;
          _sessionExpired = false;
          _appTokenExpired = false;
          errorMessage = 'An error occurred: ${e.toString()}';
        });
      }
    }
  }

  void _navigateToLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => LoginPage()),
      (route) => false,
    );
  }

  List<Map<String, String>> _parseApiResponse(List<dynamic> apiData) {
    final List<Map<String, String>> data = [];

    for (var item in apiData) {
      final date = item['RepDate']?.toString() ?? '';
      final walkIn = _formatAmount(item['WalkInAmt'] ?? 0);
      final op = _formatAmount(item['OPAmt'] ?? 0);
      final ip = _formatAmount(item['IPAmt'] ?? 0);
      final daycare = _formatAmount(item['DaycareAmt'] ?? 0);
      final total = _formatAmount(item['TotalAmt'] ?? 0);

      data.add({
        'date': date,
        'walkIn': walkIn,
        'op': op,
        'ip': ip,
        'daycare': daycare,
        'total': total,
      });
    }

    return data;
  }

  String _formatAmount(dynamic amount) {
    if (amount == null || amount == 0 || amount == '0') {
      return '-';
    }

    double numericAmount = 0.0;

    if (amount is String) {
      numericAmount = double.tryParse(amount.replaceAll(',', '')) ?? 0.0;
    } else if (amount is int) {
      numericAmount = amount.toDouble();
    } else if (amount is double) {
      numericAmount = amount;
    } else {
      numericAmount =
          double.tryParse(amount.toString().replaceAll(',', '')) ?? 0.0;
    }

    if (numericAmount == 0) {
      return '-';
    }

    return _formatIndianCurrency(numericAmount);
  }

  Widget _buildLoadingState() {
    return Center(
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

  Widget _buildErrorState() {
    return Center(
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
            Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Text(
              errorMessage,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.red,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _fetchPharmacyData,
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
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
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
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'No data available',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppTokenExpiredUI() {
    return TokenExpiredScreen(
      message:
          'Your application is outdated. For continued access, please contact your administrator to install the latest version.',
      title: 'App Update Required',
    );
  }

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
              onPressed: _fetchPharmacyData,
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
            'Pharmacy - ${widget.locationRawData}',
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
                      : () {
                          setState(() {
                            isHorizontalView = !isHorizontalView;
                          });
                        },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isHorizontalView
                          ? Icons.screen_rotation_outlined
                          : Icons.screen_rotation_outlined,
                      size: 18,
                      color: _primaryColor,
                    ),
                  ),
                ),
              ),
            ),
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
          child: _appTokenExpired
              ? _buildAppTokenExpiredUI()
              : _sessionExpired
              ? _buildSessionExpiredUI()
              : !_isConnected
              ? _buildNoInternetUI()
              : isLoading
              ? _buildLoadingState()
              : errorMessage.isNotEmpty
              ? _buildErrorState()
              : tableData.isEmpty
              ? _buildEmptyState()
              : isHorizontalView
              ? _buildHorizontalView()
              : _buildModernVerticalView(),
        ),
      ),
    );
  }

  Widget _buildModernVerticalView() {
    final shortMonthName = _getShortMonthName(widget.monthName);

    return Column(
      children: [
        // Header Card - Matching DialysisPage design
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$shortMonthName - ${widget.selectedYear}',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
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
                  widget.locationRawData,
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
        // Table Section
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
            child: _buildModernVerticalTable(),
          ),
        ),
      ],
    );
  }

  Widget _buildModernVerticalTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dateColumnWidth = constraints.maxWidth * 0.25;
        final dataColumnWidth = (constraints.maxWidth - dateColumnWidth) / 5;

        return Row(
          children: [
            // Fixed Date Column
            Container(
              width: dateColumnWidth,
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: _borderColor)),
              ),
              child: Column(
                children: [
                  // Date Header
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: _tableHeaderBg,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'DATE',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        color: _textPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  // Date Data Rows
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dateScrollController,
                      child: Column(
                        children: tableData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final backgroundColor = index % 2 == 0
                              ? _rowEven
                              : _rowOdd;
                          final bool isLastRow = index == tableData.length - 1;

                          // Check if this is a total/average row
                          final isTotalRow =
                              data['date']?.toLowerCase().contains('total') ??
                              false;
                          final isAverageRow =
                              data['date']?.toLowerCase().contains('average') ??
                              false;
                          final isSpecialRow = isTotalRow || isAverageRow;

                          return Container(
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSpecialRow
                                  ? _summaryBackground
                                  : backgroundColor,
                              border: Border(
                                bottom: isLastRow
                                    ? BorderSide.none
                                    : BorderSide(
                                        color: _borderColor,
                                        width: 0.5,
                                      ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                _formatDateWithoutYear(data['date']!),
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  color: isSpecialRow
                                      ? _summaryText
                                      : _dateColumnTextColor,
                                  fontSize: 10,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Scrollable Data Columns
            Expanded(
              child: Column(
                children: [
                  // Data Headers
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: _tableHeaderBg,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildHeaderCell('WALK-IN', dataColumnWidth),
                        _buildHeaderCell('OP', dataColumnWidth),
                        _buildHeaderCell('IP', dataColumnWidth),
                        _buildHeaderCell('DAYCARE', dataColumnWidth),
                        _buildHeaderCell('TOTAL', dataColumnWidth),
                      ],
                    ),
                  ),
                  // Data Rows
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _dataScrollController,
                      child: Column(
                        children: tableData.asMap().entries.map((entry) {
                          final index = entry.key;
                          final data = entry.value;
                          final backgroundColor = index % 2 == 0
                              ? _rowEven
                              : _rowOdd;
                          final bool isLastRow = index == tableData.length - 1;

                          // Check if this is a total/average row
                          final isTotalRow =
                              data['date']?.toLowerCase().contains('total') ??
                              false;
                          final isAverageRow =
                              data['date']?.toLowerCase().contains('average') ??
                              false;
                          final isSpecialRow = isTotalRow || isAverageRow;

                          return Container(
                            height: 46,
                            decoration: BoxDecoration(
                              color: isSpecialRow
                                  ? _summaryBackground
                                  : backgroundColor,
                              border: Border(
                                bottom: isLastRow
                                    ? BorderSide.none
                                    : BorderSide(
                                        color: _borderColor,
                                        width: 0.5,
                                      ),
                              ),
                            ),
                            child: Row(
                              children: [
                                _buildDataCell(
                                  data['walkIn']!,
                                  dataColumnWidth,
                                  isSpecialRow ? _summaryText : _dataTextColor,
                                ),
                                _buildDataCell(
                                  data['op']!,
                                  dataColumnWidth,
                                  isSpecialRow ? _summaryText : _dataTextColor,
                                ),
                                _buildDataCell(
                                  data['ip']!,
                                  dataColumnWidth,
                                  isSpecialRow ? _summaryText : _dataTextColor,
                                ),
                                _buildDataCell(
                                  data['daycare']!,
                                  dataColumnWidth,
                                  isSpecialRow ? _summaryText : _dataTextColor,
                                ),
                                _buildDataCell(
                                  data['total']!,
                                  dataColumnWidth,
                                  isSpecialRow ? _summaryText : _dataTextColor,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHorizontalView() {
    final screenSize = MediaQuery.of(context).size;
    final shortMonthName = _getShortMonthName(widget.monthName);

    return SizedBox(
      width: screenSize.width,
      height: screenSize.height,
      child: RotatedBox(
        quarterTurns: 1,
        child: SizedBox(
          width: screenSize.height,
          height: screenSize.width,
          child: Column(
            children: [
              // Header Card for Horizontal View
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.selectedYear} - $shortMonthName',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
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
                        widget.locationRawData,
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
              // Table Section for Horizontal View
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
                      // Table Header
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _tableHeaderBg,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(12),
                            topRight: Radius.circular(12),
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: dateColumnWidth,
                              child: Center(
                                child: Text(
                                  'DATE',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: _textPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: walkInColumnWidth,
                              child: Center(
                                child: Text(
                                  'WALK-IN',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: _textPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: opColumnWidth,
                              child: Center(
                                child: Text(
                                  'OP',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: _textPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: ipColumnWidth,
                              child: Center(
                                child: Text(
                                  'IP',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: _textPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: daycareColumnWidth,
                              child: Center(
                                child: Text(
                                  'DAYCARE',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: _textPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: totalColumnWidth,
                              child: Center(
                                child: Text(
                                  'TOTAL',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                    color: _textPrimary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Table Data
                      Expanded(
                        child: ListView.builder(
                          itemCount: tableData.length,
                          itemBuilder: (context, index) {
                            final data = tableData[index];
                            final backgroundColor = index % 2 == 0
                                ? _rowEven
                                : _rowOdd;
                            final bool isLastRow =
                                index == tableData.length - 1;

                            // Check if this is a total/average row
                            final isTotalRow =
                                data['date']?.toLowerCase().contains('total') ??
                                false;
                            final isAverageRow =
                                data['date']?.toLowerCase().contains(
                                  'average',
                                ) ??
                                false;
                            final isSpecialRow = isTotalRow || isAverageRow;

                            return Container(
                              height: 46,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSpecialRow
                                    ? _summaryBackground
                                    : backgroundColor,
                                border: Border(
                                  bottom: isLastRow
                                      ? BorderSide.none
                                      : BorderSide(
                                          color: _borderColor,
                                          width: 0.5,
                                        ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: dateColumnWidth,
                                    child: Center(
                                      child: Text(
                                        _formatDateWithoutYear(data['date']!),
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          color: isSpecialRow
                                              ? _summaryText
                                              : _dateColumnTextColor,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: walkInColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['walkIn']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          color: isSpecialRow
                                              ? _summaryText
                                              : _dataTextColor,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: opColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['op']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          color: isSpecialRow
                                              ? _summaryText
                                              : _dataTextColor,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: ipColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['ip']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          color: isSpecialRow
                                              ? _summaryText
                                              : _dataTextColor,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: daycareColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['daycare']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          color: isSpecialRow
                                              ? _summaryText
                                              : _dataTextColor,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: totalColumnWidth,
                                    child: Center(
                                      child: Text(
                                        data['total']!,
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                          color: isSpecialRow
                                              ? _summaryText
                                              : _dataTextColor,
                                          fontSize: 10,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            fontSize: 10, // Changed from 11 to 10
            color: _textPrimary,
            letterSpacing: 0.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaleFactor: 1.0, // Prevents system text scaling
        ),
      ),
    );
  }

  Widget _buildDataCell(String text, double width, Color textColor) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: textColor,
            fontSize: 10,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  String _formatDateWithoutYear(String date) {
    // Remove the year part from dates like "01 Nov 2025" to "01 Nov"
    if (date.contains(' ')) {
      List<String> parts = date.split(' ');
      if (parts.length >= 2) {
        // Take only the first two parts (day and month)
        return '${parts[0]} ${parts[1]}';
      }
    }
    return date;
  }
}
