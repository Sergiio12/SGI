// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../../config/design/app_colors.dart';
import '../../config/design/tokens.dart';

/// Shared page scaffold for settings subsections: one app bar style, one
/// scroll viewport, optional pinned top content and a consistent bottom bar.
class SettingsPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? top;
  final Widget? bottomBar;
  final EdgeInsetsGeometry listPadding;
  final bool centerTitle;

  const SettingsPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.top,
    this.bottomBar,
    this.listPadding = const EdgeInsets.only(bottom: 48),
    this.centerTitle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        centerTitle: centerTitle,
        actions: actions,
      ),
      body: SafeArea(
        child: Column(
          children: [
            ?top,
            Expanded(
              child: ListView(padding: listPadding, children: children),
            ),
            ?bottomBar,
          ],
        ),
      ),
    );
  }
}

/// Sticky action bar at the bottom of a settings screen.
class SettingsBottomBar extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const SettingsBottomBar({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 12),
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.scaffoldBackground,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Small helper paragraph under a settings group.
class SettingsNote extends StatelessWidget {
  final String text;
  final IconData? icon;

  const SettingsNote({super.key, required this.text, this.icon});

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 14, color: colors.textTertiary),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared bottom-sheet layout: drag handle, title, optional subtitle, close
/// button, body and optional action row.
class SettingsSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget>? actions;
  final bool expand;

  const SettingsSheet({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    final material = MaterialLocalizations.of(context);
    final header = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: material.closeButtonTooltip,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 20),
            color: colors.textSecondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 12),
        child: Column(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(BrainRadius.full),
                ),
              ),
            ),
            const SizedBox(height: 12),
            header,
            const SizedBox(height: 12),
            if (expand) Expanded(child: child) else Flexible(child: child),
            if (actions != null && actions!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: actions!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
