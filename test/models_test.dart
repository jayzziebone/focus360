import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftsync/features/admin/data/models/location_model.dart';
import 'package:shiftsync/features/auth/data/models/user_model.dart';
import 'package:shiftsync/features/employee/data/models/attendance_record_model.dart';
import 'package:shiftsync/features/employee/data/models/shift_model.dart';

void main() {
  group('UserModel', () {
    test('round-trips toMap and fromMap preserving role and fields', () {
      final now = DateTime(2026, 12, 1, 9, 0);
      final user = UserModel(
        uid: 'u1',
        email: 'alex@example.com',
        fullName: 'Alex Mercer',
        role: UserRole.employee,
        employerId: 'emp_1',
        employeeId: 'ee_1',
        createdAt: now,
        updatedAt: now,
        isActive: true,
        latitude: 37.7749,
        longitude: -122.4194,
      );

      final map = user.toMap();
      final decoded = UserModel.fromMap(map);

      expect(decoded.uid, 'u1');
      expect(decoded.email, 'alex@example.com');
      expect(decoded.fullName, 'Alex Mercer');
      expect(decoded.role, UserRole.employee);
      expect(decoded.employerId, 'emp_1');
      expect(decoded.employeeId, 'ee_1');
      expect(decoded.isActive, isTrue);
      expect(decoded.latitude, closeTo(37.7749, 0.0001));
      expect(decoded.longitude, closeTo(-122.4194, 0.0001));
    });

    test('parses admin role correctly', () {
      final decoded = UserModel.fromMap({
        'uid': 'a1',
        'email': 'admin@example.com',
        'fullName': 'Admin User',
        'role': 'admin',
        'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'updatedAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'isActive': true,
      });

      expect(decoded.role, UserRole.admin);
    });
  });

  group('ShiftModel', () {
    test('round-trips toMap and fromMap', () {
      final start = DateTime(2026, 12, 1, 9, 0);
      final end = DateTime(2026, 12, 1, 17, 0);
      final shift = ShiftModel(
        id: 's1',
        employeeId: 'ee_1',
        employeeName: 'Alex Mercer',
        employerId: 'emp_1',
        locationId: 'loc_1',
        locationName: 'HQ',
        startTime: start,
        endTime: end,
        status: 'scheduled',
        createdAt: start,
      );

      final decoded = ShiftModel.fromMap(shift.toMap(), 's1');
      expect(decoded.id, 's1');
      expect(decoded.employeeId, 'ee_1');
      expect(decoded.locationName, 'HQ');
      expect(decoded.status, 'scheduled');
      expect(decoded.startTime, start);
      expect(decoded.endTime, end);
    });
  });

  group('AttendanceRecordModel', () {
    test('defaults approvedStatus to pending and round-trips coordinates', () {
      final inTime = DateTime(2026, 12, 1, 9, 5);
      final record = AttendanceRecordModel(
        id: 'att_1',
        employeeId: 'ee_1',
        employeeName: 'Alex Mercer',
        employerId: 'emp_1',
        shiftId: 's1',
        punchInTime: inTime,
        punchInLatitude: 37.7749,
        punchInLongitude: -122.4194,
        punchInVerified: false,
      );

      final decoded = AttendanceRecordModel.fromMap(record.toMap(), 'att_1');
      expect(decoded.id, 'att_1');
      expect(decoded.approvedStatus, 'pending');
      expect(decoded.punchInVerified, isFalse);
      expect(decoded.punchOutTime, isNull);
    });
  });

  group('LocationModel', () {
    test('round-trips toMap and fromMap', () {
      final loc = LocationModel(
        id: 'loc_1',
        name: 'HQ',
        address: '123 Main St',
        latitude: 37.7749,
        longitude: -122.4194,
        radiusMeters: 150,
        employerId: 'emp_1',
      );

      final decoded = LocationModel.fromMap(loc.toMap(), 'loc_1');
      expect(decoded.id, 'loc_1');
      expect(decoded.name, 'HQ');
      expect(decoded.radiusMeters, 150);
      expect(decoded.employerId, 'emp_1');
    });
  });
}
