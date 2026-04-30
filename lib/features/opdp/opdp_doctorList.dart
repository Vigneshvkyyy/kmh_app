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
import 'package:kmh_my_app/features/opdp/opdp_doctorAppointment.dart';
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
  final List<Animation<double>> _cardAnimations = [];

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

    String gender = item['Gender']?.toString().toLowerCase() ?? '';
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
