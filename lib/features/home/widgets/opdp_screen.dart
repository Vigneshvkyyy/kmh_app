// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';

//=============================================================================
// PAGE 1: DOCTORS LIST PAGE - ENHANCED WITH BOTTOM SEARCH BAR (NO FILTER)
//=============================================================================
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';

//=============================================================================
// PAGE 1: DOCTORS LIST PAGE - ENHANCED WITH BOTTOM SEARCH BAR (NO FILTER)
//=============================================================================
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_svg/svg.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;

class DoctorsListPage extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginDatas;

  const DoctorsListPage({
    super.key,
    required this.loginId,
    required this.loginDatas,
  });

  @override
  State<DoctorsListPage> createState() => _DoctorsListPageState();
}

class _DoctorsListPageState extends State<DoctorsListPage>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  @override
  bool get wantKeepAlive => true;

  // Animation controllers for bottom scroll animation
  late final AnimationController _bottomFadeController;
  late final Animation<double> _bottomFadeAnimation;
  late final AnimationController _bottomSlideController;
  late final Animation<Offset> _bottomSlideAnimation;

  // API Integration variables
  bool _isLoading = false;
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  String _apiResponse = '';
  bool _apiMessageShown = false;
  int _countdown = 5;
  Timer? _countdownTimer;
  bool _isFetching = false;
  String _fullApiResponse = ''; // Store full API response

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // UI controllers
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  // Data
  List<Map<String, dynamic>> doctors = [];
  List<Map<String, dynamic>> filteredDoctors = [];

  String _searchQuery = '';
  bool _isRefreshing = false;
  bool _showBottomAnimation = false; // Track when to show bottom animation

  // Colors
  final Color primaryPurple = const Color(0xFF6C47FF);
  final Color secondaryPurple = const Color(0xFF9B7BFF);
  final Color accentPurple = const Color(0xFFE9E2FF);
  final Color textPrimary = const Color(0xFF1E293B);
  final Color textSecondary = const Color(0xFF64748B);

  // Branch selection
  String selectedBranchValue = 'Pallikaranai';
  final List<String> dropdownBranch = [
    "Pallikaranai",
    "Adyar",
    "Medavakkam",
    "Siruseri",
  ];

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  DateTime? _selectedDate;

  List<Map<String, dynamic>> get filteredDoctorsList {
    if (_searchQuery.isEmpty) return filteredDoctors;
    return filteredDoctors.where((doctor) {
      final name = doctor['name']?.toString().toLowerCase() ?? '';
      final specializations =
          doctor['specializations']?.toString().toLowerCase() ?? '';
      final query = _searchQuery.toLowerCase();
      return name.contains(query) || specializations.contains(query);
    }).toList();
  }

  String get todayDateFormatted {
    final now = DateTime.now();
    return DateFormat('EEE, dd MMM yyyy').format(now);
  }

  @override
  void initState() {
    super.initState();

    // Initialize bottom animation controllers
    _bottomFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _bottomFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _bottomFadeController, curve: Curves.easeOut),
    );

    _bottomSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _bottomSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _bottomSlideController,
            curve: Curves.easeOutCubic,
          ),
        );

    _fetchDoctorsData();
    _isLoading = true;
    final now = DateTime.now();
    _selectedDate = now;

    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });

    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Add scroll listener for bottom animation
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      doctors.clear();
      filteredDoctors.clear();
      _apiResponse = '';
      if (_isConnected) {
        await _fetchDoctorsData();
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _apiResponse = 'No internet connection.';
          });
        }
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    // Check if scrolled to bottom
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    final threshold = 100.0; // Trigger animation when 100px from bottom

    if (maxScroll - currentScroll <= threshold && !_showBottomAnimation) {
      // Reached bottom, trigger animation
      setState(() {
        _showBottomAnimation = true;
      });
      _bottomFadeController.forward();
      _bottomSlideController.forward();
    } else if (maxScroll - currentScroll > threshold && _showBottomAnimation) {
      // Scrolled away from bottom, reset animation
      setState(() {
        _showBottomAnimation = false;
      });
      _bottomFadeController.reverse();
      _bottomSlideController.reverse();
    }
  }

  @override
  void dispose() {
    _bottomFadeController.dispose();
    _bottomSlideController.dispose();
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  // -------------------- Connectivity Methods --------------------
  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      developer.log("Couldn't check connectivity status: $e");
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
      await _fetchDoctorsData();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _isLoading = false;
      });
    }
  }

  // -------------------- API Methods --------------------
  Future<void> _fetchDoctorsData() async {
    if (_isFetching) return;
    _isFetching = true;

    try {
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
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await prefs.setString('loginId', widget.loginId);
      await prefs.setInt('firstId', widget.loginDatas['LoginId']);
      await prefs.setString('loginData', jsonEncode(widget.loginDatas));

      if (mounted) {
        setState(() {
          _isLoading = true;
          _sessionExpired = false;
          _appTokenExpired = false;
        });
      }

      if (_selectedDate != null) {
        final locationId =
            branchLocationMap[selectedBranchValue.trim()] ?? "300300";

        // final queryParams = {
        //   "fdate": _formatDate(_selectedDate!),
        //   "tdate": _formatDate(_selectedDate!),
        //   "locationid": locationId,
        // };

        final apiUrl = Uri(
          scheme: "http",
          host: "drkmh.net",
          port: 80,
          path: "KmhInternalsApi/aircare/v1/physicians/v1",
          // queryParameters: queryParams,
        );

        // http: //drkmh.net/KmhInternalsApi/aircare/v1/physicians/v1

        developer.log('Fetching doctors from: $apiUrl');

        try {
          final AppAuthToken = AppConstants.appAuthToken;
          final AuthToken = widget.loginDatas['UserAuthToken'] ?? '';
          final registeredBy = widget.loginDatas['LoginId']?.toString() ?? '';

          final client = HttpClient();
          client.connectionTimeout = const Duration(seconds: 30);

          final request = await client.openUrl('GET', apiUrl);

          request.headers.add(
            'AppAuthToken',
            AppAuthToken,
            preserveHeaderCase: true,
          );
          request.headers.add('AuthToken', AuthToken, preserveHeaderCase: true);
          request.headers.add(
            'registeredBy',
            registeredBy,
            preserveHeaderCase: true,
          );

          final response = await request.close();

          if (response.statusCode == 200) {
            final responseBody = await response.transform(utf8.decoder).join();

            // Store full API response
            _fullApiResponse = responseBody;

            // Print FULL API response to console
            print('\n🔵 ========== FULL API RESPONSE START ==========');
            print('🔵 Status Code: ${response.statusCode}');
            print('🔵 Response Body Length: ${responseBody.length} characters');
            print('🔵 Complete Response Body:');
            print('----------------------------------------');

            // Print the entire response
            print(responseBody);

            print('----------------------------------------');
            print('🔵 ========== FULL API RESPONSE END ==========\n');

            // Try to parse and show count
            try {
              final jsonData = json.decode(responseBody);
              int doctorCount = 0;
              if (jsonData is List) {
                doctorCount = jsonData.length;
              } else if (jsonData is Map && jsonData.containsKey('data')) {
                final dataList = jsonData['data'];
                if (dataList is List) {
                  doctorCount = dataList.length;
                }
              }
              print('🔵 Total Doctors in Response: $doctorCount');

              // Print first few items as sample
              if (jsonData is List && jsonData.isNotEmpty) {
                print('🔵 Sample First 3 Doctors:');
                for (
                  int i = 0;
                  i < (jsonData.length > 3 ? 3 : jsonData.length);
                  i++
                ) {
                  print('   Doctor ${i + 1}: ${jsonData[i]}');
                }
              }
            } catch (e) {
              print('🔴 Error parsing JSON for count: $e');
            }

            final jsonData = json.decode(responseBody);

            if (mounted) {
              setState(() {
                doctors.clear();
                filteredDoctors.clear();
                _sessionExpired = false;
                _appTokenExpired = false;

                if (jsonData is List) {
                  doctors = jsonData.map<Map<String, dynamic>>((item) {
                    return _mapDoctorData(item);
                  }).toList();
                  filteredDoctors = List.from(doctors);
                  _apiResponse = doctors.isEmpty ? 'No doctors available' : '';

                  developer.log(
                    'Parsed ${doctors.length} doctors from List response',
                  );

                  // Print first 3 doctors as sample
                  if (doctors.isNotEmpty) {
                    developer.log('Sample Doctors (First 3):');
                    for (
                      int i = 0;
                      i < (doctors.length > 3 ? 3 : doctors.length);
                      i++
                    ) {
                      developer.log(
                        'Doctor ${i + 1}: ${doctors[i]['name']} - ${doctors[i]['specializations']} - Languages: ${doctors[i]['languages']}',
                      );
                    }
                  }
                } else if (jsonData is Map && jsonData.containsKey('data')) {
                  final dataList = jsonData['data'];
                  if (dataList is List && dataList.isNotEmpty) {
                    doctors = dataList.map<Map<String, dynamic>>((item) {
                      return _mapDoctorData(item);
                    }).toList();
                    filteredDoctors = List.from(doctors);
                    _apiResponse = '';

                    developer.log(
                      'Parsed ${doctors.length} doctors from data field',
                    );

                    // Print first 3 doctors as sample
                    if (doctors.isNotEmpty) {
                      developer.log('Sample Doctors (First 3):');
                      for (
                        int i = 0;
                        i < (doctors.length > 3 ? 3 : doctors.length);
                        i++
                      ) {
                        developer.log(
                          'Doctor ${i + 1}: ${doctors[i]['name']} - ${doctors[i]['specializations']} - Languages: ${doctors[i]['languages']}',
                        );
                      }
                    }
                  } else {
                    _apiResponse = 'No doctors data available';
                    developer.log('No doctors in data field');
                  }
                } else if (jsonData is Map && jsonData['Message'] != null) {
                  _apiResponse = jsonData['Message'].toString();
                  developer.log('API Message: ${jsonData['Message']}');
                } else {
                  _apiResponse = 'No doctors available';
                  developer.log('Unexpected response format');
                }

                _apiMessageShown = false;
              });
            }
          } else if (response.statusCode == 204) {
            developer.log('API Response: 204 - No Content');
            if (mounted) {
              setState(() {
                doctors.clear();
                filteredDoctors.clear();
                _sessionExpired = false;
                _appTokenExpired = false;
                _apiResponse = 'No doctors available.';
              });
            }
          } else if (response.statusCode == 500) {
            developer.log('API Response: 500 - Server Error');
            if (mounted) {
              setState(() {
                doctors.clear();
                filteredDoctors.clear();
                _sessionExpired = false;
                _appTokenExpired = false;
                _apiResponse = 'Server error. Please try again later.';
              });
            }
          } else {
            final responseBody = await response.transform(utf8.decoder).join();
            developer.log(
              'API Response Error - Status: ${response.statusCode}',
            );
            developer.log('Error Body: $responseBody');

            final isSessionExpiry =
                response.statusCode == 401 || response.statusCode == 403;

            if (isSessionExpiry) {
              final jsonData = json.decode(responseBody);
              final errorMessage =
                  jsonData['Message']?.toString().toLowerCase() ?? '';

              if (errorMessage.contains('invalid application token') ||
                  errorMessage.contains('app token') ||
                  errorMessage.contains('application token')) {
                if (mounted) {
                  setState(() {
                    doctors.clear();
                    filteredDoctors.clear();
                    _appTokenExpired = true;
                    _sessionExpired = false;
                    _apiResponse =
                        'Application token expired. Please update the app.';
                  });
                }
              } else {
                if (mounted) {
                  setState(() {
                    doctors.clear();
                    filteredDoctors.clear();
                    _sessionExpired = true;
                    _appTokenExpired = false;
                    _apiResponse =
                        'Your session has ended. Please sign in again.';
                    _countdown = 10;
                  });
                }

                _startCountdownTimer();
              }
            } else {
              if (mounted) {
                setState(() {
                  doctors.clear();
                  filteredDoctors.clear();
                  _sessionExpired = false;
                  _appTokenExpired = false;
                  _apiResponse =
                      'Error: ${response.statusCode}. Please try again.';
                });
              }
            }
          }

          client.close();
        } on SocketException catch (e) {
          developer.log('SocketException: $e');
          if (mounted) {
            setState(() {
              _isConnected = false;
              _apiResponse = 'No internet connection.';
            });
          }
        } on HttpException catch (e) {
          developer.log('HttpException: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'Server error: ${e.message}';
            });
          }
        } on TimeoutException catch (e) {
          developer.log('TimeoutException: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'Connection timeout. Please try again.';
            });
          }
        } catch (e) {
          developer.log('Unexpected error: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'An error occurred: ${e.toString()}';
            });
          }
        }
      }
    } finally {
      _isFetching = false;
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  int _extractDoctorCount(String responseBody) {
    try {
      final jsonData = json.decode(responseBody);
      if (jsonData is List) {
        return jsonData.length;
      } else if (jsonData is Map && jsonData.containsKey('data')) {
        final dataList = jsonData['data'];
        if (dataList is List) {
          return dataList.length;
        }
      }
    } catch (e) {
      return 0;
    }
    return 0;
  }

  // Helper method to map doctor data consistently using new API data structure
  Map<String, dynamic> _mapDoctorData(dynamic item) {
    // Extract doctor name - using FirstName from API
    String doctorName = item['FirstName']?.toString() ?? '';

    // If FirstName is empty, try other possible fields
    if (doctorName.isEmpty) {
      doctorName = item['ConsultantName']?.toString() ?? '';
    }

    // Extract qualifications - using Qualification from API
    String qualifications = item['Qualification']?.toString() ?? '';

    // Extract specializations - using Specializations from API
    String specializations = item['Specializations']?.toString() ?? '';

    // Extract consultation days/time - using VisitTimes and ConsultationDay from API
    String visitTimes = item['VisitTimes']?.toString() ?? '';
    String consultationDay = item['ConsultationDay']?.toString() ?? '';

    // Combine VisitTimes and ConsultationDay for available time display
    String availableTime = '';
    if (consultationDay.isNotEmpty && visitTimes.isNotEmpty) {
      availableTime = '$consultationDay $visitTimes';
    } else if (visitTimes.isNotEmpty) {
      availableTime = visitTimes;
    } else if (consultationDay.isNotEmpty) {
      availableTime = consultationDay;
    } else {
      availableTime = item['AOPSlotTime']?.toString() ?? 'Not specified';
    }

    // Extract gender - using Gender from API
    String gender = item['Gender']?.toString()?.toLowerCase() ?? '';

    // Map gender to our expected format
    if (gender == 'm' || gender == 'male') {
      gender = 'male';
    } else if (gender == 'f' || gender == 'female') {
      gender = 'female';
    } else {
      gender = 'unknown';
    }

    // Extract languages - using Languagesknown from API
    String languages = item['Languagesknown']?.toString() ?? '';

    // Extract consultation fee - using OpConsultationFee or ODCConsultationFee from API
    double consultationFee = 0.0;
    if (item['OpConsultationFee'] != null) {
      consultationFee = item['OpConsultationFee'] is double
          ? item['OpConsultationFee']
          : (item['OpConsultationFee'] as num?)?.toDouble() ?? 0.0;
    } else if (item['ODCConsultationFee'] != null) {
      consultationFee = item['ODCConsultationFee'] is double
          ? item['ODCConsultationFee']
          : (item['ODCConsultationFee'] as num?)?.toDouble() ?? 0.0;
    } else {
      consultationFee = item['ConsultationFee'] ?? 0.0;
    }

    // Extract doctor ID - using DoctorId from API
    String doctorId = item['DoctorId']?.toString() ?? '';

    // Extract medical register number - using MedicalRegisterNo from API
    String medicalRegisterNo = item['MedicalRegisterNo']?.toString() ?? '';

    // Extract mobile number - using MobileNo from API
    String mobileNo = item['MobileNo']?.toString() ?? '';

    // Extract experience - using Experience from API
    int experience = item['Experience'] ?? 0;

    // Extract designation - using Designation from API
    String designation = item['Designation']?.toString() ?? '';

    // Extract consultant type - using ConsultantTypeDesc from API
    String consultantType = item['ConsultantTypeDesc']?.toString() ?? '';

    // Extract HMS ID - using HMSId from API
    int hmsId = item['HMSId'] ?? 0;

    // Extract image URI - using ConsultantImageUri from API
    String imageUri = item['ConsultantImageUri']?.toString() ?? '';

    // Extract visit days - using VisitDays from API
    String visitDays = item['VisitDays']?.toString() ?? '';

    // Extract current availability - using CurrentAvailability from API
    String currentAvailability = item['CurrentAvailability']?.toString() ?? '';

    // Extract fellow ship - using FellowShip from API
    String fellowShip = item['FellowShip']?.toString() ?? '';

    // Extract professional highlights - using ProfessionalHighlights from API
    String professionalHighlights =
        item['ProfessionalHighlights']?.toString() ?? '';

    // Extract awards - using AwardsAccoladates from API
    String awards = item['AwardsAccoladates']?.toString() ?? '';

    // Extract meta information
    String metaTitle = item['MetaTitle']?.toString() ?? '';
    String metaDescription = item['MetaDescription']?.toString() ?? '';

    return {
      'id': doctorId,
      'doctorId': doctorId,
      'scheduleId': item['ScheduleId']?.toString() ?? '',
      'visitId': item['VisitId']?.toString() ?? '',
      'name': doctorName,
      'firstName': item['FirstName']?.toString() ?? '',
      'qualifications': qualifications,
      'specializations': specializations,
      'specializationIds': item['Specializationids']?.toString() ?? '',
      'availableTime': availableTime,
      'visitTimes': visitTimes,
      'consultationDay': consultationDay,
      'visitDays': visitDays,
      'mobile': mobileNo,
      'gender': gender,
      'languages': languages,
      'consultationFee': consultationFee,
      'opConsultationFee': item['OpConsultationFee'] ?? 0.0,
      'odcConsultationFee': item['ODCConsultationFee'] ?? 0.0,
      'consultationStatus': item['ConsultationStatus']?.toString() ?? '',
      'patientCount': item['PatientCount'] ?? 0,
      'medicalRegisterNo': medicalRegisterNo,
      'canBook': item['CanBook'] ?? false,
      'consultationStartTime': item['ConsultationStartTime']?.toString() ?? '',
      'consultationEndTime': item['ConsultationEndTime']?.toString() ?? '',
      'consultationMode': item['ConsultationMode'] ?? 0,
      'opDuration': item['OpDuration'] ?? 0,
      'experience': experience,
      'designation': designation,
      'consultantType': consultantType,
      'consultantTypeDesc': consultantType,
      'hmsId': hmsId,
      'imageUri': imageUri,
      'consultantImageUri': imageUri,
      'currentAvailability': currentAvailability,
      'fellowShip': fellowShip,
      'professionalHighlights': professionalHighlights,
      'awards': awards,
      'metaTitle': metaTitle,
      'metaDescription': metaDescription,
      'refUId': item['RefUId'] ?? 0,
      'doctorImageName': item['Doctor_Image_Name'] ?? 0.0,
    };
  }

  void _startCountdownTimer() {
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
            MaterialPageRoute(builder: (context) => const LoginPage()),
            (route) => false,
          );
        }
      }
    });
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  Future<void> _refreshDoctors() async {
    setState(() => _isRefreshing = true);
    await _fetchDoctorsData();
    setState(() => _isRefreshing = false);
  }

  void _navigateToAppointment(Map doctor) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DoctorAppointmentPage(
          doctor: doctor,
          loginId: widget.loginId,
          loginDatas: widget.loginDatas,
        ),
      ),
    );

    developer.log('Navigate to appointment for doctor: ${doctor['name']}');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final size = MediaQuery.of(context).size;

    return WillPopScope(
      onWillPop: () async {
        if (_sessionExpired || _appTokenExpired) {
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFF),
        appBar: AppBar(
          title: const Text(
            "Doctors",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 20),
          ),
          backgroundColor: Colors.white,
          foregroundColor: textPrimary,
          elevation: 0,
          centerTitle: false,
          toolbarHeight: 56,
          actions: [
            // Branch selector
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              decoration: BoxDecoration(
                color: accentPurple,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: primaryPurple.withOpacity(0.2)),
              ),
              height: 36,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on, size: 14, color: primaryPurple),
                  const SizedBox(width: 2),
                  DropdownButton<String>(
                    value: selectedBranchValue,
                    icon: Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: primaryPurple,
                    ),
                    elevation: 4,
                    style: TextStyle(
                      color: primaryPurple,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    underline: const SizedBox(),
                    onChanged:
                        _sessionExpired || _appTokenExpired || !_isConnected
                        ? null
                        : (String? newValue) {
                            if (newValue != null) {
                              setState(() {
                                selectedBranchValue = newValue;
                              });
                              _fetchDoctorsData();
                            }
                          },
                    items: dropdownBranch.map<DropdownMenuItem<String>>((
                      String value,
                    ) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(
                          value,
                          style: const TextStyle(fontSize: 12),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            // Refresh button
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: accentPurple,
                borderRadius: BorderRadius.circular(8),
              ),
              height: 36,
              width: 36,
              child: IconButton(
                icon: _isRefreshing
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            primaryPurple,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        color: primaryPurple,
                        size: 18,
                      ),
                onPressed:
                    _isRefreshing ||
                        _sessionExpired ||
                        _appTokenExpired ||
                        !_isConnected
                    ? null
                    : _refreshDoctors,
                splashRadius: 18,
                padding: EdgeInsets.zero,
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
            : _isLoading
            ? _buildShimmerLoading()
            : RefreshIndicator(
                onRefresh: _refreshDoctors,
                color: primaryPurple,
                displacement: 10,
                strokeWidth: 2,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    // Animated Header with Doctor Count and Date
                    SliverToBoxAdapter(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        height: 60,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 300),
                          opacity: 1.0,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                              borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(20),
                                bottomRight: Radius.circular(20),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Doctor count with animation
                                TweenAnimationBuilder(
                                  duration: const Duration(milliseconds: 500),
                                  tween: Tween<double>(begin: 0, end: 1),
                                  curve: Curves.elasticOut,
                                  builder: (context, double value, child) {
                                    return Transform.scale(
                                      scale: value,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              primaryPurple.withOpacity(0.1),
                                              secondaryPurple.withOpacity(0.05),
                                            ],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            30,
                                          ),
                                          border: Border.all(
                                            color: primaryPurple.withOpacity(
                                              0.2,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.people_alt_rounded,
                                              size: 16,
                                              color: primaryPurple,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '${filteredDoctorsList.length} ${filteredDoctorsList.length == 1 ? 'Doctor' : 'Doctors'}',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: primaryPurple,
                                              ),
                                            ),
                                            if (_searchQuery.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 6,
                                                ),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: primaryPurple,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '${filteredDoctorsList.length}',
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),

                                // Today's date
                                TweenAnimationBuilder(
                                  duration: const Duration(milliseconds: 500),
                                  tween: Tween<double>(begin: 0, end: 1),
                                  curve: Curves.elasticOut,
                                  builder: (context, double value, child) {
                                    return Transform.translate(
                                      offset: Offset(0, 10 * (1 - value)),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accentPurple,
                                          borderRadius: BorderRadius.circular(
                                            30,
                                          ),
                                          border: Border.all(
                                            color: primaryPurple.withOpacity(
                                              0.3,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.calendar_today_rounded,
                                              size: 12,
                                              color: primaryPurple,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              todayDateFormatted,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: primaryPurple,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Doctors List
                    if (filteredDoctorsList.isEmpty && _apiResponse.isNotEmpty)
                      SliverFillRemaining(
                        child: Center(child: _buildMessageUI(_apiResponse)),
                      )
                    else if (filteredDoctorsList.isEmpty)
                      SliverFillRemaining(
                        child: Center(
                          child: _buildMessageUI(
                            doctors.isEmpty ? "No doctors available" : "",
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.only(
                          bottom: 100 + MediaQuery.of(context).padding.bottom,
                          top: 12,
                          left: 12,
                          right: 20,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            return TweenAnimationBuilder(
                              duration: Duration(
                                milliseconds: 400 + (index * 30),
                              ),
                              tween: Tween<double>(begin: 0, end: 1),
                              curve: Curves.easeOutCubic,
                              builder: (context, double value, child) {
                                return Opacity(
                                  opacity: value,
                                  child: Transform.translate(
                                    offset: Offset(0, 20 * (1 - value)),
                                    child: child,
                                  ),
                                );
                              },
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: _buildDoctorCard(
                                  filteredDoctorsList[index],
                                  index,
                                ),
                              ),
                            );
                          }, childCount: filteredDoctorsList.length),
                        ),
                      ),

                    // Bottom Animation when scrolling to end
                    if (filteredDoctorsList.isNotEmpty)
                      SliverToBoxAdapter(
                        child: FadeTransition(
                          opacity: _bottomFadeAnimation,
                          child: SlideTransition(
                            position: _bottomSlideAnimation,
                            child: Container(
                              margin: EdgeInsets.only(
                                bottom: 20,
                                top: 10,
                                left: 20,
                                right: 20,
                              ),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    primaryPurple.withOpacity(0.1),
                                    secondaryPurple.withOpacity(0.05),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: primaryPurple.withOpacity(0.2),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 20,
                                    color: primaryPurple,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'You\'ve reached the end',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: primaryPurple,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.arrow_upward_rounded,
                                    size: 20,
                                    color: primaryPurple,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
        bottomSheet: _sessionExpired || _appTokenExpired || !_isConnected
            ? null
            : _buildBottomSearchBar(),
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, left: 12, right: 12),
      itemCount: 5,
      physics: const BouncingScrollPhysics(),
      itemBuilder: (_, __) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        height: 165,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: primaryPurple.withOpacity(0.08),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  Widget _buildBottomSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom > 0
              ? 8
              : MediaQuery.of(context).padding.bottom + 8,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              height: 45,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: primaryPurple.withOpacity(0.2)),
                boxShadow: [
                  BoxShadow(
                    color: primaryPurple.withOpacity(0.1),
                    blurRadius: 20,
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: primaryPurple, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search by name or specialization...',
                        hintStyle: TextStyle(
                          color: textSecondary.withOpacity(0.5),
                          fontSize: 13,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _searchFocusNode.unfocus();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: accentPurple,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: primaryPurple,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String getDoctorImage(String? gender) {
    if (gender == null || gender.isEmpty) {
      return 'assets/doctor-male.svg'; // default
    }

    gender = gender.toLowerCase();

    if (gender.startsWith('f')) {
      return 'assets/images/doctor-female.svg';
    }

    return 'assets/images/doctor-male.svg';
  }

  Widget _buildDoctorCard(Map doctor, int index) {
    String gender = doctor['gender'] ?? 'unknown';
    String imageAsset;

    if (gender == 'male') {
      imageAsset = 'assets/images/doctor-male.svg';
    } else if (gender == 'female') {
      imageAsset = 'assets/images/doctor-female.svg';
    } else {
      imageAsset = 'assets/images/doctor-male.svg';
    }

    // Get available time from API data (combination of ConsultationDay and VisitTimes)
    String availableTime = doctor['availableTime'] ?? 'Not specified';

    // Format time display
    String timeOnly = availableTime;
    if (availableTime.contains(' ')) {
      timeOnly = availableTime;
    }

    // Get languages from API data
    String languages = doctor['languages'] ?? 'Not specified';

    // Get consultation fee from API data
    double consultationFee = doctor['consultationFee'] ?? 0.0;

    // Format fee display
    String feeDisplay = consultationFee > 0
        ? '₹${consultationFee.toStringAsFixed(0)}'
        : 'Contact for fee';

    // Get experience from API data
    int experience = doctor['experience'] ?? 0;
    String expDisplay = experience > 0 ? '$experience+ years' : '';

    // Get designation from API data
    String designation = doctor['designation'] ?? '';

    return GestureDetector(
      onTap: () => _navigateToAppointment(doctor),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: primaryPurple.withOpacity(0.08),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Decorative gradient
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 100,
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      primaryPurple.withOpacity(0.1),
                      Colors.transparent,
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(50),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Doctor header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Doctor image with gradient border
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [primaryPurple, secondaryPurple],
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 22,
                          backgroundColor: Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.all(6), // adjust size
                            child: SvgPicture.asset(
                              getDoctorImage(doctor['gender']),
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Doctor name and qualifications - SINGLE LINE WITH ELLIPSIS
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doctor['name'] ?? 'Unknown Doctor',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textPrimary,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              doctor['qualifications']?.isNotEmpty == true
                                  ? doctor['qualifications']
                                  : 'MBBS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (designation.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                designation,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: primaryPurple,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Info grid
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: primaryPurple.withOpacity(0.1)),
                    ),
                    child: Column(
                      children: [
                        // Row 1: Specializations - SINGLE LINE WITH ELLIPSIS
                        Row(
                          children: [
                            Expanded(
                              child: _buildInfoChip(
                                icon: Icons.medical_services_outlined,
                                label: 'Specialization',
                                value:
                                    doctor['specializations']?.isNotEmpty ==
                                        true
                                    ? doctor['specializations']
                                    : 'General',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Row 2: Available Time - Using ConsultationDay and VisitTimes from API
                        Row(
                          children: [
                            Expanded(
                              child: _buildInfoChip(
                                icon: Icons.access_time_rounded,
                                label: 'Available',
                                value: timeOnly,
                              ),
                            ),
                          ],
                        ),
                        // if (languages.isNotEmpty &&
                        //     languages != 'Not specified') ...[
                        //   const SizedBox(height: 8),
                        //   // Row 3: Languages
                        //   Row(
                        //     children: [
                        //       Expanded(
                        //         child: _buildInfoChip(
                        //           icon: Icons.language_rounded,
                        //           label: 'Languages',
                        //           value: languages,
                        //         ),
                        //       ),
                        //     ],
                        //   ),
                        // ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Schedule button
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: LinearGradient(
                        colors: [primaryPurple, secondaryPurple],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: primaryPurple.withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: () => _navigateToAppointment(doctor),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        minimumSize: const Size(double.infinity, 28),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_month_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            "Book Appointment",
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildInfoChip({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: primaryPurple.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: accentPurple,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 10, color: primaryPurple),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                    letterSpacing: 0.2,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Error UI Builders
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
              onPressed: _fetchDoctorsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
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

  Widget _buildMessageUI(String message) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildVectorImage(),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.red,
          ),
        ),
      ],
    );
  }

  Widget _buildVectorImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset(
        "assets/images/vector.jpg",
        errorBuilder: (_, __, ___) => const SizedBox(),
      ),
    );
  }

  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset(
        "assets/images/re-login.jpg",
        errorBuilder: (_, __, ___) => const SizedBox(),
      ),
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
          errorBuilder: (_, __, ___) => const SizedBox(),
        ),
      ),
    );
  }
}
//=============================================================================
// PAGE 2: DOCTOR APPOINTMENT PAGE - ENHANCED
//=============================================================================
// ONLY SPACING REDUCED — EVERYTHING ELSE SAME

// Import the PatientListPage (you'll need to create this)
// import 'patient_list_page.dart';
class DoctorAppointmentPage extends StatefulWidget {
  final Map<dynamic, dynamic> doctor;
  final String loginId;
  final Map<String, dynamic> loginDatas;

  const DoctorAppointmentPage({
    super.key,
    required this.doctor,
    required this.loginId,
    required this.loginDatas,
  });

  @override
  State<DoctorAppointmentPage> createState() => _DoctorAppointmentPageState();
}

class _DoctorAppointmentPageState extends State<DoctorAppointmentPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late AnimationController _animationController;
  late AnimationController _fabAnimationController;
  late AnimationController _tabAnimationController;

  DateTime? _selectedFromDate;
  DateTime? _selectedToDate;
  bool _isRefreshing = false;

  // API Integration variables
  bool _isLoading = false;
  bool _sessionExpired = false;
  bool _appTokenExpired = false;
  bool _isConnected = true;
  String _apiResponse = '';
  String _fullApiResponse = '';
  bool _apiMessageShown = false;
  int _countdown = 5;
  Timer? _countdownTimer;
  bool _isFetching = false;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Data lists from API only
  List<Map<String, dynamic>> todayAppointments = [];
  List<Map<String, dynamic>> upcomingAppointments = [];
  List<Map<String, dynamic>> previousAppointments = [];

  // Patient lists from API only
  List<Map<String, dynamic>> onPausePatients = [];
  List<Map<String, dynamic>> ongoingPatients = [];
  List<Map<String, dynamic>> upcomingSlotPatients = [];

  final Color primaryPurple = const Color(0xFF6C47FF);
  final Color primaryDarkPurple = const Color(0xFF5A2DFF);
  final Color successGreen = const Color(0xFF2E7D32);
  final Color warningOrange = const Color(0xFFED6C02);
  final Color errorRed = const Color(0xFFD32F2F);
  final Color pauseYellow = const Color(0xFFFFA000);
  final Color textPrimary = const Color(0xFF1E293B);
  final Color textSecondary = const Color(0xFF64748B);
  final Color glassWhite = const Color(0xFFF8FAFC).withOpacity(0.7);

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  DateTime? _selectedDate;
  String selectedBranchValue = 'Pallikaranai';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _tabController.addListener(_handleTabSelection);
    _animationController.forward();
    _fabAnimationController.forward();
    _tabAnimationController.forward();

    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );
    final now = DateTime.now();
    _selectedDate = now;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isConnected) {
        _fetchAppointmentsData();
      } else {
        setState(() {
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
      }
    });
  }

  void _handleTabSelection() {
    _tabAnimationController.reset();
    _tabAnimationController.forward();
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    _animationController.dispose();
    _fabAnimationController.dispose();
    _tabAnimationController.dispose();
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      developer.log("Couldn't check connectivity status: $e");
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
      await _fetchAppointmentsData();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchAppointmentsData() async {
    if (_isFetching) return;
    _isFetching = true;

    try {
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
          _isLoading = false;
          _apiResponse = 'No internet connection.';
        });
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isLoggedIn', true);
      await prefs.setString('loginId', widget.loginId);
      await prefs.setInt('firstId', widget.loginDatas['LoginId']);
      await prefs.setString('loginData', jsonEncode(widget.loginDatas));

      if (mounted) {
        setState(() {
          _isLoading = true;
          _sessionExpired = false;
          _appTokenExpired = false;
        });
      }

      if (_selectedDate != null) {
        final locationId =
            branchLocationMap[selectedBranchValue.trim()] ?? "300300";

        // Get the DoctorId from the doctor map passed from the first page
        String consultantId = widget.doctor['doctorId']?.toString() ?? '';

        // If doctorId is empty, try other possible fields
        if (consultantId.isEmpty) {
          consultantId = widget.doctor['id']?.toString() ?? '';
        }
        if (consultantId.isEmpty) {
          consultantId = widget.doctor['ConsultantId']?.toString() ?? '';
        }

        final queryParams = {
          "fdate": _formatDate(_selectedDate!),
          "tdate": _formatDate(_selectedDate!),
          "locationid": locationId,
          "Consultantid":
              consultantId, // Pass the DoctorId from first page as Consultantid
        };

        final apiUrl = Uri(
          scheme: "http",
          host: "111.93.118.27",
          port: 80,
          path: "KmhInternalsApi/aircare/v1/consultant/schedule/v2",
          queryParameters: queryParams,
        );

        try {
          final AppAuthToken = AppConstants.appAuthToken;
          final AuthToken = widget.loginDatas['UserAuthToken'] ?? '';
          final registeredBy = widget.loginDatas['LoginId']?.toString() ?? '';

          final client = HttpClient();
          client.connectionTimeout = const Duration(seconds: 30);

          final request = await client.openUrl('GET', apiUrl);

          request.headers.add(
            'AppAuthToken',
            AppAuthToken,
            preserveHeaderCase: true,
          );
          request.headers.add('AuthToken', AuthToken, preserveHeaderCase: true);
          request.headers.add(
            'registeredBy',
            registeredBy,
            preserveHeaderCase: true,
          );

          final response = await request.close();

          if (response.statusCode == 200) {
            final responseBody = await response.transform(utf8.decoder).join();

            _fullApiResponse = responseBody;

            print('----------------------------------------');
            print('🔵 ========== FULL API RESPONSE ==========');
            print(_fullApiResponse);
            print('----------------------------------------');

            final jsonData = json.decode(responseBody);
            print('🔵 Parsed JSON data:');
            print(jsonData);

            if (mounted) {
              setState(() {
                todayAppointments.clear();
                upcomingAppointments.clear();
                previousAppointments.clear();
                onPausePatients.clear();
                ongoingPatients.clear();
                upcomingSlotPatients.clear();

                _sessionExpired = false;
                _appTokenExpired = false;

                if (jsonData is List) {
                  _parseAppointmentsList(jsonData);
                } else if (jsonData is Map) {
                  if (jsonData.containsKey('ConsultantId') ||
                      jsonData.containsKey('ScheduleId')) {
                    _parseSingleAppointment(jsonData);
                  } else if (jsonData.containsKey('data')) {
                    final dataList = jsonData['data'];
                    if (dataList is List) {
                      _parseAppointmentsList(dataList);
                    } else if (dataList is Map) {
                      _parseSingleAppointment(dataList);
                    }
                  } else if (jsonData['Message'] != null) {
                    _apiResponse = jsonData['Message'].toString();
                    developer.log('API Message: ${jsonData['Message']}');
                  }
                }

                _apiMessageShown = false;

                if (todayAppointments.isEmpty &&
                    upcomingAppointments.isEmpty &&
                    previousAppointments.isEmpty) {
                  _apiResponse = 'No appointments available for this doctor';
                }
              });
            }
          } else if (response.statusCode == 204) {
            developer.log('API Response: 204 - No Content');
            if (mounted) {
              setState(() {
                todayAppointments.clear();
                upcomingAppointments.clear();
                previousAppointments.clear();
                _sessionExpired = false;
                _appTokenExpired = false;
                _apiResponse = 'No appointments available.';
              });
            }
          } else if (response.statusCode == 500) {
            developer.log('API Response: 500 - Server Error');
            if (mounted) {
              setState(() {
                todayAppointments.clear();
                upcomingAppointments.clear();
                previousAppointments.clear();
                _sessionExpired = false;
                _appTokenExpired = false;
                _apiResponse = 'Server error. Please try again later.';
              });
            }
          } else {
            final responseBody = await response.transform(utf8.decoder).join();
            developer.log(
              'API Response Error - Status: ${response.statusCode}',
            );
            developer.log('Error Body: $responseBody');

            final isSessionExpiry =
                response.statusCode == 401 || response.statusCode == 403;

            if (isSessionExpiry) {
              final jsonData = json.decode(responseBody);
              final errorMessage =
                  jsonData['Message']?.toString().toLowerCase() ?? '';

              if (errorMessage.contains('invalid application token') ||
                  errorMessage.contains('app token') ||
                  errorMessage.contains('application token')) {
                if (mounted) {
                  setState(() {
                    todayAppointments.clear();
                    upcomingAppointments.clear();
                    previousAppointments.clear();
                    _appTokenExpired = true;
                    _sessionExpired = false;
                    _apiResponse =
                        'Application token expired. Please update the app.';
                  });
                }
              } else {
                if (mounted) {
                  setState(() {
                    todayAppointments.clear();
                    upcomingAppointments.clear();
                    previousAppointments.clear();
                    _sessionExpired = true;
                    _appTokenExpired = false;
                    _apiResponse =
                        'Your session has ended. Please sign in again.';
                    _countdown = 10;
                  });
                }

                _startCountdownTimer();
              }
            } else {
              if (mounted) {
                setState(() {
                  todayAppointments.clear();
                  upcomingAppointments.clear();
                  previousAppointments.clear();
                  _sessionExpired = false;
                  _appTokenExpired = false;
                  _apiResponse =
                      'Error: ${response.statusCode}. Please try again.';
                });
              }
            }
          }

          client.close();
        } on SocketException catch (e) {
          developer.log('SocketException: $e');
          if (mounted) {
            setState(() {
              _isConnected = false;
              _apiResponse = 'No internet connection.';
            });
          }
        } on HttpException catch (e) {
          developer.log('HttpException: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'Server error: ${e.message}';
            });
          }
        } on TimeoutException catch (e) {
          developer.log('TimeoutException: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'Connection timeout. Please try again.';
            });
          }
        } catch (e) {
          developer.log('Unexpected error: $e');
          if (mounted) {
            setState(() {
              _apiResponse = 'An error occurred: ${e.toString()}';
            });
          }
        }
      }
    } finally {
      _isFetching = false;
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Fixed method to handle Map<dynamic, dynamic>
  void _parseSingleAppointment(Map<dynamic, dynamic> appointmentData) {
    print('🔵 Parsing single appointment:');
    print(appointmentData);

    // Convert Map<dynamic, dynamic> to Map<String, dynamic>
    Map<String, dynamic> appointment = {};
    appointmentData.forEach((key, value) {
      if (key != null) {
        appointment[key.toString()] = value;
      }
    });

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    DateTime? appointmentDate;

    if (appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        if (dateStr.contains('T')) {
          final datePart = dateStr.split('T')[0];
          final parts = datePart.split('-');
          if (parts.length == 3) {
            final year = int.parse(parts[0]);
            final month = int.parse(parts[1]);
            final day = int.parse(parts[2]);
            appointmentDate = DateTime(year, month, day);
          }
        }
      } catch (e) {
        print('Error parsing ConsultationStartTime: $e');
      }
    }

    if (appointmentDate != null) {
      if (appointmentDate.year == today.year &&
          appointmentDate.month == today.month &&
          appointmentDate.day == today.day) {
        todayAppointments.add(appointment);
        print('✅ Added to today appointments');
      } else if (appointmentDate.isAfter(today)) {
        upcomingAppointments.add(appointment);
        print('✅ Added to upcoming appointments');
      } else {
        previousAppointments.add(appointment);
        print('✅ Added to previous appointments');
      }
    } else {
      upcomingAppointments.add(appointment);
      print('✅ Added to upcoming appointments (default)');
    }
  }

  void _parseAppointmentsList(List<dynamic> appointmentsList) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    print('🔵 Parsing ${appointmentsList.length} appointments from API');

    for (var item in appointmentsList) {
      Map<String, dynamic> appointment = {};

      if (item is Map) {
        item.forEach((key, value) {
          if (key != null && value != null) {
            appointment[key.toString()] = value;
          }
        });
      }

      DateTime? appointmentDate;

      String? dateStr;

      if (item['ConsultationStartTime'] != null) {
        dateStr = item['ConsultationStartTime'].toString();
      } else if (item['ScheduleDate'] != null) {
        dateStr = item['ScheduleDate'].toString();
      } else if (item['AppointmentDate'] != null) {
        dateStr = item['AppointmentDate'].toString();
      } else if (item['Date'] != null) {
        dateStr = item['Date'].toString();
      } else if (item['date'] != null) {
        dateStr = item['date'].toString();
      }

      if (dateStr != null && dateStr.isNotEmpty) {
        try {
          if (dateStr.contains('T')) {
            final datePart = dateStr.split('T')[0];
            final parts = datePart.split('-');
            if (parts.length == 3) {
              final year = int.parse(parts[0]);
              final month = int.parse(parts[1]);
              final day = int.parse(parts[2]);
              appointmentDate = DateTime(year, month, day);
            }
          } else if (dateStr.contains('-')) {
            final parts = dateStr.split('-');
            if (parts.length == 3) {
              if (parts[0].length == 4) {
                final year = int.parse(parts[0]);
                final month = int.parse(parts[1]);
                final day = int.parse(parts[2]);
                appointmentDate = DateTime(year, month, day);
              } else {
                final day = int.parse(parts[0]);
                final month = int.parse(parts[1]);
                final year = int.parse(parts[2]);
                appointmentDate = DateTime(year, month, day);
              }
            }
          } else if (dateStr.contains('/')) {
            final parts = dateStr.split('/');
            if (parts.length == 3) {
              final day = int.parse(parts[0]);
              final month = int.parse(parts[1]);
              final year = int.parse(parts[2]);
              appointmentDate = DateTime(year, month, day);
            }
          }
        } catch (e) {
          developer.log('Error parsing date: $e');
        }
      }

      if (appointmentDate != null) {
        if (appointmentDate.year == today.year &&
            appointmentDate.month == today.month &&
            appointmentDate.day == today.day) {
          todayAppointments.add(appointment);
        } else if (appointmentDate.isAfter(today)) {
          upcomingAppointments.add(appointment);
        } else {
          previousAppointments.add(appointment);
        }
      } else {
        upcomingAppointments.add(appointment);
      }
    }

    todayAppointments.sort((a, b) {
      final aTime =
          a['AOPSlotTime']?.toString() ?? a['OPSlotTime']?.toString() ?? '';
      final bTime =
          b['AOPSlotTime']?.toString() ?? b['OPSlotTime']?.toString() ?? '';
      return aTime.compareTo(bTime);
    });

    upcomingAppointments.sort((a, b) {
      final aDate =
          a['ConsultationStartTime']?.toString() ??
          a['ScheduleDate']?.toString() ??
          a['AppointmentDate']?.toString() ??
          '';
      final bDate =
          b['ConsultationStartTime']?.toString() ??
          b['ScheduleDate']?.toString() ??
          b['AppointmentDate']?.toString() ??
          '';
      return aDate.compareTo(bDate);
    });

    previousAppointments.sort((a, b) {
      final aDate =
          a['ConsultationStartTime']?.toString() ??
          a['ScheduleDate']?.toString() ??
          a['AppointmentDate']?.toString() ??
          '';
      final bDate =
          b['ConsultationStartTime']?.toString() ??
          b['ScheduleDate']?.toString() ??
          b['AppointmentDate']?.toString() ??
          '';
      return bDate.compareTo(aDate);
    });

    developer.log('Parsed ${todayAppointments.length} today appointments');
    developer.log(
      'Parsed ${upcomingAppointments.length} upcoming appointments',
    );
    developer.log(
      'Parsed ${previousAppointments.length} previous appointments',
    );
  }

  String _getStatusCode(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('ongoing') ||
        statusLower.contains('in progress')) {
      return 'ongoing';
    } else if (statusLower.contains('pause') ||
        statusLower.contains('on hold')) {
      return 'on_pause';
    } else if (statusLower.contains('cancel')) {
      return 'cancelled';
    } else if (statusLower.contains('arrive')) {
      return 'not_arrived';
    } else if (statusLower.contains('complete') ||
        statusLower.contains('check-out')) {
      return 'completed';
    } else if (statusLower.contains('schedule')) {
      return 'scheduled';
    }
    return 'scheduled';
  }

  Color _getStatusColor(String statusCode) {
    switch (statusCode) {
      case 'ongoing':
        return successGreen;
      case 'not_arrived':
        return warningOrange;
      case 'cancelled':
        return errorRed;
      case 'on_pause':
        return pauseYellow;
      case 'completed':
        return Colors.grey;
      case 'scheduled':
        return primaryPurple;
      default:
        return textSecondary;
    }
  }

  IconData _getStatusIcon(String statusCode) {
    switch (statusCode) {
      case 'ongoing':
        return Icons.play_circle_filled_rounded;
      case 'not_arrived':
        return Icons.access_time_rounded;
      case 'cancelled':
        return Icons.cancel_rounded;
      case 'on_pause':
        return Icons.pause_circle_filled_rounded;
      case 'completed':
        return Icons.check_circle_rounded;
      case 'scheduled':
        return Icons.schedule_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  void _startCountdownTimer() {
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
            MaterialPageRoute(builder: (context) => const LoginPage()),
            (route) => false,
          );
        }
      }
    });
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  Future<void> _refreshData() async {
    setState(() {
      _isRefreshing = true;
    });

    if (_isConnected) {
      await _fetchAppointmentsData();
    } else {
      await Future.delayed(const Duration(seconds: 1));
      setState(() {
        _isRefreshing = false;
      });
    }

    _animationController.reset();
    _animationController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isTablet = size.width > 600;

    return WillPopScope(
      onWillPop: () async {
        if (_sessionExpired || _appTokenExpired) {
          return false;
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: _buildAppBar(isTablet),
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
            : GestureDetector(
                onTap: () {
                  FocusScope.of(context).unfocus();
                },
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: _buildTabBar(),
                    ),
                    Expanded(
                      child: _isLoading
                          ? _buildShimmerLoading()
                          : FadeTransition(
                              opacity: _animationController,
                              child: TabBarView(
                                controller: _tabController,
                                children: [
                                  _buildTodayAppointments(),
                                  _buildUpcomingAppointments(),
                                  _buildPreviousAppointments(),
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

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: 4,
      itemBuilder: (_, __) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        height: 280,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 600),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Container(
              margin: const EdgeInsets.only(left: 12),
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade50,
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: textPrimary,
                    size: 18,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          );
        },
      ),
      title: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 600),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - value)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.doctor['name']?.toString() ?? 'Doctor',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.doctor['specializations']?.toString() ??
                        'Specialist',
                    style: TextStyle(
                      color: textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 700),
          tween: Tween(begin: 0.0, end: 1.0),
          curve: Curves.easeOutBack,
          builder: (context, value, child) {
            return Transform.scale(
              scale: value,
              child: Container(
                margin: const EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: _isRefreshing
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              primaryPurple,
                            ),
                          ),
                        )
                      : Icon(Icons.refresh, color: textPrimary),
                  onPressed:
                      _isRefreshing ||
                          _sessionExpired ||
                          _appTokenExpired ||
                          !_isConnected
                      ? null
                      : _refreshData,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildTabBar() {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300, width: 1),
      ),
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: _tabAnimationController,
            builder: (context, child) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                margin: EdgeInsets.only(
                  left:
                      _tabController.index *
                      (MediaQuery.of(context).size.width - 32) /
                      3,
                ),
                width: (MediaQuery.of(context).size.width - 32) / 3,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [primaryPurple, primaryDarkPurple],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              );
            },
          ),
          TabBar(
            controller: _tabController,
            indicator: const BoxDecoration(),
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorPadding: EdgeInsets.zero,
            labelColor: Colors.white,
            unselectedLabelColor: textSecondary,
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            tabs: const [
              Tab(text: 'TODAY'),
              Tab(text: 'UPCOMING'),
              Tab(text: 'PREVIOUS'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTodayAppointments() {
    if (todayAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(child: _buildMessageUI(_apiResponse));
    }

    if (todayAppointments.isEmpty) {
      return Center(child: _buildMessageUI("No appointments for today"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: todayAppointments.length,
      itemBuilder: (context, index) {
        final appointment = todayAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 400 + (index * 100)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 30 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildTodayAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildTodayAppointmentCard(Map<String, dynamic> appointment) {
    final String doctorName =
        appointment['ConsultantName']?.toString() ?? 'DR.PILLAI C.V.';
    final String specializations =
        appointment['Specializations']?.toString() ?? 'Diabetology';
    final String qualification =
        appointment['Qualification']?.toString() ??
        'MBBS MD (GENERAL MEDICINE) DIPLOMATE IN DIABETOLOGY';
    final String timeSlot =
        appointment['AOPSlotTime']?.toString() ??
        appointment['OPSlotTime']?.toString() ??
        '05-Mar 8:00AM-10:00AM';
    final String status =
        appointment['ConsultationStatus']?.toString() ?? 'Check-Out';
    final String statusCode = _getStatusCode(status);
    final Color statusColor = _getStatusColor(statusCode);

    final int patientCount = appointment['PatientCount'] != null
        ? (appointment['PatientCount'] is int
              ? appointment['PatientCount']
              : int.tryParse(appointment['PatientCount'].toString()) ?? 3)
        : 3;

    final String gender = appointment['Gender']?.toString() ?? 'M';
    final String languages =
        appointment['Languagesknown']?.toString() ?? 'Tamil, English';
    final double consultationFee = appointment['ConsultationFee'] != null
        ? (appointment['ConsultationFee'] is double
              ? appointment['ConsultationFee']
              : double.tryParse(appointment['ConsultationFee'].toString()) ??
                    550.0)
        : 550.0;

    String displayTime = timeSlot;
    if (timeSlot.isNotEmpty && timeSlot.contains(' ')) {
      final parts = timeSlot.split(' ');
      if (parts.length > 1) {
        displayTime = parts.sublist(1).join(' ');
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.person, size: 12, color: statusColor),
                    ),
                    const SizedBox(width: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doctorName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          specializations,
                          style: TextStyle(fontSize: 10, color: textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        statusColor.withOpacity(0.2),
                        statusColor.withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: statusColor.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.people_rounded, size: 12, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        '$patientCount Patients',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.9),
                    Colors.grey.shade50.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withOpacity(0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: statusColor.withOpacity(0.1),
                    blurRadius: 8,
                    spreadRadius: 0,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              statusColor.withOpacity(0.15),
                              statusColor.withOpacity(0.05),
                            ],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Available Time',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: textSecondary.withOpacity(0.9),
                          letterSpacing: 0.2,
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
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      displayTime,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.9),
                    Colors.grey.shade50.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withOpacity(0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: statusColor.withOpacity(0.1),
                    blurRadius: 8,
                    spreadRadius: 0,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          statusColor.withOpacity(0.15),
                          statusColor.withOpacity(0.05),
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.school_rounded,
                      size: 14,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Qualifications',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: textSecondary.withOpacity(0.8),
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          qualification,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withOpacity(0.9),
                    Colors.grey.shade50.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withOpacity(0.5),
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.people_rounded, size: 14, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        gender == 'M' ? 'Male' : 'Female',
                        style: TextStyle(fontSize: 11, color: textPrimary),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.language_rounded,
                        size: 14,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        languages,
                        style: TextStyle(fontSize: 11, color: textPrimary),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.currency_rupee_rounded,
                        size: 14,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        consultationFee.toStringAsFixed(0),
                        style: TextStyle(fontSize: 11, color: textPrimary),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            InkWell(
              onTap: patientCount > 0
                  ? () => _navigateToPatientList(appointment)
                  : null,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _getStatusIcon(statusCode),
                      size: 14,
                      color: statusColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                    if (patientCount > 0) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 12,
                        color: statusColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingAppointments() {
    if (upcomingAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(child: _buildMessageUI(_apiResponse));
    }

    if (upcomingAppointments.isEmpty) {
      return Center(child: _buildMessageUI("No upcoming appointments"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: upcomingAppointments.length,
      itemBuilder: (context, index) {
        final appointment = upcomingAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 400 + (index * 100)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 30 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildUpcomingAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildUpcomingAppointmentCard(Map<String, dynamic> appointment) {
    final String doctorName =
        appointment['ConsultantName']?.toString() ?? 'DR.PILLAI C.V.';
    final String specializations =
        appointment['Specializations']?.toString() ?? 'Diabetology';
    final String timeSlot =
        appointment['AOPSlotTime']?.toString() ??
        appointment['OPSlotTime']?.toString() ??
        '05-Mar 8:00AM-10:00AM';

    String scheduleDate = '';
    if (appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        if (dateStr.contains('T')) {
          final parts = dateStr.split('T')[0].split('-');
          if (parts.length == 3) {
            scheduleDate = '${parts[2]}-${parts[1]}-${parts[0]}';
          }
        }
      } catch (e) {
        scheduleDate = '05-03-2026';
      }
    } else {
      scheduleDate = '05-03-2026';
    }

    final int patientCount = appointment['PatientCount'] != null
        ? (appointment['PatientCount'] is int
              ? appointment['PatientCount']
              : int.tryParse(appointment['PatientCount'].toString()) ?? 3)
        : 3;

    List<Map<String, dynamic>> slots = [];
    if (timeSlot.isNotEmpty) {
      slots.add({'time': timeSlot, 'patientCount': patientCount});
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctorName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        specializations,
                        style: TextStyle(
                          fontSize: 12,
                          color: textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (scheduleDate.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          primaryPurple.withOpacity(0.2),
                          primaryPurple.withOpacity(0.1),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: primaryPurple.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 10,
                          color: primaryPurple,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          scheduleDate,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: primaryPurple,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            ...slots.map<Widget>((slot) {
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withOpacity(0.9),
                      Colors.grey.shade50.withOpacity(0.8),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.5),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 8,
                      spreadRadius: 0,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                primaryPurple.withOpacity(0.15),
                                primaryPurple.withOpacity(0.05),
                              ],
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.access_time_rounded,
                            size: 12,
                            color: primaryPurple,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          slot['time']?.toString() ?? '',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: slot['patientCount'] > 0
                            ? primaryPurple.withOpacity(0.1)
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(16),
                        border: slot['patientCount'] > 0
                            ? Border.all(
                                color: primaryPurple.withOpacity(0.3),
                                width: 1,
                              )
                            : null,
                      ),
                      child: Text(
                        '${slot['patientCount'] ?? 0} patients',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: slot['patientCount'] > 0
                              ? primaryPurple
                              : textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),

            const SizedBox(height: 8),
            if (patientCount > 0)
              InkWell(
                onTap: () => _navigateToPatientList(appointment),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryPurple, primaryDarkPurple],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: primaryPurple.withOpacity(0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'VIEW PATIENTS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 12,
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

  Widget _buildPreviousAppointments() {
    if (previousAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(child: _buildMessageUI(_apiResponse));
    }

    if (previousAppointments.isEmpty) {
      return Center(child: _buildMessageUI("No previous appointments"));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: previousAppointments.length,
      itemBuilder: (context, index) {
        final appointment = previousAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 400 + (index * 100)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 30 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildPreviousAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildPreviousAppointmentCard(Map<String, dynamic> appointment) {
    final String doctorName =
        appointment['ConsultantName']?.toString() ?? 'DR.PILLAI C.V.';
    final String specializations =
        appointment['Specializations']?.toString() ?? 'Diabetology';

    String scheduleDate = '';
    if (appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        if (dateStr.contains('T')) {
          final parts = dateStr.split('T')[0].split('-');
          if (parts.length == 3) {
            scheduleDate = '${parts[2]}-${parts[1]}-${parts[0]}';
          }
        }
      } catch (e) {
        scheduleDate = '05-03-2026';
      }
    } else {
      scheduleDate = '05-03-2026';
    }

    final String status =
        appointment['ConsultationStatus']?.toString() ?? 'Check-Out';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                doctorName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _selectFromDate(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'From',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: textSecondary,
                                ),
                              ),
                              Text(
                                _selectedFromDate != null
                                    ? "${_selectedFromDate!.day.toString().padLeft(2, '0')}-${_selectedFromDate!.month.toString().padLeft(2, '0')}-${_selectedFromDate!.year}"
                                    : scheduleDate,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: primaryPurple,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: InkWell(
                    onTap: () => _selectToDate(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'To',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: textSecondary,
                                ),
                              ),
                              Text(
                                _selectedToDate != null
                                    ? "${_selectedToDate!.day.toString().padLeft(2, '0')}-${_selectedToDate!.month.toString().padLeft(2, '0')}-${_selectedToDate!.year}"
                                    : scheduleDate,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: primaryPurple,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      if (_selectedFromDate != null &&
                          _selectedToDate != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Filtering from ${_selectedFromDate!.day}-${_selectedFromDate!.month}-${_selectedFromDate!.year} to ${_selectedToDate!.day}-${_selectedToDate!.month}-${_selectedToDate!.year}',
                            ),
                            backgroundColor: primaryPurple,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryPurple,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Filter', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _selectedFromDate = null;
                        _selectedToDate = null;
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      side: BorderSide(color: Colors.grey.shade300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Reset',
                      style: TextStyle(
                        color: textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.event_busy_rounded,
                    size: 36,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    status,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Appointment on $scheduleDate',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectFromDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedFromDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryPurple,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedFromDate = picked;
      });
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedToDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryPurple,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedToDate = picked;
      });
    }
  }

  void _navigateToPatientList(Map<String, dynamic> appointment) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => Scaffold(
          appBar: AppBar(
            title: Text('Patient List - ${appointment['ScheduleId'] ?? ''}'),
          ),
          body: Center(child: Text('Patient List Page (To be implemented)')),
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOutCubic;
          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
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
              onPressed: _fetchAppointmentsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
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

  Widget _buildMessageUI(String message) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildVectorImage(),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.red,
          ),
        ),
      ],
    );
  }

  Widget _buildVectorImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset(
        "assets/images/vector.jpg",
        errorBuilder: (_, __, ___) => const SizedBox(),
      ),
    );
  }

  Widget _buildReLoginImage() {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.35,
      width: MediaQuery.of(context).size.width,
      child: Image.asset(
        "assets/images/re-login.jpg",
        errorBuilder: (_, __, ___) => const SizedBox(),
      ),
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
          errorBuilder: (_, __, ___) => const SizedBox(),
        ),
      ),
    );
  }
}

// //=============================================================================
// // PAGE 3: PATIENT LIST PAGE - ENHANCED WITH ACTION BUTTONS


class PatientListPage extends StatefulWidget {
  final String doctorName;
  final String specialization;
  final String date;
  final String time;
  final List<Map<String, dynamic>> patients;
  final String appointmentId;

  const PatientListPage({
    super.key,
    required this.doctorName,
    required this.specialization,
    required this.date,
    required this.time,
    required this.patients,
    required this.appointmentId,
  });

  @override
  State<PatientListPage> createState() => _PatientListPageState();
}

class _PatientListPageState extends State<PatientListPage>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late AnimationController _headerAnimationController;
  late Animation<double> _headerScaleAnimation;
  late Animation<Offset> _headerSlideAnimation;

  // Scroll controller for custom scrollbar
  late ScrollController _scrollController;
  late AnimationController _scrollbarFadeController;
  bool _isScrollbarVisible = false;
  Timer? _scrollbarTimer;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String _selectedFilter = 'All';
  bool _showFilters = false;
  bool _isRefreshing = false;

  final Color primaryPurple = const Color(0xFF6C47FF);
  final Color primaryDarkPurple = const Color(0xFF5A2DFF);
  final Color successGreen = const Color(0xFF2E7D32);
  final Color warningOrange = const Color(0xFFED6C02);
  final Color infoBlue = const Color(0xFF0288D1);
  final Color textPrimary = const Color(0xFF1E293B);
  final Color textSecondary = const Color(0xFF64748B);
  final Color backgroundLight = const Color(0xFFF8FAFC);
  final Color cardBackground = Colors.white;

  List<Map<String, dynamic>> get filteredPatients {
    if (_searchQuery.isEmpty && _selectedFilter == 'All')
      return widget.patients;

    return widget.patients.where((patient) {
      bool matchesSearch =
          _searchQuery.isEmpty ||
          patient['name'].toLowerCase().contains(_searchQuery.toLowerCase()) ||
          patient['uhid'].toLowerCase().contains(_searchQuery.toLowerCase()) ||
          patient['mobile'].contains(_searchQuery);

      bool matchesFilter =
          _selectedFilter == 'All' ||
          (_selectedFilter == 'New' && patient['isNew']) ||
          (_selectedFilter == 'Appointment' && patient['mode'] == 'A') ||
          (_selectedFilter == 'Walk-in' && patient['mode'] == 'W') ||
          (_selectedFilter == 'Visited' && patient['status'] == 'Visited') ||
          (_selectedFilter == 'Consultation' && patient['type'] == 'C') ||
          (_selectedFilter == 'Review' && patient['type'] == 'F');

      return matchesSearch && matchesFilter;
    }).toList();
  }

  int get totalPatients => widget.patients.length;
  int get appointmentPatients =>
      widget.patients.where((p) => p['mode'] == 'A').length;
  int get walkinPatients =>
      widget.patients.where((p) => p['mode'] == 'W').length;
  int get consultationPatients =>
      widget.patients.where((p) => p['type'] == 'C').length;
  int get followupPatients =>
      widget.patients.where((p) => p['type'] == 'F').length;

  int get activeFilterCount {
    int count = 0;
    if (_selectedFilter != 'All') count++;
    return count;
  }

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _headerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _headerScaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(
        parent: _headerAnimationController,
        curve: Curves.easeOutBack,
      ),
    );

    _headerSlideAnimation =
        Tween<Offset>(begin: const Offset(0, -0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _headerAnimationController,
            curve: Curves.easeOutCubic,
          ),
        );

    // Initialize scroll controller and scrollbar animation
    _scrollController = ScrollController();
    _scrollbarFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _scrollController.addListener(_onScroll);

    _animationController.forward();
    _headerAnimationController.forward();

    _searchController.addListener(_onSearchChanged);

    // Add listener to handle focus changes
    _searchFocusNode.addListener(() {
      if (!_searchFocusNode.hasFocus) {
        // Optional: Add behavior when focus is lost
      }
    });
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      if (_scrollController.position.isScrollingNotifier.value) {
        _showScrollbar();
      }
    }
  }

  void _showScrollbar() {
    if (!_isScrollbarVisible) {
      setState(() {
        _isScrollbarVisible = true;
      });
      _scrollbarFadeController.forward();
    }

    _scrollbarTimer?.cancel();
    _scrollbarTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        _scrollbarFadeController.reverse().then((_) {
          if (mounted) {
            setState(() {
              _isScrollbarVisible = false;
            });
          }
        });
      }
    });
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _headerAnimationController.dispose();
    _scrollController.dispose();
    _scrollbarFadeController.dispose();
    _scrollbarTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _toggleFilters() {
    setState(() {
      _showFilters = !_showFilters;
    });
  }

  Future<void> _refreshPatients() async {
    setState(() {
      _isRefreshing = true;
    });

    await Future.delayed(const Duration(seconds: 1));

    setState(() {
      _isRefreshing = false;
    });

    // Reset and forward animations
    _animationController.reset();
    _animationController.forward();

    // Also reset header animation to fix glitch
    _headerAnimationController.reset();
    _headerAnimationController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bool isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: backgroundLight,
      appBar: _buildAppBar(isTablet),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshPatients,
          color: primaryPurple,
          backgroundColor: Colors.white,
          child: GestureDetector(
            onTap: () {
              // Dismiss keyboard when tapping outside
              FocusScope.of(context).unfocus();
            },
            child: FadeTransition(
              opacity: _animationController,
              child: Column(
                children: [
                  _buildHeaderCard(),
                  Expanded(child: _buildPatientList()),
                ],
              ),
            ),
          ),
        ),
      ),
      // Same bottomSheet style as DoctorsListPage
      bottomSheet: _buildBottomSearchBar(size),
    );
  }

  // Exact same search bar style as DoctorsListPage
  Widget _buildBottomSearchBar(Size size) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom > 0
            ? 0
            : MediaQuery.of(context).padding.bottom,
      ),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _searchFocusNode.hasFocus
                      ? primaryPurple.withOpacity(0.35)
                      : primaryPurple.withOpacity(0.15),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                  if (_searchFocusNode.hasFocus)
                    BoxShadow(
                      color: primaryPurple.withOpacity(0.15),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: Row(
                children: [
                  // 🔍 Search Icon
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.search_rounded,
                      color: _searchFocusNode.hasFocus
                          ? primaryPurple
                          : Colors.grey.shade600,
                      size: 20,
                    ),
                  ),

                  const SizedBox(width: 8),

                  // ✍️ Input
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: textPrimary,
                        letterSpacing: 0.2,
                      ),
                      cursorColor: primaryPurple,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search patients, UHID, mobile...',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),

                  // ❌ Clear Button (Animated)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, animation) {
                      return ScaleTransition(scale: animation, child: child);
                    },
                    child: _searchController.text.isNotEmpty
                        ? GestureDetector(
                            key: const ValueKey('clear'),
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                              FocusScope.of(context).unfocus();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: primaryPurple.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: primaryPurple,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    return AppBar(
      backgroundColor: cardBackground,
      elevation: 0,
      leading: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 600),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Container(
              margin: const EdgeInsets.only(left: 12),
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade50,
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: textPrimary,
                    size: 18,
                  ),
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          );
        },
      ),
      title: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 600),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - value)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.doctorName,
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 700),
          tween: Tween(begin: 0.0, end: 1.0),
          curve: Curves.easeOutBack,
          builder: (context, value, child) {
            return Transform.scale(
              scale: value,
              child: Container(
                margin: const EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: _isRefreshing
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              primaryPurple,
                            ),
                          ),
                        )
                      : Icon(Icons.refresh, color: textPrimary),
                  onPressed: _isRefreshing ? null : _refreshPatients,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildHeaderCard() {
    return SlideTransition(
      position: _headerSlideAnimation,
      child: ScaleTransition(
        scale: _headerScaleAnimation,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryPurple, primaryDarkPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: primaryPurple.withOpacity(0.25),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.calendar_today_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.date,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: Colors.white70,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.time,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              if (_showFilters) ...[
                const SizedBox(height: 16),
                _buildFilterChips(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildFilterChip('All', primaryPurple),
          _buildFilterChip('New', infoBlue),
          _buildFilterChip('Appointment', infoBlue),
          _buildFilterChip('Walk-in', warningOrange),
          _buildFilterChip('Visited', warningOrange),
          _buildFilterChip('Consultation', primaryPurple),
          _buildFilterChip('Review', successGreen),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, Color color) {
    final isSelected = _selectedFilter == label;

    return Container(
      margin: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          setState(() => _selectedFilter = label);
        },
        backgroundColor: Colors.white.withOpacity(0.2),
        selectedColor: Colors.white,
        checkmarkColor: color,
        labelStyle: TextStyle(
          color: isSelected ? color : Colors.grey,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          fontSize: 12,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? Colors.white : Colors.white.withOpacity(0.3),
            width: 1,
          ),
        ),
      ),
    );
  }

  Widget _buildPatientList() {
    if (filteredPatients.isEmpty) {
      return _buildEmptyState();
    }

    return Stack(
      children: [
        // Main ListView
        ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          itemCount: filteredPatients.length,
          itemBuilder: (context, index) {
            final patient = filteredPatients[index];
            return _buildAnimatedPatientCard(patient, index);
          },
        ),

        // Custom Animated Scrollbar
        if (_isScrollbarVisible)
          Positioned(
            right: 4,
            top: 8,
            bottom: 8,
            child: FadeTransition(
              opacity: _scrollbarFadeController,
              child: SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0.2, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: _scrollbarFadeController,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: Container(
                  width: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.transparent,
                  ),
                  child: AnimatedBuilder(
                    animation: _scrollController,
                    builder: (context, child) {
                      if (!_scrollController.hasClients) {
                        return const SizedBox();
                      }

                      final double maxScrollExtent =
                          _scrollController.position.maxScrollExtent;
                      final double minScrollExtent =
                          _scrollController.position.minScrollExtent;
                      final double currentOffset = _scrollController.offset;
                      final double viewportHeight =
                          _scrollController.position.viewportDimension;

                      // Calculate thumb height and position
                      final double contentHeight =
                          maxScrollExtent - minScrollExtent + viewportHeight;
                      final double thumbHeight =
                          (viewportHeight / contentHeight) * viewportHeight;
                      final double thumbPosition =
                          (currentOffset / contentHeight) * viewportHeight;

                      return Container(
                        margin: EdgeInsets.only(
                          top: thumbPosition.clamp(
                            0,
                            viewportHeight - thumbHeight,
                          ),
                        ),
                        height: thumbHeight.clamp(40, viewportHeight),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              primaryPurple.withOpacity(0.5),
                              primaryDarkPurple.withOpacity(0.8),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: primaryPurple.withOpacity(0.2),
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAnimatedPatientCard(Map<String, dynamic> patient, int index) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 400 + (index * 50)),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: child,
            ),
          ),
        );
      },
      child: _buildPatientCard(patient),
    );
  }

  Widget _buildPatientCard(Map<String, dynamic> patient) {
    // Check if UHID is empty or null to determine if it's a new patient
    bool isNewPatient =
        patient['uhid'] == null || patient['uhid'].toString().trim().isEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showPatientDetails(patient),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBackground,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isNewPatient
                  ? primaryPurple.withOpacity(0.3)
                  : Colors.grey.shade100,
              width: isNewPatient ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Avatar and Basic Info
              Row(
                children: [
                  _buildPatientAvatar(patient, isNewPatient),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                patient['name'],
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: textPrimary,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // Show NEW tag only if UHID is empty
                            if (isNewPatient)
                              Container(
                                margin: const EdgeInsets.only(left: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryPurple.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: primaryPurple.withOpacity(0.3),
                                    width: 0.5,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.fiber_new_rounded,
                                      size: 10,
                                      color: primaryPurple,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'NEW',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
                                        color: primaryPurple,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isNewPatient
                                    ? 'UHID: Pending'
                                    : 'UHID: ${patient['uhid']}',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: isNewPatient
                                      ? warningOrange
                                      : textSecondary,
                                ),
                              ),
                            ),
                            _buildInfoChip(
                              Icons.cake_rounded,
                              '${patient['age']}Y • ${patient['gender']}',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),
              // Row 2: Slot and Bill
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    // LEFT SIDE (Slot)
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 12,
                            color: primaryPurple,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              patient['slot'],
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryPurple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Divider
                    Container(
                      width: 1,
                      height: 16,
                      color: Colors.grey.shade300,
                    ),

                    // RIGHT SIDE (Bill)
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Icon(
                            Icons.receipt_rounded,
                            size: 12,
                            color: textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              patient['bill'].isNotEmpty
                                  ? 'Bill: ${patient['bill']}'
                                  : 'No Bill',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 6),
              // Row 3: Mode and Type
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    // LEFT SIDE (Mode)
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            "Mode: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              patient['modeFull'],
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: patient['mode'] == 'A'
                                    ? infoBlue
                                    : warningOrange,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Divider
                    Container(
                      width: 1,
                      height: 16,
                      color: Colors.grey.shade300,
                    ),

                    // RIGHT SIDE (Type)
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            "Type: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              patient['typeFull'],
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: patient['type'] == 'C'
                                    ? primaryPurple
                                    : successGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),
              // Row 4: Action Buttons
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _showVitalsDialog(patient),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: primaryPurple.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(
                            color: primaryPurple.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.monitor_heart,
                              color: primaryPurple,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'VITALS',
                              style: TextStyle(
                                color: primaryPurple,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => _showAssessmentDialog(patient),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: successGreen.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(
                            color: successGreen.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.assignment,
                              color: successGreen,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'ASSESSMENT',
                              style: TextStyle(
                                color: successGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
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
  }

  Widget _buildPatientAvatar(Map<String, dynamic> patient, bool isNewPatient) {
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isNewPatient
              ? [warningOrange.withOpacity(0.2), primaryPurple.withOpacity(0.1)]
              : [
                  primaryPurple.withOpacity(0.2),
                  primaryDarkPurple.withOpacity(0.1),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: isNewPatient
            ? Border.all(color: warningOrange.withOpacity(0.3), width: 1)
            : null,
      ),
      child: Center(
        child: Text(
          patient['name']
              .split(' ')
              .map((e) => e.isNotEmpty ? e[0] : '')
              .take(2)
              .join()
              .toUpperCase(),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: isNewPatient ? warningOrange : primaryPurple,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(
    IconData icon,
    String text, {
    bool isHighlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 10,
            color: isHighlighted ? primaryPurple : textSecondary,
          ),
          const SizedBox(width: 2),
          Text(
            text,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? primaryPurple : textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 800),
        tween: Tween(begin: 0.0, end: 1.0),
        curve: Curves.elasticOut,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade100,
                  ),
                  child: Icon(
                    Icons.calendar_today_rounded,
                    size: 48,
                    color: Colors.grey.shade400,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No patients found',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _searchQuery.isNotEmpty
                      ? 'Try adjusting your search or filters'
                      : 'No patients match the current filters',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Checked In':
        return successGreen;
      case 'Waiting':
        return warningOrange;
      case 'Registered':
        return infoBlue;
      case 'Scheduled':
        return primaryPurple;
      case 'On Pause':
        return const Color(0xFFFFA000);
      default:
        return textSecondary;
    }
  }

  void _showPatientDetails(Map<String, dynamic> patient) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _buildPatientDetailsSheet(patient);
      },
    );
  }

  Widget _buildPatientDetailsSheet(Map<String, dynamic> patient) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _buildPatientHeader(patient),
                    const SizedBox(height: 24),
                    _buildInfoSection('Personal Information', [
                      {'label': 'UHID', 'value': patient['uhid']},
                      {'label': 'Age', 'value': '${patient['age']} Years'},
                      {'label': 'Gender', 'value': patient['genderFull']},
                      {'label': 'Mobile', 'value': patient['mobile']},
                      {'label': 'Last Visit', 'value': patient['lastVisit']},
                    ]),
                    const SizedBox(height: 20),
                    _buildInfoSection('Appointment Details', [
                      {'label': 'Time Slot', 'value': patient['slot']},
                      {
                        'label': 'Mode',
                        'value': '${patient['modeFull']} (${patient['mode']})',
                      },
                      {
                        'label': 'Type',
                        'value': '${patient['typeFull']} (${patient['type']})',
                      },
                      {'label': 'Fee', 'value': patient['consultationFee']},
                      {'label': 'Bill No.', 'value': patient['bill']},
                    ]),
                    const SizedBox(height: 20),
                    _buildVitalsSection(),
                    const SizedBox(height: 20),
                    _buildActionButtons(patient),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPatientHeader(Map<String, dynamic> patient) {
    return Row(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryPurple, primaryDarkPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Center(
            child: Text(
              '#${patient['slNo']}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                patient['name'],
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: primaryPurple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'UHID: ${patient['uhid']}',
                      style: TextStyle(
                        fontSize: 12,
                        color: primaryPurple,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection(String title, List<Map<String, String>> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: items.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item['label']!,
                      style: TextStyle(fontSize: 13, color: textSecondary),
                    ),
                    Text(
                      item['value']!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildVitalsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vitals',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _buildVitalRow(
                'Temperature',
                '98.6 °F',
                Icons.thermostat_rounded,
              ),
              const SizedBox(height: 12),
              _buildVitalRow('Pulse Rate', '72 bpm', Icons.favorite_rounded),
              const SizedBox(height: 12),
              _buildVitalRow(
                'Blood Pressure',
                '120/80 mmHg',
                Icons.speed_rounded,
              ),
              const SizedBox(height: 12),
              _buildVitalRow('SPO2', '98%', Icons.air_rounded),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVitalRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: primaryPurple.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: primaryPurple),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: textSecondary),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(Map<String, dynamic> patient) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _showAssessmentDialog(patient),
            icon: const Icon(Icons.assessment),
            label: const Text('Assessment'),
            style: ElevatedButton.styleFrom(
              backgroundColor: successGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _showVitalsDialog(patient),
            icon: const Icon(Icons.monitor_heart),
            label: const Text('Vitals'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryPurple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showAssessmentDialog(Map<String, dynamic> patient) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Assessment for ${patient['name']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Chief Complaint',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Diagnosis',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Treatment Plan',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Prescription',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Assessment saved for ${patient['name']}'),
                    backgroundColor: successGreen,
                  ),
                );
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: successGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Assessment'),
            ),
          ],
        );
      },
    );
  }

  void _showVitalsDialog(Map<String, dynamic> patient) {
    // Controllers for each vital field
    TextEditingController temperatureController = TextEditingController();
    TextEditingController pulseRateController = TextEditingController();
    TextEditingController respiratoryRateController = TextEditingController();
    TextEditingController spo2Controller = TextEditingController();
    TextEditingController systolicController = TextEditingController();
    TextEditingController diastolicController = TextEditingController();
    TextEditingController painScoreController = TextEditingController();
    TextEditingController heightController = TextEditingController();
    TextEditingController weightController = TextEditingController();

    // Error states
    ValueNotifier<String?> temperatureError = ValueNotifier(null);
    ValueNotifier<String?> pulseRateError = ValueNotifier(null);
    ValueNotifier<String?> respiratoryRateError = ValueNotifier(null);
    ValueNotifier<String?> spo2Error = ValueNotifier(null);
    ValueNotifier<String?> systolicError = ValueNotifier(null);
    ValueNotifier<String?> diastolicError = ValueNotifier(null);
    ValueNotifier<String?> painScoreError = ValueNotifier(null);

    // BMI calculator
    ValueNotifier<double> bmi = ValueNotifier(0.0);

    void calculateBMI() {
      double height = double.tryParse(heightController.text) ?? 0;
      double weight = double.tryParse(weightController.text) ?? 0;

      if (height > 0 && weight > 0) {
        // Height in cm to meters
        double heightInMeters = height / 100;
        bmi.value = weight / (heightInMeters * heightInMeters);
      } else {
        bmi.value = 0;
      }
    }

    // Add listeners for BMI calculation
    heightController.addListener(calculateBMI);
    weightController.addListener(calculateBMI);

    void resetForm() {
      temperatureController.clear();
      pulseRateController.clear();
      respiratoryRateController.clear();
      spo2Controller.clear();
      systolicController.clear();
      diastolicController.clear();
      painScoreController.clear();
      heightController.clear();
      weightController.clear();

      temperatureError.value = null;
      pulseRateError.value = null;
      respiratoryRateError.value = null;
      spo2Error.value = null;
      systolicError.value = null;
      diastolicError.value = null;
      painScoreError.value = null;

      bmi.value = 0.0;
    }

    bool validateForm() {
      bool isValid = true;

      // Temperature validation (95-106 °F)
      double? temp = double.tryParse(temperatureController.text);
      if (temp == null) {
        temperatureError.value = 'Temperature is required';
        isValid = false;
      } else if (temp < 95 || temp > 106) {
        temperatureError.value = 'Temperature should be between 95°F to 106°F';
        isValid = false;
      } else {
        temperatureError.value = null;
      }

      // Pulse rate validation (30-220 bpm)
      double? pulse = double.tryParse(pulseRateController.text);
      if (pulse == null) {
        pulseRateError.value = 'Pulse rate is required';
        isValid = false;
      } else if (pulse < 30 || pulse > 220) {
        pulseRateError.value = 'Pulse rate should be between 30 to 220 bpm';
        isValid = false;
      } else {
        pulseRateError.value = null;
      }

      // Respiratory rate validation (8-60 breaths/min)
      double? respiratory = double.tryParse(respiratoryRateController.text);
      if (respiratory == null) {
        respiratoryRateError.value = 'Respiratory rate is required';
        isValid = false;
      } else if (respiratory < 8 || respiratory > 60) {
        respiratoryRateError.value =
            'Respiratory rate should be between 8 to 60 breaths/min';
        isValid = false;
      } else {
        respiratoryRateError.value = null;
      }

      // SPO2 validation (50-100%)
      double? spo2 = double.tryParse(spo2Controller.text);
      if (spo2 == null) {
        spo2Error.value = 'SPO2 is required';
        isValid = false;
      } else if (spo2 < 50 || spo2 > 100) {
        spo2Error.value = 'SPO2 should be between 50% to 100%';
        isValid = false;
      } else {
        spo2Error.value = null;
      }

      // Systolic validation (70-250 mmHg)
      double? systolic = double.tryParse(systolicController.text);
      if (systolic == null) {
        systolicError.value = 'Systolic pressure is required';
        isValid = false;
      } else if (systolic < 70 || systolic > 250) {
        systolicError.value = 'Systolic should be between 70 and 250 mmHg';
        isValid = false;
      } else {
        systolicError.value = null;
      }

      // Diastolic validation (40-150 mmHg)
      double? diastolic = double.tryParse(diastolicController.text);
      if (diastolic == null) {
        diastolicError.value = 'Diastolic pressure is required';
        isValid = false;
      } else if (diastolic < 40 || diastolic > 150) {
        diastolicError.value = 'Diastolic should be between 40 and 150 mmHg';
        isValid = false;
      } else {
        diastolicError.value = null;
      }

      // Pain score validation (0-10)
      double? painScore = double.tryParse(painScoreController.text);
      if (painScore == null) {
        painScoreError.value = 'Pain score is required';
        isValid = false;
      } else if (painScore < 0 || painScore > 10) {
        painScoreError.value = 'Pain score must be between 0 and 10';
        isValid = false;
      } else {
        painScoreError.value = null;
      }

      return isValid;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.9,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  // Header with drag handle
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),

                  // Patient Info Header
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: primaryPurple.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.person_rounded,
                                  color: primaryPurple,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      patient['name'],
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      'UHID: ${patient['uhid']}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textSecondary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  // Vitals Form - Scrollable
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Vitals Title
                          const Text(
                            'VITALS',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Temperature
                          ValueListenableBuilder(
                            valueListenable: temperatureError,
                            builder: (context, error, child) {
                              return _buildVitalInputField(
                                'Temperature',
                                '°F',
                                true,
                                Icons.thermostat_rounded,
                                temperatureController,
                                error,
                                (value) {
                                  temperatureError.value = null;
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Pulse Rate
                          ValueListenableBuilder(
                            valueListenable: pulseRateError,
                            builder: (context, error, child) {
                              return _buildVitalInputField(
                                'Pulse Rate',
                                '/min',
                                true,
                                Icons.favorite_rounded,
                                pulseRateController,
                                error,
                                (value) {
                                  pulseRateError.value = null;
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Respiratory Rate
                          ValueListenableBuilder(
                            valueListenable: respiratoryRateError,
                            builder: (context, error, child) {
                              return _buildVitalInputField(
                                'Respiratory Rate',
                                '/min',
                                true,
                                Icons.air_rounded,
                                respiratoryRateController,
                                error,
                                (value) {
                                  respiratoryRateError.value = null;
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // SPO2
                          ValueListenableBuilder(
                            valueListenable: spo2Error,
                            builder: (context, error, child) {
                              return _buildVitalInputField(
                                'SPO2',
                                '%',
                                false,
                                Icons.bloodtype_rounded,
                                spo2Controller,
                                error,
                                (value) {
                                  spo2Error.value = null;
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Blood Pressure
                          ValueListenableBuilder(
                            valueListenable: systolicError,
                            builder: (context, systolicErr, child) {
                              return ValueListenableBuilder(
                                valueListenable: diastolicError,
                                builder: (context, diastolicErr, child) {
                                  return _buildBloodPressureField(
                                    systolicController,
                                    diastolicController,
                                    systolicErr,
                                    diastolicErr,
                                  );
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Pain Score
                          ValueListenableBuilder(
                            valueListenable: painScoreError,
                            builder: (context, error, child) {
                              return _buildVitalInputField(
                                'Pain Score',
                                '/10',
                                false,
                                Icons.heart_broken_rounded,
                                painScoreController,
                                error,
                                (value) {
                                  painScoreError.value = null;
                                },
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Height and Weight Row
                          Row(
                            children: [
                              Expanded(
                                child: _buildVitalInputField(
                                  'Height',
                                  'cm',
                                  false,
                                  Icons.height_rounded,
                                  heightController,
                                  null,
                                  (value) {},
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildVitalInputField(
                                  'Weight',
                                  'kg',
                                  false,
                                  Icons.monitor_weight_rounded,
                                  weightController,
                                  null,
                                  (value) {},
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // BMI (Auto-calculated)
                          ValueListenableBuilder(
                            valueListenable: bmi,
                            builder: (context, bmiValue, child) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'BMI',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: textSecondary,
                                      ),
                                    ),
                                    Text(
                                      bmiValue > 0
                                          ? '${bmiValue.toStringAsFixed(1)} kg/m²'
                                          : '-- kg/m²',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Bottom Buttons - Fixed at bottom
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, -5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (validateForm()) {
                                // Save vitals
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Vitals saved for ${patient['name']}',
                                    ),
                                    backgroundColor: successGreen,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                Navigator.pop(context);
                              } else {
                                // Show validation error
                                setModalState(() {});
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              backgroundColor: primaryPurple,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Submit'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              resetForm();
                              setModalState(() {});
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: BorderSide(color: Colors.grey.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Text(
                              'Reset',
                              style: TextStyle(color: textSecondary),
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
      },
    );
  }

  Widget _buildVitalInputField(
    String label,
    String unit,
    bool required,
    IconData icon,
    TextEditingController controller,
    String? errorText,
    Function(String) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
            if (required) ...[
              const SizedBox(width: 4),
              Text(
                '*',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.red.shade400,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: errorText != null
                  ? Colors.red.shade300
                  : Colors.grey.shade300,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    decoration: InputDecoration(
                      hintText: 'Enter value',
                      hintStyle: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 14,
                      ),
                      border: InputBorder.none,
                      errorText: null,
                    ),
                    keyboardType: TextInputType.number,
                  ),
                ),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 14,
                    color: textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 8),
            child: Text(
              errorText,
              style: TextStyle(fontSize: 12, color: Colors.red.shade600),
            ),
          ),
      ],
    );
  }

  Widget _buildBloodPressureField(
    TextEditingController systolicController,
    TextEditingController diastolicController,
    String? systolicError,
    String? diastolicError,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.speed_rounded, size: 16, color: primaryPurple),
            const SizedBox(width: 8),
            const Text(
              'Blood Pressure',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            Text(
              '*',
              style: TextStyle(
                fontSize: 16,
                color: Colors.red.shade400,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: systolicError != null
                            ? Colors.red.shade300
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: systolicController,
                        decoration: InputDecoration(
                          hintText: 'Systolic',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          errorText: null,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ),
                  if (systolicError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        systolicError,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.red.shade600,
                        ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '/',
                style: TextStyle(
                  fontSize: 24,
                  color: textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: diastolicError != null
                            ? Colors.red.shade300
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: diastolicController,
                        decoration: InputDecoration(
                          hintText: 'Diastolic',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          errorText: null,
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ),
                  if (diastolicError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        diastolicError,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.red.shade600,
                        ),
                        textAlign: TextAlign.left,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'mmHg',
                style: TextStyle(
                  fontSize: 14,
                  color: textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
