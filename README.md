<h1 align="center" style="font-size:28px; line-height:1"><b>Kashew</b></h1>

<div align="center">
  <img alt="Kashew icon" src="branding/icon.png" width="150px">
</div>

<br />

## Attribution

**Kashew** is a rebranded, modified fork of a chain of open-source projects:

1. [**Cashew**](https://github.com/jameskokoska/Cashew) by [James Kokoska](https://github.com/jameskokoska), the original project.
2. [**ADAIBLOG/Cashew**](https://github.com/ADAIBLOG/Cashew), a fork of the original that Kashew is directly based on.
3. **Kashew**, this project, which builds on the fork above.

All credit for the original app, its design and its core functionality belongs to James Kokoska and the Cashew contributors. Original copyrights remain with their respective authors.

## License

Copyright (C) 2026 midnightkoderr (Kashew modifications)  
Copyright (C) James Kokoska and the Cashew contributors (original work)

Kashew is licensed under the [GNU General Public License v3.0](LICENSE), the same license as upstream Cashew. You are free to use, modify and redistribute it under the terms of that license, including making source code available for any distributed modified versions and keeping the original copyright notices.

## AI Disclosure

This project's modifications, including the code changes, translations and documentation, were built and edited with the help of AI tools. The code may contain mistakes, and its readability may vary. Please review it yourself before relying on it, and always keep backups of your data.

## Main Changes

1. **Removed cloud services**: Google sign-in, Firebase sync/backup, Google Drive backup and every other feature that depends on third-party cloud services are disabled. Data is stored only on the local device, for privacy.
2. **Notification-based transaction detection**: Listens to and parses notifications from banks, payment apps and similar sources. It extracts the amount, transaction type and other key details to create transaction records quickly (requires notification access permission).
3. **New native Android widgets**: Current-month expenses, current-month income, current-day expenses and current-day income.
4. **Fixed language display bugs**: Resolved mixed-up or broken translations in some languages, so UI text is accurate and properly laid out.
5. **Simplified UI**: Removed non-essential auxiliary buttons and streamlined the layout to focus on core expense tracking.
6. **Changed category icon selection**: Category icons now match the transaction type (income or expense).

## Known Issues

1. Widget data only updates after Kashew is opened manually.
2. Notification-based transaction detection only takes effect after Kashew has been opened manually once.

There is currently no fix for these issues.

## Notes

1. AI was used to build and edit this project (see [AI Disclosure](#ai-disclosure)).
2. With cloud services disabled, data is stored only on the local device. Uninstalling the app or clearing app data will delete your records, so please keep your own local backups.
3. The only network feature in use is syncing exchange-rate data.
4. Notification detection relies on system notification permission. Some apps' notification formats may not be parsed correctly, so treat it as an assistive entry method only.
5. All modifications are released under GPL-3.0, as required by the original project's license.
