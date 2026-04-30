// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:kmh_my_app/features/home/widgets/admission_discharged_page.dart';
import 'package:kmh_my_app/features/home/widgets/agewise_os.dart';
import 'package:kmh_my_app/features/home/widgets/bed_occupancy_page.dart';
import 'package:kmh_my_app/features/home/widgets/billed_page.dart';
import 'package:kmh_my_app/features/home/widgets/dern_page.dart';
import 'package:kmh_my_app/features/home/widgets/imaging_page.dart';
import 'package:kmh_my_app/features/home/widgets/pharmacy_page.dart';
import 'package:kmh_my_app/features/home/widgets/dialysis_page.dart';
import 'package:kmh_my_app/features/home/widgets/drawer_widget.dart';
import 'package:kmh_my_app/features/opdp/opdp_doctorList.dart';
import 'package:kmh_my_app/features/schedule/sample.dart' hide AnimatedBuilder;
import 'package:kmh_my_app/features/schedule/sample2.dart' hide AnimatedBuilder;
import '../../schedule/pages/schedule_page.dart';

class HomePage extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginData;

  const HomePage({super.key, required this.loginId, required this.loginData});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? currentBackPressTime;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _slideAnimation = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
      ),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<bool> _onWillPop() async {
    DateTime now = DateTime.now();

    if (_scaffoldKey.currentState?.isDrawerOpen == true) {
      Navigator.of(context).pop();
      return false;
    }

    if (currentBackPressTime == null ||
        now.difference(currentBackPressTime!) > const Duration(seconds: 2)) {
      currentBackPressTime = now;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Press back again to exit app'),
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.deepPurple,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );

      return false;
    }

    return true;
  }

  Widget _buildMenuButton({
    required String title,
    required IconData icon,
    required Widget page,
    String? imagePath,
    required int index,
  }) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final delay = index * 0.05;

        // Create a separate animation for each button based on the controller
        final buttonAnimation = CurvedAnimation(
          parent: _animationController,
          curve: Interval(
            delay.clamp(0.0, 0.95),
            0.5 + delay.clamp(0.0, 0.5),
            curve: Curves.easeOut,
          ),
        );

        return Transform.translate(
          offset: Offset(
            0,
            _slideAnimation.value * (1 - buttonAnimation.value),
          ),
          child: Opacity(opacity: buttonAnimation.value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.deepPurple.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
              spreadRadius: 1,
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Colors.white, Colors.white, Color(0xFFFCFAFF)],
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              _onMenuTap(title, page);
            },
            borderRadius: BorderRadius.circular(16),
            splashColor: Colors.deepPurple.withOpacity(0.1),
            highlightColor: Colors.deepPurple.withOpacity(0.05),
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.deepPurple.withOpacity(0.1),
                          Colors.deepPurple.withOpacity(0.2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.deepPurple.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: imagePath != null
                          ? Image.asset(
                              imagePath,
                              color: Colors.deepPurple,
                              height: 26,
                              width: 26,
                              fit: BoxFit.contain,
                            )
                          : Icon(icon, color: Colors.deepPurple, size: 26),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade800,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _getSubtitle(title),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.deepPurple,
                        size: 20,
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

  String _getSubtitle(String title) {
    switch (title) {
      case 'DERN':
        return 'Referral & Contribution';
      case 'Bed Occupancy':
        return 'Hospital Bed Status';
      case 'Age wise OS':
        return 'Patient Age Analysis';
      case 'Admission & Discharge':
        return 'Patient Flow';
      case 'Dialysis':
        return 'Treatment Data';
      case 'Pharmacy':
        return 'Medicine & Inventory';
      case 'Imaging':
        return 'Radiology & Scans';
      case 'Billed':
        return 'Active Patient Bills';
      case 'Billed(Discharged)':
        return 'Discharged Patient Bills';
      case 'Receipts':
        return 'Payment Records';
      case 'Consultants Schedule (OP)':
        return 'Doctor Appointments';
      default:
        return 'View Details';
    }
  }

  void _onMenuTap(String title, Widget page) async {
    if (title == 'Consultants Schedule (OP)') {
      await Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => SchedulePage(
            loginId: widget.loginId,
            loginDatas: widget.loginData,
          ),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(1.0, 0.0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeInOut),
                  ),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    } else {
      await Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(1.0, 0.0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeInOut),
                  ),
              child: child,
            );
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          iconTheme: const IconThemeData(color: Colors.deepPurple),
          title: AnimatedBuilder(
            animation: _fadeAnimation,
            builder: (context, child) {
              return Opacity(
                opacity: _fadeAnimation.value,
                child: Transform.translate(
                  offset: Offset(0, 5 * (1 - _fadeAnimation.value)),
                  child: child,
                ),
              );
            },
            child: Text(
              'Dr.Kamakshi Memorial Hospital',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.3,
              ),
            ),
          ),
          centerTitle: true,
          shape: Border(
            bottom: BorderSide(color: Colors.grey.shade200, width: 1),
          ),
        ),
        drawer: MyDrawerWidget(
          loginData: widget.loginData,
          loginId: widget.loginId,
          scaffoldKey: _scaffoldKey,
        ),
        body: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Opacity(
              opacity: _fadeAnimation.value,
              child: Transform.translate(
                offset: Offset(0, 10 * (1 - _fadeAnimation.value)),
                child: child,
              ),
            );
          },
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMenuButton(
                  title: 'DERN',
                  icon: Icons.share,
                  page: DERNReferralContributionScreen(),
                  imagePath: 'assets/images/dern_referred.png',
                  index: 0,
                ),
                _buildMenuButton(
                  title: 'Bed Occupancy',
                  icon: Icons.bed,
                  page: BedOccupancyScreen(),
                  index: 1,
                ),
                _buildMenuButton(
                  title: 'Age wise OS',
                  icon: Icons.timeline,
                  page: AgeWiseOsTable(),
                  index: 2,
                ),
                _buildMenuButton(
                  title: 'Admission & Discharge',
                  icon: Icons.door_front_door,
                  page: AdmissionsDischargePage(),
                  index: 3,
                ),
                _buildMenuButton(
                  title: 'Dialysis',
                  icon: Icons.water_drop,
                  page: DialysisPage(),
                  index: 4,
                ),
                _buildMenuButton(
                  title: 'Pharmacy',
                  icon: Icons.local_hospital,
                  page: PharmacyPage(),
                  index: 5,
                ),
                _buildMenuButton(
                  title: 'Imaging',
                  icon: Icons.biotech,
                  page: ImagingPage(),
                  index: 6,
                ),
                _buildMenuButton(
                  title: 'Billed',
                  icon: Icons.receipt_long,
                  page: BilledPage(reporttype: 0),
                  index: 7,
                ),
                _buildMenuButton(
                  title: 'Billed(Discharged)',
                  icon: Icons.assignment_turned_in,
                  page: BilledPage(reporttype: 1),
                  index: 8,
                ),
                _buildMenuButton(
                  title: 'Receipts',
                  icon: Icons.payment,
                  page: BilledPage(reporttype: 2),
                  index: 9,
                ),
                _buildMenuButton(
                  title: 'Consultants Schedule (OP)',
                  icon: Icons.calendar_today,
                  page: SchedulePage(loginId: '', loginDatas: {}),
                  imagePath: 'assets/images/calendar-clock.png',
                  index: 10,
                ),
                _buildMenuButton(
                  title: 'OPDP',
                  icon: FontAwesomeIcons.procedures,
                  page: DoctorsListPage(
                    loginId: widget.loginId,
                    loginDatas: widget.loginData,
                  ),
                  index: 11,
                ),
                 _buildMenuButton(
                  title: 'OPDP- physician 286377   api data',
                  icon: FontAwesomeIcons.procedures,
                  page: PatientListPage2(doctorName: '', specialization: '', date: '', time: '', patients: [], appointmentId: '', physicianVisitId: '',),
                  index: 11,
                ),
                 _buildMenuButton(
                  title: 'OPDP-  physician 287139  api data',
                  icon: FontAwesomeIcons.procedures,
                  page: PatientListPage3(
                    doctorName: '',
                    specialization: '',
                    date: '',
                    time: '',
                    patients: [],
                    appointmentId: '',
                    physicianVisitId: '',
                  ),
                  index: 11,
                ),
               
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.deepPurple.withOpacity(0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: Colors.deepPurple,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Tap any module to access detailed information and management tools',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
