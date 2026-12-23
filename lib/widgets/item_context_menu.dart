// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/material.dart';

import '../config/design/app_colors.dart';
import '../l10n/app_localizations.dart';

/// Muestra un bottom sheet unificado con acciones contextuales para cualquier item.
///
/// Opciones: Editar, Duplicar, Favorito/No favorito, Compartir PDF, Eliminar.
Future<void> showItemContextMenu({
  required BuildContext context,
  required String title,
  required String subtitle,
  required Widget icon,
  required bool isFavorite,
  required VoidCallback onEdit,
  required VoidCallback onDuplicate,
  required VoidCallback onToggleFavorite,
  required VoidCallback onSharePdf,
  required VoidCallback onDelete,
  VoidCallback? onChangeColor,
}) {
  final colors = BrainColors.of(context);
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: colors.textTertiary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                    Row(
                      children: [
                        const SizedBox(width: 12),
                        icon,
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (subtitle.isNotEmpty)
                                Text(
                                  subtitle,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.textTertiary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _MenuTile(
                      icon: Icons.edit_outlined,
                      label: l10n.edit,
                      onTap: () {
                        Navigator.pop(ctx);
                        onEdit();
                      },
                    ),
                    _MenuTile(
                      icon: Icons.copy_outlined,
                      label: l10n.duplicate,
                      onTap: () {
                        Navigator.pop(ctx);
                        onDuplicate();
                      },
                    ),
                    _MenuTile(
                      icon: isFavorite ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                      label: isFavorite
                          ? l10n.removeFromFavorites
                          : l10n.addToFavorites,
                      iconColor: isFavorite ? colors.pink : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        onToggleFavorite();
                      },
                    ),
                    _MenuTile(
                      icon: Icons.picture_as_pdf_outlined,
                      label: l10n.sharePdf,
                      onTap: () {
                        Navigator.pop(ctx);
                        onSharePdf();
                      },
                    ),
                    if (onChangeColor != null)
                      _MenuTile(
                        icon: Icons.palette_outlined,
                        label: l10n.taskColor,
                        onTap: () {
                          Navigator.pop(ctx);
                          onChangeColor();
                        },
                      ),
                    _MenuTile(
                      icon: Icons.delete_outline_rounded,
                      label: l10n.moveToTrashTitle,
                      iconColor: colors.red,
                      textColor: colors.textPrimary,
                      onTap: () {
                        Navigator.pop(ctx);
                        onDelete();
                      },
                    ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? iconColor;
  final Color? textColor;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.label,
    this.iconColor,
    this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = BrainColors.of(context);
    return ListTile(
      leading: Icon(icon, color: iconColor ?? colors.textSecondary, size: 22),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: textColor ?? colors.textPrimary,
        ),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      dense: true,
      visualDensity: VisualDensity.compact,
    );
  }
}
