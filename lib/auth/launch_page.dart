import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../client_map_page.dart';
import '../driver_home_page.dart';
import 'driver_pending_approval_page.dart';
import 'role_page.dart';

class LaunchPage extends StatelessWidget {
  const LaunchPage({super.key});

  Future<Widget> _resolveStartPage() async {
    final auth = FirebaseAuth.instance;
    User? user = auth.currentUser;

    // ✅ If no user at all, go to RolePage
    if (user == null) {
      return const RolePage();
    }

    // ✅ Anonymous/guest users go directly to ClientMapPage
    if (user.isAnonymous) {
      return const ClientMapPage();
    }

    // ✅ Registered users - check their role
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!userDoc.exists) {
      await auth.signOut();
      return const RolePage();
    }

    final data = userDoc.data()!;
    final role = data['role'] as String? ?? '';

    if (role == 'driver') {
      final approvalStatus = data['approvalStatus'] as String? ?? 'pending';

      if (approvalStatus == 'approved') {
        return const DriverHomePage();
      }

      return const DriverPendingApprovalPage();
    }

    // ✅ Registered client
    return const ClientMapPage();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _resolveStartPage(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return snapshot.data!;
      },
    );
  }
}
