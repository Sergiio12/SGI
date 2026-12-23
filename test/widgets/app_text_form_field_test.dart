// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/config/design/app_colors.dart';
import 'package:second_brain/config/theme.dart';
import 'package:second_brain/widgets/app_text_form_field.dart';

void main() {
  testWidgets(
    'a failed validator renders an icon and coral text under the field',
    (tester) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: BrainTheme.darkTheme,
          home: Scaffold(
            body: Form(
              key: formKey,
              child: AppTextFormField(
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Required'), findsNothing);
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();

      expect(find.text('Required'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      final text = tester.widget<Text>(find.text('Required'));
      expect(text.style?.color, BrainColors.validationError);
    },
  );

  testWidgets(
    'focusing on Windows does not select the whole field',
    (tester) async {
      // The desktop default selects all text when the field receives focus
      // externally; editing must start with a caret instead.
      final controller = TextEditingController(text: 'Hola mundo');
      addTearDown(controller.dispose);
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: BrainTheme.darkTheme,
          home: Scaffold(
            body: AppTextFormField(
              controller: controller,
              focusNode: focusNode,
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();

      expect(controller.selection.isCollapsed, isTrue);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
