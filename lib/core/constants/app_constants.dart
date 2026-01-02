class AppConstants {
  static const String appName = "KMH Hospital App";
  static const String apiBaseUrl = "http://111.93.118.27:80";
  static const String appAuthToken =
      "W3siTG9naW5JZCI6MSwiUm9sZXMiOiJLbWhBZG1pbiIsIkNyZWF0ZWRUaW1lU3RhbXAiOiJTZXAgMzAgMjAyNSAxMjo0OVBNIiwiRXhwaXJ5RGF0ZSI6IkRlYyAyOSAyMDI1IDEyOjQ5UE0iLCJBcHBOYW1lIjoiS21oQWRtaW4ifV0=";

  // Branch location mappings
  static const Map<String, String> branchLocationMap = {
    "Pallikaranai": "300300",
    "Adyar": "200300",
    "Medavakkam": "500500",
    "Siruseri": "900900",
  };
}

class ApiBaseUrl {
  static const String bseURL = "/KmhInternalsApi/";
}

class ApiUriConstants {
  static const String scheme = "http";
  static const String host = "111.93.118.27";
  static const int port = 80;
}

class ApiEndpoints {
  static const String billed = "skyranger/v1/statics/billed";
  static const String billedDayWise = "skyranger/v1/statics/billed/dayWise";
  static const String billedDischarged =
      "skyranger/v1/statics/billed/discharged";
  static const String billedDischargedDayWise =
      "skyranger/v1/statics/billed/discharged/dayWise";
  static const String receipts = "skyranger/v1/statics/receipts";
  static const String receiptsDayWise = "skyranger/v1/statics/receipts/daywise";
  static const String dailysisMonthWise =
      "skyranger/v1/statics/dailysis/monthwise";
  static const String dailysisDayWise = "skyranger/v1/statics/dailysis/daywise";
  static const String ageWiseOS = "skyranger/v1/statics/agewiseos";
  static const String pharmacy = "skyranger/v1/statics/pharmacy/monthsummary";
  static const String pharmacyDayWise = "skyranger/v1/statics/pharmacy/daywise";
  static const String imaging = "skyranger/v1/statics/imaging/daywise";
  static const String imageList = "skyranger/v1/statics/imaging/list";
  static const String scheduleList = "aircare/v1/consultant/schedule/v2";

  static const String laboratory = "skyranger/v1/statics/lap/daywise";
  static const String patientOutstanding =
      "skyranger/v1/statics/patientoutstanding/osperiod";
  static const String admissionAndDischarge =
      "skyranger/v1/statics/admissiondischarge/summary/daywise";
  static const String bedOccupancy =
      "skyranger/v1/statics/occupancy/statistics";
       static const String dern =
      "skyranger/v1/statics/dern/referral/contribution";
             static const String dernReferrralRatio = "skyranger/v1/statics/dern/referral/ratio";
             static const String dernMonthlyReferral =
      '/skyranger/v1/statics/dern/doctor/referral/monthwise';
      //==================================================
        static const String dernVisitRatio =
      'skyranger/v1/statics/dern/visits/ratio';
        static const String dernMonthlyVisits  =
      'skyranger/v1/statics/dern/doctor/visits/monthwise';
}
