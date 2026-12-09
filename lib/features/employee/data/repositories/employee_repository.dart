import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shiftsync/core/constants/app_constants.dart';
import '../models/shift_model.dart';
import '../models/attendance_record_model.dart';
import 'package:shiftsync/features/admin/data/models/location_model.dart';
import 'package:shiftsync/features/auth/data/models/user_model.dart';

class EmployeeRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Stream of shifts for a specific employee (bounded)
  Stream<List<ShiftModel>> getEmployeeShifts(String employeeId) {
    return _firestore
        .collection(AppConstants.shiftsCollection)
        .where('employeeId', isEqualTo: employeeId)
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ShiftModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Stream of attendance records for a specific employee (bounded)
  Stream<List<AttendanceRecordModel>> getEmployeeAttendanceHistory(String employeeId) {
    return _firestore
        .collection(AppConstants.attendanceCollection)
        .where('employeeId', isEqualTo: employeeId)
        .limit(100)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceRecordModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Get active/ongoing attendance record if any
  Future<AttendanceRecordModel?> getActiveAttendance(String employeeId) async {
    try {
      final snapshot = await _firestore
          .collection(AppConstants.attendanceCollection)
          .where('employeeId', isEqualTo: employeeId)
          .where('approvedStatus', isEqualTo: 'pending')
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data();
        if (data['punchOutTime'] == null) {
          return AttendanceRecordModel.fromMap(data, doc.id);
        }
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  // Punch clock in (geofence verification & notifications are handled server-side by Cloud Functions)
  Future<void> punchIn(AttendanceRecordModel record) async {
    try {
      // Ensure client cannot self-verify or self-approve on creation
      final sanitizedRecord = record.copyWith(
        punchInVerified: false,
        approvedStatus: 'pending',
      );

      // 1. Save attendance record
      await _firestore
          .collection(AppConstants.attendanceCollection)
          .doc(sanitizedRecord.id.isEmpty ? null : sanitizedRecord.id)
          .set(sanitizedRecord.toMap());

      // 2. Update shift status to 'in_progress'
      await _firestore
          .collection(AppConstants.shiftsCollection)
          .doc(sanitizedRecord.shiftId)
          .update({'status': 'in_progress'});
    } catch (e) {
      rethrow;
    }
  }

  // Punch clock out (geofence verification & notifications are handled server-side by Cloud Functions)
  Future<void> punchOut({
    required String recordId,
    required String shiftId,
    required double latitude,
    required double longitude,
    required bool verified,
  }) async {
    try {
      // 1. Update attendance record (punchOutVerified is set authoritatively by Cloud Functions)
      await _firestore
          .collection(AppConstants.attendanceCollection)
          .doc(recordId)
          .update({
        'punchOutTime': Timestamp.fromDate(DateTime.now()),
        'punchOutLatitude': latitude,
        'punchOutLongitude': longitude,
        'punchOutVerified': false,
      });

      // 2. Update shift status to 'completed'
      await _firestore
          .collection(AppConstants.shiftsCollection)
          .doc(shiftId)
          .update({'status': 'completed'});
    } catch (e) {
      rethrow;
    }
  }

  // Stream of locations for a specific employer
  Stream<List<LocationModel>> getEmployerLocations(String employerId) {
    return _firestore
        .collection(AppConstants.locationsCollection)
        .where('employerId', isEqualTo: employerId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => LocationModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Get location details by ID
  Future<LocationModel?> getLocationById(String locationId) async {
    try {
      final doc = await _firestore
          .collection(AppConstants.locationsCollection)
          .doc(locationId)
          .get();
      if (doc.exists && doc.data() != null) {
        return LocationModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  // Stream of employer user details
  Stream<UserModel?> getEmployerDetails(String employerId) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .where('role', isEqualTo: 'employer')
        .where('employerId', isEqualTo: employerId)
        .limit(1)
        .snapshots()
        .map((snapshot) {
          if (snapshot.docs.isNotEmpty) {
            return UserModel.fromMap(snapshot.docs.first.data());
          }
          return null;
        });
  }
}
