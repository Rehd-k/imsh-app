import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../config/legal_urls.dart';
import '../../../core/theme/imsh_accent_colors.dart';
import '../../../shared/widgets/imsh_solid_icon.dart';

class LegalLinksSection extends StatelessWidget {
  const LegalLinksSection({super.key});

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const ImshSolidIcon(
            icon: Icons.privacy_tip_outlined,
            color: ImshAccentColors.indigo,
            size: 32,
            iconSize: 16,
            radius: 8,
          ),
          title: const Text('Privacy policy'),
          subtitle: const Text('How IMSH handles your patient data.'),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => _open(LegalUrls.privacyPolicy),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const ImshSolidIcon(
            icon: Icons.description_outlined,
            color: ImshAccentColors.teal,
            size: 32,
            iconSize: 16,
            radius: 8,
          ),
          title: const Text('Terms of use'),
          subtitle: const Text('Rules for using the patient portal.'),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => _open(LegalUrls.termsOfUse),
        ),
      ],
    );
  }
}
