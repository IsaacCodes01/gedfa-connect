import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedfa_connect/features/auth/data/auth_error_messages.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// Continue with Google on an Android phone: the account list, then Firebase.
void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('the ID token of the chosen account goes to Firebase', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final auth = _FakeAuth();
    final google = _FakeGoogle();
    final repository = AuthRepository(auth, google: google);

    await repository.signInWithGoogle();
    await repository.signInWithGoogle();

    expect(auth.received, hasLength(2));
    expect(auth.received.first.providerId, 'google.com');
    expect((auth.received.first as OAuthCredential).idToken, 'signed-note');
    expect(google.inits, 1, reason: 'Google is made ready only once');
  });

  test('cancelling the list signs nobody in and is not an error', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final auth = _FakeAuth();
    const cancelled = GoogleSignInException(
      code: GoogleSignInExceptionCode.canceled,
    );
    final repository = AuthRepository(
      auth,
      google: _FakeGoogle(error: cancelled),
    );

    await expectLater(
      repository.signInWithGoogle(),
      throwsA(isA<GoogleSignInException>()),
    );
    expect(auth.received, isEmpty);
    expect(authErrorMessage(cancelled), 'Google sign-in was cancelled.');
    expect(isInfoAuthError(cancelled), isTrue);
  });

  test('no ID token: Firebase is never asked', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final auth = _FakeAuth();
    final repository = AuthRepository(auth, google: _FakeGoogle(token: null));

    await expectLater(
      repository.signInWithGoogle(),
      throwsA(isA<GoogleSignInException>()),
    );
    expect(auth.received, isEmpty);
  });

  test('every Google problem has friendly words, never a code', () {
    for (final code in GoogleSignInExceptionCode.values) {
      final error = GoogleSignInException(code: code, description: 'raw');
      expect(authErrorMessage(error), contains('Google sign-in'));
      expect(authErrorMessage(error), isNot(contains('raw')));
      expect(
        isInfoAuthError(error),
        code == GoogleSignInExceptionCode.canceled,
      );
    }
  });

  test('other devices are told to use their email', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final repository = AuthRepository(_FakeAuth(), google: _FakeGoogle());

    await expectLater(
      repository.signInWithGoogle(),
      throwsA(isA<UnsupportedError>()),
    );
    expect(authErrorMessage(UnsupportedError('')), contains('Use your email'));
  });
}

class _FakeGoogle extends GoogleSignInPlatform {
  _FakeGoogle({this.error, this.token = 'signed-note'});

  final GoogleSignInException? error;
  final String? token;
  int inits = 0;

  @override
  Future<void> init(InitParameters params) async => inits++;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    if (error case final error?) throw error;
    return AuthenticationResults(
      user: const GoogleSignInUserData(email: 'coach@example.com', id: '1'),
      authenticationTokens: AuthenticationTokenData(idToken: token),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends Fake implements FirebaseAuth {
  final received = <AuthCredential>[];

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    received.add(credential);
    return _FakeCredential();
  }
}

class _FakeCredential extends Fake implements UserCredential {
  @override
  User? get user => null;
}
