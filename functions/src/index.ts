import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import {
  onDocumentCreated,
  onDocumentUpdated,
} from "firebase-functions/v2/firestore";

initializeApp();

const db = getFirestore();
const messaging = getMessaging();

const DEFAULT_RADIUS_METERS = 100;
const DEFAULT_TIMEZONE = "America/New_York";

/**
 * Computes the great-circle distance in meters between two WGS84 coordinates.
 */
function haversineDistanceMeters(
  lat1: number,
  lon1: number,
  lat2: number,
  lon2: number
): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const earthRadiusMeters = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return earthRadiusMeters * c;
}

/**
 * Verifies whether (lat, lon) falls within the shift's location geofence.
 */
async function verifyGeofence(
  shiftId: string,
  lat: number,
  lon: number
): Promise<boolean> {
  if (!shiftId) return false;
  const shiftSnap = await db.collection("shifts").doc(shiftId).get();
  const locationId = shiftSnap.data()?.locationId as string | undefined;
  if (!locationId) return false;

  const locSnap = await db.collection("locations").doc(locationId).get();
  const locData = locSnap.data();
  if (!locData) return false;

  const targetLat = Number(locData.latitude);
  const targetLon = Number(locData.longitude);
  const radius = Number(locData.radiusMeters ?? DEFAULT_RADIUS_METERS);
  if (Number.isNaN(targetLat) || Number.isNaN(targetLon)) return false;

  return haversineDistanceMeters(lat, lon, targetLat, targetLon) <= radius;
}

async function createNotification(
  userId: string,
  title: string,
  body: string,
  type: string
): Promise<void> {
  await db.collection("notifications").add({
    userId,
    title,
    body,
    type,
    isRead: false,
    createdAt: FieldValue.serverTimestamp(),
  });
}

async function getUidByEmployeeId(employeeId: string): Promise<string | null> {
  if (!employeeId) return null;
  const snap = await db
    .collection("users")
    .where("employeeId", "==", employeeId)
    .limit(1)
    .get();
  return snap.empty ? null : snap.docs[0].id;
}

async function getAdminUids(): Promise<string[]> {
  const snap = await db.collection("users").where("role", "==", "admin").get();
  return snap.docs.map((doc) => doc.id);
}

function formatTime(ts: unknown, timeZone = DEFAULT_TIMEZONE): string {
  const date = ts instanceof Timestamp ? ts.toDate() : new Date();
  return date.toLocaleTimeString("en-US", {
    hour: "2-digit",
    minute: "2-digit",
    timeZone,
  });
}

function formatDate(ts: unknown, timeZone = DEFAULT_TIMEZONE): string {
  const date = ts instanceof Timestamp ? ts.toDate() : new Date();
  return date.toLocaleDateString("en-US", {
    weekday: "short",
    month: "short",
    day: "numeric",
    timeZone,
  });
}

/**
 * Dispatches FCM push notifications whenever a document is created in `notifications`.
 * Replaces insecure client-side service account usage.
 */
export const onNotificationCreated = onDocumentCreated(
  "notifications/{notificationId}",
  async (event) => {
    const data = event.data?.data();
    if (!data) return;

    const userId = data.userId as string | undefined;
    const title = (data.title as string | undefined) ?? "ShiftSync Alert";
    const body = (data.body as string | undefined) ?? "";
    if (!userId) return;

    const userSnap = await db.collection("users").doc(userId).get();
    const rawTokens = userSnap.data()?.fcmTokens;
    if (!Array.isArray(rawTokens) || rawTokens.length === 0) return;

    const tokens = rawTokens.map(String).filter(Boolean);
    if (tokens.length === 0) return;

    const response = await messaging.sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: {
        click_action: "FLUTTER_NOTIFICATION_CLICK",
        title,
        body,
      },
      android: {
        notification: {
          channelId: "high_importance_channel",
          sound: "default",
        },
      },
      apns: {
        headers: {
          "apns-push-type": "alert",
          "apns-priority": "10",
        },
        payload: {
          aps: {
            alert: { title, body },
            sound: "default",
            badge: 1,
          },
        },
      },
    });

    const staleTokens: string[] = [];
    response.responses.forEach((res, idx) => {
      if (!res.success && res.error) {
        const code = res.error.code;
        if (
          code === "messaging/registration-token-not-registered" ||
          code === "messaging/invalid-registration-token"
        ) {
          staleTokens.push(tokens[idx]);
        }
      }
    });

    if (staleTokens.length > 0) {
      await db
        .collection("users")
        .doc(userId)
        .update({
          fcmTokens: FieldValue.arrayRemove(...staleTokens),
        });
    }
  }
);

