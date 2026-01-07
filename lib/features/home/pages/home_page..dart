// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/home/widgets/admission_discharged_page.dart';
import 'package:kmh_my_app/features/home/widgets/agewise_os.dart';
import 'package:kmh_my_app/features/home/widgets/bed_occupancy_page.dart';
import 'package:kmh_my_app/features/home/widgets/billed_page.dart';
import 'package:kmh_my_app/features/home/widgets/dern_page.dart';
import 'package:kmh_my_app/features/home/widgets/dern_page_2.dart';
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

    // If drawer is open, close it first
    if (_scaffoldKey.currentState?.isDrawerOpen == true) {
      Navigator.of(context).pop();
      return false;
    }

    // Double tap to exit logic
    if (currentBackPressTime == null ||
        now.difference(currentBackPressTime!) > Duration(seconds: 2)) {
      currentBackPressTime = now;

      // Show snackbar message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Press back again to exit app'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.all(10),
        ),
      );

      return false;
    }

    // Exit the app
    return true;
  }

  @override
  Widget build(BuildContext context) {
    var size = MediaQuery.of(context).size;
    print("9999999999999999999999999999999999999999: ${widget.loginData}");

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          iconTheme: const IconThemeData(size: 30, color: Colors.deepPurple),
          title: Text(
            'Dr.Kamakshi Memorial Hospital',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          centerTitle: true,
        ),

        drawer: MyDrawerWidget(
          loginData: widget.loginData,
          loginId: widget.loginId,
          scaffoldKey: _scaffoldKey,
        ),

        body: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DERNReferralContributionScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Layer 1 – outer thickness
                                ImageIcon(
                                  AssetImage('assets/images/dern_referred.png'),
                                  color: Colors.white.withOpacity(0.35),
                                  size:
                                      MediaQuery.of(context).size.width * 0.09,
                                ),

                                // Layer 2 – mid thickness
                                ImageIcon(
                                  AssetImage('assets/images/dern_referred.png'),
                                  color: Colors.white.withOpacity(0.65),
                                  size:
                                      MediaQuery.of(context).size.width * 0.083,
                                ),

                                // Layer 3 – sharp front
                                ImageIcon(
                                  AssetImage('assets/images/dern_referred.png'),
                                  color: Colors.white,
                                  size:
                                      MediaQuery.of(context).size.width * 0.075,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      SizedBox(width: size.width * 0.05),
                      Text(
                        "DERN",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              //////////////////////////////////////////////////////////1111111111111111111111111
               Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DERN2(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Layer 1 – outer thickness
                                ImageIcon(
                                  AssetImage('assets/images/dern_referred.png'),
                                  color: Colors.white.withOpacity(0.35),
                                  size:
                                      MediaQuery.of(context).size.width * 0.09,
                                ),

                                // Layer 2 – mid thickness
                                ImageIcon(
                                  AssetImage('assets/images/dern_referred.png'),
                                  color: Colors.white.withOpacity(0.65),
                                  size:
                                      MediaQuery.of(context).size.width * 0.083,
                                ),

                                // Layer 3 – sharp front
                                ImageIcon(
                                  AssetImage('assets/images/dern_referred.png'),
                                  color: Colors.white,
                                  size:
                                      MediaQuery.of(context).size.width * 0.075,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      SizedBox(width: size.width * 0.05),
                      Text(
                        "DERN",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              //////////////////////////////////222222222222222222222222222222222222222222
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BedOccupancyScreen(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.bed,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Bed Occupancy",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              /////////////////////////////////////////////////////////1111111111111111111111111
              /////////////////////////////////////////////////////////22222222222222222222222
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => AgeWiseOsTable()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.home_repair_service_rounded,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Age wise OS",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              /////////////////////////////////////////////////////////22222222222222222222222
              /////////////////////////////////////////////////////////33333333333333333333333
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AdmissionsDischargePage(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.door_front_door,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Admission & Discharge",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ////////////////////////////////////////////////////////333333333333333333333333
              ////////////////////////////////////////////////////////444444444444444444444444
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => DialysisPage()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.water_drop,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Dialysis",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              //============================================
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => PharmacyPage()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.local_hospital_rounded,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Pharmacy",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => ImagingPage()),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.biotech,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Imaging",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              //==================================================
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BilledPage(reporttype: 0),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.receipt_long,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Billed",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BilledPage(reporttype: 1),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.assignment_turned_in,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Billed(Discharged)",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BilledPage(reporttype: 2),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.payment,
                              color: Colors.white,
                              size: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Receipts",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              //===================================================================

              ////////////////////////////////////////////////////////44444444444444444444444
              Container(
                margin: const EdgeInsets.all(12),
                width: double.infinity,
                height: size.height * 0.08,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SchedulePage(
                          loginId: widget.loginId,
                          loginDatas: widget.loginData,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.deepPurple,
                    elevation: 5,
                    splashFactory: NoSplash.splashFactory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: MediaQuery.of(context).size.width * 0.12,
                        height: MediaQuery.of(context).size.width * 0.12,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.deepPurple,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Center(
                            child: Image.asset(
                              "assets/images/calendar-clock.png",
                              color: Colors.white,
                              // colorBlendMode: BlendMode.srcIn,
                              height: MediaQuery.of(context).size.width * 0.07,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: size.width * 0.05),
                      Text(
                        "Consultants Schedule (OP)",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              //============================================

              //================================================================

              //================================================================
            ],
          ),
        ),
      ),
    );
  }
}
