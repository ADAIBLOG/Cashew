import 'dart:async';
import 'package:budget/database/tables.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/pages/addEmailTemplate.dart';
import 'package:budget/pages/addTransactionPage.dart';
import 'package:budget/pages/editCategoriesPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openContainerNavigation.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/notificationsSettings.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:budget/widgets/statusBox.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:budget/functions.dart';

import 'addButton.dart';

Timer? _notificationHealthCheckTimer;
bool _listenerRepairInProgress = false;
DateTime? _lastListenerRepairPrompt;

const MethodChannel _notificationListenerNativeChannel =
    MethodChannel('com.budget.tracker_app/notification_listener');

Future<bool> forceRestartNotificationListenerService() async {
  try {
    return await _notificationListenerNativeChannel
            .invokeMethod<bool>('forceRestartNotificationListener') ??
        false;
  } catch (e) {
    return false;
  }
}

/// Read the native side's "real" state:
/// - granted: whether notification access is granted in system settings
/// - connected: whether NotificationListenerService is actually bound by the system right now
///
/// The two must be considered separately. The aggressive power saving/background cleanup of OEM ROMs may only unbind the service without revoking the permission,
/// so checking only granted gives the wrong conclusion that "everything is fine".
Future<Map<String, dynamic>> getNotificationListenerStatusNative() async {
  try {
    final Map<dynamic, dynamic>? status = await _notificationListenerNativeChannel
        .invokeMethod<Map<dynamic, dynamic>>('getNotificationListenerStatus');
    if (status == null) return <String, dynamic>{};
    return status.map<String, dynamic>(
      (dynamic key, dynamic value) => MapEntry(key.toString(), value),
    );
  } catch (e) {
    return <String, dynamic>{};
  }
}

Future<bool> isNotificationListenerConnectedNative() async {
  final Map<String, dynamic> status = await getNotificationListenerStatusNative();
  return status["connected"] == true;
}

Future<bool> requestNotificationListenerRebindNative() async {
  try {
    return await _notificationListenerNativeChannel
            .invokeMethod<bool>('requestNotificationListenerRebind') ??
        false;
  } catch (e) {
    return false;
  }
}

Future<bool> isNotificationAccessGrantedNative() async {
  try {
    return await _notificationListenerNativeChannel
            .invokeMethod<bool>('isNotificationAccessGranted') ??
        false;
  } catch (e) {
    return false;
  }
}

Future<void> openNotificationAccessSettingsNative() async {
  try {
    await _notificationListenerNativeChannel
        .invokeMethod('openNotificationAccessSettings');
  } catch (e) {}
}

Future<String?> getPendingNativeTransactionPayload() async {
  try {
    return await _notificationListenerNativeChannel
        .invokeMethod<String>('getPendingTransactionPayload');
  } catch (e) {
    return null;
  }
}

Future initNotificationScanning() async {
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return;
  if (appStateSettings["notificationScanning"] != true) {
    _stopHealthCheck();
    return;
  }

  await ensureNotificationListenerConnected();
  _startHealthCheck();
}

/// Ensure the notification listener service is really in the "connected" state, requesting a system rebind if necessary.
///
/// Core scenario fixed: HyperOS/MIUI aggressive power saving or background cleanup unbinds the listener service,
/// but "notification access" remains enabled. In that case `isNotificationAccessGrantedNative()`
/// still returns true, so the old code did nothing - restarting the app didn't help either; recovery only worked by turning notification access
/// off and on again in system settings (triggering a system rebind).
/// This now checks the real native connection state and calls the official system `requestRebind()` to recover.
Future<bool> ensureNotificationListenerConnected({bool prompt = true}) async {
  if (_listenerRepairInProgress) {
    return isNotificationListenerConnectedNative();
  }
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return false;
  if (appStateSettings["notificationScanning"] != true) return false;

  _listenerRepairInProgress = true;
  try {
    final Map<String, dynamic> status =
        await getNotificationListenerStatusNative();

    // Do not misjudge as "permission lost" and bother the user when the native channel is temporarily unavailable
    if (status.isEmpty) return false;

    if (status["granted"] != true) {
      // Rebinding is pointless when the system has revoked the permission; we can only guide the user to grant it again.
      // Keep the health check so the user needn't restart the app after re-granting in system settings.
      if (prompt) {
        await Future.delayed(const Duration(milliseconds: 500));
        _showListenerRepairHint();
      }
      return false;
    }

    if (status["connected"] == true) return true;

    // On cold start or just after returning from background, the system binding service has a delay; give it some time before judging
    await Future.delayed(const Duration(milliseconds: 800));
    if (await isNotificationListenerConnectedNative()) return true;

    // The service is really offline: request a system rebind. The interval must exceed the native request cooldown,
    // so the second request isn't dropped by local throttling.
    for (int attempt = 0; attempt < 2; attempt++) {
      if (attempt == 0) {
        await requestNotificationListenerRebindNative();
      } else {
        // If the normal rebind didn't succeed, do a full reconnect "unbind -> rebind" (API 34+)
        await forceRestartNotificationListenerService();
      }
      await Future.delayed(const Duration(seconds: 4));
      if (await isNotificationListenerConnectedNative()) return true;
    }

    // A few ROMs refuse rebinding (e.g. component disabled by the system); fall back to asking the user to fix it manually.
    if (prompt) _showListenerRepairHint();
    return false;
  } finally {
    _listenerRepairInProgress = false;
  }
}

