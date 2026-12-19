import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/objectivesListPage.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:budget/widgets/util/infiniteRotationAnimation.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';

class TransactionEntryTag extends StatelessWidget {
  const TransactionEntryTag({
    required this.transaction,
    this.showObjectivePercentage = true,
    this.category,
    this.subCategory,
    this.budget,
    this.objective,
    this.objectiveLoan,
    this.showExcludedBudgetTag,
    this.showAccountTag = true,
    super.key,
  });
  final Transaction transaction;
  final bool showObjectivePercentage;
  final TransactionCategory? category;
  final TransactionCategory? subCategory;
  final Budget? budget;
  final Objective? objective;
  final Objective? objectiveLoan;
  final bool Function(Transaction transaction)? showExcludedBudgetTag;
  final bool showAccountTag;

  @override
  Widget build(BuildContext context) {
    bool showObjectivePercentageCheck = showObjectivePercentage;
    if (transaction.sharedReferenceBudgetPk != null ||
        transaction.subCategoryFk != null ||
        (objective != null && getIsDifferenceOnlyLoan(objective!)))
      showObjectivePercentageCheck = false;

    bool showExcludedBudgetTagCheck = false;
    if (transaction.budgetFksExclude != null && showExcludedBudgetTag != null) {
      showExcludedBudgetTagCheck = showExcludedBudgetTag!(transaction);
    }

    return Theme(
      data: Theme.of(context)
          .copyWith(colorScheme: getColorScheme(Theme.of(context).brightness)),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: 1.0),
        child: LayoutBuilder(builder: (context, constraints) {
          double maxWidth = constraints.maxWidth;
          List<bool> tagsToShow = [
            showAccountTag &&
                appStateSettings["showAccountLabelTagInTransactionEntry"] ==
                    true, //0
            // Show the subcategory tag when there is a subcategory; show the main category tag when there is no subcategory but there is a title
            transaction.subCategoryFk != null ||
                (transaction.subCategoryFk == null &&
                    transaction.name.toString().trim() != ""), //1
            transaction.sharedReferenceBudgetPk != null, //2
            transaction.objectiveLoanFk != null, //3
            transaction.objectiveFk != null, //4
            showExcludedBudgetTagCheck, //5
          ];
          int tagCount = tagsToShow.where((element) => element == true).length;
          List<Widget> tags = [
            // 0
            AccountLabelTag(transaction: transaction),
            // 1
            Builder(builder: (context) {
              if (subCategory != null) {
                return SubCategoryTag(category: subCategory!);
              } else if (transaction.subCategoryFk == null) {
                // Main category tag
                if (category != null) {
                  return SubCategoryTag(category: category!);
                }
                return StreamBuilder<TransactionCategory?>(
                  stream: database.getCategory(transaction.categoryFk).$1,
                  builder: (context, snapshot) {
                    if (snapshot.hasData) {
                      TransactionCategory? category = snapshot.data!;
                      return SubCategoryTag(category: category);
                    }
                    return SizedBox.shrink();
                  },
                );
              } else {
                return StreamBuilder<TransactionCategory?>(
                  stream: database.getCategory(transaction.subCategoryFk!).$1,
                  builder: (context, snapshot) {
                    if (snapshot.hasData) {
                      TransactionCategory? category = snapshot.data!;
                      return SubCategoryTag(category: category);
                    }
                    return SizedBox.shrink();
                  },
                );
              }
            }),
            // 2
            Builder(builder: (context) {
              if (budget != null) {
                return TransactionTag(
                  color: HexColor(budget?.colour,
                      defaultColor: Theme.of(context).colorScheme.primary),
                  name: budget?.name ?? "",
                );
              } else {
                return StreamBuilder<Budget>(
                  stream:
                      database.getBudget(transaction.sharedReferenceBudgetPk!),
                  builder: (context, snapshot) {
                    if (snapshot.hasData) {
                      Budget budget = snapshot.data!;
                      return TransactionTag(
                        color: HexColor(budget.colour,
                            defaultColor:
                                Theme.of(context).colorScheme.primary),
                        name: budget.name,
                      );
                    }
                    return Container();
                  },
                );
              }
            }),
            // 3
            Builder(builder: (context) {
              if (objectiveLoan != null) {
                return ObjectivePercentTag(
                  transaction: transaction,
                  objective: objectiveLoan!,
                  showObjectivePercentageCheck: showObjectivePercentageCheck,
                );
              }
              return StreamBuilder<Objective>(
                stream: database.getObjective(transaction.objectiveLoanFk!),
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    if (snapshot.data == null) return Container();
                    Objective objective = snapshot.data!;
                    return ObjectivePercentTag(
                      transaction: transaction,
                      objective: objective,
                      showObjectivePercentageCheck:
                          showObjectivePercentageCheck,
                    );
                  }
                  return Container();
                },
              );
            }),
            // 4
            Builder(builder: (context) {
              if (objective != null) {
                return ObjectivePercentTag(
                  transaction: transaction,
                  objective: objective!,
                  showObjectivePercentageCheck: showObjectivePercentageCheck,
                );
              }
              return StreamBuilder<Objective>(
                stream: database.getObjective(transaction.objectiveFk!),
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    Objective objective = snapshot.data!;
                    return ObjectivePercentTag(
                      transaction: transaction,
                      objective: objective,
                      showObjectivePercentageCheck:
                          showObjectivePercentageCheck,
                    );
                  }
                  return Container();
                },
              );
            }),
            // 5
            TransactionTag(
              color: Colors.grey,
              name: "excluded".tr(),
            ),
          ];
          // work in preogress...
          // if maxwidth > maxWidth/tagCount, wrap in flexible, otherwise dont
          return Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (int i = 0; i < tags.length; i++)
                    if (tagsToShow[i]) Flexible(child: tags[i])
                ],
              ),
              if (transaction.sharedKey != null ||
                  transaction.sharedStatus == SharedStatus.waiting)
                SharedBudgetLabel(transaction: transaction),
            ],
          );
        }),
      ),
    );
  }
}

