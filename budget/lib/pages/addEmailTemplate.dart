import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/addCategoryPage.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/widgets/animatedExpanded.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:budget/widgets/saveBottomButton.dart';
import 'package:budget/widgets/selectChips.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textInput.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:provider/provider.dart';

class AddEmailTemplate extends StatefulWidget {
  AddEmailTemplate({
    Key? key,
    this.scannerTemplate,
  }) : super(key: key);
  //When a transaction is passed in, we are editing that transaction
  final ScannerTemplate? scannerTemplate;

  @override
  _AddEmailTemplateState createState() => _AddEmailTemplateState();
}

class _AddEmailTemplateState extends State<AddEmailTemplate> {
  bool? canAddTemplate;
  String? selectedWalletPk;
  String? selectedName;
  String? selectedSubject;
  TransactionCategory? selectedCategory;
  String? expandedMainCategoryFk;

  @override
  void initState() {
    super.initState();
    if (widget.scannerTemplate != null) {
      selectedWalletPk = widget.scannerTemplate!.walletFk == "-1"
          ? null
          : widget.scannerTemplate!.walletFk;
      selectedName = widget.scannerTemplate!.templateName;
      selectedSubject = widget.scannerTemplate!.contains;
      // Load the existing default category ("-1" means not set)
      if (widget.scannerTemplate!.defaultCategoryFk != "-1") {
        Future.delayed(Duration.zero, () async {
          TransactionCategory? getSelectedCategory = await database
              .getCategoryInstanceOrNull(
                  widget.scannerTemplate!.defaultCategoryFk);
          if (mounted) {
            setState(() {
              selectedCategory = getSelectedCategory;
              // If the default category is a subcategory, expand its parent main category
              if (getSelectedCategory?.mainCategoryPk != null) {
                expandedMainCategoryFk = getSelectedCategory!.mainCategoryPk;
              }
            });
          }
        });
      }
    }
    determineBottomButton();
  }

  @override
  void dispose() {
    super.dispose();
  }

  determineBottomButton() {
    bool canAdd = true;
    
    // Simplified validation: only the template name and subject text are required
    if (selectedName == null || selectedName!.trim() == "") {
      canAdd = false;
    }
    
    if (selectedSubject == null || selectedSubject!.trim() == "") {
      canAdd = false;
    }

    setState(() {
      canAddTemplate = canAdd;
    });
    return canAdd;
  }



  Future addTemplate() async {
    print("Added template");
    await database.createOrUpdateScannerTemplate(
      insert: widget.scannerTemplate == null,
      createTemplate(),
    );
    // Removed undefined method call
    popRoute(context);
  }

