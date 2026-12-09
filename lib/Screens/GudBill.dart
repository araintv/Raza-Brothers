import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:quickalert/models/quickalert_type.dart';
import 'package:quickalert/widgets/quickalert_dialog.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shop/Components/snackBar.dart';
import 'package:shop/Services/GsheetApi.dart';
import 'package:shop/Widgets/Button.dart';

class GudBillScreen extends StatefulWidget {
  const GudBillScreen({super.key});

  @override
  State<GudBillScreen> createState() => _GudBillScreenState();
}

class _GudBillScreenState extends State<GudBillScreen> {
  final List<Map<String, dynamic>> partyList = [];

  final TextEditingController purchasedParty = TextEditingController();
  final TextEditingController driverNumber = TextEditingController();
  final TextEditingController goodBillNumber = TextEditingController();
  final TextEditingController totalKG = TextEditingController();
  final TextEditingController totalRaqam = TextEditingController();
  final TextEditingController truckNumber = TextEditingController();

  final TextEditingController dateController = TextEditingController(
    text: DateFormat('dd-MM-yyyy').format(DateTime.now()),
  );

  bool isLoading = false;

  List<String> jamaSuggestions = [];
  List<String> naamSuggestions = [];

  TextEditingController _controller() => TextEditingController();

  Map<String, TextEditingController> _newItem() => {
    'bags': _controller(),
    'kg': _controller(),
    'description': _controller(),
    'rate': _controller(),
    'total': _controller(),
  };

  // Fetch Jama and Naam values from Google Sheets.
  Future<void> _fetchAutocompleteData() async {
    try {
      final sheetData = await UserSheetsApi.fetchAllRows();

      final jamaSet = <String>{};
      final naamSet = <String>{};

      for (final row in sheetData) {
        if (row.length > 1 && row[1].trim().isNotEmpty) {
          jamaSet.add(row[1].trim());
        }

        if (row.length > 3 && row[3].trim().isNotEmpty) {
          naamSet.add(row[3].trim());
        }
      }

      if (!mounted) return;

      setState(() {
        jamaSuggestions = jamaSet.toList()..sort();
        naamSuggestions = naamSet.toList()..sort();
      });
    } catch (e) {
      debugPrint('Autocomplete data error: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchAutocompleteData();
  }

  void addNewParty() {
    setState(() {
      partyList.add({
        'partyName': TextEditingController(),
        'items': <Map<String, TextEditingController>>[_newItem()],
      });
    });
  }

  void addNewItem(int partyIndex) {
    setState(() {
      (partyList[partyIndex]['items'] as List).add(_newItem());
    });
  }

  void removeItem(int partyIndex, int itemIndex) {
    final items = partyList[partyIndex]['items'] as List;

    if (items.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least one selling detail is required.'),
        ),
      );
      return;
    }

    final item =
        items.removeAt(itemIndex) as Map<String, TextEditingController>;

    for (final controller in item.values) {
      controller.dispose();
    }

    setState(() {});
  }

  void _disposeParty(Map<String, dynamic> party) {
    (party['partyName'] as TextEditingController).dispose();

    for (final item in party['items'] as List) {
      for (final controller
          in (item as Map<String, TextEditingController>).values) {
        controller.dispose();
      }
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final initial =
        DateFormat('dd-MM-yyyy').tryParse(dateController.text) ??
        DateTime.now();

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );

    if (pickedDate != null && mounted) {
      setState(() {
        dateController.text = DateFormat('dd-MM-yyyy').format(pickedDate);
      });
    }
  }

  void calculateTotal(int partyIndex, int itemIndex) {
    final item =
        partyList[partyIndex]['items'][itemIndex]
            as Map<String, TextEditingController>;

    final bags = double.tryParse(item['bags']!.text) ?? 0;
    final kg = double.tryParse(item['kg']!.text) ?? 0;
    final rate = double.tryParse(item['rate']!.text) ?? 0;

    final total = (bags * kg) / 40 * rate;

    setState(() {
      item['total']!.text = total.toStringAsFixed(2);
    });
  }