class AccountLabelTag extends StatelessWidget {
  const AccountLabelTag({
    required this.transaction,
    super.key,
  });
  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    return TransactionTag(
      color: HexColor(
          Provider.of<AllWallets>(context)
              .indexedByPk[transaction.walletFk]
              ?.colour,
          defaultColor: Theme.of(context).colorScheme.primary),
      name: getWalletStringName(
          Provider.of<AllWallets>(context),
          Provider.of<AllWallets>(context).indexedByPk[transaction.walletFk]),
    );
  }
}

class WalletBalanceAfterTransactionTag extends StatelessWidget {
  const WalletBalanceAfterTransactionTag({
    required this.transaction,
    super.key,
  });
  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    // Same capsule style as the account tag; shows the account balance after the transaction on its own
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 3),
      child: Container(
        decoration: BoxDecoration(
          color: HexColor(
                  Provider.of<AllWallets>(context)
                      .indexedByPk[transaction.walletFk]
                      ?.colour,
                  defaultColor: Theme.of(context).colorScheme.primary)
              .withOpacity(0.25),
          borderRadius: BorderRadiusDirectional.circular(6),
        ),
        padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 4.5, vertical: 1.05),
        child: WalletBalanceAfterTransactionText(transaction: transaction),
      ),
    );
  }
}

class WalletBalanceAfterCreditDebtTag extends StatefulWidget {
  const WalletBalanceAfterCreditDebtTag({
    required this.transaction,
    required this.isCredit,
    super.key,
  });
  final Transaction transaction;
  final bool isCredit;

  @override
  State<WalletBalanceAfterCreditDebtTag> createState() =>
      _WalletBalanceAfterCreditDebtTagState();
}

