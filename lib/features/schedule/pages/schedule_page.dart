// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/schedule/pages/check_in_out_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/widgets/bottom_search_bar.dart';
import '../widgets/consultant_card_widget.dart';
import '../widgets/consultant_filter_dialog.dart';
import 'cancelled_edit_page.dart';
import 'edit_schedule_page.dart';
import 'leave_edit_page.dart';
import '../widgets/schedule_toplocation_widget.dart';
import '../../../core/widgets/shimmer_widget.dart';
import '../../auth/pages/login.dart';

class SchedulePage extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginDatas;

  const SchedulePage({
    super.key,
    required this.loginId,
    required this.loginDatas,
  });

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  bool _isLoading = false;
  bool _sessionExpired = false;
  bool _appTokenExpired = false; // NEW: Track app token expiry
  bool _isConnected = true;
  DateTime? _selectedDate;
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  final ScrollController _horizontalController = ScrollController();

  String timeRange = '';
  String _apiResponse = '';
  List<dynamic> _consultants = [];
  List<dynamic> _filteredConsultants = [];

  // Changed from single FilterType to Set for multiple status selection
  Set<FilterType> _selectedStatusFilters = {FilterType.all};
  FilterType _selectedModeFilter = FilterType.all;

  bool get _isFilterActive =>
      !_selectedStatusFilters.contains(FilterType.all) ||
      _selectedModeFilter != FilterType.all;

  // branch
  String selectedBranchValue = 'Pallikaranai';
  String? BranchErrorText;
  bool _apiMessageShown = false;

  // timer
  int _countdown = 5;
  Timer? _countdownTimer;

  // Connectivity
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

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

  @override
  void initState() {
    super.initState();
    _isLoading = true;
    final now = DateTime.now();
    _selectedDate = now;
    _dateController.text = _formatDate(_selectedDate!);
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.unfocus();
    });

    // Initialize connectivity check
    _initConnectivity();

    // Listen to connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _updateConnectionStatus,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _consultants.clear();
      _filteredConsultants.clear();
      _apiResponse = '';
      if (_isConnected) {
        await _fetchData();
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
    _dateController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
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

    // Check if any of the connectivity results indicate a connection
    final isConnected =
        results.isNotEmpty &&
        results.any((result) => result != ConnectivityResult.none);

    if (mounted) {
      setState(() {
        _isConnected = isConnected;
      });
    }

    // If we just regained connectivity, fetch data immediately
    if (!previouslyConnected && _isConnected && mounted) {
      setState(() {
        _apiResponse = ''; // Clear error message
        _isLoading = true; // Show loading
      });
      await _fetchData();
    }
    // If we lost connectivity, show error message
    else if (previouslyConnected && !_isConnected && mounted) {
      setState(() {
        _apiResponse = 'No internet connection.';
        _isLoading = false;
      });
    }
  }

  // -------------------- Helpers --------------------
  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  void _onSearchChanged() => _applyFilter();

  // Apply filter logic - Make this public so it can be accessed
  void _applyFilter() {
    if (!mounted) return;

    final query = _searchController.text.toLowerCase();
    setState(() {
      // On initial load, filter out Leave and Cancelled consultants
      List<dynamic> consultantsToFilter = _consultants;

      _filteredConsultants = consultantsToFilter.where((c) {
        final name = (c['ConsultantName'] ?? '').toString().toLowerCase();
        final speciality = (c['Specializations'] ?? '')
            .toString()
            .toLowerCase();
        final rawStatus = (c['ConsultationStatus'] ?? '')
            .toString()
            .toLowerCase();
        final normalizedStatus = rawStatus.replaceAll(RegExp(r'\s+|-|_'), '');

        final matchesSearch =
            query.isEmpty || name.contains(query) || speciality.contains(query);

        bool matchesStatus = true;
        bool matchesMode = true;

        // Status filter logic - check if any selected status matches
        if (!_selectedStatusFilters.contains(FilterType.all)) {
          matchesStatus = false;
          for (var statusFilter in _selectedStatusFilters) {
            switch (statusFilter) {
              case FilterType.leave:
                if (normalizedStatus.contains('leave')) {
                  matchesStatus = true;
                }
                break;
              case FilterType.cancelOp:
                if (normalizedStatus.contains('cancel')) {
                  matchesStatus = true;
                }
                break;
              case FilterType.deferred:
                if (normalizedStatus.contains('deferred')) {
                  matchesStatus = true;
                }
                break;
              default:
                matchesStatus = true;
            }
            if (matchesStatus) break; // Break early if any status matches
          }
        }

        // Mode filter logic
        if (_selectedModeFilter != FilterType.all) {
          final mode = c['ConsultationMode']?.toString();
          switch (_selectedModeFilter) {
            case FilterType.direct:
              matchesMode = (mode == '0');
              break;
            case FilterType.videoCall:
              matchesMode = (mode == '1');
              break;
            default:
              matchesMode = true;
          }
        }

        return matchesSearch && matchesStatus && matchesMode;
      }).toList();
    });
  }

  // Get filtered consultants based on specific filter criteria
  List<dynamic> _getFilteredConsultantsForStatus(Set<FilterType> statusFilters, FilterType modeFilter, String searchQuery) {
    final query = searchQuery.toLowerCase();
    
    return _consultants.where((c) {
      final name = (c['ConsultantName'] ?? '').toString().toLowerCase();
      final speciality = (c['Specializations'] ?? '')
          .toString()
          .toLowerCase();
      final rawStatus = (c['ConsultationStatus'] ?? '')
          .toString()
          .toLowerCase();
      final normalizedStatus = rawStatus.replaceAll(RegExp(r'\s+|-|_'), '');

      final matchesSearch =
          query.isEmpty || name.contains(query) || speciality.contains(query);

      bool matchesStatus = true;
      bool matchesMode = true;

      // Status filter logic
      if (!statusFilters.contains(FilterType.all)) {
        matchesStatus = false;
        for (var statusFilter in statusFilters) {
          switch (statusFilter) {
            case FilterType.leave:
              if (normalizedStatus.contains('leave')) {
                matchesStatus = true;
              }
              break;
            case FilterType.cancelOp:
              if (normalizedStatus.contains('cancel')) {
                matchesStatus = true;
              }
              break;
            case FilterType.deferred:
              if (normalizedStatus.contains('deferred')) {
                matchesStatus = true;
              }
              break;
            default:
              matchesStatus = true;
          }
          if (matchesStatus) break;
        }
      }

      // Mode filter logic
      if (modeFilter != FilterType.all) {
        final mode = c['ConsultationMode']?.toString();
        switch (modeFilter) {
          case FilterType.direct:
            matchesMode = (mode == '0');
            break;
          case FilterType.videoCall:
            matchesMode = (mode == '1');
            break;
          default:
            matchesMode = true;
        }
      }

      return matchesSearch && matchesStatus && matchesMode;
    }).toList();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (mounted) {
      _applyFilter();
    }
  }

  // -------------------- API --------------------
  Future<void> _fetchData() async {
    // First, check the current connectivity status
    final connectivityResult = await _connectivity.checkConnectivity();
    final currentlyConnected =
        connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);

    // Update our connection state with mounted check
    if (mounted) {
      setState(() {
        _isConnected = currentlyConnected;
      });
    }

    // Don't try to fetch data if there's no internet connection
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
        _appTokenExpired = false; // Reset app token expired state
      });
    }

    if (_selectedDate != null) {
      final locationId =
          branchLocationMap[selectedBranchValue.trim()] ?? "300300";

      final queryParams = {
        "fdate": _formatDate(_selectedDate!),
        "tdate": _formatDate(_selectedDate!),
        "locationid": locationId,
      };
      print("666666666666666666666666666${queryParams}");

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
          final jsonData = json.decode(responseBody);

          if (mounted) {
            setState(() {
              _consultants.clear();
              _filteredConsultants.clear();
              _sessionExpired = false;
              _appTokenExpired = false;

              if (jsonData is List && jsonData.isNotEmpty) {
                _consultants = jsonData.map((consultant) {
                  final opSlotTime = consultant['OPSlotTime']?.toString();
                  final aopSlotTime = consultant['AOPSlotTime']?.toString();

                  if (opSlotTime != null &&
                      aopSlotTime != null &&
                      opSlotTime != aopSlotTime) {
                    consultant['ConsultationStatus'] = 'Deferred';
                  }
                  if (consultant['ConsultationStatusCode'] == 5 &&
                      opSlotTime != aopSlotTime) {
                    consultant['ConsultationStatus'] = 'Leave';
                  }
                  if (consultant['ConsultationStatusCode'] == -1 &&
                      opSlotTime != aopSlotTime) {
                    consultant['ConsultationStatus'] = 'Cancelled';
                  }

                  return consultant;
                }).toList();

                _applyFilter();
                _apiResponse = '';
                _apiMessageShown = false;
              } else if (jsonData is Map && jsonData['Message'] != null) {
                if (!_apiMessageShown) {
                  _apiResponse = jsonData['Message'].toString();
                  _apiMessageShown = true;
                }
              } else {
                if (!_apiMessageShown) {
                  _apiResponse = 'No data available for the selected date.';
                  _apiMessageShown = true;
                }
              }
            });
          }
        } else if (response.statusCode == 204) {
          if (mounted) {
            setState(() {
              _consultants.clear();
              _filteredConsultants.clear();
              _sessionExpired = false;
              _appTokenExpired = false;
              _apiResponse = 'No consultant slot available for selected date.';
            });
          }
        } else if (response.statusCode == 500) {
          // Handle server error (500)
          if (mounted) {
            setState(() {
              _consultants.clear();
              _filteredConsultants.clear();
              _sessionExpired = false;
              _appTokenExpired = false;
              _apiResponse = 'Server error. Please try again later.';
              _apiMessageShown = false;
            });
          }
        } else {
          // For 401/403 status codes, check the error message to distinguish between token types
          final isSessionExpiry =
              response.statusCode == 401 || response.statusCode == 403;

          if (isSessionExpiry) {
            final responseBody = await response.transform(utf8.decoder).join();
            final jsonData = json.decode(responseBody);
            final errorMessage =
                jsonData['Message']?.toString().toLowerCase() ?? '';

            // Check if it's app token expiration
            if (errorMessage.contains('invalid application token') ||
                errorMessage.contains('app token') ||
                errorMessage.contains('application token')) {
              if (mounted) {
                setState(() {
                  _consultants.clear();
                  _filteredConsultants.clear();
                  _appTokenExpired = true;
                  _sessionExpired = false;
                  _apiResponse =
                      'Application token expired. Please update the app.';
                  _apiMessageShown = false;
                });
              }
            } else {
              // User token expiration
              if (mounted) {
                setState(() {
                  _consultants.clear();
                  _filteredConsultants.clear();
                  _sessionExpired = true;
                  _appTokenExpired = false;
                  _apiResponse =
                      'Your session has ended. Please sign in again to continue using the app.';
                  _apiMessageShown = false;
                  _countdown = 10;
                });
              }

              // Start countdown timer for session expiry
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
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => LoginPage()),
                      (route) => false,
                    );
                  }
                }
              });
            }
          } else {
            // For other errors (400, 404, etc.)
            if (mounted) {
              setState(() {
                _consultants.clear();
                _filteredConsultants.clear();
                _sessionExpired = false;
                _appTokenExpired = false;
                _apiResponse =
                    'Error: ${response.statusCode}. Please try again.';
              });
            }
          }
        }
      } on SocketException catch (_) {
        if (mounted) {
          setState(() {
            _isConnected = false;
            _apiResponse = 'No internet connection.';
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _sessionExpired = false;
            _appTokenExpired = false;
            _apiResponse = 'An error occurred: ${e.toString()}';
          });
        }
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  int _getStatusCount(FilterType filter) {
    switch (filter) {
      case FilterType.leave:
        return _consultants.where((c) {
          final status = (c['ConsultationStatus'] ?? '')
              .toString()
              .toLowerCase();
          return status.contains('leave');
        }).length;
      case FilterType.cancelOp:
        return _consultants.where((c) {
          final status = (c['ConsultationStatus'] ?? '')
              .toString()
              .toLowerCase();
          return status.contains('cancel');
        }).length;
      case FilterType.deferred:
        return _consultants.where((c) {
          final status = (c['ConsultationStatus'] ?? '')
              .toString()
              .toLowerCase();
          return status.contains('deferred');
        }).length;
      default:
        return 0;
    }
  }

  int _getModeCount(FilterType filter) {
    switch (filter) {
      case FilterType.direct:
        return _consultants.where((c) {
          final mode = (c['ConsultationMode'] ?? '').toString().toLowerCase();
          return mode.contains('direct');
        }).length;
      case FilterType.videoCall:
        return _consultants.where((c) {
          final mode = (c['ConsultationMode'] ?? '').toString().toLowerCase();
          return mode.contains('video');
        }).length;
      default:
        return 0;
    }
  }

  // -------------------- Filter Dialog --------------------
  void _showFilterDialog() {
    // Calculate status counts from consultants data
    final statusCounts = {
      FilterType.leave: _consultants.where((c) {
        final status = (c['ConsultationStatus'] ?? '').toString().toLowerCase();
        return status.contains('leave');
      }).length,
      FilterType.cancelOp: _consultants.where((c) {
        final status = (c['ConsultationStatus'] ?? '').toString().toLowerCase();
        return status.contains('cancel');
      }).length,
      FilterType.deferred: _consultants.where((c) {
        final status = (c['ConsultationStatus'] ?? '').toString().toLowerCase();
        return status.contains('deferred');
      }).length,
    };

    // Calculate mode counts from consultants data
    final modeCounts = {
      FilterType.direct: _consultants.where((c) {
        final mode = (c['ConsultationMode'] ?? '').toString().toLowerCase();
        return mode.contains('direct');
      }).length,
      FilterType.videoCall: _consultants.where((c) {
        final mode = (c['ConsultationMode'] ?? '').toString().toLowerCase();
        return mode.contains('video');
      }).length,
    };

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return FilterDialog(
          initialBranchValue: selectedBranchValue,
          initialStatusFilters: _selectedStatusFilters,
          initialModeFilter: _selectedModeFilter,
          initialSelectedDate: _selectedDate,
          dropdownBranch: dropdownBranch,
          statusCounts: statusCounts,
          modeCounts: modeCounts,
          onApply: (branchValue, statusFilters, modeFilter, selectedDate) {
            if (mounted) {
              setState(() {
                _selectedStatusFilters = statusFilters;
                _selectedModeFilter = modeFilter;
                selectedBranchValue = branchValue;
                if (selectedDate != null) {
                  _selectedDate = selectedDate;
                  _dateController.text = _formatDate(_selectedDate!);
                }
                _applyFilter();
              });
            }
            _fetchData();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mq = MediaQuery.of(context);
    final size = mq.size;

    return WillPopScope(
      onWillPop: () async {
        if (_sessionExpired || _appTokenExpired) {
          return false;
        }
        return true;
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Back Button
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back,
                        size: 20,
                        color: Colors.black,
                      ),
                      onPressed: _sessionExpired || _appTokenExpired
                          ? null
                          : () => Navigator.pop(context),
                    ),

                    // Title
                    const Expanded(
                      child: Text(
                        "Consultants List (OP)",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),

                // Only show consultant info if session is not expired and has internet
                if (!_sessionExpired &&
                    !_appTokenExpired &&
                    _isConnected &&
                    _selectedDate != null)
                  ConsultantCardTopInfo(
                    selectedBranchValue: selectedBranchValue,
                    filteredConsultants: _filteredConsultants
                        .cast<Map<String, dynamic>>(),
                    selectedDate: _selectedDate!,
                    // Pass filter parameters
                    searchQuery: _searchController.text,
                    statusFilters: _selectedStatusFilters,
                    modeFilter: _selectedModeFilter,
                    allConsultants: _consultants.cast<Map<String, dynamic>>(),
                    // Pass the filter function
                    onFilterApplied: () {
                      // This function will be called from ConsultantCardTopInfo
                      // when the user wants to apply a filter from there
                      _showFilterDialog();
                    },
                  ),

                // Filter indicators (only show when filters are active and session is valid)
                if (_isFilterActive &&
                    !_sessionExpired &&
                    !_appTokenExpired &&
                    _isConnected)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        if (!_selectedStatusFilters.contains(FilterType.all))
                          ..._selectedStatusFilters.map((filter) {
                            // ✅ Get count for this status
                            final count = _getStatusCount(filter);
                            final label =
                                'Status: ${_getFilterLabel(filter)}${count > 0 ? ' ($count)' : ''}';

                            return Chip(
                              label: Text(
                                label,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: Colors.grey.shade100,
                              deleteIcon: const Icon(Icons.close, size: 16),
                              onDeleted: () {
                                if (mounted) {
                                  setState(() {
                                    _selectedStatusFilters.remove(filter);
                                    if (_selectedStatusFilters.isEmpty) {
                                      _selectedStatusFilters.add(
                                        FilterType.all,
                                      );
                                    }
                                    _applyFilter();
                                  });
                                }
                              },
                            );
                          }),
                        if (_selectedModeFilter != FilterType.all)
                          // ✅ Get count for this mode
                          Chip(
                            label: Text(
                              'Mode: ${_getFilterLabel(_selectedModeFilter)}${_getModeCount(_selectedModeFilter) > 0 ? ' (${_getModeCount(_selectedModeFilter)})' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: Colors.deepPurple.withOpacity(0.1),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            onDeleted: () {
                              if (mounted) {
                                setState(() {
                                  _selectedModeFilter = FilterType.all;
                                  _applyFilter();
                                });
                              }
                            },
                          ),
                      ],
                    ),
                  ),

                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.only(top: 2),
                    child: _appTokenExpired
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
                        ? ListView.builder(
                            itemCount: 5,
                            itemBuilder: (_, __) => shimmerLoadingCard(size),
                          )
                        : _filteredConsultants.isNotEmpty
                        ? Scrollbar(
                            controller: _horizontalController,
                            thumbVisibility: false,
                            trackVisibility: false,
                            interactive: true,
                            thickness: 4,
                            radius: const Radius.circular(10),
                            child: ListView.builder(
                              controller: _horizontalController,
                              padding: EdgeInsets.only(
                                bottom:
                                    (80 +
                                    MediaQuery.of(
                                      context,
                                    ).padding.bottom), // <-- increase padding
                              ),

                              itemCount: _filteredConsultants.length,
                              itemBuilder: (context, index) {
                                final c = _filteredConsultants[index];
                                return ConsultantCard(
                                  consultant: c,
                                  size: size,
                                  searchQuery: _searchController.text,
                                  onTap: () async {
                                    final status =
                                        (c['ConsultationStatus'] ?? '')
                                            .toString()
                                            .toLowerCase();
                                    final statusCode =
                                        (c['ConsultationStatusCode'] ?? '')
                                            .toString()
                                            .toLowerCase();

                                    Future<void> refreshData({
                                      bool resetFilters = true,
                                    }) async {
                                      if (mounted) {
                                        setState(() {
                                          _isLoading = true;
                                          _searchController.clear();
                                          FocusScope.of(context).unfocus();
                                        });
                                      }

                                      await _fetchData();

                                      if (mounted) {
                                        setState(() {
                                          _filteredConsultants = _consultants;
                                          _isLoading = false;

                                          if (resetFilters) {
                                            _selectedStatusFilters = {
                                              FilterType.all,
                                            };
                                            _selectedModeFilter =
                                                FilterType.all;
                                          }
                                        });
                                      }
                                    }

                                    if (statusCode.contains('-1')) {
                                      final shouldRefresh =
                                          await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  CancelOpDetailPage(
                                                    logId: widget.loginId,
                                                    consultant: c,
                                                    location:
                                                        selectedBranchValue,
                                                    selectedDate:
                                                        _selectedDate!,
                                                  ),
                                            ),
                                          );

                                      if (shouldRefresh == true) {
                                        await refreshData();
                                      }
                                    } else if (statusCode.contains('5')) {
                                      final result = await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => LeaveEditPage(
                                            logId: widget.loginId,
                                            consultant: c,
                                            location: selectedBranchValue,
                                            selectedDate: _selectedDate!,
                                          ),
                                        ),
                                      );

                                      if (result == true) {
                                        await refreshData();
                                      }
                                    } else if (statusCode.contains('1') ||
                                        statusCode.contains('2')) {
                                      final result = await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => CheckInOut(
                                            logId: widget.loginId,
                                            consultant: c,
                                            location: selectedBranchValue,
                                            selectedDate: _selectedDate!,
                                          ),
                                        ),
                                      );

                                      if (result == true) {
                                        await refreshData();
                                      }
                                    } else {
                                      _searchFocusNode.unfocus();
                                      final result = await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => EditPage(
                                            logId: widget.loginId,
                                            consultant: c,
                                            location: selectedBranchValue,
                                            selectedDate: _selectedDate!,
                                          ),
                                        ),
                                      );

                                      if (result == true) {
                                        await refreshData();
                                      }
                                    }
                                  },
                                  selectedDate: _selectedDate!,
                                );
                              },
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _fetchData,
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: SizedBox(
                                height: size.height * 0.7,
                                child: Center(child: _buildEmptyMessage()),
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // ---------------- Bottom Search Bar ----------------
        // Only show search bar if session is not expired and has internet
        bottomSheet: _sessionExpired || _appTokenExpired || !_isConnected
            ? null
            : Container(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom > 0
                      ? 0
                      : MediaQuery.of(context).padding.bottom,
                ),
                color: Colors.white,
                child: BottomSearchBar(
                  size: size,
                  searchController: _searchController,
                  searchFocusNode: _searchFocusNode,
                  onFilterPressed: () {
                    _searchFocusNode.unfocus();
                    _showFilterDialog();
                  },
                  filteredConsultantsCount: _filteredConsultants.length,
                  isFilterActive: _isFilterActive,
                  onSearchChanged: (_) => _applyFilter(),
                ),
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
            // Updated retry button to match your UI style
            ElevatedButton(
              onPressed: _fetchData,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple, // Primary color
                foregroundColor: Colors.white, // Text color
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
      )
    );
  }

  Widget _buildEmptyMessage() {
    if (_isLoading || _sessionExpired || _appTokenExpired || !_isConnected) {
      return const SizedBox.shrink();
    }

    String message = '';
    final isSearchActive = _searchController.text.trim().isNotEmpty;
    final hasActiveFilters =
        !_selectedStatusFilters.contains(FilterType.all) ||
        _selectedModeFilter != FilterType.all;

    if (isSearchActive && _filteredConsultants.isEmpty) {
      message = 'No matching consultant found.';
    } else if (hasActiveFilters && _filteredConsultants.isEmpty) {
      message = 'No consultants match the selected filters.';
    } else if (_apiResponse.isNotEmpty) {
      message = _apiResponse;
    } else if (_consultants.isEmpty) {
      message = "No consultants available for ${_formatDate(_selectedDate!)}.";
    }

    if (message.isEmpty) return const SizedBox.shrink();

    return _buildMessageUI(message);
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
      )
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
      child: Image.asset("assets/images/vector.jpg"),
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
          height: 200, // fixed height
          width: 200, // fixed width
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  // Helper method to get filter labels
  String _getFilterLabel(FilterType filter) {
    switch (filter) {
      case FilterType.leave:
        return 'Leave';
      case FilterType.cancelOp:
        return 'Cancelled';
      case FilterType.deferred:
        return 'Deferred';
      case FilterType.direct:
        return 'Direct';
      case FilterType.videoCall:
        return 'Video Call';
      default:
        return 'All';
    }
  }
}