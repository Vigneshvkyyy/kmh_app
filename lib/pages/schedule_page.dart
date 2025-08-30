// ignore_for_file: unused_field, non_constant_identifier_names, deprecated_member_use, use_build_context_synchronously, avoid_print, unnecessary_brace_in_string_interps

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/animated_dropdown2.dart';
import '../widgets/consultant_card_widget.dart';
import 'cancelled_edit_page.dart';
import 'edit_schedule_page.dart';
import 'leave_edit_page.dart';
import '../widgets/schedule_toplocation_widget.dart';
import '../widgets/shimmer_widget.dart';
import 'login.dart';

enum FilterType { all, leave, cancelOp, deferred, direct, videoCall }

extension FilterTypeExtension on FilterType {
  bool isStatusFilter() {
    return this == FilterType.leave ||
        this == FilterType.cancelOp ||
        this == FilterType.deferred;
  }

  bool isModeFilter() {
    return this == FilterType.direct || this == FilterType.videoCall;
  }
}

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
  DateTime? _selectedDate;
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  final ScrollController _horizontalController = ScrollController();

  String timeRange = '';
  String _apiResponse = '';
  List<dynamic> _consultants = [];
  List<dynamic> _filteredConsultants = [];

  FilterType _selectedFilter = FilterType.all;

  bool get _isFilterActive => _selectedFilter != FilterType.all;

  // branch
  String selectedBranchValue = 'Pallikaranai';
  String? BranchErrorText;
  bool _apiMessageShown = false;
  FilterType _selectedStatusFilter = FilterType.all;
  FilterType _selectedModeFilter = FilterType.all;

  // timer
  int _countdown = 5;
  Timer? _countdownTimer;

  // WhatsApp-style inline filter panel state
  bool _isFilterOpen = false;

  // visual constants
  static const double _kSearchBarHeight = 70.0; // approximate visual height
  static const double _kGapBetweenPanelAndBar = 8.0;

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
    final now = DateTime.now();
    _selectedDate = now;
    _dateController.text = _formatDate(_selectedDate!);
    _searchController.addListener(_onSearchChanged);
    _searchController.addListener(() {
      setState(() {}); // update suffixIcon, etc.
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.unfocus();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _consultants.clear();
      _filteredConsultants.clear();
      _apiResponse = '';
      await _fetchData();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _dateController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  // -------------------- Helpers --------------------
  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  void _onSearchChanged() => _applyFilter();

  void _applyFilter() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredConsultants = _consultants.where((c) {
        final name = (c['ConsultantName'] ?? '').toString().toLowerCase();
        final speciality =
            (c['Specializations'] ?? '').toString().toLowerCase();
        final rawStatus =
            (c['ConsultationStatus'] ?? '').toString().toLowerCase();
        final normalizedStatus = rawStatus.replaceAll(RegExp(r'\s+|-|_'), '');

        final matchesSearch =
            query.isEmpty || name.contains(query) || speciality.contains(query);

        bool matchesStatus = true;
        bool matchesMode = true;

        switch (_selectedStatusFilter) {
          case FilterType.leave:
            matchesStatus = normalizedStatus.contains('leave');
            break;
          case FilterType.cancelOp:
            matchesStatus = normalizedStatus.contains('cancel');
            break;
          case FilterType.deferred:
            matchesStatus = normalizedStatus.contains('deferred');
            break;
          default:
            matchesStatus = true;
        }

        switch (_selectedModeFilter) {
          case FilterType.direct:
            matchesMode = (c['ConsultationMode']?.toString() == '0');
            break;
          case FilterType.videoCall:
            matchesMode = (c['ConsultationMode']?.toString() == '1');
            break;
          default:
            matchesMode = true;
        }

        return matchesSearch && matchesStatus && matchesMode;
      }).toList();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _applyFilter();
  }

  // -------------------- API --------------------
  Future<void> _fetchData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('loginId', widget.loginId);
    await prefs.setString('firstId', widget.loginDatas['LoginId'].toString());
    await prefs.setString('loginData', jsonEncode(widget.loginDatas));

    setState(() {
      _isLoading = true; // start shimmer
    });

    if (_selectedDate != null) {
      final locationId =
          branchLocationMap[selectedBranchValue.trim()] ?? "300300";

      final queryParams = {
        "fdate": _formatDate(_selectedDate!),
        "tdate": _formatDate(_selectedDate!),
        "locationid": locationId,
      };

      final apiUrl = Uri(
        scheme: "http",
        host: "111.93.118.27",
        port: 80,
        path: "KmhIApi/aircare/v1/consultant/schedule/v1",
        queryParameters: queryParams,
      );

      try {
        final AppAuthToken =
            "W3siTG9naW5JZCI6MSwiUm9sZXMiOiJTa3lSYW5nZXIiLCJDcmVhdGVkVGltZVN0YW1wIjoiSnVsIDI2IDIwMjUgIDI6NDdQTSIsIkV4cGlyeURhdGUiOiJTZXAgMjQgMjAyNSAgMjo0N1BNIiwiQXBwTmFtZSI6IlNreVJhbmdlciJ9XQ==";
        final AuthToken = widget.loginDatas['UserAuthToken'];
        final registeredBy = widget.loginDatas['LoginId'].toString();

        final client = HttpClient();
        final request = await client.openUrl('GET', apiUrl);
        request.headers.add('AppAuthToken', AppAuthToken,
            preserveHeaderCase: true);
        request.headers.add('AuthToken', AuthToken, preserveHeaderCase: true);
        request.headers.add('registeredBy', registeredBy,
            preserveHeaderCase: true);

        final response = await request.close();
        if (response.statusCode == 200) {
          final responseBody = await response.transform(utf8.decoder).join();
          final jsonData = json.decode(responseBody);

          setState(() {
            _consultants.clear();
            _filteredConsultants.clear();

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
        } else if (response.statusCode == 204) {
          setState(() {
            _consultants.clear();
            _filteredConsultants.clear();
            _apiResponse = 'No consultant slot available for selected date.';
          });
        } else {
          setState(() {
            _consultants.clear();
            _filteredConsultants.clear();
            _apiResponse =
                'Your session has ended. Please sign in again to continue using the app.';
            _apiMessageShown = false;
            _countdown = 10;
          });

          _countdownTimer?.cancel();
          _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
            if (_countdown > 1) {
              setState(() {
                _countdown--;
              });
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
      } catch (e) {
        setState(() {
          _apiResponse = 'Check your internet connection.';
        });
      }
    }

    setState(() {
      _isLoading = false; // stop shimmer
    });
  }

  // -------------------- Filter Dialog --------------------
 void _showFilterDialog() {
  String tempBranchValue = selectedBranchValue;
  FilterType tempStatusFilter = _selectedStatusFilter;
  FilterType tempModeFilter = _selectedModeFilter;
  DateTime? tempSelectedDate = _selectedDate;

  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: '',
    transitionDuration: const Duration(milliseconds: 400),
    pageBuilder: (context, animation, secondaryAnimation) {
      return const SizedBox.shrink();
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
      );

      return Transform.scale(
        scale: curved.value,
        child: Opacity(
          opacity: animation.value,
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Dialog(
                insetPadding: const EdgeInsets.all(16),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Center(
                        child: AnimatedOpacity(
                          opacity: 1,
                          duration: const Duration(milliseconds: 600),
                          child: const Text(
                            "Consultants Filter",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Branch + Date
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: AnimatedFancyDropdown2(
                              selectedValue: tempBranchValue,
                              items: dropdownBranch,
                              isExpanded: false,
                              onExpand: () {},
                              onChanged: (val) {
                                setModalState(() {
                                  tempBranchValue = val;
                                  BranchErrorText = null;
                                });
                              },
                              errorText: BranchErrorText,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: GestureDetector(
                              onTap: () async {
                                final now = DateTime.now();
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: tempSelectedDate ?? now,
                                  firstDate: now,
                                  lastDate: DateTime(now.year, now.month + 3, now.day),
                                  helpText: '',
                                  initialEntryMode: DatePickerEntryMode.calendarOnly,
                                  builder: (context, child) {
                                    return Theme(
                                      data: Theme.of(context).copyWith(
                                        dialogBackgroundColor: Colors.white,
                                        colorScheme: const ColorScheme.light(
                                          primary: Colors.deepPurple,
                                          onPrimary: Colors.white,
                                          surface: Colors.white,
                                          onSurface: Colors.black,
                                        ),
                                      ),
                                      child: child!,
                                    );
                                  },
                                );
                                if (picked != null && picked != tempSelectedDate) {
                                  setModalState(() => tempSelectedDate = picked);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeInOut,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade400),
                                  boxShadow: tempSelectedDate != null
                                      ? [
                                          BoxShadow(
                                            color: Colors.deepPurple.withOpacity(0.15),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          )
                                        ]
                                      : [],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tempSelectedDate != null
                                            ? DateFormat('dd-MM-yyyy').format(tempSelectedDate!)
                                            : "Select Date",
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: tempSelectedDate == null ? Colors.grey : Colors.black,
                                        ),
                                      ),
                                    ),
                                    Icon(Icons.calendar_today, size: 16, color: Colors.grey.shade600),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Status Filter
                      const Text("Status", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildHorizontalRadioOption(context, value: FilterType.all, groupValue: tempStatusFilter, label: 'All',
                              onChanged: (val) => setModalState(() => tempStatusFilter = val!)),
                            _buildHorizontalRadioOption(context, value: FilterType.leave, groupValue: tempStatusFilter, label: 'Leave',
                              onChanged: (val) => setModalState(() => tempStatusFilter = val!)),
                            _buildHorizontalRadioOption(context, value: FilterType.cancelOp, groupValue: tempStatusFilter, label: 'Cancelled',
                              onChanged: (val) => setModalState(() => tempStatusFilter = val!)),
                            _buildHorizontalRadioOption(context, value: FilterType.deferred, groupValue: tempStatusFilter, label: 'Deferred',
                              onChanged: (val) => setModalState(() => tempStatusFilter = val!)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Mode Filter
                      const Text("Consultation Mode", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildHorizontalRadioOption(context, value: FilterType.all, groupValue: tempModeFilter, label: 'All',
                              onChanged: (val) => setModalState(() => tempModeFilter = val!)),
                            _buildHorizontalRadioOption(context, value: FilterType.direct, groupValue: tempModeFilter, label: 'Direct',
                              onChanged: (val) => setModalState(() => tempModeFilter = val!)),
                            _buildHorizontalRadioOption(context, value: FilterType.videoCall, groupValue: tempModeFilter, label: 'Video',
                              onChanged: (val) => setModalState(() => tempModeFilter = val!)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Buttons
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey.shade300,
                                foregroundColor: Colors.black87,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: const Text('Close'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  _selectedStatusFilter = tempStatusFilter;
                                  _selectedModeFilter = tempModeFilter;
                                  selectedBranchValue = tempBranchValue;
                                  if (tempSelectedDate != null) {
                                    _selectedDate = tempSelectedDate;
                                    _dateController.text = _formatDate(_selectedDate!);
                                  }
                                  _applyFilter();
                                });
                                Navigator.of(context).pop();
                                _fetchData();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.deepPurple,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 4,
                                shadowColor: Colors.deepPurple.withOpacity(0.4),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: const Text('Apply', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}



  Widget _buildHorizontalRadioOption(
    BuildContext context, {
    required FilterType value,
    required FilterType groupValue,
    required String label,
    required ValueChanged<FilterType?> onChanged,
  }) {
    final isSelected = value == groupValue;

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        showCheckmark: false,
        avatar: null,
        label: Text(label, style:  TextStyle(fontSize: 11.5,color: Colors.black,fontWeight: FontWeight.bold)),
        selected: isSelected,
        onSelected: (selected) => onChanged(selected ? value : null),
        selectedColor: Colors.white,
        labelStyle: TextStyle(
          color: isSelected ? Colors.deepPurple : Colors.grey.shade800,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? Colors.deepPurple : Colors.grey.shade300,
            width: 1,
          ),
        ),
        backgroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mq = MediaQuery.of(context);
    final size = mq.size;

    return WillPopScope(
      onWillPop: () async {
        // If session ended, block back
        if (_apiResponse.contains("Your session has ended")) {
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
                      onPressed: () => Navigator.pop(context),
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

                ConsultantCardTopInfo(
                  selectedBranchValue: selectedBranchValue,
                  filteredConsultants:
                      _filteredConsultants.cast<Map<String, dynamic>>(),
                  selectedDate: _selectedDate,
                ),

                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.only(top: 2),
                    child: _isLoading
                        ? ListView.builder(
                            itemCount: 6,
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
                                  padding: const EdgeInsets.only(bottom: 80),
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

                                        Future<void> refreshData() async {
                                          setState(() {
                                            _isLoading = true;
                                            _searchController.clear();
                                            FocusScope.of(context)
                                                .unfocus();
                                          });

                                          await _fetchData();

                                          setState(() {
                                            _filteredConsultants =
                                                _consultants;
                                            _isLoading = false;
                                          });
                                        }

                                        if (status.contains('cancelled')) {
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
                                        } else if (status
                                            .contains('leave')) {
                                          final result = await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => LeaveEditPage(
                                                logId: widget.loginId,
                                                consultant: c,
                                                location:
                                                    selectedBranchValue,
                                                selectedDate:
                                                    _selectedDate!,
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
                                                location:
                                                    selectedBranchValue,
                                                selectedDate:
                                                    _selectedDate!,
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
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  child: SizedBox(
                                    height: size.height * 0.7,
                                    child: Center(
                                      child: _buildEmptyMessage(),
                                    ),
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
        bottomSheet: _buildBottomSearchBar(size),
      ),
    );
  }

  Widget _buildBottomSearchBar(Size size) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.7),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: Colors.deepPurple.withOpacity(0.1)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
            child: Row(
              children: [
                // Search Field
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    onChanged: (_) => _applyFilter(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search name & speciality',
                      hintStyle: TextStyle(
                        fontFamily: 'Poppins',
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Image.asset(
                          "assets/images/basic-ui.png",
                          height: size.height * 0.02,
                          width: size.width * 0.05,
                          fit: BoxFit.contain,
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear,
                                color: Colors.deepPurple,
                                size: 20,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                FocusScope.of(context).unfocus();
                                _fetchData();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 30,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(40),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Filter Button with Badge
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      _searchFocusNode.unfocus();
                      _showFilterDialog();
                    },
                    borderRadius: BorderRadius.circular(100),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.deepPurple.withOpacity(0.08),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                            border: Border.all(
                              color: _isFilterActive
                                  ? Colors.deepPurple.withOpacity(0.3)
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Icon(
                            Icons.filter_list_rounded,
                            size: 24,
                            color: _isFilterActive
                                ? Colors.deepPurple
                                : Colors.grey.shade700,
                          ),
                        ),

                        if (_filteredConsultants.isNotEmpty)
                          Positioned(
                            top: -1,
                            right: -4,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 400),
                              opacity: 1.0,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.deepPurple,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.deepPurple.withOpacity(0.35),
                                      blurRadius: 5,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  _filteredConsultants.length.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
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
    );
  }

Widget _buildEmptyMessage() {
  String message = '';

  // ✅ Step 1: Handle session expired first (highest priority)
  if (_apiResponse.contains("Your session has ended")) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.35,
              width: MediaQuery.of(context).size.width,
              child: Image.asset("assets/images/vector.jpg"),
            ),
            const SizedBox(height: 12),
            Text(
              "Your session has ended. Please sign in again to continue using the app.",
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
            Column(
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.35,
                  width: MediaQuery.of(context).size.width,
                  child: Image.asset("assets/images/re-login.jpg"),
                ),
                const SizedBox(height: 20),
                Text(
                  "Automatically redirecting to login page in ${_countdown} seconds..",
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ✅ Step 2: Handle search / filter empty cases
  final isSearchActive = _searchController.text.trim().isNotEmpty;

  if (isSearchActive && _filteredConsultants.isEmpty) {
    message = 'No matching consultant found.';
  } else {
    if (_selectedStatusFilter != FilterType.all) {
      switch (_selectedStatusFilter) {
        case FilterType.leave:
          message = 'No consultants on leave.';
          break;
        case FilterType.cancelOp:
          message = 'No consultants with canceled OP.';
          break;
        case FilterType.deferred:
          message = 'No consultants with deferred.';
          break;
        default:
          message = '';
      }
    } else if (_selectedModeFilter != FilterType.all) {
      switch (_selectedModeFilter) {
        case FilterType.direct:
          message = 'No direct doctors available.';
          break;
        case FilterType.videoCall:
          message = 'No video call doctors available.';
          break;
        default:
          message = '';
      }
    } else {
      // ✅ Step 3: Handle empty consultants for the selected date (like Sunday)
      if (_apiResponse.isNotEmpty) {
        message = _apiResponse;
      } else if (_consultants.isEmpty) {
        message = "No consultants available for the selected date.";
      }
    }
  }

  // ✅ Step 4: Return empty widget if still no message
  if (message.isEmpty) return const SizedBox.shrink();

  // ✅ Step 5: Default empty message UI
  return Center(
    child: Padding(
      padding: const EdgeInsets.only(top: 50),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.35,
            width: MediaQuery.of(context).size.width,
            child: Image.asset("assets/images/vector.jpg"),
          ),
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
      ),
    ),
  );
}


}