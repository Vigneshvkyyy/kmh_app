// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/home/widgets/admission_discharged_page.dart';
import 'package:kmh_my_app/features/home/widgets/agewise_os.dart';
import 'package:kmh_my_app/features/home/widgets/bed_occupancy_page.dart';
import 'package:kmh_my_app/features/home/widgets/billed_page.dart';
import 'package:kmh_my_app/features/home/widgets/dern_page.dart';
import 'package:kmh_my_app/features/home/widgets/imaging_page.dart';
import 'package:kmh_my_app/features/home/widgets/pharmacy_page.dart';
import 'package:kmh_my_app/features/home/widgets/dialysis_page.dart';
import 'package:kmh_my_app/features/home/widgets/drawer_widget.dart';
import '../../schedule/pages/schedule_page.dart';

class HomePage extends StatefulWidget {
  final String loginId;
  final Map<String, dynamic> loginData;

  const HomePage({super.key, required this.loginId, required this.loginData});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? currentBackPressTime;

  Future<bool> _onWillPop() async {
    DateTime now = DateTime.now();

    if (_scaffoldKey.currentState?.isDrawerOpen == true) {
      Navigator.of(context).pop();
      return false;
    }

    if (currentBackPressTime == null ||
        now.difference(currentBackPressTime!) > Duration(seconds: 2)) {
      currentBackPressTime = now;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Press back again to exit app'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.deepPurple,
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
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (title == 'Consultants Schedule (OP)') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SchedulePage(
                    loginId: widget.loginId,
                    loginDatas: widget.loginData,
                  ),
                ),
              );
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => page),
              );
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.deepPurple.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: imagePath != null
                        ? Image.asset(
                            imagePath,
                            color: Colors.deepPurple,
                            height: 24,
                          )
                        : Icon(icon, color: Colors.deepPurple, size: 24),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Colors.black87,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: Colors.grey.shade400,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: IconThemeData(color: Colors.deepPurple),
          title: Text(
            'KMH Dashboard',
            style: TextStyle(
              fontSize: 18,
              color: Colors.black87,
              fontWeight: FontWeight.w600,
            ),
          ),
          centerTitle: true,
        ),
        drawer: MyDrawerWidget(
          loginData: widget.loginData,
          loginId: widget.loginId,
          scaffoldKey: _scaffoldKey,
        ),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
             
              _buildMenuButton(
                title: 'DERN',
                icon: Icons.share,
                page: DERNReferralContributionScreen(),
                imagePath: 'assets/images/dern_referred.png',
              ),
              _buildMenuButton(
                title: 'Bed Occupancy',
                icon: Icons.bed,
                page: BedOccupancyScreen(),
              ),
              _buildMenuButton(
                title: 'Age wise OS',
                icon: Icons.timeline,
                page: AgeWiseOsTable(),
              ),
              _buildMenuButton(
                title: 'Admission & Discharge',
                icon: Icons.door_front_door,
                page: AdmissionsDischargePage(),
              ),
              _buildMenuButton(
                title: 'Dialysis',
                icon: Icons.water_drop,
                page: DialysisPage(),
              ),
              _buildMenuButton(
                title: 'Pharmacy',
                icon: Icons.local_hospital,
                page: PharmacyPage(),
              ),
              _buildMenuButton(
                title: 'Imaging',
                icon: Icons.biotech,
                page: ImagingPage(),
              ),
              _buildMenuButton(
                title: 'Billed',
                icon: Icons.receipt_long,
                page: BilledPage(reporttype: 0),
              ),
              _buildMenuButton(
                title: 'Billed(Discharged)',
                icon: Icons.assignment_turned_in,
                page: BilledPage(reporttype: 1),
              ),
              _buildMenuButton(
                title: 'Receipts',
                icon: Icons.payment,
                page: BilledPage(reporttype: 2),
              ),
              _buildMenuButton(
                title: 'Consultants Schedule (OP)',
                icon: Icons.calendar_today,
                page: SchedulePage(loginId: '', loginDatas: {}),
                imagePath: 'assets/images/calendar-clock.png',
              ),
              SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
