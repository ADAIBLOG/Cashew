import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class IncomeExpenseTabSelector extends StatefulWidget {
  final Function(bool isIncome) onTabChanged;
  final bool initialTabIsIncome;
  final Color? color;
  final Color? unselectedColor;
  final bool syncWithInitial;
  final String? incomeLabel;
  final String? expenseLabel;
  final Color? unselectedLabelColor;
  final bool showIcons;
  final TabController? tabController;
  final Widget? expenseCustomIcon;
  final Widget? incomeCustomIcon;
  final Widget Function(bool selectedIncome)? belowWidgetBuilder;
  final bool hasBorderRadius;
  final Color? incomeIconColor;
  final Color? expenseIconColor;
  // Optional third "Refund" tab. A refund is added to the account balance but is
  // not counted as income.
  final bool showRefundTab;
  final bool initialTabIsRefund;
  final Function()? onRefundTabSelected;

  IncomeExpenseTabSelector({
    super.key,
    required this.onTabChanged,
    required this.initialTabIsIncome,
    this.color,
    this.unselectedColor,
    this.syncWithInitial = false,
    this.incomeLabel,
    this.expenseLabel,
    this.unselectedLabelColor,
    this.showIcons = true,
    this.tabController,
    this.expenseCustomIcon,
    this.incomeCustomIcon,
    this.belowWidgetBuilder,
    this.hasBorderRadius = true,
    this.incomeIconColor,
    this.expenseIconColor,
    this.showRefundTab = false,
    this.initialTabIsRefund = false,
    this.onRefundTabSelected,
  });

  @override
  _IncomeExpenseTabSelectorState createState() =>
      _IncomeExpenseTabSelectorState();
}

class _IncomeExpenseTabSelectorState extends State<IncomeExpenseTabSelector>
    with SingleTickerProviderStateMixin {
  late TabController _incomeTabController;
  bool selectedIncome = false;
  bool selectedRefund = false;

  int get selectedIndex => selectedRefund ? 2 : (selectedIncome ? 1 : 0);

  @override
  void initState() {
    super.initState();
    selectedIncome = widget.initialTabIsIncome;
    selectedRefund = widget.showRefundTab && widget.initialTabIsRefund;
    _incomeTabController = (widget.showRefundTab ? null : widget.tabController) ??
        TabController(
          length: widget.showRefundTab ? 3 : 2,
          vsync: this,
          initialIndex: selectedIndex,
        );
    if (widget.tabController != null && widget.showRefundTab == false)
      _incomeTabController.addListener(onControllerTabSwitch);
  }

  @override
  void didUpdateWidget(covariant IncomeExpenseTabSelector oldWidget) {
    if (widget.syncWithInitial) {
      bool refund = widget.showRefundTab && widget.initialTabIsRefund;
      _incomeTabController
          .animateTo(refund ? 2 : (widget.initialTabIsIncome ? 1 : 0));
      setState(() {
        selectedIncome = widget.initialTabIsIncome;
        selectedRefund = refund;
      });
    }
    super.didUpdateWidget(oldWidget);
  }

  void onControllerTabSwitch() {
    setState(() {
      selectedIncome = _incomeTabController.index != 0;
    });
  }

  @override
  void dispose() {
    if (widget.tabController == null || widget.showRefundTab)
      _incomeTabController.dispose();
    if (widget.tabController != null && widget.showRefundTab == false)
      _incomeTabController.removeListener(onControllerTabSwitch);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget tabSelector = ClipRRect(
      borderRadius: widget.hasBorderRadius
          ? BorderRadiusDirectional.circular(
              getPlatform() == PlatformOS.isIOS ? 10 : 15)
          : BorderRadiusDirectional.zero,
      child: Material(
        color: widget.unselectedColor == null
            ? appStateSettings["materialYou"]
                ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
                : Theme.of(context).brightness == Brightness.dark
                    ? getColor(context, "lightDarkAccentHeavyLight")
                        .withOpacity(0.5)
                    : Colors.black.withOpacity(0.03)
            : widget.unselectedColor,
        child: TabBar(
          splashFactory:
              getPlatform() == PlatformOS.isIOS ? NoSplash.splashFactory : null,
          controller: _incomeTabController,
          dividerColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: widget.color != null
                ? widget.color
                : (appStateSettings["materialYou"]
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.25)
                    : Theme.of(context).brightness == Brightness.dark
                        ? getColor(context, "black").withOpacity(0.15)
                        : Theme.of(context).colorScheme.secondaryContainer),
          ),
          labelColor: getColor(context, "black"),
          unselectedLabelColor: widget.unselectedLabelColor ??
              getColor(context, "black").withOpacity(0.3),
          onTap: (value) {
            if (value == 2) {
              setState(() {
                selectedRefund = true;
                selectedIncome = true;
              });
              widget.onRefundTabSelected?.call();
              return;
            }
            widget.onTabChanged(value == 1);
            setState(() {
              selectedIncome = value == 1;
              selectedRefund = false;
            });
          },
          tabs: [
            Tab(
              child: ExpenseIncomeSelectorLabel(
                selectedIncome: selectedIncome,
                showIcons: widget.showIcons,
                label: widget.expenseLabel,
                isIncome: false,
                customIcon: widget.expenseCustomIcon,
                tabController:
                    widget.showRefundTab ? null : _incomeTabController,
                customColor: widget.expenseIconColor,
                isSelected: widget.showRefundTab ? selectedIndex == 0 : null,
              ),
            ),
            Tab(
              child: ExpenseIncomeSelectorLabel(
                selectedIncome: selectedIncome,
                showIcons: widget.showIcons,
                label: widget.incomeLabel,
                isIncome: true,
                customIcon: widget.incomeCustomIcon,
                tabController:
                    widget.showRefundTab ? null : _incomeTabController,
                customColor: widget.incomeIconColor,
                isSelected: widget.showRefundTab ? selectedIndex == 1 : null,
              ),
            ),
            if (widget.showRefundTab)
              Tab(
                child: ExpenseIncomeSelectorLabel(
                  selectedIncome: selectedIncome,
                  showIcons: false,
                  label: "refund".tr(),
                  isIncome: true,
                  customIcon: Icon(
                    appStateSettings["outlinedIcons"]
                        ? Icons.undo_outlined
                        : Icons.undo_rounded,
                    size: 19,
                    color: getColor(context, "incomeAmount"),
                  ),
                  isSelected: selectedIndex == 2,
                ),
              ),
          ],
        ),
      ),
    );
    if (widget.belowWidgetBuilder == null)
      return tabSelector;
    else
      return Column(
        children: [tabSelector, widget.belowWidgetBuilder!(selectedIncome)],
      );
  }
}

