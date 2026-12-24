import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gedfa_connect/app/app.dart';
import 'package:gedfa_connect/app/theme_mode_provider.dart';
import 'package:gedfa_connect/core/firebase/emulators.dart';
import 'package:gedfa_connect/firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The fonts are in assets/fonts: never fetched, so they work offline
  GoogleFonts.config.allowRuntimeFetching = false;
  // A page opened on top (push) shows its own address on the web, so a
  // refresh keeps it (3.0f2)
  GoRouter.optionURLReflectsImperativeAPIs = true;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // S3: on the web, keep a copy of what you saw (phones do this already), so
  // your Home still shows it with no internet. Before anything uses Firestore.
  if (kIsWeb) {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      webPersistentTabManager: WebPersistentMultipleTabManager(),
    );
  }
  await connectToEmulatorsIfNeeded();

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const GedfaApp(),
    ),
  );
  // The web splash (deep blue + logo, in web/index.html) stays until the app
  // has drawn its first frame; on phones this happens by itself (R-a).
  FlutterNativeSplash.remove();
}
