// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_permissions.dart';
import 'fixed_message_rules.dart';
import 'fixed_messages.dart';

/// Host for the global fixed-message rules above the active module.
///
/// Today the permission warning is the only global rule. It uses the same
/// card as transient notifications but does not expire, and it can be
/// dismissed with its close button. Dismissals live in the rule registry, so
/// closing the warning on one screen hides it on every screen for the rest of
/// the session.
class PermissionStatusBanner extends StatefulWidget {
  const PermissionStatusBanner({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 8),
  });

  final EdgeInsetsGeometry padding;

  @override
  State<PermissionStatusBanner> createState() => _PermissionStatusBannerState();
}

class _PermissionStatusBannerState extends State<PermissionStatusBanner>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(AppPermissions.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(AppPermissions.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppPermissions.status,
        FixedMessageRules.revision,
      ]),
      builder: (context, _) {
        final globalMessages = FixedMessageRules.resolveGlobal(
          FixedMessageRuleContext(
            context: context,
            screenId: FixedMessageScreenScope.of(context),
            permissions: AppPermissions.status.value,
            onPermissionDismiss: () {},
          ),
        );
        return RepaintBoundary(
          child: FixedMessageStack(
            messages: globalMessages,
            padding: widget.padding,
          ),
        );
      },
    );
  }
}