  // Save data to Google Sheets.
  Future<void> saveData() async {
    if (isLoading) return;

    if (dateController.text.isEmpty ||
        purchasedParty.text.isEmpty ||
        driverNumber.text.isEmpty ||
        goodBillNumber.text.isEmpty ||
        totalKG.text.isEmpty ||
        totalRaqam.text.isEmpty ||
        truckNumber.text.isEmpty ||
        partyList.isEmpty) {
      CustomSnackBar(
        context,
        const Text('All fields must be filled before saving!'),
      );
      return;
    }

    for (int i = 0; i < partyList.length; i++) {
      final partyName = (partyList[i]['partyName'] as TextEditingController)
          .text
          .trim();

      if (partyName.isEmpty) {
        CustomSnackBar(
          context,
          Text('Please enter Party Name for selling party ${i + 1}.'),
        );
        return;
      }
    }

    setState(() => isLoading = true);

    try {
      double totalQuantity = 0;
      final totalAmount = double.tryParse(totalRaqam.text) ?? 0;

      for (final party in partyList) {
        for (final item in party['items'] as List) {
          final controllers = item as Map<String, TextEditingController>;

          totalQuantity += double.tryParse(controllers['bags']!.text) ?? 0;
        }
      }

      // Main entry.
      final List<String> firstEntry = [
        dateController.text.replaceAll("'", ""),
        purchasedParty.text,
        'Good Bill',
        'Rizwan Rasheed',
        totalQuantity.toString(),
        totalAmount.toString(),
        'Total Weight : ${totalKG.text}, Gud Bill Number : ${goodBillNumber.text}, Driver Number : ${driverNumber.text}, Truck Number : ${truckNumber.text}',
      ];

      await UserSheetsApi.insertRow(firstEntry);

      // One additional sheet row for each selling party.
      for (final party in partyList) {
        final partyName = (party['partyName'] as TextEditingController).text
            .trim();

        double partyQuantity = 0;
        double partyAmount = 0;
        double multipliedWeight = 0;

        final tafseelList = <String>[];

        for (final item in party['items'] as List) {
          final controllers = item as Map<String, TextEditingController>;

          final bags = double.tryParse(controllers['bags']!.text) ?? 0;

          final kg = double.tryParse(controllers['kg']!.text) ?? 0;

          final total = double.tryParse(controllers['total']!.text) ?? 0;

          final tafseel = controllers['description']!.text.trim();

          partyQuantity += bags;
          partyAmount += total;
          multipliedWeight += bags * kg;

          if (tafseel.isNotEmpty) {
            tafseelList.add(tafseel);
          }
        }

        final tafseelDetails = tafseelList.isNotEmpty
            ? tafseelList.join(', ')
            : 'No Tafseel';

        final List<String> partyEntry = [
          dateController.text.replaceAll("'", ""),
          'Rizwan Rasheed',
          'Good Bill',
          partyName,
          partyQuantity.toString(),
          partyAmount.toString(),
          'Total Bags: ${partyQuantity.toString()} Total Weight: ${multipliedWeight.toString()}, Gud Bill Number: ${goodBillNumber.text}, Tafseel: $tafseelDetails',
        ];

        await UserSheetsApi.insertRow(partyEntry);
      }

      if (!mounted) return;

      CustomSnackBar(
        context,
        const Text('Data successfully saved to Google Sheets!'),
      );

      final shareText =
          'Date : ${dateController.text}, \nDriver Phone Number : ${driverNumber.text}, \nTruck Number : ${truckNumber.text} \nBaboo and Company, Galla Mandi, Liaqatpur';

      // Clear the form after successful upload.
      purchasedParty.clear();
      driverNumber.clear();
      goodBillNumber.clear();
      totalKG.clear();
      totalRaqam.clear();
      truckNumber.clear();

      for (final party in partyList) {
        _disposeParty(party);
      }

      setState(() => partyList.clear());

      await Share.share(shareText);
    } catch (e, stackTrace) {
      debugPrint('Gud Bill upload error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: 'Upload Failed',
          text:
              'Could not complete the upload. Please check your connection and try again.\n$e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<bool> isInternetAvailable() async {
    final results = await Connectivity().checkConnectivity();

    return results.contains(ConnectivityResult.mobile) ||
        results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
  }

  Future<void> _handleUpload() async {
    if (isLoading) return;

    try {
      final hasInternet = await isInternetAvailable();

      if (!mounted) return;

      if (hasInternet) {
        await saveData();
      } else {
        QuickAlert.show(
          context: context,
          type: QuickAlertType.error,
          title: 'No Internet',
          text: 'You are Disconnected',
        );
      }
    } catch (e) {
      if (!mounted) return;

      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        title: 'Connection Error',
        text: 'Unable to check your internet connection.',
      );
    }
  }

  @override
  void dispose() {
    purchasedParty.dispose();
    driverNumber.dispose();
    goodBillNumber.dispose();
    totalKG.dispose();
    totalRaqam.dispose();
    truckNumber.dispose();
    dateController.dispose();

    for (final party in partyList) {
      _disposeParty(party);
    }

    super.dispose();
  }

  // Normal text field.
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  Widget _buildResponsiveField({required double width, required Widget child}) {
    return SizedBox(width: width, child: child);
  }

  // PURCHASED FROM AUTOCOMPLETE FIELD.
  // Suggestions come from both Jama and Naam columns.
  Widget _buildPurchasedFromField() {
    final suggestions = (jamaSuggestions + naamSuggestions).toSet().toList();

    return Autocomplete<String>(
      initialValue: TextEditingValue(text: purchasedParty.text),

      optionsBuilder: (value) {
        if (value.text.trim().isEmpty) {
          return const Iterable<String>.empty();
        }

        return suggestions.where(
          (option) => option.toLowerCase().contains(value.text.toLowerCase()),
        );
      },

      onSelected: (selection) {
        purchasedParty.text = selection;
        setState(() {});
      },

      fieldViewBuilder:
          (context, textController, focusNode, onEditingComplete) {
            if (textController.text != purchasedParty.text) {
              textController.value = purchasedParty.value;
            }

            return TextField(
              controller: textController,
              focusNode: focusNode,
              onChanged: (value) {
                purchasedParty.text = value;
              },
              onEditingComplete: onEditingComplete,
              decoration: const InputDecoration(
                labelText: 'Purchased From',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            );
          },
    );
  }

  Widget _buildHeaderFields(double availableWidth) {
    final fieldWidth = availableWidth >= 1100
        ? (availableWidth - 36) / 4
        : availableWidth >= 650
        ? (availableWidth - 12) / 2
        : availableWidth;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _buildResponsiveField(
          width: fieldWidth,
          child: GestureDetector(
            onTap: () => _selectDate(context),
            child: AbsorbPointer(
              child: TextField(
                controller: dateController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Date',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today),
                  isDense: true,
                ),
              ),
            ),
          ),
        ),

        // Updated Purchased From field.
        _buildResponsiveField(
          width: fieldWidth,
          child: _buildPurchasedFromField(),
        ),

        _buildResponsiveField(
          width: fieldWidth,
          child: _buildTextField(
            controller: totalKG,
            label: 'Total Weight KG',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),

        _buildResponsiveField(
          width: fieldWidth,
          child: _buildTextField(
            controller: goodBillNumber,
            label: 'Gud Bill',
            keyboardType: TextInputType.number,
          ),
        ),

        _buildResponsiveField(
          width: fieldWidth,
          child: _buildTextField(
            controller: totalRaqam,
            label: 'Total Raqam',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),

        _buildResponsiveField(
          width: fieldWidth,
          child: _buildTextField(controller: truckNumber, label: 'Truck No'),
        ),

        _buildResponsiveField(
          width: fieldWidth,
          child: _buildTextField(
            controller: driverNumber,
            label: 'Driver Number',
            keyboardType: TextInputType.phone,
          ),
        ),
      ],
    );
  }

  // SELLING PARTY NAME AUTOCOMPLETE.
  Widget _buildPartyNameField(int partyIndex) {
    final controller =
        partyList[partyIndex]['partyName'] as TextEditingController;

    final suggestions = (jamaSuggestions + naamSuggestions).toSet().toList();

    return Autocomplete<String>(
      initialValue: TextEditingValue(text: controller.text),

      optionsBuilder: (value) {
        if (value.text.trim().isEmpty) {
          return const Iterable<String>.empty();
        }

        return suggestions.where(
          (option) => option.toLowerCase().contains(value.text.toLowerCase()),
        );
      },

      onSelected: (selection) {
        controller.text = selection;
        setState(() {});
      },

      fieldViewBuilder:
          (context, textController, focusNode, onEditingComplete) {
            if (textController.text != controller.text) {
              textController.value = controller.value;
            }

            return TextField(
              controller: textController,
              focusNode: focusNode,
              onChanged: (value) => controller.text = value,
              onEditingComplete: onEditingComplete,
              decoration: const InputDecoration(
                labelText: 'Party Name',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            );
          },
    );
  }

  Widget _buildItemCard(int partyIndex, int itemIndex, double availableWidth) {
    final item =
        partyList[partyIndex]['items'][itemIndex]
            as Map<String, TextEditingController>;

    final bags = double.tryParse(item['bags']!.text) ?? 0;
    final kg = double.tryParse(item['kg']!.text) ?? 0;
    final itemWeight = bags * kg;

    final isWide = availableWidth >= 1100;

    final fieldWidth = isWide
        ? (availableWidth - 48) / 5
        : availableWidth >= 560
        ? (availableWidth - 12) / 2
        : availableWidth;

    Widget quantityField() => SizedBox(
      width: fieldWidth,
      child: _buildTextField(
        controller: item['bags']!,
        label: 'Quantity',
        hint: 'Katta',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => calculateTotal(partyIndex, itemIndex),
      ),
    );

    Widget kgField() => SizedBox(
      width: fieldWidth,
      child: _buildTextField(
        controller: item['kg']!,
        label: 'Kilogram',
        hint: 'Weight Per Bag',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => calculateTotal(partyIndex, itemIndex),
      ),
    );

    Widget rateField() => SizedBox(
      width: fieldWidth,
      child: _buildTextField(
        controller: item['rate']!,
        label: 'Rate',
        hint: 'Rate as per 40 KG',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => calculateTotal(partyIndex, itemIndex),
      ),
    );

    Widget totalValue() => SizedBox(
      width: fieldWidth,
      child: Container(
        height: 40,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          'Rs. ${item['total']!.text.isEmpty ? '0.00' : item['total']!.text}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );

    return Card(
      elevation: 3,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                quantityField(),
                kgField(),
                Text(
                  '${itemWeight.toStringAsFixed(2)} KG',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                rateField(),
                totalValue(),
              ],
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: item['description']!,
                    label: 'Tafseel',
                    hint: 'Bori/Lal/Sabza',
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Delete detail',
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => removeItem(partyIndex, itemIndex),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPartyCard(int partyIndex, double availableWidth) {
    final items = partyList[partyIndex]['items'] as List;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 10,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(child: Text('${partyIndex + 1}')),

                const SizedBox(width: 12),

                const Expanded(
                  child: Text(
                    'Selling Party',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),

                Text(
                  '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ],
            ),

            const SizedBox(height: 14),

            _buildPartyNameField(partyIndex),

            const SizedBox(height: 14),

            ...List.generate(
              items.length,
              (itemIndex) =>
                  _buildItemCard(partyIndex, itemIndex, availableWidth),
            ),

            Align(
              alignment: Alignment.centerRight,
              child: Button_Widget(
                context,
                'Add Selling Details',
                Colors.black,
                () => addNewItem(partyIndex),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cash Memo Gud Bill'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: isLoading
                ? const Center(
                    child: SizedBox(
                      height: 25,
                      width: 25,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Upload bill',
                    onPressed: _handleUpload,
                    icon: const Icon(Icons.file_upload_outlined, size: 30),
                  ),
          ),
        ],
      ),

      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;

          final horizontalPadding = screenWidth >= 1000 ? 24.0 : 12.0;

          final availableWidth = (screenWidth - horizontalPadding * 2).clamp(
            280.0,
            1400.0,
          );

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1450),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 16,
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildHeaderFields(availableWidth),

                            const SizedBox(height: 18),

                            const Divider(thickness: 1.5),

                            const SizedBox(height: 12),

                            if (partyList.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(Icons.receipt_long, size: 38),
                                    SizedBox(height: 8),
                                    Text(
                                      'No selling party added yet.',
                                      style: TextStyle(fontSize: 16),
                                    ),
                                    Text('Tap "Add Selling Party" to begin.'),
                                  ],
                                ),
                              ),

                            ...List.generate(
                              partyList.length,
                              (index) => _buildPartyCard(index, availableWidth),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    SizedBox(
                      width: screenWidth >= 700 ? 360 : double.infinity,
                      child: Button_Widget(
                        context,
                        'Add Selling Party',
                        Colors.redAccent,
                        addNewParty,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
