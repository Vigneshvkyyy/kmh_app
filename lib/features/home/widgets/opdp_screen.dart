// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/core/widgets/animated_dropdown_location.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;

//=============================================================================
// PAGE 1: DOCTORS LIST PAGE - ENHANCED WITH BOTTOM SEARCH BAR (NO FILTER)
//=============================================================================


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

  // Simple scroll controller
  late final ScrollController _scrollController;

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
  String _fullApiResponse = '';
  bool _isRefreshing = false;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // UI controllers
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Data
  List<Map<String, dynamic>> doctors = [];
  List<Map<String, dynamic>> filteredDoctors = [];

  String _searchQuery = '';

  // Colors - Deep Purple theme (matching DoctorAppointmentPage)
  final Color primaryPurple = const Color(0xFF673AB7); // Deep Purple
  final Color secondaryPurple = const Color(0xFF9575CD); // Light Deep Purple
  final Color accentPurple = const Color(0xFFEDE7F6); // Very light purple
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

  // Dropdown animation state
  bool _isDropdownExpanded = false;

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  DateTime? _selectedDate;

  // Animation for doctor cards
  late AnimationController _cardsAnimationController;
  List<Animation<double>> _cardAnimations = [];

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

  @override
  void initState() {
    super.initState();

    // Simple scroll controller - no complex listeners
    _scrollController = ScrollController();

    _cardsAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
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

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _connectivitySubscription?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    _cardsAnimationController.dispose();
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

        final apiUrl = Uri(
          scheme: "http",
          host: "drkmh.net",
          port: 80,
          path: "KmhInternalsApi/aircare/v1/physicians/v1",
          queryParameters: {'locationid': locationId},
        );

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

            _fullApiResponse = responseBody;

            print('\n🔵 ========== FULL API RESPONSE START ==========');
            print('🔵 Status Code: ${response.statusCode}');
            print('🔵 Response Body Length: ${responseBody.length} characters');
            print('🔵 Complete Response Body:');
            print('----------------------------------------');
            print(responseBody);
            print('----------------------------------------');
            print('🔵 ========== FULL API RESPONSE END ==========\n');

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

              // Animate cards after data load
              _cardsAnimationController.reset();
              _cardsAnimationController.forward();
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

  Map<String, dynamic> _mapDoctorData(dynamic item) {
    String doctorName = item['FirstName']?.toString() ?? '';
    if (doctorName.isEmpty) {
      doctorName = item['ConsultantName']?.toString() ?? '';
    }

    String qualifications = item['Qualification']?.toString() ?? '';
    String specializations = item['Specializations']?.toString() ?? '';
    String visitTimes = item['VisitTimes']?.toString() ?? '';
    String consultationDay = item['ConsultationDay']?.toString() ?? '';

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

    String gender = item['Gender']?.toString()?.toLowerCase() ?? '';
    if (gender == 'm' || gender == 'male') {
      gender = 'male';
    } else if (gender == 'f' || gender == 'female') {
      gender = 'female';
    } else {
      gender = 'unknown';
    }

    String languages = item['Languagesknown']?.toString() ?? '';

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

    String doctorId = item['DoctorId']?.toString() ?? '';
    String medicalRegisterNo = item['MedicalRegisterNo']?.toString() ?? '';
    String mobileNo = item['MobileNo']?.toString() ?? '';
    int experience = item['Experience'] ?? 0;
    String designation = item['Designation']?.toString() ?? '';
    String consultantType = item['ConsultantTypeDesc']?.toString() ?? '';
    int hmsId = item['HMSId'] ?? 0;
    String imageUri = item['ConsultantImageUri']?.toString() ?? '';
    String visitDays = item['VisitDays']?.toString() ?? '';
    String currentAvailability = item['CurrentAvailability']?.toString() ?? '';
    String fellowShip = item['FellowShip']?.toString() ?? '';
    String professionalHighlights =
        item['ProfessionalHighlights']?.toString() ?? '';
    String awards = item['AwardsAccoladates']?.toString() ?? '';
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
          backgroundColor: Colors.white,
          foregroundColor: textPrimary,
          elevation: 0,
          centerTitle: false,
          toolbarHeight: 56, // Original height kept
          actions: [
            // Location dropdown with original sizing
            SizedBox(
              width: 160,
              height: 60,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                constraints: const BoxConstraints(maxWidth: 140),
                child: AnimatedFancyDropdown2(
                  selectedValue: selectedBranchValue,
                  items: dropdownBranch,
                  isExpanded: _isDropdownExpanded,
                  onExpand: () {
                    setState(() {
                      _isDropdownExpanded = !_isDropdownExpanded;
                    });
                  },
                  onChanged: (newValue) {
                    setState(() {
                      selectedBranchValue = newValue;
                      _isDropdownExpanded = false;
                    });
                    _fetchDoctorsData();
                  },
                  errorText: null,
                  label: null,
                ),
              ),
            ),
            // Doctor count field with original sizing
            if (filteredDoctorsList.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: primaryPurple.withOpacity(0.2)),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.people_alt_rounded,
                      size: 14,
                      color: primaryPurple,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${filteredDoctorsList.length}',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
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
            ? Center(child: CircularProgressIndicator(color: primaryPurple))
            : RefreshIndicator(
                onRefresh: _refreshDoctors,
                color: primaryPurple,
                displacement: 10,
                strokeWidth: 2,
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  thickness: 6,
                  radius: const Radius.circular(10),
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: [
                      if (filteredDoctorsList.isEmpty &&
                          _apiResponse.isNotEmpty)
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
                              final animation = CurvedAnimation(
                                parent: _cardsAnimationController,
                                curve: Interval(
                                  (index / filteredDoctorsList.length) * 0.5,
                                  ((index + 1) / filteredDoctorsList.length) *
                                          0.5 +
                                      0.5,
                                  curve: Curves.easeOutCubic,
                                ),
                              );

                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.1),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: _buildDoctorCard(
                                      filteredDoctorsList[index],
                                      index,
                                    ),
                                  ),
                                ),
                              );
                            }, childCount: filteredDoctorsList.length),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        bottomSheet: _sessionExpired || _appTokenExpired || !_isConnected
            ? null
            : _buildBottomSearchBar(),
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
                        margin: const EdgeInsets.only(left: 4),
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
      return 'assets/doctor-male.svg';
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

    String availableTime = doctor['availableTime'] ?? 'Not specified';
    String timeOnly = availableTime;
    if (availableTime.contains(' ')) {
      timeOnly = availableTime;
    }

    String languages = doctor['languages'] ?? 'Not specified';
    double consultationFee = doctor['consultationFee'] ?? 0.0;
    String feeDisplay = consultationFee > 0
        ? '₹${consultationFee.toStringAsFixed(0)}'
        : 'Contact for fee';
    int experience = doctor['experience'] ?? 0;
    String expDisplay = experience > 0 ? '$experience+ years' : '';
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: primaryPurple.withOpacity(0.1),
                        backgroundImage:
                            (doctor['imageUri'] != null &&
                                doctor['imageUri'].toString().isNotEmpty)
                            ? NetworkImage(doctor['imageUri'])
                            : null,
                        child:
                            (doctor['imageUri'] == null ||
                                doctor['imageUri'].toString().isEmpty)
                            ? Text(
                                (doctor['name'] ?? 'U').trim()[0].toUpperCase(),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: primaryPurple,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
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
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: primaryPurple.withOpacity(0.1)),
                    ),
                    child: Column(
                      children: [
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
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
                            "View slots",
                            style: TextStyle(
                              fontSize: 12,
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
                    style: TextStyle(color: primaryPurple),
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
// PAGE 2: DOCTOR APPOINTMENT PAGE - ENHANCED WITH UPDATED DATE HANDLING
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================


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
  late AnimationController _tabSlideController;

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

  // Modern, clean color palette - Deep Purple primary
  final Color primaryColor = const Color(0xFF673AB7); // Deep Purple
  final Color primaryDark = const Color(0xFF512DA8); // Darker Deep Purple
  final Color primaryLight = const Color(0xFF9575CD); // Light Deep Purple
  final Color accentGreen = const Color(0xFF059669); // Success green
  final Color accentOrange = const Color(0xFFD97706); // Warning orange
  final Color accentRed = const Color(0xFFDC2626); // Error red
  final Color neutralWhite = Colors.white;
  final Color neutralBackground = const Color(0xFFF8FAFC); // Soft background
  final Color neutralCard = Colors.white;
  final Color neutralBorder = const Color(0xFFE2E8F0); // Light border
  final Color textDark = const Color(0xFF1E293B); // Dark text
  final Color textMedium = const Color(0xFF64748B); // Medium text
  final Color textLight = const Color(0xFF94A3B8); // Light text
  final Color shadowColor = const Color(0x1A000000); // Subtle shadow
  final Color greyBackground = const Color(0xFFF1F5F9); // Grey background

  final Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };

  DateTime? _selectedDate;
  String selectedBranchValue = 'Pallikaranai';

  // Get today's date but with year fixed to 2025
  DateTime get _todayDate {
    final now = DateTime.now();
    return DateTime(2025, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _tabSlideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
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
    _tabSlideController.forward();

    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    // Set selectedDate to today's date with year 2025
    _selectedDate = _todayDate;

    // Set default from and to dates for previous tab (6 days before today)
    _selectedFromDate = _todayDate.subtract(const Duration(days: 6));
    _selectedToDate = _todayDate.subtract(const Duration(days: 1));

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
    _tabSlideController.reset();
    _tabSlideController.forward();

    // When tab changes, fetch data with appropriate date parameters
    if (_isConnected && mounted) {
      _fetchAppointmentsData();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabSelection);
    _tabController.dispose();
    _animationController.dispose();
    _fabAnimationController.dispose();
    _tabAnimationController.dispose();
    _tabSlideController.dispose();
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

  // Get date parameters based on selected tab
  Map<String, String> _getTabDateParams() {
    switch (_tabController.index) {
      case 0: // TODAY tab - today's date with year 2025
        return {
          'fromDate': _formatDate(_todayDate),
          'toDate': _formatDate(_todayDate),
        };

      case 1: // UPCOMING tab - tomorrow to 6 days from tomorrow
        final upcomingFromDate = _todayDate.add(const Duration(days: 1));
        final upcomingToDate = _todayDate.add(const Duration(days: 7));
        return {
          'fromDate': _formatDate(upcomingFromDate),
          'toDate': _formatDate(upcomingToDate),
        };

      case 2: // PREVIOUS tab - 6 days before today to yesterday
        if (_selectedFromDate != null && _selectedToDate != null) {
          return {
            'fromDate': _formatDate(_selectedFromDate!),
            'toDate': _formatDate(_selectedToDate!),
          };
        } else {
          // Default to 6 days before today to yesterday
          final previousFromDate = _todayDate.subtract(const Duration(days: 6));
          final previousToDate = _todayDate.subtract(const Duration(days: 1));
          return {
            'fromDate': _formatDate(previousFromDate),
            'toDate': _formatDate(previousToDate),
          };
        }

      default:
        return {
          'fromDate': _formatDate(_todayDate),
          'toDate': _formatDate(_todayDate),
        };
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

        // Get the DoctorId from the doctor map passed from first page
        String consultantId = widget.doctor['doctorId']?.toString() ?? '';

        // If doctorId is empty, try other possible field names
        if (consultantId.isEmpty) {
          consultantId = widget.doctor['DoctorId']?.toString() ?? '';
        }
        if (consultantId.isEmpty) {
          consultantId = widget.doctor['id']?.toString() ?? '';
        }

        // Get date parameters based on current tab
        final dateParams = _getTabDateParams();

        final queryParams = {
          "fdate": dateParams['fromDate']!,
          "tdate": dateParams['toDate']!,
          "locationid": locationId,
          "Consultantid": consultantId,
        };

        final apiUrl = Uri(
          scheme: "http",
          host: "111.93.118.27",
          port: 80,
          path: "KmhInternalsApi/aircare/v1/consultant/schedule/v2",
          queryParameters: queryParams,
        );

        developer.log('Fetching appointments for ConsultantId: $consultantId');
        developer.log('Tab: ${_tabController.index}');
        developer.log(
          'Date range: ${dateParams['fromDate']} to ${dateParams['toDate']}',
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
                // Clear appropriate lists based on current tab
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }

                // Clear other lists as needed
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

                // Set appropriate message based on current tab
                if (_tabController.index == 0 && todayAppointments.isEmpty) {
                  _apiResponse =
                      'No appointments for ${_formatDate(_todayDate)}';
                } else if (_tabController.index == 1 &&
                    upcomingAppointments.isEmpty) {
                  final fromDate = _formatDate(
                    _todayDate.add(const Duration(days: 1)),
                  );
                  final toDate = _formatDate(
                    _todayDate.add(const Duration(days: 7)),
                  );
                  _apiResponse =
                      'No upcoming appointments from $fromDate to $toDate';
                } else if (_tabController.index == 2 &&
                    previousAppointments.isEmpty) {
                  if (_selectedFromDate != null && _selectedToDate != null) {
                    _apiResponse =
                        'No previous appointments for selected date range';
                  } else {
                    _apiResponse =
                        'Select date range and click Filter to view previous appointments';
                  }
                }
              });
            }
          } else if (response.statusCode == 204) {
            developer.log('API Response: 204 - No Content');
            if (mounted) {
              setState(() {
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }
                _sessionExpired = false;
                _appTokenExpired = false;

                if (_tabController.index == 2 &&
                    _selectedFromDate != null &&
                    _selectedToDate != null) {
                  _apiResponse =
                      'No appointments found for selected date range.';
                } else if (_tabController.index == 0) {
                  _apiResponse =
                      'No appointments for ${_formatDate(_todayDate)}';
                } else if (_tabController.index == 1) {
                  final fromDate = _formatDate(
                    _todayDate.add(const Duration(days: 1)),
                  );
                  final toDate = _formatDate(
                    _todayDate.add(const Duration(days: 7)),
                  );
                  _apiResponse =
                      'No upcoming appointments from $fromDate to $toDate';
                } else if (_tabController.index == 2) {
                  _apiResponse =
                      'Select date range and click Filter to view previous appointments';
                } else {
                  _apiResponse = 'No appointments available.';
                }
              });
            }
          } else if (response.statusCode == 400) {
            // Handle 400 error specifically
            final responseBody = await response.transform(utf8.decoder).join();
            developer.log('API Response: 400 - Bad Request');
            developer.log('Error Body: $responseBody');

            if (mounted) {
              setState(() {
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }
                _sessionExpired = false;
                _appTokenExpired = false;

                if (_tabController.index == 2) {
                  if (_selectedFromDate != null && _selectedToDate != null) {
                    _apiResponse =
                        'No appointments found for selected date range.';
                  } else {
                    _apiResponse =
                        'Select date range and click Filter to view previous appointments';
                  }
                } else {
                  _apiResponse =
                      'Unable to fetch appointments. Please try again.';
                }
              });
            }
          } else if (response.statusCode == 500) {
            developer.log('API Response: 500 - Server Error');
            if (mounted) {
              setState(() {
                if (_tabController.index == 0) {
                  todayAppointments.clear();
                } else if (_tabController.index == 1) {
                  upcomingAppointments.clear();
                } else if (_tabController.index == 2) {
                  previousAppointments.clear();
                }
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
                    if (_tabController.index == 0) {
                      todayAppointments.clear();
                    } else if (_tabController.index == 1) {
                      upcomingAppointments.clear();
                    } else if (_tabController.index == 2) {
                      previousAppointments.clear();
                    }
                    _appTokenExpired = true;
                    _sessionExpired = false;
                    _apiResponse =
                        'Application token expired. Please update the app.';
                  });
                }
              } else {
                if (mounted) {
                  setState(() {
                    if (_tabController.index == 0) {
                      todayAppointments.clear();
                    } else if (_tabController.index == 1) {
                      upcomingAppointments.clear();
                    } else if (_tabController.index == 2) {
                      previousAppointments.clear();
                    }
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
                  if (_tabController.index == 0) {
                    todayAppointments.clear();
                  } else if (_tabController.index == 1) {
                    upcomingAppointments.clear();
                  } else if (_tabController.index == 2) {
                    previousAppointments.clear();
                  }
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

    _categorizeAppointment(appointment);
  }

  void _parseAppointmentsList(List<dynamic> appointmentsList) {
    print('🔵 Parsing ${appointmentsList.length} appointments from API');

    for (var item in appointmentsList) {
      Map<String, dynamic> appointment = {};

      // Fix: Properly extract data from the item which is already a Map
      if (item is Map) {
        // Convert all keys to String and keep values
        item.forEach((key, value) {
          if (key != null) {
            appointment[key.toString()] = value;
          }
        });
      }

      // If appointment is empty, try to parse differently
      if (appointment.isEmpty && item is Map) {
        appointment = Map<String, dynamic>.from(item);
      }

      _categorizeAppointment(appointment);
    }

    // Sort appointments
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

    print('📊 FINAL COUNTS:');
    print('📊 Today: ${todayAppointments.length}');
    print('📊 Upcoming: ${upcomingAppointments.length}');
    print('📊 Previous: ${previousAppointments.length}');
  }

  void _categorizeAppointment(Map<String, dynamic> appointment) {
    // Use today's date with year 2025 for comparison
    final todayDateTime = DateTime(
      _todayDate.year,
      _todayDate.month,
      _todayDate.day,
    );

    DateTime? appointmentDate;

    // Try to get date from ConsultationStartTime (primary source)
    if (appointment.containsKey('ConsultationStartTime') &&
        appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        print('🔍 Processing ConsultationStartTime: $dateStr');

        if (dateStr.contains('T')) {
          final datePart = dateStr.split('T')[0];
          final parts = datePart.split('-');
          if (parts.length == 3) {
            final year = int.parse(parts[0]);
            final month = int.parse(parts[1]);
            final day = int.parse(parts[2]);
            appointmentDate = DateTime(year, month, day);
            print(
              '✅ Parsed date from ConsultationStartTime: $year-$month-$day',
            );
          }
        }
      } catch (e) {
        print('❌ Error parsing ConsultationStartTime: $e');
      }
    }

    // If no date found, try AOPSlotTime or OPSlotTime
    if (appointmentDate == null) {
      String? slotTime =
          appointment['AOPSlotTime']?.toString() ??
          appointment['OPSlotTime']?.toString();

      if (slotTime != null && slotTime.isNotEmpty) {
        try {
          // Format like "09-Mar 10:30AM- 2:00PM"
          final parts = slotTime.split(' ');
          if (parts.isNotEmpty) {
            final datePart = parts[0]; // "09-Mar"
            final dateParts = datePart.split('-');
            if (dateParts.length == 2) {
              final day = int.parse(dateParts[0]);
              final monthStr = dateParts[1];

              // Convert month abbreviation to number
              int month = _getMonthNumber(monthStr);

              if (month > 0) {
                // Use year from today's date (2025)
                final year = _todayDate.year;
                appointmentDate = DateTime(year, month, day);
                print('✅ Parsed date from slot time: $year-$month-$day');
              }
            }
          }
        } catch (e) {
          print('❌ Error parsing slot time: $e');
        }
      }
    }

    if (appointmentDate != null) {
      print(
        '📅 Appointment date: ${appointmentDate.year}-${appointmentDate.month}-${appointmentDate.day}',
      );
      print(
        '📅 Today date: ${todayDateTime.year}-${todayDateTime.month}-${todayDateTime.day}',
      );

      if (appointmentDate.year == todayDateTime.year &&
          appointmentDate.month == todayDateTime.month &&
          appointmentDate.day == todayDateTime.day) {
        todayAppointments.add(appointment);
        print(
          '✅ Added to TODAY appointments: ${appointment['ConsultantName']}',
        );
      } else if (appointmentDate.isAfter(todayDateTime)) {
        upcomingAppointments.add(appointment);
        print(
          '✅ Added to UPCOMING appointments: ${appointment['ConsultantName']}',
        );
      } else {
        previousAppointments.add(appointment);
        print(
          '✅ Added to PREVIOUS appointments: ${appointment['ConsultantName']} (Date: ${appointmentDate.year}-${appointmentDate.month}-${appointmentDate.day})',
        );
      }
    } else {
      print(
        '⚠️ Could not parse date for appointment: ${appointment['ConsultantName']}',
      );
      // If we can't parse date, don't add to any list
    }
  }

  int _getMonthNumber(String monthAbbr) {
    switch (monthAbbr.toLowerCase()) {
      case 'jan':
        return 1;
      case 'feb':
        return 2;
      case 'mar':
        return 3;
      case 'apr':
        return 4;
      case 'may':
        return 5;
      case 'jun':
        return 6;
      case 'jul':
        return 7;
      case 'aug':
        return 8;
      case 'sep':
        return 9;
      case 'oct':
        return 10;
      case 'nov':
        return 11;
      case 'dec':
        return 12;
      default:
        return 0;
    }
  }

  String _getFormattedTimeRange(Map<String, dynamic> appointment) {
    String startTime = '';
    String endTime = '';

    if (appointment.containsKey('ConsultationStartTime') &&
        appointment['ConsultationStartTime'] != null) {
      try {
        final dateStr = appointment['ConsultationStartTime'].toString();
        if (dateStr.contains('T')) {
          final timePart = dateStr.split('T')[1];
          if (timePart.length >= 5) {
            // Convert 24-hour format to 12-hour format with AM/PM
            final hourMin = timePart.substring(0, 5).split(':');
            int hour = int.parse(hourMin[0]);
            final minute = hourMin[1];
            final period = hour >= 12 ? 'PM' : 'AM';
            if (hour > 12) hour -= 12;
            if (hour == 0) hour = 12;
            startTime = '$hour:$minute $period';
          }
        }
      } catch (e) {
        print('Error parsing start time: $e');
      }
    }

    if (appointment.containsKey('ConsultationEndTime') &&
        appointment['ConsultationEndTime'] != null) {
      try {
        final dateStr = appointment['ConsultationEndTime'].toString();
        if (dateStr.contains('T')) {
          final timePart = dateStr.split('T')[1];
          if (timePart.length >= 5) {
            // Convert 24-hour format to 12-hour format with AM/PM
            final hourMin = timePart.substring(0, 5).split(':');
            int hour = int.parse(hourMin[0]);
            final minute = hourMin[1];
            final period = hour >= 12 ? 'PM' : 'AM';
            if (hour > 12) hour -= 12;
            if (hour == 0) hour = 12;
            endTime = '$hour:$minute $period';
          }
        }
      } catch (e) {
        print('Error parsing end time: $e');
      }
    }

    if (startTime.isNotEmpty && endTime.isNotEmpty) {
      return '$startTime - $endTime';
    } else {
      return appointment['AOPSlotTime']?.toString() ??
          appointment['OPSlotTime']?.toString() ??
          'Time not available';
    }
  }

  String _getFormattedDate(String? dateTimeStr) {
    if (dateTimeStr == null || dateTimeStr.isEmpty) return '';

    try {
      if (dateTimeStr.contains('T')) {
        final datePart = dateTimeStr.split('T')[0];
        final parts = datePart.split('-');
        if (parts.length == 3) {
          return '${parts[2]}-${parts[1]}-${parts[0]}';
        }
      }
    } catch (e) {
      print('Error formatting date: $e');
    }
    return dateTimeStr;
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

  // Unified color - always use primary color for all statuses
  Color _getStatusColor(String statusCode) {
    return primaryColor; // Same primary color for all statuses
  }

  // Unified icon - use same icon style
  IconData _getStatusIcon(String statusCode) {
    return Icons.event_available_rounded; // Unified icon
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
        backgroundColor: neutralBackground,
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
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: _buildImprovedTabBar(),
                    ),
                    Expanded(
                      child: _isLoading
                          ? _buildShimmerLoading()
                          : FadeTransition(
                              opacity: _animationController,
                              child: SlideTransition(
                                position:
                                    Tween<Offset>(
                                      begin: const Offset(0.1, 0),
                                      end: Offset.zero,
                                    ).animate(
                                      CurvedAnimation(
                                        parent: _tabSlideController,
                                        curve: Curves.easeOutCubic,
                                      ),
                                    ),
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
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  // Improved Tab Bar with better UI design, animations, and no bottom line
 // Improved Tab Bar with better UI design, animations, and no bottom line
  Widget _buildImprovedTabBar() {
    return Container(
      height: 48, // Reduced from 56 to 48
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(14), // Slightly reduced radius
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Animated sliding background
          AnimatedBuilder(
            animation: _tabAnimationController,
            builder: (context, child) {
              final screenWidth = MediaQuery.of(context).size.width - 40;
              final tabWidth = screenWidth / 3;
              final leftPosition = _tabController.index * tabWidth;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                margin: EdgeInsets.only(left: leftPosition),
                width: tabWidth,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [primaryColor, primaryDark],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              );
            },
          ),

          // Tab buttons
          Row(
            children: List.generate(3, (index) {
              final isSelected = _tabController.index == index;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_tabController.index != index) {
                      _tabController.animateTo(index);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: Center(
                      // Added Center widget
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Content
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: isSelected ? 1.1 : 1.0,
                                duration: const Duration(milliseconds: 200),
                                child: Icon(
                                  index == 0
                                      ? Icons.today_rounded
                                      : index == 1
                                      ? Icons.upcoming_rounded
                                      : Icons.history_rounded,
                                  size: 16, // Reduced from 18
                                  color: isSelected ? neutralWhite : textMedium,
                                ),
                              ),
                              const SizedBox(width: 6), // Reduced from 8
                              AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 200),
                                style: TextStyle(
                                  fontSize: 12, // Reduced from 14
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected ? neutralWhite : textMedium,
                                  letterSpacing: 0.3,
                                ),
                                child: Text(
                                  index == 0
                                      ? 'TODAY'
                                      : index == 1
                                      ? 'UPCOMING'
                                      : 'PREVIOUS',
                                ),
                              ),
                            ],
                          ),

                          // Ripple effect on tap
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    if (_tabController.index != index) {
                                      _tabController.animateTo(index);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  splashColor: isSelected
                                      ? neutralWhite.withOpacity(0.2)
                                      : primaryColor.withOpacity(0.1),
                                  highlightColor: Colors.transparent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      itemBuilder: (context, index) {
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 500 + (index * 100)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: neutralWhite,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            height: 14,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 100,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(bool isTablet) {
    return AppBar(
      backgroundColor: neutralWhite,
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
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: neutralBackground,
              ),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: textDark,
                  size: 18,
                ),
                onPressed: () => Navigator.pop(context),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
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
                      color: textDark,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.doctor['specializations']?.toString() ??
                        'Specialist',
                    style: TextStyle(
                      color: textMedium,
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
        // Location chip
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primaryColor.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on_rounded, size: 14, color: primaryColor),
                const SizedBox(width: 4),
                Text(
                  selectedBranchValue,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTodayAppointments() {
    if (todayAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(child: _buildEmptyState(_apiResponse, Icons.today_rounded));
    }

    if (todayAppointments.isEmpty) {
      return Center(
        child: _buildEmptyState(
          "No appointments for ${_formatDate(_todayDate)}",
          Icons.today_rounded,
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: todayAppointments.length,
      itemBuilder: (context, index) {
        final appointment = todayAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 300 + (index * 50)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildTodayAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildTodayAppointmentCard(Map<String, dynamic> appointment) {
    final String timeRange = _getFormattedTimeRange(appointment);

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

    final String scheduleDate = _getFormattedDate(
      appointment['ConsultationStartTime']?.toString(),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            // Status indicator bar - using primary color
            Container(
              height: 4,
              decoration: BoxDecoration(color: primaryColor),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Header with patient count
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.people_rounded,
                              size: 14,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$patientCount Patients',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: neutralBackground,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          scheduleDate,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: textMedium,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Time slot
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.access_time_rounded,
                          color: primaryColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Consultation Time',
                              style: TextStyle(
                                fontSize: 12,
                                color: textMedium,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              timeRange,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Action button - using primary color
                  InkWell(
                    onTap: patientCount > 0
                        ? () => _navigateToPatientList(
                            appointment,
                            widget.doctor['name']?.toString() ?? 'Doctor',
                            widget.doctor['specializations']?.toString() ?? '',
                            scheduleDate,
                            timeRange,
                          )
                        : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _getStatusIcon(statusCode),
                            color: neutralWhite,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            status.toUpperCase(),
                            style: TextStyle(
                              color: neutralWhite,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                          if (patientCount > 0) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.arrow_forward_rounded,
                              color: neutralWhite,
                              size: 16,
                            ),
                          ],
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

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: neutralBackground,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: neutralBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: primaryColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingAppointments() {
    if (upcomingAppointments.isEmpty && _apiResponse.isNotEmpty) {
      return Center(
        child: _buildEmptyState(_apiResponse, Icons.upcoming_rounded),
      );
    }

    if (upcomingAppointments.isEmpty) {
      final fromDate = _formatDate(_todayDate.add(const Duration(days: 1)));
      final toDate = _formatDate(_todayDate.add(const Duration(days: 7)));
      return Center(
        child: _buildEmptyState(
          "No upcoming appointments from $fromDate to $toDate",
          Icons.upcoming_rounded,
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: upcomingAppointments.length,
      itemBuilder: (context, index) {
        final appointment = upcomingAppointments[index];
        return TweenAnimationBuilder<double>(
          duration: Duration(milliseconds: 300 + (index * 50)),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0.0, end: 1.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 20 * (1 - value)),
              child: Opacity(opacity: value, child: child),
            );
          },
          child: _buildUpcomingAppointmentCard(appointment),
        );
      },
    );
  }

  Widget _buildUpcomingAppointmentCard(Map<String, dynamic> appointment) {
    final String timeRange = _getFormattedTimeRange(appointment);

    String scheduleDate = _getFormattedDate(
      appointment['ConsultationStartTime']?.toString(),
    );

    final int patientCount = appointment['PatientCount'] != null
        ? (appointment['PatientCount'] is int
              ? appointment['PatientCount']
              : int.tryParse(appointment['PatientCount'].toString()) ?? 3)
        : 3;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 12,
                        color: primaryColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        scheduleDate,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: patientCount > 0
                        ? primaryColor.withOpacity(0.1)
                        : neutralBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.people_rounded,
                        size: 12,
                        color: patientCount > 0 ? primaryColor : textLight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$patientCount',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: patientCount > 0 ? primaryColor : textLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Time slot
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.access_time_rounded,
                    color: primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Consultation Time',
                        style: TextStyle(
                          fontSize: 12,
                          color: textMedium,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        timeRange,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Action button
            if (patientCount > 0)
              InkWell(
                onTap: () => _navigateToPatientList(
                  appointment,
                  widget.doctor['name']?.toString() ?? 'Doctor',
                  widget.doctor['specializations']?.toString() ?? '',
                  scheduleDate,
                  timeRange,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'VIEW PATIENTS',
                        style: TextStyle(
                          color: neutralWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: neutralWhite,
                        size: 16,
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
      return Center(
        child: _buildEmptyState(_apiResponse, Icons.history_rounded),
      );
    }

    if (previousAppointments.isEmpty) {
      return Center(
        child: _buildEmptyState(
          _selectedFromDate != null && _selectedToDate != null
              ? "No previous appointments"
              : "Select date range",
          Icons.history_rounded,
        ),
      );
    }

    return Column(
      children: [
        // Date range filter
        Padding(
          padding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: neutralWhite,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _selectPreviousFromDate(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: neutralBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: neutralBorder),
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
                                      fontSize: 10,
                                      color: textMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _selectedFromDate != null
                                        ? "${_selectedFromDate!.day.toString().padLeft(2, '0')}/${_selectedFromDate!.month.toString().padLeft(2, '0')}/${_selectedFromDate!.year}"
                                        : 'Select',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textDark,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () => _selectPreviousToDate(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: neutralBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: neutralBorder),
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
                                      fontSize: 10,
                                      color: textMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _selectedToDate != null
                                        ? "${_selectedToDate!.day.toString().padLeft(2, '0')}/${_selectedToDate!.month.toString().padLeft(2, '0')}/${_selectedToDate!.year}"
                                        : 'Select',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: textDark,
                                    ),
                                  ),
                                ],
                              ),
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          if (_selectedFromDate != null &&
                              _selectedToDate != null) {
                            _fetchPreviousAppointments();
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text(
                                  'Please select both dates',
                                  style: TextStyle(fontSize: 13),
                                ),
                                backgroundColor: primaryColor,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: neutralWhite,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'APPLY FILTER',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _selectedFromDate = _todayDate.subtract(
                              const Duration(days: 6),
                            );
                            _selectedToDate = _todayDate.subtract(
                              const Duration(days: 1),
                            );
                            _fetchPreviousAppointments();
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: neutralBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'RESET',
                          style: TextStyle(
                            color: textMedium,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            letterSpacing: 0.5,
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
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: previousAppointments.length,
            itemBuilder: (context, index) {
              final appointment = previousAppointments[index];
              return TweenAnimationBuilder<double>(
                duration: Duration(milliseconds: 300 + (index * 50)),
                curve: Curves.easeOutCubic,
                tween: Tween(begin: 0.0, end: 1.0),
                builder: (context, value, child) {
                  return Transform.translate(
                    offset: Offset(0, 20 * (1 - value)),
                    child: Opacity(opacity: value, child: child),
                  );
                },
                child: _buildPreviousAppointmentCard(appointment),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPreviousAppointmentCard(Map<String, dynamic> appointment) {
    String scheduleDate = _getFormattedDate(
      appointment['ConsultationStartTime']?.toString(),
    );

    final String timeRange = _getFormattedTimeRange(appointment);

    final String status =
        appointment['ConsultationStatus']?.toString() ?? 'Check-Out';
    final String statusCode = _getStatusCode(status);
    final Color statusColor = _getStatusColor(statusCode);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: neutralWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ),
                Text(
                  scheduleDate,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textMedium,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Time slot
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: neutralBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.access_time_rounded,
                    color: primaryColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    timeRange,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textDark,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Date picker methods
  Future<void> _selectPreviousFromDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedFromDate ?? _todayDate.subtract(const Duration(days: 6)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2026),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
              onPrimary: neutralWhite,
              surface: neutralWhite,
              onSurface: textDark,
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

  Future<void> _selectPreviousToDate(BuildContext context) async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          _selectedToDate ?? _todayDate.subtract(const Duration(days: 1)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2026),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: primaryColor,
              onPrimary: neutralWhite,
              surface: neutralWhite,
              onSurface: textDark,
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

  Future<void> _fetchPreviousAppointments() async {
    if (_selectedFromDate == null || _selectedToDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select both dates'),
          backgroundColor: primaryColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (_selectedFromDate!.isAfter(_selectedToDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('From date must be before To date'),
          backgroundColor: primaryColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    await _fetchAppointmentsData();
  }

  void _navigateToPatientList(
    Map<String, dynamic> appointment,
    String doctorName,
    String specialization,
    String date,
    String time,
  ) {
    // Extract physicianVisitId from appointment
    String physicianVisitId =
        appointment['PhysicianVisitId']?.toString() ??
        appointment['physicianVisitId']?.toString() ??
        appointment['VisitId']?.toString() ??
        appointment['visitId']?.toString() ??
        appointment['ScheduleId']?.toString() ??
        appointment['AppointmentId']?.toString() ??
        '';

    print(
      '📍 Navigating to PatientListPage with physicianVisitId: $physicianVisitId',
    );

    List<Map<String, dynamic>> samplePatients = [
      {
        'slNo': 1,
        'name': 'John Doe',
        'uhid': 'UHID001',
        'age': 45,
        'gender': 'M',
        'genderFull': 'Male',
        'mobile': '9876543210',
        'lastVisit': '12 Mar 2024',
        'slot': '10:30 AM',
        'bill': 'INV001',
        'mode': 'A',
        'modeFull': 'Appointment',
        'type': 'C',
        'typeFull': 'Consultation',
        'consultationFee': '₹500',
        'status': 'Checked In',
      },
      {
        'slNo': 2,
        'name': 'Jane Smith',
        'uhid': 'UHID002',
        'age': 32,
        'gender': 'F',
        'genderFull': 'Female',
        'mobile': '9876543211',
        'lastVisit': '15 Mar 2024',
        'slot': '11:00 AM',
        'bill': 'INV002',
        'mode': 'A',
        'modeFull': 'Appointment',
        'type': 'F',
        'typeFull': 'Follow-up',
        'consultationFee': '₹400',
        'status': 'Waiting',
      },
      {
        'slNo': 3,
        'name': 'Robert Johnson',
        'uhid': 'UHID003',
        'age': 58,
        'gender': 'M',
        'genderFull': 'Male',
        'mobile': '9876543212',
        'lastVisit': '10 Mar 2024',
        'slot': '11:30 AM',
        'bill': 'INV003',
        'mode': 'W',
        'modeFull': 'Walk-in',
        'type': 'C',
        'typeFull': 'Consultation',
        'consultationFee': '₹600',
        'status': 'In Consultation',
      },
    ];

    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            PatientListPage(
              doctorName: doctorName,
              specialization: specialization,
              date: date,
              time: time,
              patients: samplePatients,
              appointmentId:
                  appointment['ScheduleId']?.toString() ??
                  appointment['AppointmentId']?.toString() ??
                  '',
              physicianVisitId: physicianVisitId,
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

  Widget _buildEmptyState(String message, IconData icon) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 40, color: primaryColor.withOpacity(0.5)),
        ),
        const SizedBox(height: 20),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: textMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildSessionExpiredUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_clock_rounded,
                size: 40,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "Session Expired",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Please sign in again",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: textMedium),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: textDark,
                  ),
                  children: [
                    const TextSpan(text: "Redirecting in "),
                    TextSpan(
                      text: "$_countdown s",
                      style: TextStyle(color: primaryColor),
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
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off_rounded,
                size: 40,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              "No Internet Connection",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Please check your connection and try again",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: textMedium),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _fetchAppointmentsData,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: neutralWhite,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              child: const Text(
                "RETRY",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
//=============================================================================
// PAGE 3: PATIENT LIST PAGE - ENHANCED WITH ACTION BUTTONS






class PatientListPage extends StatefulWidget {
  final String doctorName;
  final String specialization;
  final String date;
  final String time;
  final List<Map<String, dynamic>> patients;
  final String appointmentId;
  final String physicianVisitId;

  const PatientListPage({
    super.key,
    required this.doctorName,
    required this.specialization,
    required this.date,
    required this.time,
    required this.patients,
    required this.appointmentId,
    required this.physicianVisitId,
  });

  @override
  State<PatientListPage> createState() => _PatientListPageState();
}

class _PatientListPageState extends State<PatientListPage>
    with TickerProviderStateMixin {
  late final ScrollController _scrollController;

  late AnimationController _animationController;
  late AnimationController _headerAnimationController;
  late Animation<double> _headerScaleAnimation;
  late Animation<Offset> _headerSlideAnimation;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  String _selectedFilter = 'All';
  bool _showFilters = false;
  bool _isRefreshing = false;

  // API Integration variables
  bool _isLoading = true;
  bool _isConnected = true;
  String _apiResponse = '';
  String _apiErrorDetails = '';
  bool _isFetching = false;

  // New API data for OutPatientAppointments
  List<Map<String, dynamic>> _appointmentsList = [];
  bool _isLoadingAppointments = false;

  // Store appointments for each patient
  Map<String, List<Map<String, dynamic>>> _patientAppointmentsMap = {};

  // Store vitals data for each patient (key: admissionId)
  Map<String, Map<String, dynamic>> _patientVitalsMap = {};

  // Token management variables
  bool _isRefreshingToken = false;
  String? _currentAccessToken;
  String? _currentRefreshToken;
  int _retryCount = 0;
  static const int maxRetries = 2;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  // Data lists from API
  List<Map<String, dynamic>> _apiPatients = [];

  // Track API call status for debugging
  Map<String, bool> _apiCallStatus = {
    'PatientList': false,
    'RefreshToken': false,
    'OutPatientAppointments': false,
    'Vitals': false,
  };

  // Deep Purple color scheme
  final Color primaryPurple = const Color(0xFF673AB7);
  final Color primaryDarkPurple = const Color(0xFF512DA8);
  final Color successGreen = const Color(0xFF2E7D32);
  final Color warningOrange = const Color(0xFFED6C02);
  final Color infoBlue = const Color(0xFF0288D1);
  final Color textPrimary = const Color(0xFF1E293B);
  final Color textSecondary = const Color(0xFF64748B);
  final Color textLight = const Color(0xFF94A3B8);
  final Color backgroundLight = const Color(0xFFF8FAFC);
  final Color cardBackground = Colors.white;
  final Color greyBorder = const Color(0xFFE2E8F0);
  final Color greyBackground = const Color(0xFFF1F5F9);

  List<Map<String, dynamic>> get filteredPatients {
    if (_apiPatients.isEmpty) return [];

    if (_searchQuery.isEmpty && _selectedFilter == 'All') return _apiPatients;

    return _apiPatients.where((patient) {
      String name = patient['patientName']?.toString() ?? '';
      String uhid = patient['uhid']?.toString() ?? '';
      String mobile = patient['mobileNo']?.toString() ?? '';

      bool matchesSearch =
          _searchQuery.isEmpty ||
          name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          uhid.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          mobile.contains(_searchQuery);

      bool matchesFilter =
          _selectedFilter == 'All' ||
          (_selectedFilter == 'New' &&
              (patient['uhid'] == null ||
                  patient['uhid'].toString().isEmpty)) ||
          (_selectedFilter == 'Appointment' &&
              patient['bookingMode'] == 'Appointment') ||
          (_selectedFilter == 'Walk-in' &&
              patient['bookingMode'] == 'Walk-In') ||
          (_selectedFilter == 'Visited' &&
              patient['att_Status'] == 'Visited') ||
          (_selectedFilter == 'Consultation' &&
              patient['purposeofVisit'] == 'C') ||
          (_selectedFilter == 'Review' && patient['purposeofVisit'] == 'F');

      return matchesSearch && matchesFilter;
    }).toList();
  }

  int get totalPatients => _apiPatients.length;
  int get appointmentPatients =>
      _apiPatients.where((p) => p['bookingMode'] == 'Appointment').length;
  int get walkinPatients =>
      _apiPatients.where((p) => p['bookingMode'] == 'Walk-In').length;
  int get consultationPatients =>
      _apiPatients.where((p) => p['purposeofVisit'] == 'C').length;
  int get followupPatients =>
      _apiPatients.where((p) => p['purposeofVisit'] == 'F').length;

  int get activeFilterCount {
    int count = 0;
    if (_selectedFilter != 'All') count++;
    return count;
  }

  @override
  void initState() {
    super.initState();

    _scrollController = ScrollController();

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

    _animationController.forward();
    _headerAnimationController.forward();

    _searchController.addListener(_onSearchChanged);
    _searchFocusNode.addListener(() {});

    _initConnectivity();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isConnected) {
        _callAllAPIs();
      } else {
        setState(() {
          _isLoading = false;
          _apiResponse = 'No internet connection.';
          _apiErrorDetails = 'Please check your network settings';
        });
      }
    });
  }

  Future<void> _callAllAPIs() async {
    print('\n');
    print(
      '╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║                    STARTING ALL API CALLS                        ║',
    );
    print(
      '╚══════════════════════════════════════════════════════════════════╝',
    );
    print('\n');

    // API 1: Refresh Token
    print('\n🔐 [API 1/4] REFRESH TOKEN API');
    print(
      '┌─────────────────────────────────────────────────────────────────┐',
    );
    print('│ Endpoint: POST /api/v2/auth/refresh                            │');
    print('│ Purpose: Get fresh access token for authentication             │');
    print(
      '└─────────────────────────────────────────────────────────────────┘',
    );
    _apiCallStatus['RefreshToken'] = true;
    await _refreshAccessToken();
    _apiCallStatus['RefreshToken'] = false;
    print('\n✅ [API 1/4] REFRESH TOKEN API COMPLETED');

    // API 2: Patient List API
    print('\n👥 [API 2/4] PATIENT LIST API');
    print(
      '┌─────────────────────────────────────────────────────────────────┐',
    );
    print('│ Endpoint: GET /api/v2/opdp/get/OpPatientListByVisitId          │');
    print('│ Purpose: Fetch patients for this physician visit               │');
    print('│ Parameters: PhysicianVisitId = ${widget.physicianVisitId}      │');
    print(
      '└─────────────────────────────────────────────────────────────────┘',
    );
    _apiCallStatus['PatientList'] = true;
    await _fetchPatients();
    _apiCallStatus['PatientList'] = false;
    print('\n✅ [API 2/4] PATIENT LIST API COMPLETED');

    // API 3: OutPatient Appointments API (Now fetches for all patients)
    print('\n📅 [API 3/4] OUTPATIENT APPOINTMENTS API');
    print(
      '┌─────────────────────────────────────────────────────────────────┐',
    );
    print('│ Endpoint: GET /api/v2/opdp/get/OutPatientAppointments          │');
    print('│ Purpose: Fetch outpatient appointments for EACH patient       │');
    print('│ Note: This requires valid UHID and date parameters            │');
    print(
      '└─────────────────────────────────────────────────────────────────┘',
    );
    _apiCallStatus['OutPatientAppointments'] = true;
    await _fetchAllPatientsAppointments();
    _apiCallStatus['OutPatientAppointments'] = false;
    print('\n✅ [API 3/4] OUTPATIENT APPOINTMENTS API COMPLETED');

    // API 4: Vitals API
    print('\n💊 [API 4/4] VITALS SUBMISSION API');
    print(
      '┌─────────────────────────────────────────────────────────────────┐',
    );
    print('│ Endpoint: POST /api/v2/opdp/add/Vitals                         │');
    print('│ Purpose: Submit patient vitals data                            │');
    print('│ Status: ⚠️  Triggered manually when user clicks SUBMIT button  │');
    print('│        in the Vitals dialog                                    │');
    print(
      '└─────────────────────────────────────────────────────────────────┘',
    );
    _apiCallStatus['Vitals'] = false;
    print('\n✅ [API 4/4] VITALS API READY (awaiting user action)');

    print('\n');
    print(
      '╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              ALL INITIAL API CALLS COMPLETED                     ║',
    );
    print(
      '╚══════════════════════════════════════════════════════════════════╝',
    );
    print('\n');
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _animationController.dispose();
    _headerAnimationController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  void _toggleFilters() {
    setState(() {
      _showFilters = !_showFilters;
    });
  }

  Future<void> _initConnectivity() async {
    try {
      final List<ConnectivityResult> result = await _connectivity
          .checkConnectivity();
      await _updateConnectionStatus(result);
    } catch (e) {
      print('Connectivity error: $e');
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
        _apiErrorDetails = '';
        _isLoading = true;
      });
      await _callAllAPIs();
    } else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _apiErrorDetails = 'Please check your network settings';
        _isLoading = false;
      });
    }
  }

  // Refresh Token API
  Future<bool> _refreshAccessToken() async {
    if (_isRefreshingToken) return false;
    _isRefreshingToken = true;

    try {
      final url = Uri.parse('https://drkmh.net/OneApiTest/api/v2/auth/refresh');

      final client = HttpClient();
      client.badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
      client.connectionTimeout = const Duration(seconds: 30);

      try {
        final request = await client.postUrl(url);

        request.headers.set('Content-Type', 'application/json');
        request.headers.set('Accept', 'application/json');

        final Map<String, dynamic> refreshBody = {
          "refreshToken": "MDY2MzM5NDc3MUBJUEFFTk9ITUs4MDcy",
          "userId": "2708",
          "roles": "Development",
        };

        final String body = json.encode(refreshBody);
        request.write(body);

        final response = await request.close();

        print(
          '\n╔══════════════════════════════════════════════════════════════════╗',
        );
        print(
          '║              [API 1] REFRESH TOKEN RESPONSE                      ║',
        );
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ Status Code: ${response.statusCode}');

        if (response.statusCode == 200) {
          final responseBody = await response.transform(utf8.decoder).join();
          print('║ Response Body: $responseBody');
          print(
            '╠══════════════════════════════════════════════════════════════════╣',
          );
          print('║ ✅ TOKEN REFRESH SUCCESSFUL');

          final jsonData = json.decode(responseBody);

          if (jsonData['success'] == true) {
            final data = jsonData['data'];
            if (data != null) {
              setState(() {
                _currentAccessToken = data['accessToken'];
                _currentRefreshToken = data['refreshToken'];
              });
              print(
                '║ New Access Token: ${data['accessToken']?.substring(0, 50)}...',
              );
              print(
                '║ New Refresh Token: ${data['refreshToken']?.substring(0, 50)}...',
              );
            }
          } else {
            print('║ ⚠️ API returned success=false: ${jsonData['message']}');
          }
        } else {
          final responseBody = await response.transform(utf8.decoder).join();
          print('║ Response Body: $responseBody');
          print(
            '╠══════════════════════════════════════════════════════════════════╣',
          );
          print('║ ❌ REFRESH TOKEN FAILED');
        }
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        return response.statusCode == 200;
      } catch (e) {
        print(
          '\n╔══════════════════════════════════════════════════════════════════╗',
        );
        print(
          '║              [API 1] REFRESH TOKEN ERROR                          ║',
        );
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ Error: $e');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        return false;
      } finally {
        client.close();
      }
    } finally {
      _isRefreshingToken = false;
    }
  }

  // Main API call for patients
  Future<void> _fetchPatients() async {
    if (_isFetching) return;
    _isFetching = true;
    _retryCount = 0;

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
          _apiErrorDetails = 'Please check your network settings';
        });
        return;
      }

      if (mounted) {
        setState(() {
          _isLoading = true;
          _apiResponse = '';
          _apiErrorDetails = '';
        });
      }

      await _makeApiRequest();
    } catch (e) {
      print('❌ Fetch patients error: $e');
      if (mounted) {
        setState(() {
          _apiResponse = 'Error fetching patients';
          _apiErrorDetails = e.toString();
          _isLoading = false;
        });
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

  // API request for patients
  Future<void> _makeApiRequest() async {
    final location = '300300';
    final physicianVisitId = widget.physicianVisitId;
    final showWalkIn = 'true';

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              [API 2] PATIENT LIST REQUEST                         ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print(
      '║ URL: https://drkmh.net/OneApiTest/api/v2/opdp/get/OpPatientListByVisitId/$location?PhysicianVisitId=$physicianVisitId&showWalkIn=$showWalkIn',
    );
    print('║ PhysicianVisitId: $physicianVisitId');
    print('║ Location: $location');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    if (physicianVisitId.isEmpty) {
      print('❌ ERROR: physicianVisitId is empty!');
      if (mounted) {
        setState(() {
          _apiResponse = 'Invalid appointment data. Please try again.';
          _apiErrorDetails = 'PhysicianVisitId is required but was empty';
          _apiPatients.clear();
        });
      }
      return;
    }

    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/get/OpPatientListByVisitId/$location?PhysicianVisitId=$physicianVisitId&showWalkIn=$showWalkIn',
    );

    final token =
        _currentAccessToken ??
        'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIyNzA4IiwiUm9sZSI6IkRldmVsb3BtZW50IiwianRpIjoiZDU1YmNlZWQtZWUzYy00NDdmLTgwZjgtYTBlNjVjZWQxZTViIiwiZXhwIjoxNzczNzQzNTk1LCJpc3MiOiJLbWhPbmVBUEkiLCJhdWQiOiJLbWhPbmVVc2VyIn0.I1JfOuYn11VxRGQ3cL5LB2bmmLVLaCcvZnj_2pA0BQYUoZbcbfgPguIaQk5d57ggVn83mQD3RLgasyzRQyYf3SyxvRRiHqIlMkYi0Syeuq62I8q9I53Pq0D2ED9APH_JfGCIX1e8h-kmcJmz8gtd-TSMP8hu1qg64ReeouFsirwjlECoqasf9tEq4CqqABY1997T_Lcqliop_yecnVpsi3Llbx0bOglyFrTsJIPh7yvh6xPhnNRLniK8uhMtKM4dthT_9mVzSBdRUBXuvsO13NVFoh-2--ryNPdq9MrGeQopD-AKCrKlqNPKeVmtj_PoHdZnRQsIrsUyx1vbFlkuIvF8ClxKMI2eC_8Ac2r7L8o68GiopkfCNf46jWugekBkC6bC5sdQYq5eYVSyDr933-RXovPdXUYsu3MPKtXuVoJsGEzeyuzFaSHkZk6KJKiQbyKhfJJkxqT5ysZEYUPYu6NsjpEh8tgfQsBbQVwHwWkd6EmmcsKthPyeShRcAx_5aFSZdBzzVrHNqjr_SQjM9SzJibV6TraeganNn1OfUDG5za0LCy4pRI-X_tY9uKEUdQvNFrkOBzoLzLKBcdWHD1Ii0Doq4bTPv3Sf1i1jmU7lOLm2CunsX3tcmH1Q-DA2522Wtqvwh_LVdilkuk5I96-AaBO4F_hKvCdShBi6wLQ';

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.getUrl(url);
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');

      final response = await request.close();

      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 2] PATIENT LIST RESPONSE                        ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Status Code: ${response.statusCode}');
      print('║ Status Reason: ${response.reasonPhrase}');

      if (response.statusCode == 401) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ⚠️ Received 401 Unauthorized - Attempting token refresh...');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        if (_retryCount < maxRetries) {
          _retryCount++;
          bool tokenRefreshed = await _refreshAccessToken();

          if (tokenRefreshed && mounted) {
            print('🔄 Token refreshed, retrying request...');
            await _makeApiRequest();
            return;
          } else {
            print('❌ Token refresh failed');
            if (mounted) {
              setState(() {
                _apiResponse = 'Session expired. Please pull down to refresh.';
                _apiErrorDetails = 'Authentication failed after token refresh';
                _apiPatients.clear();
              });
            }
          }
        } else {
          print('❌ Max retries reached for authentication');
          if (mounted) {
            setState(() {
              _apiResponse = 'Unable to authenticate. Please try again later.';
              _apiErrorDetails = 'Max retries reached for authentication';
              _apiPatients.clear();
            });
          }
        }
      } else if (response.statusCode == 200) {
        _retryCount = 0;
        final responseBody = await response.transform(utf8.decoder).join();

        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ Response Body (first 500 chars):');
        print(
          '║ ${responseBody.substring(0, responseBody.length > 500 ? 500 : responseBody.length)}',
        );
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        try {
          final jsonData = json.decode(responseBody);
          print('\n✅ [API 2] JSON Parsed Successfully');
          print('   Response Type: ${jsonData.runtimeType}');
          print('   Success Field: ${jsonData['success']}');
          print('   Has Data Field: ${jsonData.containsKey('data')}');

          if (jsonData is Map) {
            if (jsonData['success'] == true) {
              final data = jsonData['data'];
              print('   Data Type: ${data.runtimeType}');

              if (data is List) {
                print('✅ Data is a List with ${data.length} items');
                _parsePatientsList(data);
              } else {
                print('❌ Data is NOT a List: ${data.runtimeType}');
                print('   Data value: $data');
                setState(() {
                  _apiResponse = 'Invalid data format from server';
                  _apiErrorDetails =
                      'Expected List but got ${data.runtimeType}\nData: $data';
                  _apiPatients.clear();
                });
              }
            } else {
              final message = jsonData['message'] ?? 'Unknown error';
              final error = jsonData['error']?.toString() ?? 'No error details';
              print('❌ API returned success=false');
              print('   Message: $message');
              print('   Error: $error');
              setState(() {
                _apiResponse = message;
                _apiErrorDetails = 'Message: $message\nError: $error';
                _apiPatients.clear();
              });
            }
          } else {
            print('❌ Response is not a Map: ${jsonData.runtimeType}');
            print('   Value: $jsonData');
            setState(() {
              _apiResponse = 'Invalid response from server';
              _apiErrorDetails =
                  'Expected Map but got ${jsonData.runtimeType}\nValue: $jsonData';
              _apiPatients.clear();
            });
          }
        } catch (e) {
          print('❌ JSON Parsing Error: $e');
          setState(() {
            _apiResponse = 'Error parsing server response';
            _apiErrorDetails =
                'Parse Error: $e\nRaw Response: ${responseBody.substring(0, 500)}';
            _apiPatients.clear();
          });
        }
      } else if (response.statusCode == 204) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ℹ️ No content received (204) - No patients found');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          setState(() {
            _apiPatients.clear();
            _apiResponse = 'No patients found.';
            _apiErrorDetails =
                'API returned 204 No Content - No data available for this visit';
          });
        }
      } else if (response.statusCode == 404) {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ API Endpoint Not Found (404)');
        print('║ Response: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          setState(() {
            _apiPatients.clear();
            _apiResponse = 'API endpoint not found. Please check the URL.';
            _apiErrorDetails = '404 Not Found: $responseBody';
          });
        }
      } else if (response.statusCode == 500) {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ Server Error (500)');
        print('║ Response: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          setState(() {
            _apiPatients.clear();
            _apiResponse = 'Server error. Please try again later.';
            _apiErrorDetails = '500 Internal Server Error: $responseBody';
          });
        }
      } else {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ Unexpected Status Code: ${response.statusCode}');
        print('║ Response: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          setState(() {
            _apiPatients.clear();
            _apiResponse = 'Error: ${response.statusCode}. Please try again.';
            _apiErrorDetails =
                'Status: ${response.statusCode}\nResponse: $responseBody';
          });
        }
      }

      client.close();
    } on SocketException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 2] SOCKET EXCEPTION                             ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        setState(() {
          _isConnected = false;
          _apiResponse = 'No internet connection.';
          _apiErrorDetails =
              'Socket Error: ${e.toString()}\nPlease check your network connection.';
          _apiPatients.clear();
        });
      }
    } on HttpException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 2] HTTP EXCEPTION                               ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        setState(() {
          _apiResponse = 'Server error: ${e.message}';
          _apiErrorDetails = 'HTTP Error: ${e.toString()}';
          _apiPatients.clear();
        });
      }
    } on TimeoutException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 2] TIMEOUT EXCEPTION                            ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        setState(() {
          _apiResponse = 'Connection timeout. Please try again.';
          _apiErrorDetails = 'Timeout: ${e.toString()}';
          _apiPatients.clear();
        });
      }
    } catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 2] UNEXPECTED ERROR                             ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        setState(() {
          _apiResponse = 'An error occurred: ${e.toString()}';
          _apiErrorDetails = 'Error: ${e.toString()}';
          _apiPatients.clear();
        });
      }
    } finally {
      client.close();
    }
  }

  void _parsePatientsList(List<dynamic> patientsList) {
    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              PARSING PATIENTS DATA                                ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ Total items in list: ${patientsList.length}');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    List<Map<String, dynamic>> transformedPatients = [];

    for (var i = 0; i < patientsList.length; i++) {
      var item = patientsList[i];
      print('\n--- Patient ${i + 1} ---');
      print('Item Type: ${item.runtimeType}');

      if (item is Map) {
        print('✅ Valid Map object');
        print('Keys: ${item.keys.toList()}');
        print('Patient Name: ${item['patientName'] ?? 'Unknown'}');
        print('UHID: ${item['uhid'] ?? 'Not set'}');
        print('Mobile: ${item['mobileNo'] ?? 'Not set'}');
        print('Booking Mode: ${item['bookingMode'] ?? 'Not set'}');
        print('Appointment Status: ${item['app_Status'] ?? 'Not set'}');
        print('Attendance Status: ${item['att_Status'] ?? 'Not set'}');

        Map<String, dynamic> patient = {};
        item.forEach((key, value) {
          if (key != null) {
            patient[key.toString()] = value;
          }
        });

        // Extract age from age1 field
        String age = '';
        if (patient['age1'] != null) {
          String age1 = patient['age1'].toString();
          RegExp regExp = RegExp(r'(\d+)');
          Match? match = regExp.firstMatch(age1);
          if (match != null) {
            age = match.group(1) ?? '0';
          } else {
            age = '0';
          }
        }

        // Parse appointment time
        String slot = '';
        if (patient['approxOPTime'] != null) {
          String approxTime = patient['approxOPTime'].toString();
          try {
            List<String> parts = approxTime.split(' ');
            if (parts.length > 1) {
              slot = parts[1];
              if (slot.length >= 5) {
                slot = slot.substring(0, 5);
              }
            }
          } catch (e) {
            slot = '00:00';
          }
        }

        Map<String, dynamic> mappedPatient = {
          'opAppointmentID': patient['opAppointmentID'] ?? 0,
          'opAssessmentID': patient['opAssessmentID'] ?? 0,
          'opAssessmentStatus': patient['opAssessmentStatus'] ?? 0,
          'physicianVisitId': patient['physicianVisitId'] ?? 0,
          'scheduleId': patient['scheduleId'] ?? 0,
          'patientId': patient['patientId'] ?? 0,
          'admissionId': patient['admissionId'] ?? 0,
          'patientName': patient['patientName'] ?? 'Unknown Patient',
          'uhid': patient['uhid']?.toString() ?? '',
          'age': age,
          'age1': patient['age1']?.toString() ?? '0 Years',
          'gender': patient['gender'] ?? 'Male',
          'genderFull': patient['gender'] ?? 'Male',
          'mobileNo': patient['mobileNo']?.toString() ?? '',
          'address': patient['address']?.toString() ?? '',
          'appointmentDate': patient['appointmentDate']?.toString() ?? '',
          'approxOPTime': patient['approxOPTime']?.toString() ?? '',
          'slot': slot,
          'bookingMode': patient['bookingMode'] ?? 'Walk-In',
          'app_Status': patient['app_Status'] ?? 'Walk-In',
          'att_Status': patient['att_Status'] ?? 'No Show',
          'purposeofVisit': patient['purposeofVisit'] ?? 'C',
          'name': patient['patientName'] ?? 'Unknown Patient',
          'mobile': patient['mobileNo']?.toString() ?? '',
          'lastVisit': patient['lastVisitDate']?.toString() ?? 'N/A',
          'billNumber': patient['billNumber']?.toString() ?? '0',
          'bill': patient['billNumber']?.toString() ?? '0',
          'mode': patient['bookingMode'] == 'Appointment' ? 'A' : 'W',
          'modeFull': patient['bookingMode'] ?? 'Walk-In',
          'type': patient['purposeofVisit'] ?? 'C',
          'typeFull': patient['purposeofVisit'] == 'C'
              ? 'Consultation'
              : 'Follow-up',
          'consultationFee': '₹0',
          'slNo': patient['rowNumber'] ?? 0,
          'status': patient['att_Status'] ?? 'Waiting',
          'referedBy': patient['referedBy'] ?? 'Self',
          'referenceNumber': patient['refernceNumber'] ?? '',
          'createdUser': patient['createdUser'] ?? '',
          'location': patient['location'] ?? 300300,
        };

        transformedPatients.add(mappedPatient);
        print('✅ Successfully transformed patient ${i + 1}');
      } else {
        print('❌ Patient $i is not a Map: ${item.runtimeType}');
        print('   Value: $item');
      }
    }

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              PARSING COMPLETE                                     ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ Total transformed: ${transformedPatients.length}');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    if (mounted) {
      setState(() {
        _apiPatients = transformedPatients;
        if (transformedPatients.isEmpty) {
          _apiResponse = 'No patients found.';
          _apiErrorDetails =
              'API returned empty list. This could mean:\n'
              '1. No patients assigned to this physician visit\n'
              '2. Invalid PhysicianVisitId\n'
              '3. No data for today\'s date';
        } else {
          _apiResponse = '';
          _apiErrorDetails = '';
        }
      });
      print('✅ Final patient count in state: ${_apiPatients.length}');
    }
  }

  // Fetch appointments for all patients
  Future<void> _fetchAllPatientsAppointments() async {
    if (_apiPatients.isEmpty) {
      print('No patients to fetch appointments for');
      return;
    }

    print('\n📅 Fetching appointments for ${_apiPatients.length} patients...\n');

    // Clear existing appointments map
    _patientAppointmentsMap.clear();

    // Fetch appointments for each patient
    for (var patient in _apiPatients) {
      String uhid = patient['uhid']?.toString() ?? '';
      if (uhid.isNotEmpty) {
        await _fetchOutPatientAppointmentsForPatient(
          uhid,
          patient['patientName'] ?? 'Unknown',
        );
      } else {
        print(
          '⚠️ Patient ${patient['patientName']} has no UHID, skipping appointments fetch',
        );
        _patientAppointmentsMap[uhid] = [];
      }
    }

    print('\n✅ Completed fetching appointments for all patients');
  }

  // Fetch OutPatientAppointments for a specific patient
  Future<void> _fetchOutPatientAppointmentsForPatient(
    String uhid,
    String patientName,
  ) async {
    if (_isLoadingAppointments) return;

    print('\n🔍 Fetching appointments for patient: $patientName (UHID: $uhid)');

    final location = '300300';

    // Get current date and date 1 year ago
    final now = DateTime.now();
    final fromDate = DateTime(now.year - 1, now.month, now.day);
    final toDate = now;

    final formattedFromDate =
        '${fromDate.year}-${fromDate.month.toString().padLeft(2, '0')}-${fromDate.day.toString().padLeft(2, '0')}';
    final formattedToDate =
        '${toDate.year}-${toDate.month.toString().padLeft(2, '0')}-${toDate.day.toString().padLeft(2, '0')}';

    if (uhid.isEmpty) {
      print('⚠️ No UHID provided for patient $patientName');
      _patientAppointmentsMap[uhid] = [];
      return;
    }

    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/get/OutPatientAppointments/$location?fromDate=$formattedFromDate&toDate=$formattedToDate&uhid=$uhid',
    );

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              [API 3] OUTPATIENT APPOINTMENTS REQUEST              ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ URL: $url');
    print('║ From Date: $formattedFromDate');
    print('║ To Date: $formattedToDate');
    print('║ UHID: $uhid');
    print('║ Patient: $patientName');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    final token =
        _currentAccessToken ??
        'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIyNzA4IiwiUm9sZSI6IkRldmVsb3BtZW50IiwianRpIjoiZDU1YmNlZWQtZWUzYy00NDdmLTgwZjgtYTBlNjVjZWQxZTViIiwiZXhwIjoxNzczNzQzNTk1LCJpc3MiOiJLbWhPbmVBUEkiLCJhdWQiOiJLbWhPbmVVc2VyIn0.I1JfOuYn11VxRGQ3cL5LB2bmmLVLaCcvZnj_2pA0BQYUoZbcbfgPguIaQk5d57ggVn83mQD3RLgasyzRQyYf3SyxvRRiHqIlMkYi0Syeuq62I8q9I53Pq0D2ED9APH_JfGCIX1e8h-kmcJmz8gtd-TSMP8hu1qg64ReeouFsirwjlECoqasf9tEq4CqqABY1997T_Lcqliop_yecnVpsi3Llbx0bOglyFrTsJIPh7yvh6xPhnNRLniK8uhMtKM4dthT_9mVzSBdRUBXuvsO13NVFoh-2--ryNPdq9MrGeQopD-AKCrKlqNPKeVmtj_PoHdZnRQsIrsUyx1vbFlkuIvF8ClxKMI2eC_8Ac2r7L8o68GiopkfCNf46jWugekBkC6bC5sdQYq5eYVSyDr933-RXovPdXUYsu3MPKtXuVoJsGEzeyuzFaSHkZk6KJKiQbyKhfJJkxqT5ysZEYUPYu6NsjpEh8tgfQsBbQVwHwWkd6EmmcsKthPyeShRcAx_5aFSZdBzzVrHNqjr_SQjM9SzJibV6TraeganNn1OfUDG5za0LCy4pRI-X_tY9uKEUdQvNFrkOBzoLzLKBcdWHD1Ii0Doq4bTPv3Sf1i1jmU7lOLm2CunsX3tcmH1Q-DA2522Wtqvwh_LVdilkuk5I96-AaBO4F_hKvCdShBi6wLQ';

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.getUrl(url);
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');

      final response = await request.close();

      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 3] OUTPATIENT APPOINTMENTS RESPONSE            ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Status Code: ${response.statusCode}');
      print('║ Patient: $patientName');
      print('║ UHID: $uhid');

      if (response.statusCode == 401) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ⚠️ Unauthorized - Attempting token refresh...');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        if (_retryCount < maxRetries) {
          _retryCount++;
          bool tokenRefreshed = await _refreshAccessToken();

          if (tokenRefreshed && mounted) {
            await _fetchOutPatientAppointmentsForPatient(uhid, patientName);
            return;
          }
        }
      } else if (response.statusCode == 200) {
        _retryCount = 0;
        final responseBody = await response.transform(utf8.decoder).join();

        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ Response Body (first 500 chars):');
        print(
          '║ ${responseBody.substring(0, responseBody.length > 500 ? 500 : responseBody.length)}',
        );
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        try {
          final jsonData = json.decode(responseBody);
          print('\n✅ [API 3] Appointments JSON Parsed Successfully');
          print('   Success: ${jsonData['success']}');

          if (jsonData is Map && jsonData['success'] == true) {
            final data = jsonData['data'];
            if (data is List) {
              print('   Found ${data.length} appointments for UHID: $uhid');
              List<Map<String, dynamic>> appointments = [];

              for (var appointment in data) {
                Map<String, dynamic> mappedAppointment = {
                  'opAppointmentID': appointment['opAppointmentID'] ?? 0,
                  'opAssessmentID': appointment['opAssessmentID'] ?? 0,
                  'opAssessmentStatus': appointment['opAssessmentStatus'] ?? 0,
                  'physicianVisitID': appointment['physicianVisitID'] ?? 0,
                  'scheduleId': appointment['scheduleId'] ?? 0,
                  'patientID': appointment['patientID'] ?? 0,
                  'uhid': appointment['uhid']?.toString() ?? '',
                  'mobileNo': appointment['mobileNo']?.toString() ?? '',
                  'age': appointment['age']?.toString() ?? '',
                  'age1': appointment['age1']?.toString() ?? '0 Years',
                  'patientName':
                      appointment['patientName'] ?? 'Unknown Patient',
                  'gender': appointment['gender'] ?? 'Male',
                  'appointmentDate':
                      appointment['appointmentDate']?.toString() ?? '',
                  'approxOPTime':
                      appointment['approxOPTime']?.toString() ?? '',
                  'bookingMode': appointment['bookingMode'] ?? 'Appointment',
                  'app_Status': appointment['app_Status'] ?? 'Scheduled',
                  'purposeofVisit': appointment['purposeofVisit'] ?? 'C',
                  'referedBy': appointment['referedBy'] ?? 'Self',
                  'admissionId': appointment['admissionId'] ?? 0,
                };
                appointments.add(mappedAppointment);
              }

              if (mounted) {
                setState(() {
                  _patientAppointmentsMap[uhid] = appointments;
                });
              }
              print(
                '✅ Stored ${appointments.length} appointments for UHID: $uhid',
              );
            } else {
              print('   No appointments found or invalid data format');
              if (mounted) {
                setState(() {
                  _patientAppointmentsMap[uhid] = [];
                });
              }
            }
          } else {
            print(
              '⚠️ Appointments API returned success=false: ${jsonData['message']}',
            );
            if (mounted) {
              setState(() {
                _patientAppointmentsMap[uhid] = [];
              });
            }
          }
        } catch (e) {
          print('❌ Appointments parsing error: $e');
          if (mounted) {
            setState(() {
              _patientAppointmentsMap[uhid] = [];
            });
          }
        }
      } else if (response.statusCode == 204) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ℹ️ No appointments found (204)');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          setState(() {
            _patientAppointmentsMap[uhid] = [];
          });
        }
      } else {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ Unexpected Status Code: ${response.statusCode}');
        print('║ Response: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          setState(() {
            _patientAppointmentsMap[uhid] = [];
          });
        }
      }

      client.close();
    } catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 3] APPOINTMENTS ERROR                           ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print('║ UHID: $uhid');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        setState(() {
          _patientAppointmentsMap[uhid] = [];
        });
      }
    } finally {
      client.close();
    }
  }

  // Fetch Vitals GET API for a patient using AdmissionID
  Future<Map<String, dynamic>?> _fetchVitalsForPatient(
    Map<String, dynamic> patient,
  ) async {
    final admissionId = patient['admissionId'] ?? 0;
    final opAssessmentID = 1; // Always use 1 as specified

    if (admissionId == 0) {
      print('⚠️ No admissionId found for patient ${patient['patientName']}');
      return null;
    }

    // Ensure we have a valid token
    if (_currentAccessToken == null) {
      bool tokenRefreshed = await _refreshAccessToken();
      if (!tokenRefreshed) {
        print('❌ Unable to authenticate for vitals fetch');
        return null;
      }
    }

    final location = '300300';
    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/get/Vitals/$location?OPAssessmentID=$opAssessmentID&AdmissionID=$admissionId',
    );

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              [Vitals GET] FETCHING VITALS DATA                    ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ URL: $url');
    print('║ Patient: ${patient['patientName']}');
    print('║ UHID: ${patient['uhid']}');
    print('║ AdmissionID: $admissionId');
    print('║ OPAssessmentID: $opAssessmentID');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.getUrl(url);
      request.headers.set('Authorization', 'Bearer $_currentAccessToken');
      request.headers.set('Accept', 'application/json');

      final response = await request.close();

      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals GET] RESPONSE                                ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Status Code: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseBody = await response.transform(utf8.decoder).join();
        print('║ Response Body: $responseBody');
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ✅ Vitals fetched successfully!');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        try {
          final jsonData = json.decode(responseBody);
          print('✅ Vitals API Response Data: $jsonData');

          if (jsonData['success'] == true) {
            final data = jsonData['data'];
            
            // The data might be directly the vitals object or contain a vitals field
            Map<String, dynamic> vitalsData;
            if (data.containsKey('vitals') && data['vitals'] != null) {
              vitalsData = data['vitals'];
            } else {
              vitalsData = data;
            }

            // Print fetched vitals data in a readable format
            print(
              '\n╔══════════════════════════════════════════════════════════════════╗',
            );
            print(
              '║              [Vitals GET] FETCHED DATA                           ║',
            );
            print(
              '╠══════════════════════════════════════════════════════════════════╣',
            );
            print('║ Admission ID: ${data['admissionId']}');
            print('║ OPD Vitals ID: ${data['opdVitalsId']}');
            print('║ OPD Assessment ID: ${data['opdAssessmentId']}');
            print(
              '╠══════════════════════════════════════════════════════════════════╣',
            );
            print('║ VITALS DATA:');
            print('║   Temperature: ${vitalsData['temperature']} °F');
            print('║   Pulse Rate: ${vitalsData['pulseRate']} /min');
            print('║   Respiratory Rate: ${vitalsData['respRate']} /min');
            print('║   SPO2: ${vitalsData['spO2']} %');
            print('║   Blood Pressure: ${vitalsData['bloodPressure']} mmHg');
            print('║   Pain Score: ${vitalsData['painScore']} /10');
            print('║   Height: ${vitalsData['height']} cm');
            print('║   Weight: ${vitalsData['weight']} kg');
            print(
              '╚══════════════════════════════════════════════════════════════════╝\n',
            );

            // Return the complete data structure
            return {
              'admissionId': data['admissionId'],
              'opdVitalsId': data['opdVitalsId'],
              'opdAssessmentId': data['opdAssessmentId'],
              'vitals': vitalsData,
              'rawData': data, // Keep raw data for reference
            };
          } else {
            final message = jsonData['message'] ?? 'Unknown error';
            print('⚠️ Vitals API Error: $message');
            return null;
          }
        } catch (e) {
          print('⚠️ Vitals API JSON parsing error: $e');
          return null;
        }
      } else if (response.statusCode == 204) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ℹ️ No vitals found (204) - No existing vitals data');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        return null;
      } else if (response.statusCode == 401) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ⚠️ Unauthorized - Attempting token refresh...');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        if (_retryCount < maxRetries) {
          _retryCount++;
          bool tokenRefreshed = await _refreshAccessToken();

          if (tokenRefreshed && mounted) {
            int currentRetry = _retryCount;
            final result = await _fetchVitalsForPatient(patient);
            if (currentRetry == _retryCount) {
              _retryCount = 0;
            }
            return result;
          } else {
            print('❌ Token refresh failed for vitals fetch');
            _retryCount = 0;
            return null;
          }
        } else {
          _retryCount = 0;
          print('❌ Max retries reached for vitals fetch');
          return null;
        }
      } else {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ Vitals API Error Response:');
        print('║ Status: ${response.statusCode}');
        print('║ Body: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        return null;
      }
    } on SocketException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals GET] SOCKET EXCEPTION                        ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      return null;
    } on TimeoutException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals GET] TIMEOUT EXCEPTION                       ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      return null;
    } catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [Vitals GET] UNEXPECTED ERROR                        ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      return null;
    } finally {
      client.close();
    }
  }

  // Vitals API Submission Method
  Future<void> _submitVitals(
    Map<String, dynamic> patient,
    Map<String, dynamic> vitalsData,
  ) async {
    final location = '300300';
    final url = Uri.parse(
      'https://drkmh.net/OneApiTest/api/v2/opdp/add/Vitals/$location?location=$location',
    );

    print(
      '\n╔══════════════════════════════════════════════════════════════════╗',
    );
    print(
      '║              [API 4] VITALS SUBMISSION REQUEST                    ║',
    );
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ URL: $url');
    print('║ Patient: ${patient['patientName']}');
    print('║ UHID: ${patient['uhid']}');
    print('║ Admission ID: ${patient['admissionId']}');
    print('║ Assessment ID: ${patient['opAssessmentID']}');
    print(
      '╠══════════════════════════════════════════════════════════════════╣',
    );
    print('║ Vitals Data:');
    print('║   Temperature: ${vitalsData['vitals']['temperature']} °F');
    print('║   Pulse Rate: ${vitalsData['vitals']['pulseRate']} /min');
    print('║   Respiratory Rate: ${vitalsData['vitals']['respRate']} /min');
    print('║   SPO2: ${vitalsData['vitals']['spO2']} %');
    print('║   Blood Pressure: ${vitalsData['vitals']['bloodPressure']} mmHg');
    print('║   Pain Score: ${vitalsData['vitals']['painScore']} /10');
    print('║   Height: ${vitalsData['vitals']['height']} cm');
    print('║   Weight: ${vitalsData['vitals']['weight']} kg');
    print(
      '╚══════════════════════════════════════════════════════════════════╝\n',
    );

    // Get token - use current token or fallback to hardcoded
    String? token = _currentAccessToken;

    // If no token available, try to refresh
    if (token == null) {
      print('⚠️ No access token available, attempting to refresh...');
      bool tokenRefreshed = await _refreshAccessToken();
      if (tokenRefreshed) {
        token = _currentAccessToken;
      }
    }

    // Final fallback token
    token ??=
        'eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIyNzA4IiwiUm9sZSI6IkRldmVsb3BtZW50IiwianRpIjoiZDU1YmNlZWQtZWUzYy00NDdmLTgwZjgtYTBlNjVjZWQxZTViIiwiZXhwIjoxNzczNzQzNTk1LCJpc3MiOiJLbWhPbmVBUEkiLCJhdWQiOiJLbWhPbmVVc2VyIn0.I1JfOuYn11VxRGQ3cL5LB2bmmLVLaCcvZnj_2pA0BQYUoZbcbfgPguIaQk5d57ggVn83mQD3RLgasyzRQyYf3SyxvRRiHqIlMkYi0Syeuq62I8q9I53Pq0D2ED9APH_JfGCIX1e8h-kmcJmz8gtd-TSMP8hu1qg64ReeouFsirwjlECoqasf9tEq4CqqABY1997T_Lcqliop_yecnVpsi3Llbx0bOglyFrTsJIPh7yvh6xPhnNRLniK8uhMtKM4dthT_9mVzSBdRUBXuvsO13NVFoh-2--ryNPdq9MrGeQopD-AKCrKlqNPKeVmtj_PoHdZnRQsIrsUyx1vbFlkuIvF8ClxKMI2eC_8Ac2r7L8o68GiopkfCNf46jWugekBkC6bC5sdQYq5eYVSyDr933-RXovPdXUYsu3MPKtXuVoJsGEzeyuzFaSHkZk6KJKiQbyKhfJJkxqT5ysZEYUPYu6NsjpEh8tgfQsBbQVwHwWkd6EmmcsKthPyeShRcAx_5aFSZdBzzVrHNqjr_SQjM9SzJibV6TraeganNn1OfUDG5za0LCy4pRI-X_tY9uKEUdQvNFrkOBzoLzLKBcdWHD1Ii0Doq4bTPv3Sf1i1jmU7lOLm2CunsX3tcmH1Q-DA2522Wtqvwh_LVdilkuk5I96-AaBO4F_hKvCdShBi6wLQ';

    final client = HttpClient();
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) => true;
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.postUrl(url);
      request.headers.set('Authorization', 'Bearer $token');
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');

      final String body = json.encode(vitalsData);
      print('📤 Request Body:');
      print('   $body');

      request.write(body);

      final response = await request.close();

      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 4] VITALS SUBMISSION RESPONSE                  ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Status Code: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseBody = await response.transform(utf8.decoder).join();
        print('║ Response Body: $responseBody');
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ✅ Vitals saved successfully!');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        try {
          final jsonData = json.decode(responseBody);
          print('✅ Vitals API Response Data: $jsonData');

          if (jsonData['success'] == true) {
            // After successful submission, fetch the updated vitals data
            print('🔄 Fetching updated vitals data for patient: ${patient['patientName']}');
            final updatedVitals = await _fetchVitalsForPatient(patient);
            if (updatedVitals != null && mounted) {
              setState(() {
                _patientVitalsMap[patient['admissionId'].toString()] = updatedVitals;
              });
              print('✅ Updated vitals stored in map');
              print('   Updated vitals data: $updatedVitals');
            } else {
              print('⚠️ Failed to fetch updated vitals data');
            }

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Vitals saved successfully for ${patient['patientName']}',
                  ),
                  backgroundColor: successGreen,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } else {
            final message = jsonData['message'] ?? 'Unknown error';
            print('⚠️ Vitals API Error: $message');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Failed to save vitals: $message'),
                  backgroundColor: Colors.red.shade400,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        } catch (e) {
          print('⚠️ Vitals API JSON parsing error: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Vitals saved, but response parsing failed'),
                backgroundColor: warningOrange,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } else if (response.statusCode == 401) {
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ⚠️ Unauthorized - Attempting token refresh...');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );

        if (_retryCount < maxRetries) {
          _retryCount++;
          bool tokenRefreshed = await _refreshAccessToken();

          if (tokenRefreshed && mounted) {
            await _submitVitals(patient, vitalsData);
            return;
          } else {
            print('❌ Token refresh failed for vitals submission');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Session expired. Please try again.'),
                  backgroundColor: Colors.red,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        } else {
          _retryCount = 0;
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Authentication failed. Please try again later.'),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } else {
        final responseBody = await response.transform(utf8.decoder).join();
        print(
          '╠══════════════════════════════════════════════════════════════════╣',
        );
        print('║ ❌ Vitals API Error Response:');
        print('║ Status: ${response.statusCode}');
        print('║ Body: $responseBody');
        print(
          '╚══════════════════════════════════════════════════════════════════╝\n',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error ${response.statusCode}: Failed to save vitals',
              ),
              backgroundColor: Colors.red.shade400,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }

      client.close();
    } on SocketException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 4] VITALS SOCKET EXCEPTION                      ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No internet connection. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on TimeoutException catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 4] VITALS TIMEOUT EXCEPTION                     ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Connection timeout. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      print(
        '\n╔══════════════════════════════════════════════════════════════════╗',
      );
      print(
        '║              [API 4] VITALS UNEXPECTED ERROR                      ║',
      );
      print(
        '╠══════════════════════════════════════════════════════════════════╣',
      );
      print('║ Error: $e');
      print(
        '╚══════════════════════════════════════════════════════════════════╝\n',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An error occurred: ${e.toString()}'),
            backgroundColor: Colors.red.shade400,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      client.close();
    }
  }

  // Show vitals dialog with existing data
  Future<void> _showVitalsDialog(Map<String, dynamic> patient) async {
    // Show loading indicator while fetching existing vitals
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Loading vitals data...'),
              ],
            ),
          ),
        ),
      ),
    );

    // Fetch existing vitals data
    Map<String, dynamic>? existingVitalsData = await _fetchVitalsForPatient(patient);
    
    // Store in map for future reference
    if (existingVitalsData != null && mounted) {
      setState(() {
        _patientVitalsMap[patient['admissionId'].toString()] = existingVitalsData;
      });
    }
    
    // Close loading dialog
    if (mounted) Navigator.pop(context);

    // Now show the vitals dialog with pre-filled data
    _showVitalsDialogWithData(patient, existingVitalsData);
  }

  void _showVitalsDialogWithData(
    Map<String, dynamic> patient,
    Map<String, dynamic>? existingVitalsData,
  ) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    int admissionId = patient['admissionId'] ?? 0;
    int opAssessmentID = patient['opAssessmentID'] ?? 0;

    TextEditingController temperatureController = TextEditingController();
    TextEditingController pulseRateController = TextEditingController();
    TextEditingController respiratoryRateController = TextEditingController();
    TextEditingController spo2Controller = TextEditingController();
    TextEditingController systolicController = TextEditingController();
    TextEditingController diastolicController = TextEditingController();
    TextEditingController painScoreController = TextEditingController();
    TextEditingController heightController = TextEditingController();
    TextEditingController weightController = TextEditingController();

    // Pre-fill with existing data if available
    if (existingVitalsData != null && existingVitalsData['vitals'] != null) {
      final vitals = existingVitalsData['vitals'];
      temperatureController.text = (vitals['temperature'] ?? '').toString();
      pulseRateController.text = (vitals['pulseRate'] ?? '').toString();
      respiratoryRateController.text = (vitals['respRate'] ?? '').toString();
      spo2Controller.text = (vitals['spO2'] ?? '').toString();
      
      if (vitals['bloodPressure'] != null && vitals['bloodPressure'].contains('/')) {
        final bpParts = vitals['bloodPressure'].split('/');
        if (bpParts.length == 2) {
          systolicController.text = bpParts[0];
          diastolicController.text = bpParts[1];
        }
      }
      
      painScoreController.text = (vitals['painScore'] ?? '').toString();
      heightController.text = (vitals['height'] ?? '').toString();
      weightController.text = (vitals['weight'] ?? '').toString();
    }

    ValueNotifier<String?> temperatureError = ValueNotifier(null);
    ValueNotifier<String?> pulseRateError = ValueNotifier(null);
    ValueNotifier<String?> respiratoryRateError = ValueNotifier(null);
    ValueNotifier<String?> spo2Error = ValueNotifier(null);
    ValueNotifier<String?> systolicError = ValueNotifier(null);
    ValueNotifier<String?> diastolicError = ValueNotifier(null);
    ValueNotifier<String?> painScoreError = ValueNotifier(null);

    ValueNotifier<double> bmi = ValueNotifier(0.0);
    ValueNotifier<bool> isSubmitting = ValueNotifier(false);

    void calculateBMI() {
      double height = double.tryParse(heightController.text) ?? 0;
      double weight = double.tryParse(weightController.text) ?? 0;

      if (height > 0 && weight > 0) {
        double heightInMeters = height / 100;
        bmi.value = weight / (heightInMeters * heightInMeters);
      } else {
        bmi.value = 0;
      }
    }

    heightController.addListener(calculateBMI);
    weightController.addListener(calculateBMI);
    
    // Initial BMI calculation
    calculateBMI();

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

      // Temperature validation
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

      // Pulse rate validation - must be integer
      int? pulse = int.tryParse(pulseRateController.text);
      if (pulse == null) {
        pulseRateError.value = 'Pulse rate is required';
        isValid = false;
      } else if (pulse < 30 || pulse > 220) {
        pulseRateError.value = 'Pulse rate should be between 30 to 220 bpm';
        isValid = false;
      } else {
        pulseRateError.value = null;
      }

      // Respiratory rate validation - must be integer
      int? respiratory = int.tryParse(respiratoryRateController.text);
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

      // SPO2 validation - must be integer
      int? spo2 = int.tryParse(spo2Controller.text);
      if (spo2 == null) {
        spo2Error.value = 'SPO2 is required';
        isValid = false;
      } else if (spo2 < 50 || spo2 > 100) {
        spo2Error.value = 'SPO2 should be between 50% to 100%';
        isValid = false;
      } else {
        spo2Error.value = null;
      }

      // Systolic validation - must be integer
      int? systolic = int.tryParse(systolicController.text);
      if (systolic == null) {
        systolicError.value = 'Systolic pressure is required';
        isValid = false;
      } else if (systolic < 70 || systolic > 250) {
        systolicError.value = 'Systolic should be between 70 and 250 mmHg';
        isValid = false;
      } else {
        systolicError.value = null;
      }

      // Diastolic validation - must be integer
      int? diastolic = int.tryParse(diastolicController.text);
      if (diastolic == null) {
        diastolicError.value = 'Diastolic pressure is required';
        isValid = false;
      } else if (diastolic < 40 || diastolic > 150) {
        diastolicError.value = 'Diastolic should be between 40 and 150 mmHg';
        isValid = false;
      } else {
        diastolicError.value = null;
      }

      // Pain score validation - must be integer
      int? painScore = int.tryParse(painScoreController.text);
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

    Map<String, dynamic> buildVitalsData() {
      // Parse values as integers
      int temperature = int.tryParse(temperatureController.text) ?? 0;
      int pulseRate = int.tryParse(pulseRateController.text) ?? 0;
      int respRate = int.tryParse(respiratoryRateController.text) ?? 0;
      int spO2 = int.tryParse(spo2Controller.text) ?? 0;
      int systolic = int.tryParse(systolicController.text) ?? 0;
      int diastolic = int.tryParse(diastolicController.text) ?? 0;
      int painScore = int.tryParse(painScoreController.text) ?? 0;
      int height = int.tryParse(heightController.text) ?? 0;
      int weight = int.tryParse(weightController.text) ?? 0;

      String bloodPressure = '$systolic/$diastolic';
      String createdOn = DateTime.now().toUtc().toIso8601String();

      return {
        "admissionId": admissionId,
        "opdVitalsID": 0,
        "opdAssessmentID": opAssessmentID,
        "createdBy": 2708,
        "createdOn": createdOn,
        "updatedBy": 0,
        "updatedOn": createdOn,
        "isDeleted": false,
        "vitals": {
          "temperature": temperature,
          "pulseRate": pulseRate,
          "respRate": respRate,
          "spO2": spO2,
          "bloodPressure": bloodPressure,
          "painScore": painScore,
          "height": height,
          "weight": weight,
        },
      };
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return ValueListenableBuilder(
              valueListenable: isSubmitting,
              builder: (context, submitting, child) {
                return Container(
                  height: MediaQuery.of(context).size.height * 0.9,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          'UHID: $uhid',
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
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VITALS',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                  color: textPrimary,
                                ),
                              ),
                              const SizedBox(height: 20),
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
                              ValueListenableBuilder(
                                valueListenable: spo2Error,
                                builder: (context, error, child) {
                                  return _buildVitalInputField(
                                    'SPO2',
                                    '%',
                                    true,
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
                              ValueListenableBuilder(
                                valueListenable: painScoreError,
                                builder: (context, error, child) {
                                  return _buildVitalInputField(
                                    'Pain Score',
                                    '/10',
                                    true,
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
                              ValueListenableBuilder(
                                valueListenable: bmi,
                                builder: (context, bmiValue, child) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: greyBackground,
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
                                onPressed: submitting
                                    ? null
                                    : () async {
                                        if (validateForm()) {
                                          isSubmitting.value = true;
                                          setModalState(() {});

                                          final vitalsData = buildVitalsData();
                                          print(
                                            '\n========== SUBMITTING VITALS ==========',
                                          );
                                          print('Patient: $name');
                                          print('UHID: $uhid');
                                          print('Vitals Data: $vitalsData');
                                          print(
                                            '=======================================\n',
                                          );

                                          await _submitVitals(
                                            patient,
                                            vitalsData,
                                          );

                                          isSubmitting.value = false;
                                          setModalState(() {});
                                          Navigator.pop(context);
                                        } else {
                                          setModalState(() {});
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  backgroundColor: primaryPurple,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: submitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : const Text('Submit'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: submitting
                                    ? null
                                    : () {
                                        resetForm();
                                        setModalState(() {});
                                      },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  side: BorderSide(color: greyBorder),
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
              color: errorText != null ? Colors.red.shade300 : greyBorder,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: greyBackground,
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
                      hintStyle: TextStyle(color: textLight, fontSize: 14),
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
                            : greyBorder,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: greyBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: systolicController,
                        decoration: InputDecoration(
                          hintText: 'Systolic',
                          hintStyle: TextStyle(color: textLight, fontSize: 14),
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
                            : greyBorder,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: greyBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: diastolicController,
                        decoration: InputDecoration(
                          hintText: 'Diastolic',
                          hintStyle: TextStyle(color: textLight, fontSize: 14),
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

  // Show patient details with vitals data from GET API
  void _showPatientDetails(Map<String, dynamic> patient) async {
    // Show loading indicator while fetching vitals data
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Loading patient details...'),
              ],
            ),
          ),
        ),
      ),
    );

    // Fetch vitals data for this patient using GET API
    Map<String, dynamic>? vitalsData = await _fetchVitalsForPatient(patient);
    
    // Store in map for future reference
    if (vitalsData != null && mounted) {
      setState(() {
        _patientVitalsMap[patient['admissionId'].toString()] = vitalsData;
      });
      print('✅ Vitals data stored for patient: ${patient['patientName']}');
      print('   Vitals data: $vitalsData');
    } else {
      print('⚠️ No vitals data found for patient: ${patient['patientName']}');
    }
    
    // Close loading dialog
    if (mounted) Navigator.pop(context);
    
    // Show the details sheet with vitals data
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _buildPatientDetailsSheet(patient, vitalsData);
      },
    );
  }

  Widget _buildPatientDetailsSheet(
    Map<String, dynamic> patient,
    Map<String, dynamic>? vitalsData,
  ) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    String age1 = patient['age1']?.toString() ?? '0 Years';
    String gender = patient['gender']?.toString() ?? 'Male';
    String mobile = patient['mobileNo']?.toString() ?? 'N/A';
    String address = patient['address']?.toString() ?? 'N/A';
    String slot = patient['slot']?.toString() ?? '00:00';
    String bookingMode = patient['bookingMode']?.toString() ?? 'Walk-In';
    String appStatus = patient['app_Status']?.toString() ?? 'Walk-In';
    String purposeofVisit = patient['purposeofVisit']?.toString() ?? 'C';
    String purposeFull = purposeofVisit == 'C' ? 'Consultation' : 'Follow-up';
    String billNumber = patient['billNumber']?.toString() ?? '0';
    String referenceNumber = patient['referenceNumber']?.toString() ?? 'N/A';
    String referedBy = patient['referedBy']?.toString() ?? 'Self';
    String createdUser = patient['createdUser']?.toString() ?? 'N/A';
    String appointmentDate = patient['appointmentDate']?.toString() ?? 'N/A';
    int rowNumber = patient['rowNumber'] ?? 0;

    // Get appointments for this patient
    List<Map<String, dynamic>> patientAppointments =
        _patientAppointmentsMap[uhid] ?? [];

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
                      {'label': 'UHID', 'value': uhid},
                      {'label': 'Age', 'value': age1},
                      {'label': 'Gender', 'value': gender},
                      {'label': 'Mobile', 'value': mobile},
                      {'label': 'Address', 'value': address},
                    ]),
                    const SizedBox(height: 20),
                    _buildInfoSection('Appointment Details', [
                      {'label': 'Appointment Date', 'value': appointmentDate},
                      {'label': 'Time Slot', 'value': slot},
                      {'label': 'Mode', 'value': bookingMode},
                      {'label': 'Status', 'value': appStatus},
                      {'label': 'Type', 'value': purposeFull},
                      {
                        'label': 'Bill No.',
                        'value': billNumber != '0' ? billNumber : 'N/A',
                      },
                      {'label': 'Ref. No.', 'value': referenceNumber},
                      {'label': 'Referred By', 'value': referedBy},
                      {'label': 'Created By', 'value': createdUser},
                    ]),
                    const SizedBox(height: 20),
                    _buildActionButtons(patient),
                    if (patientAppointments.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _buildAppointmentsSection(patientAppointments),
                    ],
                    // Vitals Section - Display existing vitals data from GET API
                    if (vitalsData != null && vitalsData['vitals'] != null) ...[
                      const SizedBox(height: 20),
                      _buildVitalsSection(vitalsData['vitals']),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Build Vitals Section to display existing vitals data
  Widget _buildVitalsSection(Map<String, dynamic> vitals) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.monitor_heart, size: 18, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              'Vitals Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: greyBackground,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _buildVitalsRow('Temperature', '${vitals['temperature'] ?? '--'} °F'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('Pulse Rate', '${vitals['pulseRate'] ?? '--'} /min'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('Respiratory Rate', '${vitals['respRate'] ?? '--'} /min'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('SPO2', '${vitals['spO2'] ?? '--'} %'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('Blood Pressure', '${vitals['bloodPressure'] ?? '--'} mmHg'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('Pain Score', '${vitals['painScore'] ?? '--'} /10'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('Height', '${vitals['height'] ?? '--'} cm'),
              const Divider(height: 16, color: Colors.grey),
              _buildVitalsRow('Weight', '${vitals['weight'] ?? '--'} kg'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVitalsRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13, color: textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: primaryPurple,
          ),
        ),
      ],
    );
  }

  Widget _buildAppointmentsSection(List<Map<String, dynamic>> appointments) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.calendar_today, size: 18, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              'Outpatient Appointments (Last 1 Year)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: greyBackground,
            borderRadius: BorderRadius.circular(16),
          ),
          child: appointments.isEmpty
              ? Center(
                  child: Text(
                    'No appointments found',
                    style: TextStyle(color: textSecondary, fontSize: 13),
                  ),
                )
              : Column(
                  children: appointments.map((appointment) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  appointment['appointmentDate']
                                          ?.toString()
                                          .split('T')[0] ??
                                      'N/A',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: primaryPurple,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  appointment['bookingMode'] ?? 'N/A',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textSecondary,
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
                              color: primaryPurple.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              appointment['approxOPTime']
                                      ?.toString()
                                      .split(' ')
                                      .last ??
                                  '--:--',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryPurple,
                              ),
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

  Widget _buildPatientHeader(Map<String, dynamic> patient) {
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String uhid = patient['uhid']?.toString() ?? 'N/A';
    int rowNumber = patient['rowNumber'] ?? 0;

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
              '#$rowNumber',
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
                name,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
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
                      'UHID: $uhid',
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
        Row(
          children: [
            Icon(Icons.info_outline, size: 18, color: primaryPurple),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: greyBackground,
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
                    Expanded(
                      child: Text(
                        item['value']!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                        textAlign: TextAlign.right,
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
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Assessment for $name'),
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
                    content: Text('Assessment saved for $name'),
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

  Future<void> _refreshPatients() async {
    setState(() {
      _isRefreshing = true;
    });

    if (_isConnected) {
      await _callAllAPIs();
    } else {
      await Future.delayed(const Duration(seconds: 1));
    }

    setState(() {
      _isRefreshing = false;
    });

    _animationController.reset();
    _animationController.forward();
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
      body: !_isConnected
          ? _buildNoInternetUI()
          : SafeArea(
              child: RefreshIndicator(
                onRefresh: _refreshPatients,
                color: primaryPurple,
                backgroundColor: Colors.white,
                child: GestureDetector(
                  onTap: () {
                    FocusScope.of(context).unfocus();
                  },
                  child: FadeTransition(
                    opacity: _animationController,
                    child: Column(
                      children: [
                        _buildHeaderCard(),
                        if (_apiErrorDetails.isNotEmpty &&
                            _apiPatients.isEmpty)
                          Container(
                            margin: const EdgeInsets.all(16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      color: Colors.red.shade700,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Debug Info',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _apiErrorDetails,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Expanded(
                          child: _isLoading
                              ? _buildShimmerLoading()
                              : _apiResponse.isNotEmpty && _apiPatients.isEmpty
                              ? _buildEmptyState(
                                  _apiResponse,
                                  Icons.info_outline_rounded,
                                )
                              : Scrollbar(
                                  controller: _scrollController,
                                  thumbVisibility: true,
                                  thickness: 6,
                                  radius: const Radius.circular(10),
                                  child: CustomScrollView(
                                    controller: _scrollController,
                                    physics: const BouncingScrollPhysics(
                                      parent: AlwaysScrollableScrollPhysics(),
                                    ),
                                    slivers: [
                                      SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          100,
                                        ),
                                        sliver: SliverList(
                                          delegate: SliverChildBuilderDelegate(
                                            (context, index) {
                                              final patient =
                                                  filteredPatients[index];
                                              return _buildAnimatedPatientCard(
                                                patient,
                                                index,
                                              );
                                            },
                                            childCount: filteredPatients.length,
                                          ),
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
              ),
            ),
      bottomSheet: _buildBottomSearchBar(size),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 80,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(4),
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
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNoInternetUI() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: warningOrange.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.wifi_off_rounded,
                size: 32,
                color: warningOrange,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "No Internet",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Check your connection",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _callAllAPIs,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                "RETRY",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
                        widget.date.isNotEmpty
                            ? widget.date
                            : 'Date not available',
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
                            widget.time.isNotEmpty
                                ? widget.time
                                : 'Time not available',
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
    String name = patient['patientName']?.toString() ?? 'Unknown Patient';
    String uhid = patient['uhid']?.toString() ?? '';
    String age = patient['age']?.toString() ?? '0';
    String age1 = patient['age1']?.toString() ?? '0 Years';
    String gender = patient['gender']?.toString() ?? 'Male';
    String genderShort = gender.isNotEmpty ? gender[0].toUpperCase() : ' ';
    String slot = patient['slot']?.toString() ?? '00:00';
    String billNumber = patient['billNumber']?.toString() ?? '0';
    String bookingMode = patient['bookingMode']?.toString() ?? 'Walk-In';
    String appStatus = patient['app_Status']?.toString() ?? 'Walk-In';
    String purposeofVisit = patient['purposeofVisit']?.toString() ?? 'C';
    int rowNumber = patient['rowNumber'] ?? 0;

    bool isNewPatient = uhid.isEmpty;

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
              color: isNewPatient ? primaryPurple.withOpacity(0.3) : greyBorder,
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
                                name,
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
                                color: greyBackground,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isNewPatient
                                    ? 'UHID: Pending'
                                    : 'UHID: $uhid',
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
                              "$genderShort /",
                              age1,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: greyBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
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
                              slot,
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
                    Container(width: 1, height: 16, color: greyBorder),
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
                              billNumber != '0'
                                  ? 'Bill: $billNumber'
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: greyBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            "Mode: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: textLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              bookingMode,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: bookingMode == 'Appointment'
                                    ? infoBlue
                                    : warningOrange,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(width: 1, height: 16, color: greyBorder),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            "Type: ",
                            style: TextStyle(
                              fontSize: 11,
                              color: textLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              purposeofVisit == 'C'
                                  ? 'Consultation'
                                  : 'Follow-up',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: purposeofVisit == 'C'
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
    String name = patient['patientName']?.toString() ?? 'Unknown';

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
          name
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
    String text1,
    String text, {
    bool isHighlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: greyBackground,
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
            text1,
            style: TextStyle(
              fontSize: 9,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              color: isHighlighted ? primaryPurple : textSecondary,
            ),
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

  Widget _buildEmptyState(String message, IconData icon) {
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
                  child: Icon(icon, size: 48, color: Colors.grey.shade400),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                  textAlign: TextAlign.center,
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
}