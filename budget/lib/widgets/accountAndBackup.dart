import 'package:budget/functions.dart';
import 'package:budget/widgets/exportCSV.dart';
import 'package:budget/widgets/exportDB.dart';
import 'package:budget/widgets/importDB.dart';
import 'package:budget/widgets/moreIcons.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

// Wrapper function for exporting to CSV
Future<void> exportToCSV(BuildContext context) async {
  final exportCSV = ExportCSV();
  await exportCSV.exportCSV(
    boxContext: context,
    dateTimeRange: null, // Export all time ranges
    selectedWalletPks: null, // Export all wallets
  );
}

class AccountAndBackup extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Keep local backup settings only
        SettingsContainerOutlined(
          title: "local-backup".tr(),
          icon: Icons.download,
          isExpanded: false,
          onTap: () async {
            await exportDB(boxContext: context);
          },
        ),
        SettingsContainerOutlined(
          title: "restore-from-backup".tr(),
          icon: Icons.upload,
          isExpanded: false,
          onTap: () async {
            await importDB(context);
          },
        ),
        SettingsContainerOutlined(
          title: "export-to-csv".tr(),
          icon: Icons.file_download,
          isExpanded: false,
          onTap: () async {
            await exportToCSV(context);
          },
        ),
      ],
    );
  }
}
