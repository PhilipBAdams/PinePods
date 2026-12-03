// lib/ui/widgets/server_error_page.dart
import 'package:flutter/material.dart';
import 'package:pinepods_mobile/bloc/settings/settings_bloc.dart';
import 'package:pinepods_mobile/bloc/ui/pager_bloc.dart';
import 'package:pinepods_mobile/ui/icons/phosphor_icons.dart';
import 'package:pinepods_mobile/l10n/L.dart';
import 'package:pinepods_mobile/ui/pinepods/downloads.dart';
import 'package:provider/provider.dart';

class ServerErrorPage extends StatelessWidget {
  final String? errorMessage;
  final VoidCallback? onRetry;
  final VoidCallback? onGoToDownloads;
  final String? title;
  final String? subtitle;
  final bool showLogo;

  const ServerErrorPage({
    Key? key,
    this.errorMessage,
    this.onRetry,
    this.onGoToDownloads,
    this.title,
    this.subtitle,
    this.showLogo = true,
  }) : super(key: key);

  void _openDownloads(BuildContext context) {
    if (onGoToDownloads != null) {
      onGoToDownloads!();
      return;
    }
    try {
      final pager = Provider.of<PagerBloc>(context, listen: false);
      final settings = Provider.of<SettingsBloc?>(context, listen: false)?.currentSettings;
      final idx = settings?.bottomBarOrder.indexOf('Downloads') ?? -1;
      if (idx >= 0) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        pager.changePage(idx);
        return;
      }
    } catch (_) {}
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(L.of(context)!.downloads)),
          body: const CustomScrollView(slivers: [PinepodsDownloads()]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 48.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // PinePods Logo
          if (showLogo) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/pinepods-logo.png',
                width: 120,
                height: 120,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  // Fallback if logo image fails to load
                  return Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      PhosphorIconsRegular.microphoneStage,
                      size: 64,
                      color: Theme.of(context).primaryColor,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 32),
          ],

          // Error Icon
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              PhosphorIconsRegular.cloudSlash,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 24),

          // Title
          Text(
            title ?? L.of(context)!.server_unavailable,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),

          // Subtitle
          Text(
            subtitle ?? L.of(context)!.unable_to_connect_server,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),

          // Error Message (if provided)
          if (errorMessage != null && errorMessage!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        PhosphorIconsRegular.info,
                        size: 16,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        L.of(context)!.error_details,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],

          // Troubleshooting suggestions
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      PhosphorIconsRegular.lightbulb,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      L.of(context)!.troubleshooting_tips,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildTroubleshootingTip(context, '• ${L.of(context)!.tip_check_internet}'),
                _buildTroubleshootingTip(context, '• ${L.of(context)!.tip_verify_settings_in_app}'),
                _buildTroubleshootingTip(context, '• ${L.of(context)!.tip_server_running}'),
                _buildTroubleshootingTip(context, '• ${L.of(context)!.tip_contact_admin_persists}'),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Action Buttons
          if (onRetry != null) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(PhosphorIconsRegular.arrowClockwise),
                label: Text(L.of(context)!.retry),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openDownloads(context),
              icon: const Icon(PhosphorIconsRegular.downloadSimple),
              label: Text(L.of(context)!.go_to_downloads),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTroubleshootingTip(BuildContext context, String tip) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        tip,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

/// A specialized server error page for SliverFillRemaining usage
class SliverServerErrorPage extends StatelessWidget {
  final String? errorMessage;
  final VoidCallback? onRetry;
  final VoidCallback? onGoToDownloads;
  final String? title;
  final String? subtitle;
  final bool showLogo;

  const SliverServerErrorPage({
    Key? key,
    this.errorMessage,
    this.onRetry,
    this.onGoToDownloads,
    this.title,
    this.subtitle,
    this.showLogo = true,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: ServerErrorPage(
        errorMessage: errorMessage,
        onRetry: onRetry,
        onGoToDownloads: onGoToDownloads,
        title: title,
        subtitle: subtitle,
        showLogo: showLogo,
      ),
    );
  }
}