class _WalletBalanceAfterCreditDebtTagState
    extends State<WalletBalanceAfterCreditDebtTag> {
  // Current total account balance (unsettled loans included)
  late Stream<double?> _totalBalanceStream = database
      .watchTotalOfWalletNoConversion(widget.transaction.walletFk);

  @override
  void didUpdateWidget(covariant WalletBalanceAfterCreditDebtTag oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transaction.transactionPk !=
            widget.transaction.transactionPk ||
        oldWidget.transaction.walletFk != widget.transaction.walletFk) {
      _totalBalanceStream = database
          .watchTotalOfWalletNoConversion(widget.transaction.walletFk);
    }
  }

  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    TransactionWallet? wallet =
        allWallets.indexedByPk[widget.transaction.walletFk];
    return StreamBuilder<double?>(
      stream: _totalBalanceStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        double totalBalance = snapshot.data ?? 0;
        // Lent (credit): amount is negative, balance increases once repaid -> total - amount;
        // Borrowed (debt): amount is positive, balance decreases once repaid -> total - amount.
        // In both cases the "account balance after settlement" equals current total - this amount.
        double balanceAfter = totalBalance - widget.transaction.amount;
        String moneyText = convertToMoney(
          allWallets,
          balanceAfter,
          currencyKey: wallet?.currency,
          decimals: wallet?.decimals,
        );
        return Padding(
          padding: const EdgeInsetsDirectional.only(start: 3),
          child: Container(
            decoration: BoxDecoration(
              color: HexColor(
                      Provider.of<AllWallets>(context)
                          .indexedByPk[widget.transaction.walletFk]
                          ?.colour,
                      defaultColor: Theme.of(context).colorScheme.primary)
                  .withOpacity(0.25),
              borderRadius: BorderRadiusDirectional.circular(6),
            ),
            padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 4.5, vertical: 1.05),
            child: TextFont(
              text: (widget.isCredit
                      ? "balance-after-collected"
                      : "balance-after-repaid")
                  .tr()
                  .replaceAll("{}", moneyText),
              fontSize: 11,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              textColor: getColor(context, "black").withOpacity(0.7),
            ),
          ),
        );
      },
    );
  }
}

class SubCategoryTag extends StatelessWidget {
  const SubCategoryTag({required this.category, super.key});
  final TransactionCategory category;

  @override
  Widget build(BuildContext context) {
    return TransactionTag(
      color: HexColor(category.colour,
          defaultColor: Theme.of(context).colorScheme.primary),
      name: (category.emojiIconName != null
              ? ((category.emojiIconName ?? "") + " ")
              : "") +
          category.name,
      leading: category.emojiIconName != null
          ? null
          : Padding(
              padding: const EdgeInsetsDirectional.only(end: 3),
              child: CategoryIcon(
                categoryPk: "-1",
                category: category,
                size: 14,
                sizePadding: 1,
                noBackground: true,
                canEditByLongPress: false,
                margin: EdgeInsetsDirectional.zero,
              ),
            ),
    );
  }
}

class ObjectivePercentTag extends StatelessWidget {
  const ObjectivePercentTag(
      {required this.transaction,
      required this.objective,
      required this.showObjectivePercentageCheck,
      super.key});
  final Transaction transaction;
  final Objective objective;
  final bool showObjectivePercentageCheck;
  @override
  Widget build(BuildContext context) {
    if (getIsDifferenceOnlyLoan(objective)) {
      return TransactionTag(
        color: HexColor(objective.colour,
            defaultColor: Theme.of(context).colorScheme.primary),
        name: objective.name,
      );
    }
    return WatchTotalAndAmountOfObjective(
      objective: objective,
      builder: (objectiveAmount, totalAmount, percentageTowardsGoal) {
        return TransactionTag(
          color: HexColor(objective.colour,
              defaultColor: Theme.of(context).colorScheme.primary),
          name: objective.name +
              ": " +
              convertToPercent(percentageTowardsGoal * 100,
                  numberDecimals: 0, useLessThanZero: true),
          progress: percentageTowardsGoal,
        );
      },
    );
  }
}

