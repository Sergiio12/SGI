# Support — SGI

Where to get help with SGI, and where not to look for it.

## Users of the distributed app

1. In-app: **Settings → About** composes a support email with your build
   details already filled in.
2. The GitHub Releases page and release notes of this repository — reviews and
   release comments are not monitored as a support channel.
3. Bug reports and feature requests:
   [GitHub Issues](https://github.com/Sergiio12/SGI/issues) (please search
   before opening).

Response time is best-effort from a single maintainer; there is no SLA.

When opening an issue, include only the minimum needed: app version/build and
commit (from **Settings → About → technical details**), platform/OS version,
steps to reproduce and expected vs actual behaviour. Remove personal records,
backup passphrases, API keys, email addresses and screenshots with private data.
For UI/layout issues, mention language (EN/ES), theme, text scale and viewport.

Before opening an issue, check [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md):
it covers most recovery, backup, finance-import, notification and signed-channel
questions.

## What support can and cannot do

- **Cannot** recover a lost portable-backup passphrase. No one can: the
  passphrase protects the data key and there is no escrow (by design).
- **Cannot** recover records from a lost device, a deleted store or a readable
  export the user did not keep; the developer has no server or copy of user data.
- **Can** help with export/restore flows, point to the encrypted-recovery
  screen, explain a setting, and diagnose reproducible app bugs from the
  technical details shown in About.
- **Will not** ask for the content of your diary, finances or other personal
  records, your PIN/biometrics, backup passphrases or API keys. Please do not
  paste private data into issues; redact screenshots and logs.

### Quick answers

- **Restore/migration:** a portable backup (passphrase ≥12 characters) is the
  supported way to move data to another device; internal backups are encrypted
  with the local key and stay on the same installation. The local key does not
  migrate automatically on iOS or across reinstalls.
- **Readable export:** Settings → Data → Export readable data creates an
  **unencrypted** ZIP with active documents and daily plans. It excludes
  attachments, settings/API keys, trash and backups; anyone receiving the file
  can read it.
- **Finance import:** CSV/XLSX with Date/Type/Amount columns (ES/EN headers),
  up to 8 MiB and 5,000 rows; invalid rows are counted and skipped, categories
  are created automatically, and no duplicate detection is performed.
- **Backup reminder:** the Data screen shows the last portable backup date and
  warns when none exists or it is older than 30 days. If notifications and the
  backup-reminder toggle are enabled, a local notification is scheduled 30 days
  after a successful export; overdue reminders are not repeated daily.
- **Widgets:** the Settings → Widgets page is a preview; native home-screen
  widgets are not implemented.
- **Sync/accounts:** SGI has no account, first-party backend or cross-device
  sync; optional network features only contact documented third parties when
  used.

## Security issues

Use the private channel in [SECURITY.md](SECURITY.md) — not public issues.

## Documentation

- [Documentation index](docs/README.md) — all public documents.
- [FAQ and troubleshooting](docs/TROUBLESHOOTING.md) — recovery, backups,
  finance import, notifications, updates and signed channel.
- [Functional guide](docs/FUNCTIONAL_GUIDE.md) — what each module does.
- [Architecture](docs/ARCHITECTURE.md) and [Code map](docs/CODE_MAP.md) — how storage, search, startup and code are organised.
- [Security model](docs/SECURITY_MODEL.md) and [Testing](docs/TESTING.md) — protections, limits and quality gates.
- [Privacy Policy](docs/PRIVACY_POLICY.md) / [EN](docs/PRIVACY_POLICY_EN.md) and [Legal Notice](docs/LEGAL_NOTICE.md) / [EN](docs/LEGAL_NOTICE_EN.md).
- [Privacy data inventory](docs/PRIVACY_DATA_INVENTORY.md) — what leaves the
  device, and to which provider, per optional feature.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and the project
[Code of Conduct](CODE_OF_CONDUCT.md).