/**
 * Verifies punch-in geofence server-side and notifies employer & admins.
 */
export const onAttendanceCreated = onDocumentCreated(
  "attendance_records/{recordId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data();

    const shiftId = String(data.shiftId ?? "");
    const lat = Number(data.punchInLatitude ?? 0);
    const lon = Number(data.punchInLongitude ?? 0);
    const verified = await verifyGeofence(shiftId, lat, lon);

    if (data.punchInVerified !== verified) {
      await snap.ref.update({ punchInVerified: verified });
    }

    const employeeName = String(data.employeeName ?? "An employee");
    const timeStr = formatTime(data.punchInTime);
    const oobStr = verified ? "" : " ⚠️ [OUT OF BOUNDS ALERT]";
    const title = "Employee Clocked In 🕒";
    const body = `${employeeName} clocked in at ${timeStr} for shift${oobStr}.`;

    const adminUids = await getAdminUids();

    await Promise.all(
      adminUids.map((uid) =>
        createNotification(uid, title, body, "punch_in")
      )
    );
  }
);

/**
 * Verifies punch-out geofence server-side and sends punch-out / approval / rejection notifications.
 */
export const onAttendanceUpdated = onDocumentUpdated(
  "attendance_records/{recordId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    const afterRef = event.data?.after.ref;
    if (!before || !after || !afterRef) return;

    // 1. Handle punch-out transition
    if (!before.punchOutTime && after.punchOutTime) {
      const shiftId = String(after.shiftId ?? "");
      const lat = Number(after.punchOutLatitude ?? 0);
      const lon = Number(after.punchOutLongitude ?? 0);
      const verified = await verifyGeofence(shiftId, lat, lon);

      if (after.punchOutVerified !== verified) {
        await afterRef.update({ punchOutVerified: verified });
      }

      const employeeName = String(after.employeeName ?? "An employee");
      const timeStr = formatTime(after.punchOutTime);
      const oobStr = verified ? "" : " ⚠️ [OUT OF BOUNDS ALERT]";
      const title = "Employee Clocked Out 🕒";
      const body = `${employeeName} clocked out at ${timeStr}${oobStr}.`;

      const adminUids = await getAdminUids();

      await Promise.all(
        adminUids.map((uid) =>
          createNotification(uid, title, body, "punch_out")
        )
      );
    }

    // 2. Handle approval/rejection transition
    if (before.approvedStatus !== after.approvedStatus) {
      const empUid = await getUidByEmployeeId(String(after.employeeId ?? ""));
      if (!empUid) return;

      const dateStr = formatDate(after.punchInTime);
      if (after.approvedStatus === "approved") {
        await createNotification(
          empUid,
          "Attendance Approved ✅",
          `Your attendance punch-in record for ${dateStr} has been approved by an administrator.`,
          "approved"
        );
      } else if (after.approvedStatus === "rejected") {
        const reason = String(after.rejectionReason ?? "No reason provided");
        await createNotification(
          empUid,
          "Attendance Clock Rejected ❌",
          `Your clock record for ${dateStr} was rejected. Reason: ${reason}`,
          "rejected"
        );
      }
    }
  }
);

/**
 * Ensures an FCM token is only registered to the most recently logged-in user,
 * preventing notifications from leaking to another user on the same device.
 */
export const onUserFcmTokensUpdated = onDocumentUpdated(
  "users/{userId}",
  async (event) => {
    const userId = event.params.userId;
    const beforeTokens = Array.isArray(event.data?.before.data()?.fcmTokens)
      ? (event.data!.before.data()!.fcmTokens as unknown[]).map(String)
      : [];
    const afterTokens = Array.isArray(event.data?.after.data()?.fcmTokens)
      ? (event.data!.after.data()!.fcmTokens as unknown[]).map(String)
      : [];

    const addedTokens = afterTokens.filter((t) => t && !beforeTokens.includes(t));
    if (addedTokens.length === 0) return;

    await Promise.all(
      addedTokens.map(async (token) => {
        const dupSnap = await db
          .collection("users")
          .where("fcmTokens", "array-contains", token)
          .get();

        const batch = db.batch();
        let hasUpdates = false;
        for (const doc of dupSnap.docs) {
          if (doc.id !== userId) {
            batch.update(doc.ref, {
              fcmTokens: FieldValue.arrayRemove(token),
            });
            hasUpdates = true;
          }
        }
        if (hasUpdates) {
          await batch.commit();
        }
      })
    );
  }
);