/// Fallback hint after a failed rebind: tap to go straight to this app's "notification access" detail page.
/// Reuses existing translation keys to avoid adding translations in dozens of languages for one hint.
void _showListenerRepairHint() {
  final DateTime now = DateTime.now();
  if (_lastListenerRepairPrompt != null &&
      now.difference(_lastListenerRepairPrompt!) < const Duration(minutes: 10)) {
    return;
  }
  // GlobalSnackbar may not be mounted yet right after app launch; show the hint on the next check/return to foreground
  if (snackbarKey.currentState == null) return;
  _lastListenerRepairPrompt = now;
  openSnackbar(
    SnackbarMessage(
      title: "notification-transactions".tr(),
      description: "please-check-your-system-settings".tr(),
      icon: Icons.notifications_off_outlined,
      timeout: const Duration(seconds: 8),
      onTap: () => openNotificationAccessSettingsNative(),
    ),
  );
}

void _startHealthCheck() {
  _stopHealthCheck();
  if (appStateSettings["notificationScanning"] != true) return;

  _notificationHealthCheckTimer = Timer.periodic(
    const Duration(minutes: 5),
    (_) async {
      if (appStateSettings["notificationScanning"] != true ||
          getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) {
        _stopHealthCheck();
        return;
      }

      // When permission is revoked, do not auto-disable the switch (to avoid "auto transactions" silently failing),
      // but still try to restore the connection; hints are left to launch/foreground time to avoid repeated popups in the background.
      await ensureNotificationListenerConnected(prompt: false);
    },
  );
}

void _stopHealthCheck() {
  _notificationHealthCheckTimer?.cancel();
  _notificationHealthCheckTimer = null;
}

Future<bool> requestReadNotificationPermission() async {
  bool status = await isNotificationAccessGrantedNative();
  if (status != true) {
    // The user may be guided to the system settings page; re-validate via onResume / health check after returning
    await openNotificationAccessSettingsNative();
    status = await isNotificationAccessGrantedNative();
  }
  return status;
}

// Register native -> Dart method callback: payload after tapping a reminder
void _setupNativeChannelHandler() {
  _notificationListenerNativeChannel.setMethodCallHandler((call) async {
    if (call.method == "onTransactionPayload") {
      notificationPayload = call.arguments as String? ?? "";
      runNotificationPayLoadsNoContext();
    }
    return null;
  });
}

class InitializeNotificationService extends StatefulWidget {
  const InitializeNotificationService({required this.child, super.key});
  final Widget child;

  @override
  State<InitializeNotificationService> createState() =>
      _InitializeNotificationServiceState();
}

