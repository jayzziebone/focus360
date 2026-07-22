class AppConstants {
  // App Info
  static const String appName = 'Focus360';

  // Firestore Collection Names
  static const String usersCollection = 'users';
  static const String employersCollection = 'employers';
  static const String locationsCollection = 'locations';
  static const String employeesCollection = 'employees';
  static const String shiftsCollection = 'shifts';
  static const String attendanceCollection = 'attendance_records';
  static const String notificationsCollection = 'notifications';

  // GPS Configuration
  static const int defaultAllowedRadiusMeters = 100;

  // Shared Preference Keys / Mock defaults if any
  static const String userRoleKey = 'user_role';

  // FCM Configuration
  static const String fcmProjectId = 'shiftsync-mvp-8593';
  static const String fcmClientEmail =
      'firebase-adminsdk-fbsvc@shiftsync-mvp-8593.iam.gserviceaccount.com';
  static const String fcmPrivateKey =
      '-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQCuEFO4Fni4L7BG\nXgn3N6zbUz3dVgDjl5a2bM1qyenyv0pgnBY4A0VRmIhLbiJ0TsEuwW+hxY4yCGVi\nmpm7IssH775RXUJvfqBHZHRFDYMY+pKaNmCPusu8TpSwPWYdhhV1n8mVIroAh0z/\nEMLjKc893cfHuvS18XqmgqkxuuJYI6m8Wt28TLS1A04Q2rpNQlLSbj6p9FwAlJd3\nNoQQPZ+Rhr0m6XmtsThdqLdzmNvKJnhcub2bY5UxzrfuBvnfIKhWl4ld80L/wBUv\n+JS/9dUyewtolEq4lAw1o/JB+Tc2Umma9HpAW/Nq3u6y/2vSpOACZcS/yYBVvl6I\nEQT0cTEhAgMBAAECggEADtX7qsC4kptW8xJ0Fz8Gs81vJBC+4+chXIReyEu0LeFl\ny6D2KFlIBN3DPSmilGb7gnqQgxlxZpyOVqaOdJOxOiiSIEF6hoIEk30xh0qw6jW+\nPdhlZ87AK3lHpVNgYyMQ7Gz9e6GBeMbPdlyFfeLsA+4Fp4WM8r6FqZBQrzlKbkBc\n5z62p6PiqBhRaK1NZrVIM6sb5tgGobzjqu8r4nOZNbpcfuZtz904wII33GetKVRg\nWlq6veVYD99noqmKkomz6eocNjg9n7NWZNI+G6RaDU9v++NmH2CDD5fN7v1LaBM+\nDinwnQZsfX+FXml5NsZZL/NFbr9fU3huy1NmyfniaQKBgQDak35uR5C8gTF5cHjb\nLM9LN+4VMzhaOA8YFdLgQgqMJcuC2BUxyad6uGfPJgSxFZQJOXIi+dk10ygbwb+l\ndcfM1sSbIppkftMX91sUrSC5apTFMbavMP6U94U+Ocb8IAjg4yJOv7lLbZm+ZBVG\nYwbPk3EzX91GoocPp3Scv43JKQKBgQDL3crHPQa0WLDianE7g3q0YPPkAsJsnLOP\nmdAsX3VGhIQuekGpS2N80e7t8ihsZvgE56+E1Uo8TMjPa03Gd42fDNAQ8EY01SbA\n3gyT9ppkPHfin1z34aIm7TyCNoIg5rhvt2cq2GRlRqwK9EmcHkiiH9fpkVYYQ04H\nETo9ayYPOQKBgEcg/mDG2zvs0vvQ9RNmFqNEtS6i93Csk4Tj/TbLZwFKf1q6FNOZ\n6u2NuwJ3Pcme2wjRb+of4maYq5G00Df5BycKsPpHHXUcrHc9IJ+u41pTa8xsLCYA\nzKgPkIW6aZ28kwcUAyMbUyJPrVt+2EmKijncolb0mF6XH1qhxNoJoAtZAoGBAJ0L\nROsISsLg05oHLyUOWpbbXOWXbphmejgz39ZezqO872oySaSVa5U6zxjDg3pGM+br\nZx0nhSFAcSy/V1F8xT7xitKRlTObw1etdfkBbdurbRrJcr+NM/FSrVsNjF61/Pwq\nRzINMgGGWH+zwYSfG4qwhw3pJG5aYqA1GC05/j6ZAoGBAKnhrQJDlhAr0CsM5qyp\nz1PGy6WpOEUhiYTXPLZ+/ezwV5PFB4Fotg/u/DdpGYx8DXTkikvslZje3Y3gOPt5\nbXlEFRkrzkBQkFN+TUeTU6bgXIO77Y/YYnyMOgdT8Ia1sojL7rHCS1V8HhtTBWmu\ntLKM9tUsHbw3dSEBcbZ63n6/\n-----END PRIVATE KEY-----\n';
}
