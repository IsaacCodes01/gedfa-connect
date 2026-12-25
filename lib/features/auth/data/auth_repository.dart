import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

const _timeout = Duration(seconds: 15);

class AuthRepository {
  AuthRepository(this._auth, {GoogleSignInPlatform? google})
    : _googleOverride = google;

  final FirebaseAuth _auth;

  /// Only for tests: a pretend Google.
  final GoogleSignInPlatform? _googleOverride;

  /// True once Google's part of the phone is ready (done once).
  bool _googleReady = false;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _auth
        .signInWithEmailAndPassword(
          email: email.trim().toLowerCase(),
          password: password,
        )
        .timeout(_timeout);
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth
        .createUserWithEmailAndPassword(
          email: email.trim().toLowerCase(),
          password: password,
        )
        .timeout(_timeout);

    await credential.user?.updateDisplayName(name.trim());
    await credential.user?.sendEmailVerification();
  }

  Future<void> sendPasswordReset(String email) {
    return _auth
        .sendPasswordResetEmail(email: email.trim().toLowerCase())
        .timeout(_timeout);
  }

  /// "Continue with Google". The website opens Firebase's Google window;
  /// an Android phone shows its own list of Google accounts.
  Future<void> signInWithGoogle() async {
    final UserCredential credential;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      credential = await _auth.signInWithPopup(provider);
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      credential = await _signInWithPhoneAccount();
    } else {
      throw UnsupportedError('Google sign-in is for the web and Android.');
    }

    // An account made with email and password first keeps an empty name
    // when Google is added to it. Put Google's name on the account, so
    // every screen (and the FA's Home greeting) can use it.
    final user = credential.user;
    final googleName = nameOf(user);
    if (user != null &&
        (user.displayName ?? '').trim().isEmpty &&
        googleName != null) {
      await user.updateDisplayName(googleName).timeout(_timeout);
      await user.reload().timeout(_timeout);
    }
  }

  /// Android: the person picks a Google account, Google hands us a signed
  /// note saying who they are (the ID token), and Firebase checks the note.
  ///
  /// Google only gives the note to an app it knows: this app's name plus
  /// the SHA of the key it was signed with, both saved in Firebase. A new
  /// signing key (the Play Store's) needs its own SHA there.
  Future<UserCredential> _signInWithPhoneAccount() async {
    final google = _googleOverride ?? GoogleSignInPlatform.instance;
    if (!_googleReady) {
      // Reads the project's web client ID from google-services.json
      await google.init(const InitParameters()).timeout(_timeout);
      _googleReady = true;
    }

    // No time limit here: the person may take a while to choose
    final result = await google.authenticate(const AuthenticateParameters());
    final idToken = result.authenticationTokens.idToken;
    if (idToken == null) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.unknownError,
        description: 'Google gave no ID token',
      );
    }
    return _auth
        .signInWithCredential(GoogleAuthProvider.credential(idToken: idToken))
        .timeout(_timeout);
  }

  /// The account's name, or the name from the way they signed in
  /// (Google) when the account itself has none. Null if neither has one.
  static String? nameOf(User? user) {
    if (user == null) return null;
    for (final name in [
      user.displayName,
      for (final info in user.providerData) info.displayName,
    ]) {
      final trimmed = name?.trim() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return null;
  }

    Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.sendEmailVerification().timeout(_timeout);
  }

  Future<bool> reloadAndCheckVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload().timeout(_timeout);
    final verified = _auth.currentUser?.emailVerified ?? false;
    if (verified) await _auth.currentUser?.getIdToken(true);
    return verified;
  }

  Future<void> signOut() => _auth.signOut();

  // ---------- My profile ----------

  /// Like [authStateChanges], but also fires when the name or email of the
  /// signed-in user changes. Used by the profile screens.
  Stream<User?> userChanges() => _auth.userChanges();

  /// True if this account logs in with an email and password.
  /// False for Google-only accounts: Google manages their email and password.
  bool get hasPassword =>
      _auth.currentUser?.providerData
          .any((info) => info.providerId == EmailAuthProvider.PROVIDER_ID) ??
      false;

  User _requireUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(code: 'no-current-user');
    }
    return user;
  }

  /// Saves a new full name on the account.
  Future<void> updateName(String name) async {
    final user = _requireUser();
    await user.updateDisplayName(name.trim()).timeout(_timeout);
    // Reload so userChanges() sends the new name to every screen.
    await user.reload().timeout(_timeout);
  }

  /// Emails the signed-in user a link to choose a new password.
  Future<void> sendPasswordResetToMe() async {
    final email = _requireUser().email;
    if (email == null) throw FirebaseAuthException(code: 'missing-email');
    await sendPasswordReset(email);
  }

  /// Checks the current password, then emails a confirmation link to
  /// [newEmail]. The email only changes when the link is opened.
  Future<void> changeEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    final user = _requireUser();
    final email = user.email;
    if (email == null) throw FirebaseAuthException(code: 'missing-email');

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential).timeout(_timeout);
    await user
        .verifyBeforeUpdateEmail(newEmail.trim().toLowerCase())
        .timeout(_timeout);
  }
}

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(firebaseAuthProvider));
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// The signed-in user, updated live when their name or email changes.
/// Screens use this; the router keeps using [authStateProvider].
final currentUserProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).userChanges();
});