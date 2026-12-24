import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the privacy policy, a plain page on the website that anyone can read
/// without signing in.
class PrivacyLink extends StatelessWidget {
  const PrivacyLink({super.key});

  static const _site = 'https://mfredin.github.io/Project-Aurora/';

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => launchUrl(
          (kIsWeb ? Uri.base : Uri.parse(_site)).resolve('privacy.html'),
          mode: LaunchMode.externalApplication,
        ),
        child: const Text('Privacy Policy'),
      );
}
