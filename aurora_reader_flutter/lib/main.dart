import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'app.dart';
import 'core/data/library_store.dart';
import 'core/platform/browser_stub.dart'
    if (dart.library.html) 'core/platform/browser_web.dart' as browser;
import 'widgets/open_elsewhere.dart';
import 'services/logging/error_logger.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Another tab has the library, so leave it alone.
  if (browser.displacedByAnotherTab) {
    runApp(const OpenElsewhereApp(onUseHere: browser.useThisTab));
    return;
  }
  // Closing the database first stops this tab writing anything stale.
  await browser.claimTab(Hive.close);
  browser.requestPersistentStorage();

  await Hive.initFlutter();
  await Hive.openBox(LibraryStore.boxName);

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Firebase not configured — app will use local auth
  }

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorLogger.instance.capture(
      details.exception,
      stackTrace: details.stack,
      source: 'FlutterError: ${details.library ?? 'unknown'}',
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLogger.instance.capture(
      error,
      stackTrace: stack,
      source: 'PlatformDispatcher',
    );
    return true;
  };

  runApp(const ProviderScope(child: AuroraReaderApp()));
}
