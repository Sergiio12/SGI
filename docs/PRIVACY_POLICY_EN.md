# SGI Privacy Policy

**Version:** 2.2 · **Last updated:** 24 December 2026
**Effective date:** from publication of this version in the project's official GitHub repository. The applicable version is the one bundled with the version of SGI installed on your device.
**Authentic language:** Spanish. This English text is a courtesy translation; in case of discrepancy, the [Spanish version](PRIVACY_POLICY.md) prevails.
**Official location:** https://github.com/Sergiio12/SGI/blob/main/docs/PRIVACY_POLICY_EN.md

## 1. Data controller

- **Sergio Asensio Rodríguez**
- Contact and privacy email: **sergiioar@protonmail.com**

SGI is a personal, free, non-profit project. There is no commercial company, no first-party server and no user account in SGI, and the owner earns no revenue from the application (no advertising, in-app purchases or subscriptions). Official distribution is through signed APKs published in the **Releases** section of https://github.com/Sergiio12/SGI.

## 2. Summary

SGI is an **offline-first** personal organisation app. Tasks, projects, goals, notes, diary, finances, calendar, trips, parking, libraries, games, medications and gym records are stored **only on your device**, encrypted with AES-256-GCM. The key is kept in the operating system's secure store.

- **There are no accounts, registration, analytics, telemetry, advertising or tracking.**
- **Your records are not sent to the developer's servers**, and the developer cannot access or recover them.
- The app automatically checks the signed official channel (the project's GitHub repository or an HTTPS channel you configure) for notices, announcements, the update manifest and remote control. These are reads of public files: they contain no record content, only your IP address and standard HTTP metadata.
- Apart from those automatic checks, data only leaves your device when **you** use a feature that requires an external service (searching for a movie, a place, an image or public holidays). At that moment only the query and standard connection metadata are sent to the chosen provider.
- You can use the app offline for almost everything. External features are optional.
- CSV/XLSX transaction import, readable ZIP export and the portable backup reminder are processed on your device: the imported file is not uploaded to any server and the ZIP only leaves your device if you share or save it.
- **Personal data is never sold or shared with third parties for advertising purposes.**
- **The app embeds no analytics, advertising, attribution or tracking SDK.** The third-party dependencies are functional UI, storage, network, cryptography, map and document libraries; their licences are listed in `NOTICE` and in the in-app licence viewer.

## 3. What data is stored and where

| Data | Purpose | Where and how |
|---|---|---|
| Tasks, projects, goals, notes, tags, events, diary, finances, trips, parking, books, media, games, medications and gym | Organisation features you choose to use | JSON documents encrypted (AES-256-GCM) in the app's private storage |
| Trash | Temporary recovery of deleted records | Same encrypted area; up to 30 days |
| Preferences, profile, language, theme, region, navigation, accessibility, notifications, app lock and optional API keys | Remember your settings | `brain/metadata/settings.json`, encrypted |
| Global index and daily planning | Speed up loading and store your daily plan | `brain/metadata/`, encrypted |
| Attachments you choose (notes, diary, parking) | Link files or photos to your records | `brain/attachments/`, encrypted |
| Internal backups | Recovery on the same device | `brain/backups/`, encrypted and limited (up to 7, 256 MiB budget; one daily attempt on launch, backgrounding or day change) |
| Portable backup (ZIP) | Migration or recovery on another device | Created by you on demand; it contains documents, attachments, settings (including optional API keys), index and trash encrypted with AES-256-GCM, with the key wrapped by PBKDF2/AES-GCM using your passphrase. It only leaves the device if you share or save it; ZIP names and sizes are visible |
| Date of the last portable backup and reminder preference | Warn about backup age and schedule a local reminder | `brain/metadata/settings.json`, encrypted; the reminder is scheduled by the operating system without network access |
| CSV/XLSX file imported into Finance | Load transactions | Read into memory during import; not copied into the store or sent anywhere; the system file picker may keep its own temporary copy |
| Readable exports you request (PDF, Markdown, JSON, XLSX or readable ZIP) | Share or save data | System temporary storage and the destination you choose; **unencrypted by design**; SGI deletes its temporary copy on a best-effort basis |
| Remote covers and photos | Show catalogues and destinations | URL stored in the encrypted document; the image is downloaded from its provider and cached outside the encrypted store |
| Local diagnostics | App failures and support | Bounded in-memory buffers (up to 2,000 entries and 500 errors); never sent automatically. Debug builds or builds with `SGI_INTERNAL_DIAGNOSTICS` may write a local, rotated readable log (2 MiB + 3 rotations), never in distributed releases. Persisted error texts redact local paths, URL credentials and search terms. Only what you copy or send from your email app leaves the device |

Store files live in the `brain/` directory inside the app's private sandbox. The file system can see file names and approximate ciphertext sizes. At-rest encryption does not protect against malware or access while the device is unlocked, screenshots, or data you share with another app.

The developer does not receive, keep or inspect the data in the table above. If applicable law considered the owner a controller of any local processing, it would be limited to performing the feature you request on your own device and would not communicate data to third parties except for the transmissions described in section 5.

## 4. Device permissions

All permissions are optional and requested in context:

- **Notifications:** task and event reminders, daily summary, official notices and the portable backup reminder. Content may appear on the lock screen depending on your system and channel settings.
- **Files and sharing:** system pickers are used to import CSV/XLSX, select portable backups and share exports. SGI does not upload those files to the developer's servers; if you share a readable export, the file is unencrypted and is received by the app or service you choose.
- **Exact alarms (Android):** to deliver reminders on time. If not granted, Android uses inexact alarms.
- **Installing updates (Android):** if you download an update from the signed official channel or from GitHub Releases, Android may ask you to allow installing unknown apps for SGI. The app only opens the installer after verifying the APK's size, SHA-256, package, version and certificate, and requiring the declared certificate to match SGI's official release certificate pinned in the app. It never installs silently.
- **Location (while in use only):** save a parking location or search for nearby places.
- **Camera and photos:** attach an image to a record through the system picker or camera.
- **Biometrics:** unlock the app. Verification is performed by the operating system; SGI never receives or stores the biometric template.

You can revoke permissions in the system settings. Features that depend on them stop working, but your local data is not deleted.

## 5. External services and data transmissions

### 5.1. Automatic official channel checks

On launch and when returning from the background (and when opening certain screens), SGI requests public files from the official channel using read-only GET requests: `notifications.json` (notices), `announcement.json` (what's new), `update-manifest.json` (update policy, Android only) and `app-config.json` (maintenance and disabled modules). By default they are read from the public repository `Sergiio12/SGI` on GitHub (including the public commits API for release announcements); you can also configure your own HTTPS channel in Settings. The host receives your IP address, the time and standard HTTP metadata (including a generic `SGI` user agent); **no record content is sent**.

The app verifies the Ed25519 signature and serial before applying those files and stores the last valid copy encrypted for offline use. If the channel fails or verification fails, the last valid copy is kept.

### 5.2. Optional features you initiate

Features in the table below contact the indicated provider only when you use them. The provider receives the required query, your IP address and standard HTTP metadata (time, user agent, language). No record content is sent.

| Feature | Provider | What is sent |
|---|---|---|
| Search for places or turn coordinates into an address | OpenStreetMap/Nominatim (default) or Google Places/Geocoding if configured | Search text or latitude/longitude; with Google, the API key you entered |
| View maps | OpenStreetMap tile server | The map area you view (zoom level, column and row) |
| Public holidays | Nager.Date / nagerholidays.com | Country and year |
| Search movies and TV shows | TVmaze, IMDb or TMDB (optional, with your key) | Search title; with TMDB, the app language; posters are downloaded from its CDN |
| Search books | Open Library or Google Books (optional) | Search text and language; when loading covers, cover ID or ISBN; optional Google Books key if you entered one |
| Search video games | CheapShark or RAWG (optional, with your key) | Search title; covers from the corresponding CDN |
| Destination photos | Wikipedia/Wikimedia Commons or Google Custom Search (optional) | Place search term and page identifiers; with Google CSE, your key and engine ID if entered |
| Open a location in maps | Google Maps, through the operating system | Coordinates included in the URL |
| Load covers and photos | The corresponding provider's CDN (TVmaze, Amazon, TMDB, Open Library, Google Books, Wikimedia or others returned by Google CSE) | Image request |
| Import CSV/XLSX, export readable data, portable backup and backup reminder | None (local processing; the reminder uses local notifications) | Nothing is sent to third parties; exports are only shared if you decide to |

API keys you optionally enter (TMDB, RAWG, Google Books, Google Places/Geocoding and Google Custom Search) are stored encrypted in the device settings and travel directly to the corresponding provider; they are not sent to the developer or included in readable exports. The app does not embed any API keys of its own.

**There are no cookies** or tracking technologies in the app. Provider websites may use their own cookies outside SGI.

Privacy policies of the main providers:

- OpenStreetMap: https://osmfoundation.org/wiki/Privacy_Policy
- Nominatim: https://operations.osmfoundation.org/policies/nominatim/
- Google: https://policies.google.com/privacy
- TVmaze: https://www.tvmaze.com/privacy
- IMDb: https://www.imdb.com/privacy
- TMDB: https://www.themoviedb.org/privacy-policy
- Open Library / Internet Archive: https://archive.org/about/terms.php
- Nager.Date: https://nagerholidays.com/
- CheapShark: https://www.cheapshark.com/
- RAWG: https://rawg.io/privacy
- Wikimedia: https://foundation.wikimedia.org/wiki/Policy:Privacy_policy
- GitHub: https://docs.github.com/site-policy/privacy-policies/github-privacy-statement

### 5.3. International transfers

Some providers are outside the European Economic Area, mainly in the United States (Google, GitHub/Microsoft, IMDb/Amazon, TVmaze, TMDB, Open Library/Internet Archive, RAWG, CheapShark and Wikimedia), the United Kingdom (OpenStreetMap/Nominatim) and Switzerland (Nager.Date). Connections to search and catalogue providers are initiated when you use the feature; official channel reads on GitHub may be automatic on launch or resume and contain no record content. The developer does not receive or store those queries. Providers apply their own safeguards (for example standard contractual clauses, adequacy decisions or applicable privacy frameworks) and privacy policies.

If you configure your own HTTPS channel, channel requests go to the host you choose, which may be in any country.

### 5.4. External links

The app may open links to third-party websites (GitHub, maps, game catalogues, support email providers or the PolyForm licence text). You open those links yourself through the operating system and they are governed by each site's terms and policies; SGI does not send them additional data. SGI's external launcher only allows the `http`, `https` and `mailto` schemes; network requests made by the app itself always use HTTPS. The browser or app you choose may apply its own protections when opening an `http` link.

### 5.5. Support, email and shared diagnostics

The app's support actions (**Contact the developer** and the error report) only open a draft in your email app; SGI does not send anything by itself. If you choose to send it, the draft may include the public technical details shown in **Settings → About** (version, build number, package, platform and OS version, provenance commit and fingerprint) and, in the error report, the error description and sanitized stack trace kept in memory by the app. Your email provider transmits and stores the message until it reaches the support recipient, whose mailbox is hosted by Proton Mail (Proton AG, Switzerland; https://proton.me/legal/privacy); the developer uses it only to answer your query and keeps it for at most 12 months since the last contact, unless a legal obligation or ongoing claim requires otherwise (section 7). Do not include personal records, passwords, API keys or backups in the email unless they are necessary for the issue.

## 6. Legal bases

- **Local features:** performance of the feature you request (Art. 6(1)(b) GDPR) and your own use of the app. You provide and keep the content; the developer has no access to it.
- **Optional external services:** your consent when enabling and using each feature or the performance of the feature you request (Art. 6(1)(a) and 6(1)(b) GDPR).
- **Automatic official channel checks:** legitimate interest in keeping the app updated, reporting incidents and protecting security (Art. 6(1)(f) GDPR); these are reads of public files with no personal data from the user.
- **Support:** your consent when writing to me and legitimate interest in answering and resolving incidents (Art. 6(1)(a) and 6(1)(f) GDPR).
- **Security:** legitimate interest in protecting the app, preventing abuse and fixing vulnerabilities (Art. 6(1)(f) GDPR).

No special categories of data (health, finances) are processed on the developer's servers. If you choose to store such data in SGI, it remains encrypted on your device and under your control. No profiling or automated decision-making producing legal effects takes place.

## 7. Retention

- **Local data:** until you delete it in the app, erase your data or uninstall SGI.
- **Trash:** deleted items are kept for up to 30 days to allow recovery.
- **Internal backups:** up to seven encrypted copies on the device (256 MiB budget), at most one per day; they rotate automatically and you can delete them from Data management.
- **Last portable backup date and reminder:** kept in encrypted settings until you delete your data or reset settings; the local reminder depends on the operating system and can be disabled in Settings.
- **Imported files:** the chosen CSV/XLSX is processed in memory and is not kept in SGI's store; the picker's temporary copy belongs to the system or plugin.
- **Exports and portable backups:** stored wherever you decide to share or save them. Readable exports are unencrypted by design; SGI deletes its temporary copy on a best-effort basis (and cleans abandoned remnants on launch), not as secure erasure.
- **Channel cache and metadata:** kept encrypted in settings until replaced by a newer version or your data is erased.
- **Support email:** for as long as needed to answer the query and, at most, **12 months** since the last contact, unless a legal obligation or ongoing claim requires otherwise.
- **Security logs:** there is no central server keeping app logs. Local diagnostics stay in bounded memory; only debug builds or builds with the internal diagnostics define write a local rotated log, which is never published. A support email you send is kept for at most 12 months since the last contact, unless a legal obligation or ongoing claim requires otherwise.

## 8. Your rights

You may exercise the rights of access, rectification, erasure, restriction, portability and objection, and withdraw your consent without affecting the lawfulness of prior processing:

- **Access and portability:** use the app's exports (PDF, Markdown, JSON, XLSX and the readable ZIP in Data management) and portable backups.
- **Rectification:** edit records in the app.
- **Erasure:** delete data from **Settings → Data management** or uninstall the app.
- **Restriction or objection:** write to **sergiioar@protonmail.com**. Since data is on your device and not on the developer's servers, I may be unable to access it; I will explain how to exercise the right locally.

I will answer your request within one month, extendable as permitted by the GDPR. You may also lodge a complaint with the competent data protection supervisory authority in your place of residence (for example, the Spanish Data Protection Agency: https://www.aepd.es).

## 9. Security

- Authenticated **AES-256-GCM** encryption of persisted files, with a random 256-bit key in the operating system's secure store.
- On iOS, the key uses Keychain `unlocked_this_device` and does not sync between devices.
- Optional PIN and biometrics to lock the interface; the PIN does not derive the encryption key.
- Encrypted internal backups and a portable backup protected by a passphrase you choose (PBKDF2-HMAC-SHA256 with 600,000 iterations for new exports and AES-GCM; the passphrase cannot be recovered).
- Readable ZIP export under explicit confirmation warning that the file is unencrypted; CSV/XLSX import processed locally with size limits and saved atomically with rollback.
- All network requests started by the app itself use **HTTPS** with time and size limits; external links you choose to open in the browser may use `http` or `https` depending on the destination. Notifications and reminders are local. Android updates require HTTPS and a signed manifest, and compare the APK signing certificate with the official certificate pinned in the binary.
- There is no first-party server that could suffer a central breach. If a vulnerability affecting users is found, a security notice and an update will be published; if it involved personal data under the controller's control, notification to the supervisory authority and affected people will be considered in accordance with the GDPR.

No system is infallible: at-rest encryption does not protect against malware on an unlocked device, screenshots, or data you share with another app. Reminders and notifications depend on the operating system, battery and device settings, so they must not be used for critical or emergency matters.

## 10. Minors

SGI is not directed at children under 14 and does not knowingly collect data from minors. There are no accounts or social features. If a minor uses the app, they should do so under the supervision of a parent or guardian.

## 11. Important notice on health and finances

SGI is a personal organisation tool. **It does not replace medical, financial, legal or other professional advice.** It is not a medical device, does not diagnose, does not prescribe and does not execute financial transactions. Always verify information before making important decisions.

## 12. Changes to this policy

This policy may be updated if the app, its providers or applicable law change. The version and last-updated date appear at the top. Material changes will be announced in the repository, in the release notes and in the app before publishing the version that introduces them. The applicable version is the one bundled with the version of SGI you have installed.

**Version 2.2 changes (24-12-2026):** detailed clarifications on local diagnostics and the debug log, email support and technical data in the draft, redaction of paths/credentials/search terms, HTTPS for the app's own requests versus external links, and pinning of the official Android signing certificate. Purposes, legal bases, providers and the absence of automatic transmission of personal records are unchanged.

## 13. Contact

For any privacy or data protection question:

**Sergio Asensio Rodríguez** · **sergiioar@protonmail.com**

You can also open an issue at https://github.com/Sergiio12/SGI/issues without including personal data.