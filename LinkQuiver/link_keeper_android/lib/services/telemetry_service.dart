import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TelemetryService {
  TelemetryService._();

  static final TelemetryService instance = TelemetryService._();

  final _analytics = FirebaseAnalytics.instance;
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;
  String? _sessionId;
  DateTime? _sessionStartedAt;

  User? get currentUser => _auth.currentUser;

  Future<void> upsertProfile({
    required String profession,
    String? displayName,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestore.collection('users').doc(user.uid).set({
      'email': user.email,
      'displayName': displayName ?? user.displayName ?? '',
      'profession': profession,
      'lastLoginAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _analytics.setUserId(id: user.uid);
    await _analytics.setUserProperty(name: 'profession', value: profession);
    await logEvent('login', metadata: {'profession': profession});
  }

  Future<String?> getProfession() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _firestore.collection('users').doc(user.uid).get();
    return doc.data()?['profession'] as String?;
  }

  Future<void> startSession() async {
    final user = _auth.currentUser;
    if (user == null || _sessionId != null) return;

    _sessionStartedAt = DateTime.now();
    final session = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('sessions')
        .add({
      'startedAt': FieldValue.serverTimestamp(),
      'platform': 'android',
    });
    _sessionId = session.id;
    await logEvent('session_started');
  }

  Future<void> endSession() async {
    final user = _auth.currentUser;
    final sessionId = _sessionId;
    if (user == null || sessionId == null) return;

    final startedAt = _sessionStartedAt;
    final durationSeconds =
        startedAt == null ? 0 : DateTime.now().difference(startedAt).inSeconds;
    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('sessions')
        .doc(sessionId)
        .set({
      'endedAt': FieldValue.serverTimestamp(),
      'durationSeconds': durationSeconds,
    }, SetOptions(merge: true));
    await logEvent('session_ended', metadata: {
      'durationSeconds': durationSeconds,
    });

    _sessionId = null;
    _sessionStartedAt = null;
  }

  Future<void> logEvent(
    String type, {
    Map<String, Object?> metadata = const {},
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final safeMetadata = Map<String, Object?>.from(metadata)
      ..removeWhere((key, value) => value == null);

    await _analytics.logEvent(
      name: type,
      parameters: _analyticsParameters(safeMetadata),
    );

    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('events')
        .add({
      'type': type,
      'timestamp': FieldValue.serverTimestamp(),
      'metadata': safeMetadata,
    });
  }

  Map<String, Object> _analyticsParameters(Map<String, Object?> metadata) {
    return metadata.map((key, value) {
      if (value is num || value is String) {
        return MapEntry<String, Object>(key, value as Object);
      }
      return MapEntry<String, Object>(key, '$value');
    });
  }

  Future<void> signOut() async {
    await endSession();
    await logEvent('logout');
    await _auth.signOut();
  }
}
