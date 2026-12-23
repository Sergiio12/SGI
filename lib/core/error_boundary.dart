// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:convert';

import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import 'navigation.dart';
import '../l10n/app_localizations.dart';
import '../utils/error_log_store.dart';
import '../utils/external_launcher.dart';
import 'provenance.dart';
import '../utils/notification_service_v2.dart';
import '../utils/support_email.dart';
import 'global_exception_manager.dart';

/// Hosts the app-wide, privacy-safe error dialog without replacing the current
/// route. Broken widget subtrees are separately replaced by SafeErrorFallback.
///
/// The dialog is a single surface owned by the [GlobalExceptionManager]: one
/// modal at a time, and a failure the user already closed never reopens it.
class ErrorBoundary extends StatefulWidget {
  const ErrorBoundary({super.key, required this.child});

  final Widget child;

  @override
  State<ErrorBoundary> createState() => _ErrorBoundaryState();
}

class _ErrorBoundaryState extends State<ErrorBoundary> {
  final GlobalExceptionManager _manager = GlobalExceptionManager.instance;
  bool _dialogVisible = false;
  bool _dialogScheduled = false;

  @override
  void initState() {
    super.initState();
    _manager.addListener(_schedulePendingDialog);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _schedulePendingDialog(),
    );
  }

  @override
  void dispose() {
    _manager.removeListener(_schedulePendingDialog);
    super.dispose();
  }

  void _schedulePendingDialog() {
    if (!mounted ||
        _dialogVisible ||
        _dialogScheduled ||
        _manager.currentDialog == null) {
      return;
    }
    _dialogScheduled = true;
    try {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _dialogScheduled = false;
        if (mounted) _showPendingDialog();
      });
      // The post-frame callback needs a real frame to run; an idle app would
      // otherwise never show the queued modal.
      WidgetsBinding.instance.scheduleFrame();
    } catch (_) {
      _dialogScheduled = false;
    }
  }

  void _showPendingDialog() {
    if (_dialogVisible) return;
    final navigatorContext = activeNavigatorContext();
    if (navigatorContext == null) return;
    // Taking the report promotes the queued one; until the navigator exists
    // the report stays queued and the next listener tick retries.
    final report = _manager.takeDialog();
    if (report == null) return;

    _dialogVisible = true;
    showDialog<void>(
      context: navigatorContext,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _ErrorReportDialog(report: report);
      },
    ).whenComplete(() {
      _dialogVisible = false;
      _manager.closeDialog(report);
      _schedulePendingDialog();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [Positioned.fill(child: widget.child)],
    );
  }
}

class _TechnicalDetailsDialog extends StatelessWidget {
  final GlobalErrorReport report;
  final Map<String, dynamic>? record;

  const _TechnicalDetailsDialog({required this.report, this.record});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    final message = record?['errorMessage'] as String?;
    final stack = (record?['stack'] as String?) ?? report.stackTrace;
    final rawContext = record?['context'];
    final contextText = rawContext is Map
        ? const JsonEncoder.withIndent('  ').convert(rawContext)
        : '';
    final hasDetails =
        (message?.trim().isNotEmpty ?? false) ||
        stack.trim().isNotEmpty ||
        contextText.trim().isNotEmpty;

    return AlertDialog(
      backgroundColor: colors.card,
      title: Text(l10n.errorDialogDetails),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 440),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.errorDialogType(report.errorType),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              if (!hasDetails)
                Text(
                  l10n.errorDialogNoTechnicalInfo,
                  style: TextStyle(fontSize: 12, color: colors.textTertiary),
                )
              else ...[
                if (message != null && message.trim().isNotEmpty)
                  _detailSection(
                    context,
                    title: l10n.errorDialogMessage,
                    body: message,
                  ),
                if (stack.trim().isNotEmpty)
                  _detailSection(
                    context,
                    title: l10n.errorDialogStackTrace,
                    body: stack,
                  ),
                if (contextText.trim().isNotEmpty)
                  _detailSection(
                    context,
                    title: l10n.errorDialogContext,
                    body: contextText,
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.errorDialogDetailsNote,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    );
  }

  Widget _detailSection(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colors.textTertiary,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border.withValues(alpha: 0.55)),
            ),
            child: SelectableText(
              body,
              style: TextStyle(
                fontSize: 11,
                height: 1.4,
                fontFamily: 'monospace',
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Error dialog shown by the global safety net.
///
/// The visible surface stays free of exception text and stack frames; those
/// live in the local [ErrorLogStore] and are attached only when the user
/// explicitly chooses to send a report to the developer.
class _ErrorReportDialog extends StatefulWidget {
  const _ErrorReportDialog({required this.report});

  final GlobalErrorReport report;

  @override
  State<_ErrorReportDialog> createState() => _ErrorReportDialogState();
}

class _ErrorReportDialogState extends State<_ErrorReportDialog> {
  bool _sending = false;

  Future<Map<String, dynamic>?> _loadRecord() async {
    final records = await ErrorLogStore.instance.readAll();
    for (final candidate in records) {
      if (candidate['reference'] == widget.report.id) return candidate;
    }
    return null;
  }

  Future<void> _showTechnicalDetails() async {
    final record = await _loadRecord();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _TechnicalDetailsDialog(report: widget.report, record: record),
    );
  }

  Future<void> _sendReport() async {
    if (_sending) return;
    setState(() => _sending = true);
    final l10n = AppLocalizations.of(context);
    try {
      final record = await _loadRecord();
      final uri = buildErrorReportEmailUri(
        l10n: l10n,
        reference: widget.report.id,
        errorType: widget.report.errorType,
        errorMessage: record?['errorMessage'] as String?,
        stackTrace: (record?['stack'] as String?) ?? widget.report.stackTrace,
        context: record?['context'] is Map
            ? Map<String, dynamic>.from(record!['context'] as Map)
            : null,
      );
      final launched = await launchExternalUri(uri);
      if (!mounted) return;
      if (!launched) {
        showErrorDialog(
          l10n.settingsMailLaunchFailed(SgiProvenance.supportEmail),
        );
      }
    } catch (_) {
      if (mounted) {
        showErrorDialog(
          l10n.settingsMailLaunchFailed(SgiProvenance.supportEmail),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = BrainColors.of(context);
    return Dialog(
      key: const ValueKey('unexpected-error-dialog'),
      backgroundColor: colors.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: colors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.error_outline_rounded,
                      color: colors.red,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.errorBoundaryTitle,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: colors.textPrimary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.unexpectedErrorBody,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colors.border.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 16,
                      color: colors.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SelectableText(
                        l10n.errorReference(widget.report.id),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: _showTechnicalDetails,
                leading: Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: colors.textTertiary,
                ),
                title: Text(
                  l10n.errorDialogDetails,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                trailing: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: colors.textTertiary,
                ),
              ),
              Text(
                l10n.errorDialogDetailsNote,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.errorDialogSendReportHelp,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _sending ? null : () => Navigator.pop(context),
                    child: Text(l10n.close),
                  ),
                  FilledButton.icon(
                    onPressed: _sending ? null : _sendReport,
                    icon: _sending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.mail_outline_rounded, size: 18),
                    label: Text(l10n.errorDialogSendReport),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