class TransactionTag extends StatelessWidget {
  final Color color;
  final String name;
  final EdgeInsetsDirectional margin;
  final EdgeInsetsDirectional padding;
  final Widget? leading;
  final double? progress;

  TransactionTag({
    required this.color,
    required this.name,
    this.margin = const EdgeInsetsDirectional.only(start: 3),
    this.padding =
        const EdgeInsetsDirectional.symmetric(horizontal: 4.5, vertical: 1.05),
    this.leading,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    Widget tagWidget = Container(
      decoration: BoxDecoration(
        color: color.withOpacity(progress != null ? 0.15 : 0.25),
        borderRadius: BorderRadiusDirectional.circular(6),
      ),
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading ?? SizedBox.shrink(),
          Flexible(
            child: TextFont(
              text: name,
              fontSize: 11.5,
              textColor: getColor(context, "black").withOpacity(0.7),
              maxLines:
                  appStateSettings["fadeTransactionNameOverflows"] == false
                      ? null
                      : 1,
              overflow:
                  appStateSettings["fadeTransactionNameOverflows"] == false
                      ? null
                      : TextOverflow.fade,
              softWrap:
                  appStateSettings["fadeTransactionNameOverflows"] == false
                      ? null
                      : false,
            ),
          ),
        ],
      ),
    );
    if (progress != null)
      return LayoutBuilder(builder: (context, constraints) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 3),
            child: ClipRRect(
              borderRadius: BorderRadiusDirectional.circular(6),
              child: Stack(
                children: [
                  tagWidget,
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    start: 0,
                    end: 0,
                    child: Stack(
                      children: [
                        FractionallySizedBox(
                          widthFactor: progress?.clamp(0, 1),
                          heightFactor: 1,
                          child: Container(
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.2),
                              borderRadius: BorderRadiusDirectional.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
        );
      });
    return Padding(padding: margin, child: tagWidget);
  }
}

class SharedBudgetLabel extends StatelessWidget {
  const SharedBudgetLabel({required this.transaction, super.key});
  final Transaction transaction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 1.0),
      child: Row(
        children: [
          transaction.sharedStatus == SharedStatus.waiting
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(top: 2.0),
                  child: InfiniteRotationAnimation(
                    duration: Duration(milliseconds: 5000),
                    child: Icon(
                      transaction.sharedStatus == SharedStatus.waiting
                          ? appStateSettings["outlinedIcons"]
                              ? Icons.sync_outlined
                              : Icons.sync_rounded
                          : transaction.transactionOwnerEmail !=
                                  appStateSettings["currentUserEmail"]
                              ? appStateSettings["outlinedIcons"]
                                  ? Icons.arrow_circle_down_outlined
                                  : Icons.arrow_circle_down_rounded
                              : appStateSettings["outlinedIcons"]
                                  ? Icons.arrow_circle_up_outlined
                                  : Icons.arrow_circle_up_rounded,
                      size: 14,
                      color: getColor(context, "black").withOpacity(0.7),
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsetsDirectional.only(top: 2),
                  child: Icon(
                    transaction.transactionOwnerEmail !=
                            appStateSettings["currentUserEmail"]
                        ? appStateSettings["outlinedIcons"]
                            ? Icons.arrow_circle_down_outlined
                            : Icons.arrow_circle_down_rounded
                        : appStateSettings["outlinedIcons"]
                            ? Icons.arrow_circle_up_outlined
                            : Icons.arrow_circle_up_rounded,
                    size: 14,
                    color: getColor(context, "black").withOpacity(0.7),
                  ),
                ),
          SizedBox(width: 2),
          Expanded(
            child: Row(
              children: [
                transaction.sharedReferenceBudgetPk == null
                    ? SizedBox.shrink()
                    : Expanded(
                        child: StreamBuilder<Budget>(
                          stream: database
                              .getBudget(transaction.sharedReferenceBudgetPk!),
                          builder: (context, snapshot) {
                            if (snapshot.hasData) {
                              return TextFont(
                                overflow: TextOverflow.ellipsis,
                                text: (transaction.transactionOwnerEmail
                                                .toString() ==
                                            appStateSettings["currentUserEmail"]
                                        ? getMemberNickname(appStateSettings[
                                            "currentUserEmail"])
                                        : transaction.sharedStatus ==
                                                    SharedStatus.waiting &&
                                                (transaction.transactionOwnerEmail ==
                                                        appStateSettings[
                                                            "currentUserEmail"] ||
                                                    transaction
                                                            .transactionOwnerEmail ==
                                                        null)
                                            ? getMemberNickname(
                                                appStateSettings[
                                                    "currentUserEmail"])
                                            : getMemberNickname(transaction
                                                .transactionOwnerEmail
                                                .toString())) +
                                    " for " +
                                    snapshot.data!.name,
                                fontSize: 12.5,
                                textColor:
                                    getColor(context, "black").withOpacity(0.7),
                              );
                            }
                            return Container();
                          },
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WalletBalanceAfterTransactionText extends StatefulWidget {
  const WalletBalanceAfterTransactionText({
    required this.transaction,
    this.fontSize = 11,
    super.key,
  });
  final Transaction transaction;
  final double fontSize;

  @override
  State<WalletBalanceAfterTransactionText> createState() =>
      _WalletBalanceAfterTransactionTextState();
}

class _WalletBalanceAfterTransactionTextState
    extends State<WalletBalanceAfterTransactionText> {
  // Current total account balance (including balance corrections)
  late Stream<double?> _totalBalanceStream = database
      .watchTotalOfWalletNoConversion(widget.transaction.walletFk);
  // Net transaction amount after this transaction
  late Stream<double?> _transactionsAfterStream = database
      .watchTotalOfWalletNoConversion(
    widget.transaction.walletFk,
    startDate: widget.transaction.dateCreated,
  );

  @override
  void didUpdateWidget(covariant WalletBalanceAfterTransactionText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transaction.transactionPk !=
            widget.transaction.transactionPk ||
        oldWidget.transaction.walletFk != widget.transaction.walletFk ||
        oldWidget.transaction.dateCreated != widget.transaction.dateCreated) {
      _totalBalanceStream = database
          .watchTotalOfWalletNoConversion(widget.transaction.walletFk);
      _transactionsAfterStream = database.watchTotalOfWalletNoConversion(
        widget.transaction.walletFk,
        startDate: widget.transaction.dateCreated,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AllWallets allWallets = Provider.of<AllWallets>(context);
    TransactionWallet? wallet =
        allWallets.indexedByPk[widget.transaction.walletFk];
    return StreamBuilder<double?>(
      stream: _totalBalanceStream,
      builder: (context, snapshotTotal) {
        return StreamBuilder<double?>(
          stream: _transactionsAfterStream,
          builder: (context, snapshotAfter) {
            // Wait for the first data to arrive to avoid initial layout jumping
            if (snapshotTotal.connectionState == ConnectionState.waiting ||
                snapshotAfter.connectionState == ConnectionState.waiting) {
              return const SizedBox.shrink();
            }
            // Note: when the query has no results the stream emits null (meaning amount 0),
            // so hasData cannot be used for the check, otherwise the latest transaction (with no later transactions) would never show its balance
            double totalBalance = snapshotTotal.data ?? 0;
            double transactionsAfter = snapshotAfter.data ?? 0;
            // Remaining account balance after this transaction
            double remainingBalance = totalBalance - transactionsAfter;
            String moneyText = convertToMoney(
              allWallets,
              remainingBalance,
              currencyKey: wallet?.currency,
              decimals: wallet?.decimals,
            );
            return TextFont(
              text: moneyText,
              fontSize: widget.fontSize,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              textColor: getColor(context, "black").withOpacity(0.7),
            );
          },
        );
      },
    );
  }
}
