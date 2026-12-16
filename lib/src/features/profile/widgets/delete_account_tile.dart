import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:imsh/app_router.gr.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../config/legal_urls.dart';
import '../../../core/theme/imsh_accent_colors.dart';
import '../../../core/utils/user_error_message.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/family_provider.dart';
import '../../../shared/widgets/imsh_solid_icon.dart';

/// App Store Guideline 5.1.1(v) — in-app account deletion entry point.
class DeleteAccountTile extends ConsumerWidget {
  const DeleteAccountTile({super.key});

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete portal account?'),
        content: const Text(
          'This permanently removes your IMSH Patient portal login and signs '
          'you out on this phone.\n\n'
          'Your hospital medical records stay with the facility. Contact the '
          'hospital separately if you need clinical records erased under local law.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );

    try {
      ref.read(familyViewProvider.notifier).clear();
      await ref.read(patientAuthProvider.notifier).deleteAccount();
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      context.router.replaceAll([const LoginRoute()]);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Portal account deleted.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      await _showFallback(context, ref, authFlowErrorMessage(e));
    }
  }

  Future<void> _showFallback(
    BuildContext context,
    WidgetRef ref,
    String error,
  ) async {
    final patient = ref.read(currentPatientProvider);
    final id = patient?.patientId ?? patient?.id ?? '';
    final mail = Uri(
      scheme: 'mailto',
      path: LegalUrls.supportEmail,
      queryParameters: {
        'subject': 'Delete IMSH Patient portal account',
        'body':
            'Please delete my IMSH Patient portal account.\n\n'
            'Patient ID: $id\n'
            'Phone: ${patient?.phoneNumber ?? ''}\n',
      },
    );

    final openMail = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Could not delete automatically'),
        content: Text(
          '$error\n\n'
          'You can email hospital support to finish deleting your portal login. '
          'After they confirm, sign out on this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Email support'),
          ),
        ],
      ),
    );

    if (openMail == true && await canLaunchUrl(mail)) {
      await launchUrl(mail);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const ImshSolidIcon(
        icon: Icons.person_off_outlined,
        color: ImshAccentColors.pink,
        size: 32,
        iconSize: 16,
        radius: 8,
      ),
      title: Text(
        'Delete portal account',
        style: TextStyle(color: colorScheme.error),
      ),
      subtitle: const Text(
        'Remove your app login. Hospital records are kept by the facility.',
      ),
      onTap: () => _confirmAndDelete(context, ref),
    );
  }
}