  ScannerTemplate createTemplate() {
    return ScannerTemplate(
      scannerTemplatePk: widget.scannerTemplate != null
          ? widget.scannerTemplate!.scannerTemplatePk
          : "-1",
      dateCreated: widget.scannerTemplate != null
          ? widget.scannerTemplate!.dateCreated
          : DateTime.now(),
      dateTimeModified: null,
      // Amount-related fields are set to "auto", meaning automatic recognition is used
      amountTransactionAfter: "auto",
      amountTransactionBefore: "auto",
      contains: selectedSubject ?? "",
      // Default category: "-1" when not selected (manual selection)
      defaultCategoryFk: selectedCategory?.categoryPk ?? "-1",
      templateName: selectedName ?? "",
      // Title-related parameters are set to empty strings
      titleTransactionAfter: "",
      titleTransactionBefore: "",
      walletFk: selectedWalletPk ?? "-1",
      ignore: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // Simplified back navigation without discard confirmation
          popRoute(context);
          return true;
      },
      child: PageFramework(
        staticOverlay: Align(
          alignment: AlignmentDirectional.bottomCenter,
          child: SaveBottomButton(
            label: widget.scannerTemplate == null
                ? "add-template".tr()
                : "save-changes".tr(),
            onTap: () {
              addTemplate();
            },
            disabled: !(canAddTemplate ?? false),
          ),
        ),
        resizeToAvoidBottomInset: true,
        dragDownToDismissEnabled: true,
        dragDownToDismiss: true,
        title:
            widget.scannerTemplate == null ? "add-template".tr() : "edit-template".tr(),
        onBackButton: () async {
          popRoute(context);
        },
        onDragDownToDismiss: () async {
          popRoute(context);
        },
        listWidgets: [
          Container(height: 10),
          // Template name input
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
            child: TextInput(
              autoFocus: kIsWeb,
              labelText: "name-placeholder".tr(),
              bubbly: false,
              initialValue: selectedName,
              onChanged: (text) {
                setState(() {
                  selectedName = text;
                });
                determineBottomButton();
              },
              padding: EdgeInsetsDirectional.only(start: 7, end: 7),
              fontSize: 30,
              fontWeight: FontWeight.bold,
              topContentPadding: 20,
            ),
          ),
          SizedBox(height: 20),
          
          // Subject text input - keywords used to identify the transaction
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
            child: TextInput(
              labelText: "template-subject-label".tr(),
              bubbly: false,
              initialValue: selectedSubject,
              onChanged: (text) {
                setState(() {
                  selectedSubject = text;
                });
                determineBottomButton();
              },
              padding: EdgeInsetsDirectional.only(start: 7, end: 7),
              fontSize: 18,

            ),
          ),
          SizedBox(height: 20),
          
          // Account selection
          SelectChips(
            wrapped: false,
            extraWidgetBeforeSticky: true,
            allowMultipleSelected: false,
            onLongPress: (TransactionWallet? wallet) {
              pushRoute(
                context,
                AddWalletPage(
                  wallet: wallet,
                  routesToPopAfterDelete: RoutesToPopAfterDelete.None,
                ),
              );
            },
            items: <TransactionWallet?>[
              null,
              ...Provider.of<AllWallets>(context).list
            ],
            getSelected: (TransactionWallet? wallet) {
              return selectedWalletPk == wallet?.walletPk;
            },
            onSelected: (TransactionWallet? wallet) {
              setState(() {
                selectedWalletPk = wallet?.walletPk;
              });
              determineBottomButton();
            },
            getCustomBorderColor: (TransactionWallet? item) {
              return dynamicPastel(
                context,
                lightenPastel(
                  HexColor(
                    item?.colour,
                    defaultColor: Theme.of(context).colorScheme.primary,
                  ),
                  amount: 0.3,
                ),
                amount: 0.4,
              );
            },
            getLabel: (TransactionWallet? wallet) {
              if (wallet == null) return "primary-default".tr();
              return getWalletStringName(
                  Provider.of<AllWallets>(context), wallet);
            },
            extraWidgetAfter: SelectChipsAddButtonExtraWidget(
              openPage: AddWalletPage(
                routesToPopAfterDelete: RoutesToPopAfterDelete.None,
              ),
            ),
          ),
          SizedBox(height: 20),

          // Default category selection (optional) - fallback category when recognition fails
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFont(
                  text: "default-category-optional".tr(),
                  textColor: getColor(context, "textLight"),
                  fontSize: 16,
                ),
                SizedBox(height: 2),
                TextFont(
                  text: "default-category-optional-description".tr(),
                  textColor: getColor(context, "textLight"),
                  fontSize: 11,
                  maxLines: 5,
                ),
                SizedBox(height: 8),
                StreamBuilder<List<TransactionCategory>>(
                  stream: database.watchAllCategories(),
                  builder: (context, snapshot) {
                    if (snapshot.hasData == false) return SizedBox.shrink();
                    List<TransactionCategory> mainCategories = snapshot.data!
                        .where((category) => category.mainCategoryPk == null)
                        .toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectChips<TransactionCategory?>(
                          wrapped: false,
                          extraWidgetBeforeSticky: true,
                          allowMultipleSelected: false,
                          items: [null, ...mainCategories],
                          getSelected: (TransactionCategory? category) {
                            if (category == null)
                              return selectedCategory == null;
                            return selectedCategory?.categoryPk ==
                                    category.categoryPk ||
                                selectedCategory?.mainCategoryPk ==
                                    category.categoryPk;
                          },
                          onSelected: (TransactionCategory? category) {
                            setState(() {
                              if (category == null) {
                                selectedCategory = null;
                                expandedMainCategoryFk = null;
                              } else {
                                // Tapping an already expanded main category collapses it
                                if (expandedMainCategoryFk ==
                                    category.categoryPk) {
                                  expandedMainCategoryFk = null;
                                } else {
                                  expandedMainCategoryFk =
                                      category.categoryPk;
                                }
                                selectedCategory = category;
                              }
                            });
                            determineBottomButton();
                          },
                          getLabel: (TransactionCategory? category) {
                            if (category == null)
                              return "manual-select-category".tr();
                            return category.name;
                          },
                          getCustomBorderColor: (TransactionCategory? item) {
                            return dynamicPastel(
                              context,
                              lightenPastel(
                                HexColor(
                                  item?.colour,
                                  defaultColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                                amount: 0.3,
                              ),
                              amount: 0.4,
                            );
                          },
                          extraWidgetAfter: SelectChipsAddButtonExtraWidget(
                            openPage: AddCategoryPage(
                              routesToPopAfterDelete:
                                  RoutesToPopAfterDelete.None,
                            ),
                          ),
                        ),
                        // After tapping a main category, show its subcategories below as chips for selection
                        if (expandedMainCategoryFk != null)
                          StreamBuilder<List<TransactionCategory>>(
                            stream: database.watchAllCategories(
                                mainCategoryPks: [expandedMainCategoryFk!]),
                            builder: (context, snapshot) {
                              if (snapshot.hasData == false ||
                                  snapshot.data!.isEmpty) {
                                return SizedBox.shrink();
                              }
                              return AnimatedExpanded(
                                expand: true,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                      top: 8),
                                  child: SelectChips<TransactionCategory>(
                                    wrapped: false,
                                    extraWidgetBeforeSticky: true,
                                    allowMultipleSelected: false,
                                    items: snapshot.data!,
                                    getSelected: (TransactionCategory category) {
                                      return selectedCategory?.categoryPk ==
                                          category.categoryPk;
                                    },
                                    onSelected:
                                        (TransactionCategory category) {
                                      setState(() {
                                        selectedCategory = category;
                                      });
                                      determineBottomButton();
                                    },
                                    getLabel: (TransactionCategory category) {
                                      return category.name;
                                    },
                                    getCustomBorderColor:
                                        (TransactionCategory item) {
                                      return dynamicPastel(
                                        context,
                                        lightenPastel(
                                          HexColor(
                                            item.colour,
                                            defaultColor: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                          amount: 0.3,
                                        ),
                                        amount: 0.4,
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: 20),
          
          // Description info
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFont(
                  text: "usage-instructions-title".tr(),
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                TextFont(text: "usage-instructions-1".tr(), fontSize: 14),
                TextFont(text: "usage-instructions-2".tr(), fontSize: 14),
                TextFont(text: "usage-instructions-3".tr(), fontSize: 14),
                TextFont(text: "usage-instructions-4".tr(), fontSize: 14),
              ],
            ),
          ),
          SizedBox(height: 70),
        ],
      ),
    );
  }
}

// Removed TemplateInfoBox class as it's no longer needed
