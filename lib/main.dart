import 'package:flutter/material.dart';

import 'data/photo_capture.dart';
import 'data/site_file.dart';
import 'data/site_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app a folder, the app still opens and still
  // adds up; the home screen says, in red, that nothing can be kept. Refusing
  // to start would teach a supervisor to keep using paper and WhatsApp.
  final store = SiteStore(await SiteFile.open());
  await store.load();

  runApp(MusterSiteApp(store: store));
}

class MusterSiteApp extends StatefulWidget {
  const MusterSiteApp({required this.store, super.key});

  final SiteStore store;

  @override
  State<MusterSiteApp> createState() => _MusterSiteAppState();
}

class _MusterSiteAppState extends State<MusterSiteApp> {
  final PhotoCapture _camera = PhotoCapture();

  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SiteScope(
      notifier: widget.store,
      child: CameraScope(
        camera: _camera,
        child: MaterialApp(
          title: 'MusterSite',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const HomeScreen(),
        ),
      ),
    );
  }
}
