import 'package:cloud_firestore/cloud_firestore.dart';

/// S11b (Isaac, 23 Dec 2026): reconnect to Firestore NOW. After a failed
/// connection Firestore waits longer and longer before it tries again
/// (its "back-off"), so asking again alone can do nothing for a while.
/// Turning its network off and on makes it connect at once.
///
/// Never throws and never hangs: Try again must always work.
Future<void> reconnectFirestore(FirebaseFirestore db) async {
  try {
    await db.disableNetwork().timeout(const Duration(seconds: 3));
  } catch (_) {
    // Already off, or slow to answer: turn it on anyway.
  }
  try {
    await db.enableNetwork().timeout(const Duration(seconds: 3));
  } catch (_) {
    // It reconnects by itself when it can.
  }
}

/// S11b: the internet came back (the phone was offline, now it isn't):
/// time to try again by itself.
bool cameBackOnline(bool? before, bool? now) => before == false && now == true;