class ExpenseIncomeSelectorLabel extends StatelessWidget {
  const ExpenseIncomeSelectorLabel({
    required this.selectedIncome,
    required this.showIcons,
    required this.isIncome,
    this.label,
    this.customIcon,
    this.tabController,
    this.customColor,
    this.isSelected,
    super.key,
  });
  // When set, overrides the income/expense based selected state
  final bool? isSelected;
  final bool selectedIncome;
  final bool showIcons;
  final String? label;
  final bool isIncome;
  final Widget? customIcon;
  final TabController? tabController;
  final Color? customColor;

  bool get isSelectedTab =>
      isSelected ??
      ((isIncome && selectedIncome) ||
          (isIncome == false && selectedIncome == false));

  @override
  Widget build(BuildContext context) {
    Widget content = Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showIcons)
              AnimatedOpacity(
                duration: Duration(milliseconds: 300),
                opacity: isSelectedTab ? 1 : 0.5,
                child: IncomeOutcomeArrow(
                  width: 19,
                  isIncome: isIncome,
                  color: customColor ??
                      (isIncome
                          ? getColor(context, "incomeAmount")
                          : getColor(context, "expenseAmount")),
                ),
              ),
            if (customIcon != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 5),
                child: customIcon!,
              ),
            Flexible(
              child: AnimatedSizeSwitcher(
                child: TextFont(
                  key: ValueKey(label.toString()),
                  text: label ?? (isIncome ? "income".tr() : "expense".tr()),
                  maxLines: 2,
                  fontSize: 14.5,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return tabController == null
        ? AnimatedOpacity(
            duration: Duration(milliseconds: 300),
            opacity: isSelectedTab ? 1 : 0.5,
            child: content,
          )
        : AnimatedBuilder(
            animation: tabController!.animation!,
            builder: (BuildContext context, Widget? child) {
              double animationProgress = isIncome
                  ? 0.5 + tabController!.animation!.value * 0.5
                  : 0.5 + (1 - tabController!.animation!.value) * 0.5;
              return AnimatedOpacity(
                duration: Duration(milliseconds: 300),
                opacity: clampDouble(animationProgress, 0, 1),
                child: content,
              );
            },
          );
  }
}

class IncomeExpenseButtonSelector extends StatefulWidget {
  const IncomeExpenseButtonSelector(
      {required this.setSelectedIncome, this.initialSelectedIncome, super.key});
  final Function(bool?) setSelectedIncome;
  final bool? initialSelectedIncome;

  @override
  State<IncomeExpenseButtonSelector> createState() =>
      _IncomeExpenseButtonSelectorState();
}

class _IncomeExpenseButtonSelectorState
    extends State<IncomeExpenseButtonSelector> {
  bool? selectedIncome;

  @override
  void initState() {
    super.initState();
    selectedIncome = widget.initialSelectedIncome;
  }

  @override
  Widget build(BuildContext context) {
    double borderRadius = getPlatform() == PlatformOS.isIOS ? 10 : 15;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 18, end: 18, bottom: 13),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadiusDirectional.circular(borderRadius),
              child: Tappable(
                onTap: () {
                  if (selectedIncome == false) {
                    setState(() {
                      selectedIncome = null;
                    });
                  } else {
                    setState(() {
                      selectedIncome = false;
                    });
                  }
                  widget.setSelectedIncome(selectedIncome);
                },
                color: Colors.transparent,
                child: OutlinedContainer(
                  filled: selectedIncome == false,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(8.0),
                    child: ExpenseIncomeSelectorLabel(
                      selectedIncome: false,
                      showIcons: true,
                      isIncome: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: 13),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadiusDirectional.circular(borderRadius),
              child: Tappable(
                onTap: () {
                  if (selectedIncome == true) {
                    setState(() {
                      selectedIncome = null;
                    });
                  } else {
                    setState(() {
                      selectedIncome = true;
                    });
                  }
                  widget.setSelectedIncome(selectedIncome);
                },
                color: Colors.transparent,
                child: OutlinedContainer(
                  filled: selectedIncome == true,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(8.0),
                    child: ExpenseIncomeSelectorLabel(
                      selectedIncome: true,
                      showIcons: true,
                      isIncome: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
