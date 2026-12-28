// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import 'package:flutter/foundation.dart' show kDebugMode;

/// Claves públicas Ed25519 autorizadas a firmar los feeds oficiales.
///
/// La clave privada vive solo en la herramienta local privada del mantenedor
/// (no incluida en este repositorio) y nunca debe añadirse aquí ni al
/// repositorio.
///
/// Sin claves configuradas la verificación falla cerrada: no se acepta ningún
/// feed oficial aunque llegue firmado, porque no hay ancla de confianza.
/// Antes de publicar una build release ejecuta:
///   python3 scripts/checks/check_official_feed_keys.py --require-keys
const Map<String, String> officialFeedPublicKeys = <String, String>{
  // Identidad Ed25519 existente del canal oficial (fingerprint verificado).
  'sgi-39ec97eb35823b21': 'g/xJmGhXjPBsaf8LkNzkUBnFn4yzM7c/I2K/X8vip4k=',
  // Identidad activa del panel SGI Management Center (fingerprint verificado).
  'sgi-8a260e407e4b996a': 'LHxvJwcbhlA8Gty7ZZ+dXMi6DxE1Ts1zgoy138QxwEo=',
};

/// Escape hatch explícito para builds de desarrollo o una migración puntual.
/// Debe activarse con `--dart-define=SGI_ALLOW_UNSIGNED_OFFICIAL_FEEDS=true`.
/// Las builds release/profile lo ignoran siempre.
const bool officialFeedAllowUnsignedDevFlag = bool.fromEnvironment(
  'SGI_ALLOW_UNSIGNED_OFFICIAL_FEEDS',
);

/// Solo en builds de depuración y con el define explícito se aceptan feeds
/// sin firma o sobres sin verificar mientras se configura la primera clave.
const bool officialFeedUnsignedMigrationAllowed =
    kDebugMode && officialFeedAllowUnsignedDevFlag;
