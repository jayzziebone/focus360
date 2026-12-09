import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shiftsync/core/constants/app_constants.dart';
import 'package:shiftsync/features/auth/data/models/user_model.dart';
import 'package:shiftsync/features/notifications/data/repositories/notification_repository.dart';
import 'package:intl/intl.dart';
import '../models/location_model.dart';
import '../../../employee/data/models/shift_model.dart';
import '../../../employee/data/models/attendance_record_model.dart';

class AdminRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationRepository _notificationRepository = NotificationRepository();

  // Stream of employers (bounded)
  Stream<List<UserModel>> getEmployers() {
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: 'employer')
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromMap(doc.data()))
            .toList());
  }

  // Stream of employees (bounded)
  Stream<List<UserModel>> getEmployees() {
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: 'employee')
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromMap(doc.data()))
            .toList());
  }

  // Stream of locations (bounded)
  Stream<List<LocationModel>> getLocations() {
    return _firestore
        .collection(AppConstants.locationsCollection)
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => LocationModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Add location
  Future<void> addLocation(LocationModel location) async {
    try {
      await _firestore
          .collection(AppConstants.locationsCollection)
          .add(location.toMap());
    } catch (e) {
      rethrow;
    }
  }

  // Stream of shifts (bounded)
  Stream<List<ShiftModel>> getShifts() {
    return _firestore
        .collection(AppConstants.shiftsCollection)
        .orderBy('startTime', descending: true)
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ShiftModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Create shift
  Future<void> createShift(ShiftModel shift) async {
    try {
      await _firestore
          .collection(AppConstants.shiftsCollection)
          .add(shift.toMap());

      // Send notifications
      final dateStr = DateFormat('EEE, MMM d').format(shift.startTime);
      final startStr = DateFormat('hh:mm a').format(shift.startTime);
      final endStr = DateFormat('hh:mm a').format(shift.endTime);

      final empUid = await _getUidByEmployeeId(shift.employeeId);
      if (empUid != null) {
        await _sendNotification(
          userId: empUid,
          title: 'New Shift Assigned 📅',
          body: 'You have been scheduled for a shift at ${shift.locationName} on $dateStr from $startStr to $endStr.',
          type: 'shift_created',
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  // Update shift
  Future<void> updateShift(ShiftModel shift) async {
    try {
      await _firestore
          .collection(AppConstants.shiftsCollection)
          .doc(shift.id)
          .update(shift.toMap());

      // Send notifications
      final dateStr = DateFormat('EEE, MMM d').format(shift.startTime);

      final empUid = await _getUidByEmployeeId(shift.employeeId);
      if (empUid != null) {
        await _sendNotification(
          userId: empUid,
          title: 'Shift Details Updated 🔄',
          body: 'Your scheduled shift at ${shift.locationName} on $dateStr has been modified.',
          type: 'shift_modified',
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  // Delete shift
  Future<void> deleteShift(String shiftId) async {
    try {
      // Fetch shift details first to notify targets
      final doc = await _firestore.collection(AppConstants.shiftsCollection).doc(shiftId).get();
      if (doc.exists) {
        final shift = ShiftModel.fromMap(doc.data()!, doc.id);
        final dateStr = DateFormat('EEE, MMM d').format(shift.startTime);

        final empUid = await _getUidByEmployeeId(shift.employeeId);
        if (empUid != null) {
          await _sendNotification(
            userId: empUid,
            title: 'Shift Cancelled ❌',
            body: 'Your scheduled shift at ${shift.locationName} on $dateStr has been cancelled.',
            type: 'shift_deleted',
          );
        }
      }

      await _firestore
          .collection(AppConstants.shiftsCollection)
          .doc(shiftId)
          .delete();
    } catch (e) {
      rethrow;
    }
  }

  // Save an employer record in Firestore without creating a Firebase Auth login account
  Future<String> saveEmployer({
    required String fullName,
    required String email,
    String? employerId,
    double? latitude,
    double? longitude,
  }) async {
    final docRef = _firestore.collection(AppConstants.usersCollection).doc();
    final resolvedEmployerId =
        employerId ?? 'employer_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    final employer = UserModel(
      uid: docRef.id,
      email: email,
      fullName: fullName,
      role: UserRole.employer,
      employerId: resolvedEmployerId,
      createdAt: now,
      updatedAt: now,
      isActive: true,
      latitude: latitude,
      longitude: longitude,
    );

    await docRef.set(employer.toMap());
    await syncEmployerLocation(employer);
    return docRef.id;
  }

  // Keep `locations/{employerId}` in sync with the employer record for GPS geofencing
  Future<void> syncEmployerLocation(UserModel employer) async {
    final empId = employer.employerId;
    if (empId == null || empId.isEmpty) return;

    final loc = LocationModel(
      id: empId,
      name: employer.fullName,
      address: employer.email,
      latitude: employer.latitude ?? 0.0,
      longitude: employer.longitude ?? 0.0,
      radiusMeters: AppConstants.defaultAllowedRadiusMeters,
      employerId: empId,
    );

    await _firestore
        .collection(AppConstants.locationsCollection)
        .doc(empId)
        .set(loc.toMap(), SetOptions(merge: true));
  }

  // Advanced Client-Side User Onboarding without interrupting current admin session
  Future<String> onboardUser({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    String? employerId,
    String? employeeId,
    double? latitude,
    double? longitude,
  }) async {
    FirebaseApp? tempApp;
    try {
      // Create temporary app instance
      final String tempAppName = 'OnboardApp_${DateTime.now().millisecondsSinceEpoch}';
      tempApp = await Firebase.initializeApp(
        name: tempAppName,
        options: Firebase.app().options,
      );

      final FirebaseAuth tempAuth = FirebaseAuth.instanceFor(app: tempApp);

      // Create credential on temporary instance
      final UserCredential credential = await tempAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final String newUid = credential.user!.uid;

      // Create model profile
      final UserModel newUser = UserModel(
        uid: newUid,
        email: email,
        fullName: fullName,
        role: role,
        employerId: employerId ?? (role == UserRole.employer ? 'employer_${DateTime.now().millisecondsSinceEpoch}' : null),
        employeeId: employeeId ?? (role == UserRole.employee ? 'employee_${DateTime.now().millisecondsSinceEpoch}' : null),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        isActive: true,
        latitude: latitude,
        longitude: longitude,
      );

      // Write profile database record from primary Firebase Firestore connection
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(newUid)
          .set(newUser.toMap());

      // Write email notification record without plaintext password; send Firebase Auth password-reset email instead
      await tempAuth.sendPasswordResetEmail(email: email);

      await _firestore.collection('mail').add({
        'to': email,
        'message': {
          'subject': 'Welcome to ${AppConstants.appName} - Set Up Your Password',
          'text': 'Hello $fullName,\n\nYour account has been created on ${AppConstants.appName} by the administrator.\n\nWe have sent a separate password setup link to this email address. Please use it to set your password before logging in.\n\nBest regards,\n${AppConstants.appName} Team',
          'html': '<p>Hello <strong>$fullName</strong>,</p>'
                  '<p>Your account has been created on <strong>${AppConstants.appName}</strong> by the administrator.</p>'
                  '<p>We have sent a separate password setup link to this email address. Please use it to set your password before logging in.</p>'
                  '<p>Best regards,<br/><strong>${AppConstants.appName} Team</strong></p>',
        },
      });

      return newUid;
    } catch (e) {
      rethrow;
    } finally {
      // Cleanup the temporary secondary app
      if (tempApp != null) {
        await tempApp.delete();
      }
    }
  }

  // Update location
  Future<void> updateLocation(LocationModel location) async {
    try {
      await _firestore
          .collection(AppConstants.locationsCollection)
          .doc(location.id)
          .update(location.toMap());
    } catch (e) {
      rethrow;
    }
  }

  // Delete location
  Future<void> deleteLocation(String locationId) async {
    try {
      await _firestore
          .collection(AppConstants.locationsCollection)
          .doc(locationId)
          .delete();
    } catch (e) {
      rethrow;
    }
  }

  // Update user profile details
  Future<void> updateUserProfile(UserModel user) async {
    try {
      await _firestore
          .collection(AppConstants.usersCollection)
          .doc(user.uid)
          .update(user.toMap());
      if (user.role == UserRole.employer) {
        await syncEmployerLocation(user);
      }
    } catch (e) {
      rethrow;
    }
  }

  // Stream of recent attendance records across the system (bounded)
  Stream<List<AttendanceRecordModel>> getAllAttendance() {
    return _firestore
        .collection(AppConstants.attendanceCollection)
        .orderBy('punchInTime', descending: true)
        .limit(200)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceRecordModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Approve employee attendance punch (employee notification is dispatched by Cloud Functions)
  Future<void> approveAttendance(String recordId, String adminUid) async {
    await _firestore
        .collection(AppConstants.attendanceCollection)
        .doc(recordId)
        .update({
      'approvedStatus': 'approved',
      'approvedByEmployerId': adminUid,
      'approvedTime': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Reject employee attendance punch (employee notification is dispatched by Cloud Functions)
  Future<void> rejectAttendance(String recordId, String adminUid, String reason) async {
    await _firestore
        .collection(AppConstants.attendanceCollection)
        .doc(recordId)
        .update({
      'approvedStatus': 'rejected',
      'approvedByEmployerId': adminUid,
      'approvedTime': Timestamp.fromDate(DateTime.now()),
      'rejectionReason': reason,
    });
  }

  // Helper to send a notification to a specific user UID
  Future<void> _sendNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
  }) async {
    await _notificationRepository.sendNotification(
      userId: userId,
      title: title,
      body: body,
      type: type,
    );
  }

  // Look up user UID from employeeId
  Future<String?> _getUidByEmployeeId(String employeeId) async {
    final query = await _firestore
        .collection(AppConstants.usersCollection)
        .where('employeeId', isEqualTo: employeeId)
        .limit(1)
        .get();
    if (query.docs.isNotEmpty) {
      return query.docs.first.id;
    }
    return null;
  }
}
