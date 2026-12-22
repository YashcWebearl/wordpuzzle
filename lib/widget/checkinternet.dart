import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

Future<bool> hasInternetConnection() async {
  final connectivityResults = await Connectivity().checkConnectivity();
  return !connectivityResults.contains(ConnectivityResult.none);
}

Future<void> checkInternetAndProceed(BuildContext context, VoidCallback onOnline) async {
  final isOnline = await hasInternetConnection();

  if (!isOnline) {
    // ❌ User is offline
    Fluttertoast.showToast(msg: "You're offline");
  } else {
    // ✅ User is online — proceed
    onOnline();
  }
}