class _InitializeNotificationServiceState
    extends State<InitializeNotificationService> with WidgetsBindingObserver {
  AppLifecycleState? _lastState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupNativeChannelHandler();
    Future.delayed(Duration.zero, () async {
      initNotificationScanning();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_lastState == null) {
      _lastState = state;
    }

    if (state == AppLifecycleState.resumed &&
        (_lastState == AppLifecycleState.paused ||
            _lastState == AppLifecycleState.inactive)) {
      _onAppResumed();
    }

    _lastState = state;
  }

  Future<void> _onAppResumed() async {
    if (appStateSettings["notificationScanning"] != true) return;
    // On returning to foreground the system may have just unbound the service (power saving, background cleanup), or permission may have just been granted.
    // initNotificationScanning checks the real connection state and calls requestRebind if needed.
    await initNotificationScanning();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class AutoTransactionsPageEmail extends StatefulWidget {
  const AutoTransactionsPageEmail({Key? key}) : super(key: key);

  @override
  State<AutoTransactionsPageEmail> createState() =>
      _AutoTransactionsPageEmailState();
}

class _AutoTransactionsPageEmailState extends State<AutoTransactionsPageEmail> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return PageFramework(
      dragDownToDismiss: true,
      title: "auto-transactions-title".tr(),
      actions: [
        RefreshButton(
          timeout: Duration.zero,
          onTap: () async {
            loadingIndeterminateKey.currentState?.setVisibility(true);
            // Manually re-check whether the listener service is still connected; try requestRebind if offline
            final bool connected =
                await ensureNotificationListenerConnected(prompt: false);
            loadingIndeterminateKey.currentState?.setVisibility(false);
            if (!connected) _showListenerRepairHint();
          },
        ),
      ],
      listWidgets: [
        Padding(
          padding:
              const EdgeInsetsDirectional.only(bottom: 5, start: 20, end: 20),
          child: TextFont(
            text: "transactions-created-based-notifications".tr(),
            fontSize: 14,
            maxLines: 10,
          ),
        ),
        SettingsContainerSwitch(
          onSwitched: (value) async {
            if (value == true) {
              // Request permission first; update the setting only after it is granted
              bool status = await requestReadNotificationPermission();
              if (status == true) {
                await updateSettings("notificationScanning", true,
                    updateGlobalState: false);
                initNotificationScanning();
                return true;
              }
              // Permission not granted: return false so the switch stays in its original position,
              // to avoid "visually on but actually not saved" causing it to flip back off later
              return false;
            } else {
              await updateSettings("notificationScanning", false,
                  updateGlobalState: false);
              _stopHealthCheck();
              return true;
            }
          },
          title: "notification-transactions".tr(),
          description: "notification-transactions-description".tr(),
          initialValue: appStateSettings["notificationScanning"],
        ),
        StreamBuilder<List<ScannerTemplate>>(
          stream: database.watchAllScannerTemplates(),
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              if (snapshot.data!.length <= 0) {
                return Padding(
                  padding: const EdgeInsetsDirectional.all(5),
                  child: StatusBox(
                    title: "notification-configuration-missing".tr(),
                    description: "please-add-configuration".tr(),
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.warning_outlined
                        : Icons.warning_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                );
              }
              return Column(
                children: [
                  for (ScannerTemplate scannerTemplate in snapshot.data!)
                    ScannerTemplateEntry(
                      scannerTemplate: scannerTemplate,
                    )
                ],
              );
            } else {
              return Container();
            }
          },
        ),
        OpenContainerNavigation(
          openPage: AddEmailTemplate(),
          borderRadius: 15,
          button: (openContainer) {
            return Row(
              children: [
                Expanded(
                  child: AddButton(
                    margin: EdgeInsetsDirectional.only(
                      start: 15,
                      end: 15,
                      bottom: 9,
                      top: 4,
                    ),
                    onTap: openContainer,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class ScannerTemplateEntry extends StatelessWidget {
  const ScannerTemplateEntry({
    required this.scannerTemplate,
    super.key,
  });
  final ScannerTemplate scannerTemplate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 15, end: 15, bottom: 10),
      child: OpenContainerNavigation(
        openPage: AddEmailTemplate(
          scannerTemplate: scannerTemplate,
        ),
        borderRadius: 15,
        button: (openContainer) {
          return Tappable(
            borderRadius: 15,
            color: Theme.of(context).colorScheme.secondaryContainer,
            onTap: openContainer,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 7,
                end: 15,
                top: 5,
                bottom: 5,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      TextFont(
                        text: scannerTemplate.templateName,
                        fontWeight: FontWeight.bold,
                      ),
                    ],
                  ),
                  ButtonIcon(
                    onTap: () async {
                      DeletePopupAction? action = await openDeletePopup(
                        context,
                        title: "delete-template-question".tr(),
                        subtitle: scannerTemplate.templateName,
                      );
                      if (action == DeletePopupAction.Delete) {
                        await database.deleteScannerTemplate(
                            scannerTemplate.scannerTemplatePk);
                        popRoute(context);
                        openSnackbar(
                          SnackbarMessage(
                            title: "deleted-template".tr() + " " + scannerTemplate.templateName,
                            icon: Icons.delete,
                          ),
                        );
                      }
                    },
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.delete_outlined
                        : Icons.delete_rounded,
                  )
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
