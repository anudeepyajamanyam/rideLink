import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../domain/models/expense.dart';
import '../../../../domain/models/rider.dart';
import '../../../core/motion_widgets.dart';
import '../../../core/theme.dart';
import '../view_models/expenses_view_model.dart';

class ExpensesView extends StatelessWidget {
  const ExpensesView({super.key, required this.viewModel});

  final ExpensesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(symbol: '₹', decimalDigits: 0);

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final balances = viewModel.netBalances;
        final transfers = viewModel.simplifiedTransfers;
        final myBalance = balances[viewModel.currentUserId] ?? 0.0;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Ride expenses',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: AlongsideTheme.textPrimary,
                          ),
                        ),
                        TactileScale(
                          onTap: () => _showAddExpenseSheet(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AlongsideTheme.accentAmber,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: const Text(
                              '+ Add',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Hero Summary Card
                SliverToBoxAdapter(
                  child: SmoothReveal(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.cardDark,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: AlongsideTheme.softShadow,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'TOTAL SPEND',
                                    style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 0.9,
                                      fontWeight: FontWeight.w700,
                                      color: AlongsideTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    currency.format(viewModel.totalGroupSpend),
                                    style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.8,
                                      color: AlongsideTheme.textPrimary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'YOUR BALANCE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 0.9,
                                      fontWeight: FontWeight.w700,
                                      color: AlongsideTheme.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    myBalance >= 0
                                        ? '+${currency.format(myBalance)}'
                                        : '-${currency.format(myBalance.abs())}',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.8,
                                      color: myBalance >= 0
                                          ? AlongsideTheme.accentGreen
                                          : AlongsideTheme.accentAmber,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Settle Up Section
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 22, 20, 10),
                    child: Text(
                      'SETTLE UP',
                      style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                        color: AlongsideTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (transfers.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AlongsideTheme.cardDark,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AlongsideTheme.softShadow,
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.check_circle_rounded,
                                color: AlongsideTheme.accentGreen, size: 20),
                            SizedBox(width: 10),
                            Text(
                              'Everyone is settled up',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.separated(
                      itemCount: transfers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final t = transfers[idx];
                        final fromName =
                            viewModel.riderName(t.fromUid).split(' ').first;
                        final toName = t.toUid == viewModel.currentUserId
                            ? 'you'
                            : viewModel.riderName(t.toUid).split(' ').first;
                        final involvesYou = t.toUid == viewModel.currentUserId ||
                            t.fromUid == viewModel.currentUserId;
                        final avatarColor =
                            AlongsideTheme.avatarColorFor(fromName);

                        return SmoothReveal(
                          delay: Duration(milliseconds: idx * 45),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AlongsideTheme.cardDark,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: AlongsideTheme.softShadow,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: avatarColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    fromName.trim().isNotEmpty
                                        ? fromName.trim().characters.first.toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$fromName owes $toName',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        currency.format(t.amount),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AlongsideTheme.accentAmber,
                                          fontFeatures: [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TactileScale(
                                  onTap: () async {
                                    if (involvesYou) {
                                      try {
                                        await viewModel.settleTransfer(t);
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Could not settle: $e')),
                                          );
                                        }
                                      }
                                    } else {
                                      final formatted =
                                          NumberFormat.currency(symbol: '₹', decimalDigits: 2)
                                              .format(t.amount);
                                      try {
                                        await Share.share(
                                          'Friendly reminder from Alongside: $fromName owes $toName $formatted.',
                                        );
                                      } catch (_) {}
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Reminder ready for $fromName ($formatted).'),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: involvesYou
                                          ? AlongsideTheme.accentAmber
                                          : AlongsideTheme.cardDark,
                                      borderRadius: BorderRadius.circular(22),
                                      border: involvesYou
                                          ? null
                                          : Border.all(
                                              color: const Color(0xFFDDD8CD),
                                            ),
                                    ),
                                    child: Text(
                                      involvesYou ? 'Settle' : 'Remind',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: involvesYou
                                            ? Colors.white
                                            : AlongsideTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Activity Section (Single Grouped White Card with hairlines)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 22, 20, 10),
                    child: Text(
                      'ACTIVITY',
                      style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                        color: AlongsideTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 112),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AlongsideTheme.cardDark,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: AlongsideTheme.softShadow,
                      ),
                      child: Column(
                        children: List.generate(
                          viewModel.expenses.length,
                          (idx) {
                            final exp = viewModel.expenses[idx];
                            final payer = viewModel
                                .riderName(exp.paidBy)
                                .split(' ')
                                .first;
                            return Column(
                              children: [
                                if (idx > 0)
                                  const Divider(
                                    indent: 18,
                                    endIndent: 18,
                                    color: AlongsideTheme.hairline,
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 15,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              exp.title,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14.5,
                                                color:
                                                    AlongsideTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              exp.isSettlement
                                                  ? 'Settlement recorded'
                                                  : 'Paid by $payer · split ${exp.splitAmong.length}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: AlongsideTheme
                                                    .textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        currency.format(exp.amount),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                          color: AlongsideTheme.textPrimary,
                                          fontFeatures: [
                                            FontFeature.tabularFigures()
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
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddExpenseSheet(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final members = viewModel.members.isNotEmpty
        ? viewModel.members
        : [
            Rider(
              uid: viewModel.currentUserId,
              displayName: 'You',
              bikeName: '',
              intercomBrand: '',
              lat: 0,
              lng: 0,
              isCurrentUser: true,
            ),
          ];

    var selectedCategory = ExpenseCategory.fuel;
    var paidBy = viewModel.currentUserId;
    final splitWith = members.map((m) => m.uid).toSet();
    String? errorText;

    try {
      await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AlongsideTheme.cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5CFC4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Add expense',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'What was it for? (e.g. Fuel, Chai, Toll)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ExpenseCategory>(
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: ExpenseCategory.values
                      .where((c) => c != ExpenseCategory.settlement)
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedCategory = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: paidBy,
                  decoration: const InputDecoration(labelText: 'Paid By'),
                  items: members
                      .map(
                        (m) => DropdownMenuItem(
                          value: m.uid,
                          child: Text(m.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setModalState(() => paidBy = val);
                  },
                ),
                const SizedBox(height: 12),
                const Text(
                  'Split equally',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AlongsideTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: members.map((m) {
                    final selected = splitWith.contains(m.uid);
                    return FilterChip(
                      label: Text(m.displayName),
                      selected: selected,
                      selectedColor: AlongsideTheme.accentSoft,
                      checkmarkColor: AlongsideTheme.accentAmber,
                      onSelected: (checked) {
                        setModalState(() {
                          if (checked) {
                            splitWith.add(m.uid);
                          } else if (splitWith.length > 1) {
                            splitWith.remove(m.uid);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    onPressed: () async {
                      final amount = double.tryParse(amountCtrl.text.trim());
                      final title = titleCtrl.text.trim();
                      if (title.isEmpty) {
                        setModalState(() => errorText = 'Enter a description.');
                        return;
                      }
                      if (amount == null || !amount.isFinite || amount <= 0) {
                        setModalState(() => errorText = 'Enter a valid positive amount.');
                        return;
                      }
                      if (viewModel.group == null) {
                        setModalState(() => errorText = 'Create or join a trip room first.');
                        return;
                      }
                      try {
                        await viewModel.addExpense(
                          title: title,
                          category: selectedCategory,
                          amount: amount,
                          paidBy: paidBy,
                          splitAmong: splitWith.toSet().toList(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setModalState(() => errorText = 'Could not save expense: $e');
                      }
                    },
                    child: const Text('Save expense'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    } finally {
      titleCtrl.dispose();
      amountCtrl.dispose();
    }
  }
}
