// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SafeAreaScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final Color? backgroundColor;
  final bool extendBody;
  final bool resizeToAvoidBottomInset;
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final Widget? drawer;
  final Widget? endDrawer;

  const SafeAreaScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor,
    this.extendBody = true,
    this.resizeToAvoidBottomInset = true,
    this.scaffoldKey,
    this.drawer,
    this.endDrawer,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isLight = brightness == Brightness.light;

    final navBarColor = isLight ? const Color(0xFFF8F9FA) : const Color(0xFF09090B);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: navBarColor,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: backgroundColor,
        extendBody: extendBody,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        appBar: appBar,
        drawer: drawer,
        endDrawer: endDrawer,
        body: SafeArea(
          top: true,
          bottom: !extendBody,
          maintainBottomViewPadding: true,
          child: body,
        ),
        bottomNavigationBar: bottomNavigationBar != null
            ? SafeArea(
                top: false,
                maintainBottomViewPadding: true,
                child: bottomNavigationBar!,
              )
            : null,
        floatingActionButton: floatingActionButton,
      ),
    );
  }
}
