import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/transactionFilters.dart';
import 'package:budget/pages/transactionsSearchPage.dart';
import 'package:budget/pages/walletDetailsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/spendingSummaryHelper.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/categoryEntry.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/transactionEntry/incomeAmountArrow.dart';
import 'package:budget/widgets/util/keepAliveClientMixin.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:budget/widgets/periodCyclePicker.dart';
import 'package:budget/widgets/pieChart.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:expandable_page_view/expandable_page_view.dart';
import 'package:budget/widgets/pageIndicator.dart';

class HomePagePieChart extends StatefulWidget {
  const HomePagePieChart({super.key});

  @override
  State<HomePagePieChart> createState() => _HomePagePieChartState();
}

class _HomePagePieChartState extends State<HomePagePieChart>
    with SingleTickerProviderStateMixin {
  void openPieChartSettings() async {
    await openPieChartHomePageBottomSheetSettings(context);
    homePageStateKey.currentState?.refreshState();
  }

  bool showToday = true;

  @override
  Widget build(BuildContext context) {
    final PageController _pageController = PageController(
        initialPage: appStateSettings["pieChartTotal"] != "incoming" ? 0 : 1);
    TransactionCategory? selectedCategory;
    final bool showTodayActive =
        appStateSettings["showTodayPieChart"] == true && showToday;
    final bool showTodayPieChart = appStateSettings["showTodayPieChart"] == true;

    const double borderRadius = 15;
    return KeepAliveClientMixin(
      child: Padding(
        padding:
            const EdgeInsetsDirectional.only(bottom: 13, start: 13, end: 13),
        child: Container(
          decoration: BoxDecoration(
            boxShadow: boxShadowCheck(boxShadowGeneral(context)),
            borderRadius: BorderRadiusDirectional.circular(borderRadius),
          ),
          child: ClipRRect(
            borderRadius: BorderRadiusDirectional.circular(borderRadius),
            child: Tappable(
              borderRadius: borderRadius,
              onLongPress: openPieChartSettings,
              onTap: () {
                setState(() {
                  selectedCategory = null;
                });
              },
              color: getColor(context, "lightDarkAccentHeavyLight"),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showTodayPieChart)
                    TodayPeriodPieChartSelector(
                      showToday: showToday,
                      onChanged: (value) {
                        setState(() {
                          showToday = value;
                        });
                      },
                    ),
                  LayoutBuilder(builder: (context, constraints) {
                if (constraints.maxWidth < 320 * 2 + 50) {
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 25),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ExpandablePageView(
                          estimatedPageSize: 255,
                          onPageChanged: (value) {
                            updateSettings(
                              "pieChartTotal",
                              value == 0 ? "outgoing" : "incoming",
                              updateGlobalState: false,
                            );
                          },
                          animationDuration: Duration(milliseconds: 500),
                          animateFirstPage: true,
                          pageSnapping: true,
                          clipBehavior: Clip.none,
                          controller: _pageController,
                          children: [
                            PieChartHomeAndCategorySummary(
                                isIncome: false,
                                showToday: showTodayActive,
                                selectedCategory: selectedCategory),
                            PieChartHomeAndCategorySummary(
                                isIncome: true,
                                showToday: showTodayActive,
                                selectedCategory: selectedCategory)
                          ],
                        ),
                        PositionedDirectional(
                          start: 0,
                          end: 0,
                          bottom: -10,
                          child: PageIndicator(
                            controller: _pageController,
                            itemCount: 2,
                          ),
                        ),
                        PositionedDirectional(
                          top: 0,
                          end: 0,
                          child: IncomeOutcomeArrowPageIndicator(
                            controller: _pageController,
                            onTap: (isIncome) {
                              _pageController.animateToPage(
                                isIncome ? 0 : 1,
                                duration: Duration(milliseconds: 600),
                                curve: Curves.easeInOutCubicEmphasized,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return Padding(
                  padding: EdgeInsetsDirectional.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: PieChartHomeAndCategorySummary(
                          isIncome: false,
                          animatedSizeCategoryContainer: true,
                          showToday: showTodayActive,
                          selectedCategory: selectedCategory,
                        ),
                      ),
                      Expanded(
                        child: PieChartHomeAndCategorySummary(
                          isIncome: true,
                          animatedSizeCategoryContainer: true,
                          showToday: showTodayActive,
                          selectedCategory: selectedCategory,
                        ),
                      )
                    ],
                  ),
                );
              }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TodayPeriodPieChartSelector extends StatelessWidget {
  const TodayPeriodPieChartSelector({
    required this.showToday,
    required this.onChanged,
    this.cycleSettingsExtension = "PieChart",
    super.key,
  });
  final bool showToday;
  final Function(bool) onChanged;
  final String cycleSettingsExtension;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(13, 13, 13, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _selectorButton(
            context,
            label: "today".tr(),
            selected: showToday,
            onTap: () => onChanged(true),
          ),
          SizedBox(width: 8),
          _selectorButton(
            context,
            label: getLabelOfSelectedCustomPeriod(cycleSettingsExtension),
            selected: !showToday,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }

  Widget _selectorButton(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 160),
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(12),
        child: Tappable(
          onTap: onTap,
          color: Colors.transparent,
          child: OutlinedContainer(
            filled: selected,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 10, vertical: 6),
              child: Center(
                child: TextFont(
                  text: label,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IncomeOutcomeArrowPageIndicator extends StatelessWidget {
  final PageController controller;
  final Function(bool isIncome) onTap;

  IncomeOutcomeArrowPageIndicator({
    required this.controller,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        int currentPage =
            controller.page?.round().toInt() ?? controller.initialPage;
        bool isIncome = currentPage != 0;
        return Tappable(
          borderRadius: 100,
          onTap: () => onTap(isIncome),
          color: Colors.transparent,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(8.0),
            child: IncomeOutcomeArrow(
              iconSize: 30,
              width: 30,
              isIncome: isIncome,
              color: isIncome
                  ? getColor(context, "incomeAmount")
                  : getColor(context, "expenseAmount"),
            ),
          ),
        );
      },
    );
  }
}

class PieChartHomeAndCategorySummary extends StatefulWidget {
  const PieChartHomeAndCategorySummary(
      {required this.isIncome,
      this.animatedSizeCategoryContainer = false,
      this.showToday = false,
      this.selectedCategory,
      super.key});
  final bool isIncome;
  final bool animatedSizeCategoryContainer;
  final bool showToday;
  final TransactionCategory? selectedCategory;

  @override
  State<PieChartHomeAndCategorySummary> createState() =>
      _PieChartHomeAndCategorySummaryState();
}

class _PieChartHomeAndCategorySummaryState
    extends State<PieChartHomeAndCategorySummary> {
  GlobalKey<PieChartDisplayState> pieChartDisplayStateKey = GlobalKey();
  late TransactionCategory? selectedCategory = widget.selectedCategory;
  bool expandCategorySelection = false;
  bool showAllSubcategories = appStateSettings["showAllSubcategories"];

  // Cache the stream to avoid duplicate database subscriptions caused by full rebuilds triggered by settings toggles
  late final Stream<List<TransactionWallet>> _pinnedWalletsStream =
      database.getAllPinnedWallets(HomePageWidgetDisplay.PieChart).$1;
  Stream<List<CategoryWithTotal>>? _totalSpentStream;
  String? _totalSpentStreamKey;

  Stream<List<CategoryWithTotal>> _getTotalSpentStream(
      BuildContext context, List<String>? walletPks) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    String key = [
      walletPks?.join(",") ?? "all",
      widget.isIncome,
      widget.showToday,
      appStateSettings["pieChartAllWallets"],
      appStateSettings["pieChartIncomeAndExpenseOnly"],
      allWallets.hashCode,
    ].join("|");
    if (_totalSpentStream == null || _totalSpentStreamKey != key) {
      _totalSpentStreamKey = key;
      _totalSpentStream =
          database.watchTotalSpentInEachCategoryInTimeRangeFromCategories(
        allWallets: allWallets,
        start: DateTime.now(),
        end: DateTime.now(),
        categoryFks: null,
        categoryFksExclude: null,
        budgetTransactionFilters: null,
        memberTransactionFilters: null,
        allTime: widget.showToday ? false : true,
        walletPks: walletPks,
        isIncome: widget.isIncome,
        followCustomPeriodCycle: widget.showToday ? false : true,
        cycleSettingsExtension: "PieChart",
        countUnassignedTransactions: true,
        includeAllSubCategories: true,
        searchFilters: SearchFilters(expenseIncome: [
          if (appStateSettings["pieChartIncomeAndExpenseOnly"] == true)
            (widget.isIncome == true
                ? ExpenseIncome.income
                : ExpenseIncome.expense)
        ]),
      );
    }
    return _totalSpentStream!;
  }

  @override
  void didUpdateWidget(covariant oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedCategory != selectedCategory) {
      if (widget.selectedCategory == null) {
        clearCategorySelection();
      } else {
        setState(() {
          selectedCategory = widget.selectedCategory;
        });
      }
    }
  }

  clearCategorySelection() {
    pieChartDisplayStateKey.currentState?.setTouchedIndex(-1);
    setState(() {
      expandCategorySelection = false;
    });
  }

  void openPieChartSettings() async {
    await openPieChartHomePageBottomSheetSettings(context);
    homePageStateKey.currentState?.refreshState();
  }

  void toggleAllSubcategories() {
    setState(() {
      showAllSubcategories = !showAllSubcategories;
    });
    Future.delayed(Duration(milliseconds: 10), () {
      if (expandCategorySelection)
        pieChartDisplayStateKey.currentState
            ?.setTouchedCategoryPk(selectedCategory?.categoryPk);
    });

    updateSettings("showAllSubcategories", showAllSubcategories,
        updateGlobalState: false);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TransactionWallet>>(
      stream: _pinnedWalletsStream,
      builder: (context, snapshot) {
        if (snapshot.hasData ||
            appStateSettings["pieChartAllWallets"] == true) {
          List<String>? walletPks =
              (snapshot.data ?? []).map((item) => item.walletPk).toList();
          if (walletPks.length <= 0 ||
              appStateSettings["pieChartAllWallets"] == true) walletPks = null;
          return StreamBuilder<List<CategoryWithTotal>>(
            stream: _getTotalSpentStream(context, walletPks),
            builder: (context, snapshot) {
              if (snapshot.hasData) {
                TotalSpentCategoriesSummary s =
                    watchTotalSpentInTimeRangeHelper(
                  dataInput: snapshot.data ?? [],
                  showAllSubcategories: showAllSubcategories,
                  multiplyTotalBy: 1,
                  absoluteTotal: true,
                );

                List<Widget> categoryEntries = [];
                double totalSpentPercent = 45 / 360;

                void addCategoryEntry(CategoryWithTotal categoryWithTotal,
                    {required bool isSubcategorySelection}) {
                  final TransactionCategory category =
                      categoryWithTotal.category;
                  categoryEntries.add(
                    CategoryEntry(
                      percentageOffset: totalSpentPercent,
                      getPercentageAfterText: (double categorySpent) {
                        return "of-total".tr().toLowerCase();
                      },
                      useHorizontalPaddingConstrained: false,
                      expandSubcategories: isSubcategorySelection == false &&
                          (showAllSubcategories ||
                              category.categoryPk ==
                                  selectedCategory?.categoryPk ||
                              category.categoryPk ==
                                  selectedCategory?.mainCategoryPk),
                      subcategoriesWithTotalMap: isSubcategorySelection
                          ? null
                          : s.subCategorySpendingIndexedByMainCategoryPk,
                      todayPercent: 0,
                      overSpentColor: categoryWithTotal.total > 0
                          ? getColor(context, "incomeAmount")
                          : getColor(context, "expenseAmount"),
                      showIncomeExpenseIcons: true,
                      onLongPress: (TransactionCategory category,
                          CategoryBudgetLimit? categoryBudgetLimit) {
                        pushRoute(
                          context,
                          AddCategoryPage(
                            routesToPopAfterDelete:
                                RoutesToPopAfterDelete.One,
                            category: category,
                          ),
                        );
                      },
                      categoryBudgetLimit:
                          categoryWithTotal.categoryBudgetLimit,
                      category: category,
                      totalSpent: s.totalSpent,
                      transactionCount: categoryWithTotal.transactionCount,
                      categorySpent: categoryWithTotal.total,
                      onTap: (TransactionCategory tappedCategory, _) {
                        pushRoute(
                          context,
                          TransactionsSearchPage(
                            initialFilters: SearchFilters().copyWith(
                              dateTimeRange:
                                  widget.showToday
                                      ? DateTimeRange(
                                          start: DateTime.now().justDay(),
                                          end: DateTime.now()
                                              .justDay(dayOffset: 1)
                                              .subtract(
                                                  const Duration(
                                                      milliseconds: 1)),
                                        )
                                      : getDateTimeRangeForPassedSearchFilters(
                                          cycleSettingsExtension: "PieChart"),
                              categoryPks: [
                                tappedCategory.mainCategoryPk ??
                                    tappedCategory.categoryPk
                              ],
                              subcategoryPks:
                                  tappedCategory.mainCategoryPk != null
                                      ? [tappedCategory.categoryPk]
                                      : null,
                              positiveCashFlow: appStateSettings[
                                          "pieChartIncomeAndExpenseOnly"] ==
                                      true
                                  ? null
                                  : widget.isIncome,
                              expenseIncome: [
                                if (appStateSettings[
                                        "pieChartIncomeAndExpenseOnly"] ==
                                    true)
                                  (widget.isIncome == true
                                      ? ExpenseIncome.income
                                      : ExpenseIncome.expense)
                              ],
                            ),
                          ),
                        );
                      },
                      selected: false,
                      allSelected: true,
                    ),
                  );
                  if (s.totalSpent != 0)
                    totalSpentPercent +=
                        categoryWithTotal.total.abs() / s.totalSpent;
                }

                if (selectedCategory != null &&
                    selectedCategory!.mainCategoryPk != null) {
                  // A subcategory is selected: show that subcategory's own share and records directly
                  CategoryWithTotal? subcategoryWithTotal;
                  for (CategoryWithTotal categoryWithTotal in snapshot.data!) {
                    if (categoryWithTotal.category.categoryPk ==
                        selectedCategory!.categoryPk) {
                      subcategoryWithTotal = categoryWithTotal;
                      break;
                    }
                  }
                  if (subcategoryWithTotal != null) {
                    addCategoryEntry(subcategoryWithTotal,
                        isSubcategorySelection: true);
                  }
                } else {
                  // A main category is selected: show the main category and its subcategories
                  for (CategoryWithTotal categoryWithTotal in snapshot.data!) {
                    if (selectedCategory?.categoryPk ==
                        categoryWithTotal.category.categoryPk) {
                      addCategoryEntry(categoryWithTotal,
                          isSubcategorySelection: false);
                    }
                  }
                }

                return Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                              start: 10, end: 10, bottom: 15, top: 30),
                          child: LayoutBuilder(
                            builder: (_, boxConstraints) {
                              bool showTopCategoriesLegend =
                                  boxConstraints.maxWidth > 320 &&
                                      snapshot.data!.length > 0;
                              return Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (showTopCategoriesLegend)
                                    Flexible(
                                      flex: 1,
                                      child: Padding(
                                        padding: EdgeInsetsDirectional.only(
                                            start: 12),
                                        child: TopCategoriesSpentLegend(
                                          categoriesWithTotal: snapshot.data!
                                              .where((categoryWithTotal) =>
                                                  categoryWithTotal
                                                      .category.mainCategoryPk ==
                                                  null)
                                              .toList(),
                                        ),
                                      ),
                                    ),
                                  Flexible(
                                    flex: 2,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      alignment: AlignmentDirectional.center,
                                      children: [
                                        Padding(
                                          padding: EdgeInsetsDirectional.only(
                                              end: showTopCategoriesLegend
                                                  ? 20
                                                  : 0),
                                          child: PieChartWrapper(
                                            disableLarge: true,
                                            pieChartDisplayStateKey:
                                                pieChartDisplayStateKey,
                                            data: s
                                                .dataFilterUnassignedTransactions,
                                            totalSpent: s.totalSpent,
                                            setSelectedCategory:
                                                (categoryPk, category) {
                                              if (category == null) {
                                                clearCategorySelection();
                                              } else {
                                                setState(() {
                                                  selectedCategory = category;
                                                  expandCategorySelection =
                                                      true;
                                                });
                                              }
                                            },
                                            middleColor: getColor(context,
                                                "lightDarkAccentHeavyLight"),
                                          ),
                                        ),
                                        if (snapshot.data!.length <= 0)
                                          Padding(
                                            padding:
                                                const EdgeInsetsDirectional.all(
                                                    8.0),
                                            child: Column(
                                              children: [
                                                ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                      maxWidth: boxConstraints
                                                                      .maxWidth -
                                                                  50 <=
                                                              10
                                                          ? 10
                                                          : boxConstraints
                                                                  .maxWidth -
                                                              50),
                                                  child: TextFont(
                                                    text: widget.isIncome
                                                        ? appStateSettings[
                                                                    "pieChartIncomeAndExpenseOnly"] ==
                                                                true
                                                            ? "no-income-within-period"
                                                                .tr()
                                                            : "no-incoming-within-period"
                                                                .tr()
                                                        : appStateSettings[
                                                                    "pieChartIncomeAndExpenseOnly"] ==
                                                                true
                                                            ? "no-expense-within-period"
                                                                .tr()
                                                            : "no-outgoing-within-period"
                                                                .tr(),
                                                    textAlign: TextAlign.center,
                                                    maxLines: 20,
                                                    fontSize: 17,
                                                  ),
                                                ),
                                                SizedBox(height: 15),
                                                LowKeyButton(
                                                  onTap: openPieChartSettings,
                                                  text: "select-period"
                                                      .tr()
                                                      .capitalizeFirstofEach,
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        PositionedDirectional(
                          bottom: -2,
                          start: 0,
                          end: 0,
                          child: PieChartOptions(
                            isIncomeBudget: false,
                            hasSubCategories: s.hasSubCategories,
                            selectedCategory: expandCategorySelection
                                ? selectedCategory
                                : null,
                            onClearSelection: clearCategorySelection,
                            onEditSpendingGoals: null,
                            showAllSubcategories: true,
                            toggleAllSubCategories: toggleAllSubcategories,
                            useHorizontalPaddingConstrained: false,
                          ),
                        ),
                      ],
                    ),
                    widget.animatedSizeCategoryContainer
                        ? AnimatedSizeSwitcher(
                            child: expandCategorySelection == false
                                ? Container(key: ValueKey(1), height: 10)
                                : Column(
                                    children: categoryEntries,
                                    key: ValueKey(
                                        selectedCategory?.categoryPk ?? ""),
                                  ),
                          )
                        : AnimatedSwitcher(
                            duration: Duration(milliseconds: 300),
                            child: expandCategorySelection == false
                                ? Container(key: ValueKey(1), height: 10)
                                : Column(
                                    children: categoryEntries,
                                    key: ValueKey(
                                        selectedCategory?.categoryPk ?? ""),
                                  ),
                          ),
                  ],
                );
              }
              return SizedBox(height: 255);
            },
          );
        }
        return SizedBox(height: 255);
      },
    );
  }
}

class TopCategoriesSpentLegend extends StatelessWidget {
  const TopCategoriesSpentLegend(
      {required this.categoriesWithTotal, super.key});
  final List<CategoryWithTotal> categoriesWithTotal;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (CategoryWithTotal categoryWithTotal in categoriesWithTotal)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadiusDirectional.circular(100),
                    color: HexColor(categoryWithTotal.category.colour),
                  ),
                ),
                SizedBox(width: 5),
                Flexible(
                  child: TextFont(
                    text: categoryWithTotal.category.name,
                    fontSize: 15,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
