
import 'package:flutter/material.dart';
import 'package:shop/Screens/BankOnlines.dart';
import 'package:shop/Screens/DuePayment.dart';
import 'package:shop/Screens/GeneraLedger.dart';
import 'package:shop/Screens/GudBill.dart';
import 'package:shop/Screens/RecentRecord.dart';
import 'package:shop/Screens/TodayCB.dart';
import 'package:shop/Screens/khata.dart';
import 'package:shop/Services/Methods.dart';
import 'package:shop/Widgets/BankBalanceWidget.dart';
import 'package:shop/Widgets/Button.dart';

class OptionsScreen extends StatefulWidget {
  const OptionsScreen({super.key});

  @override
  State<OptionsScreen> createState() => _OptionsScreenState();
}

class _OptionsScreenState extends State<OptionsScreen> {
  final Methods methods = Methods();

  late Map<String, double> accountBalances =
      methods.getInitialAccountBalances();

  final List<Map<String, dynamic>> options = [];

  @override
  void initState() {
    super.initState();
    fetchBalances();
  }

  Future<void> fetchBalances() async {
    final balances = await methods.fetchBalances(accountBalances.keys.toSet());

    if (!mounted) return;

    setState(() => accountBalances = balances);
  }

  void navigate(Widget screen) {
    methods.navigateTo(context, screen);
  }


Widget buildButtons(List<(String, Widget)> screens, int columns) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final buttonWidth =
          (constraints.maxWidth - (columns - 1) * 10) / columns;

      return Wrap(
        spacing: 5,
        runSpacing: 5,
        children: screens.map((item) {
          return SizedBox(
            width: buttonWidth,
            height: 60,
            child: Button_Widget(
              context,
              item.$1,
              Colors.black,
              () => navigate(item.$2),
            ),
          );
        }).toList(),
      );
    },
  );
}


@override
Widget build(BuildContext context) {
  final screens = <(String, Widget)>[
    ('Today Cash Book', const Todaycb()),
    ('General Ledger', const DailyCashBook()),
    ('Gud Bill', const GudBillScreen()),
    ('Recent Shipped', const RecentRecordScreen()),
    ('Khata Accounts', const KhataScreen()),
    ('Due Payment', const DuePaymentScreen()),
    ('Bank Onlines', const BankOnlines()),
  ];

  return Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isLandscape = constraints.maxWidth >= 700;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                if (isLandscape)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 1,
                        child: methods.showSlogan(context),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        flex: 2,
                        child: buildButtons(screens, 2),
                      ),
                    ],
                  )
                else ...[
                  methods.showSlogan(context),
                  const SizedBox(height: 15),
                  buildButtons(screens, 2),
                ],

                const SizedBox(height: 20),

                AccountBalanceGrid(
                  accountBalances: accountBalances,
                  onRefresh: fetchBalances,
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}


}
