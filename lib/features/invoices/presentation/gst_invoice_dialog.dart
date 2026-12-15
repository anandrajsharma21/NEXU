import 'package:flutter/material.dart';

class GstInvoiceDialog extends StatefulWidget {
  const GstInvoiceDialog({
    super.key,
    required this.invoice,
    this.defaults = const {},
  });

  final Map invoice;
  final Map<String, String?> defaults;

  @override
  State<GstInvoiceDialog> createState() => _GstInvoiceDialogState();
}

class _GstInvoiceDialogState extends State<GstInvoiceDialog> {
  final _form = GlobalKey<FormState>();
  final _details = <String, Object?>{};
  bool _confirmedSupply = false;

  static const _units = {
    'NOS': 'Numbers',
    'PCS': 'Pieces',
    'BOX': 'Boxes',
    'PAC': 'Packs',
    'SET': 'Sets',
    'PRS': 'Pairs',
    'BTL': 'Bottles',
    'BAG': 'Bags',
    'CTN': 'Cartons',
    'KGS': 'Kilograms',
    'GMS': 'Grams',
    'LTR': 'Litres',
    'MLT': 'Millilitres',
    'MTR': 'Metres',
    'CMS': 'Centimetres',
    'ROL': 'Rolls',
    'OTH': 'Others',
  };

  Widget _field(
    String label,
    String key, {
    required int maxLength,
    Pattern? pattern,
    bool optional = false,
    bool multiline = false,
    bool numeric = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: widget.defaults[key],
        decoration: InputDecoration(labelText: label, counterText: ''),
        maxLength: maxLength,
        maxLines: multiline ? 2 : 1,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        validator: (text) {
          final value = text?.trim() ?? '';
          if (value.isEmpty) return optional ? null : 'Required.';
          if (pattern != null &&
              pattern.matchAsPrefix(value.toUpperCase())?.end != value.length) {
            return 'Check the format.';
          }
          return null;
        },
        onSaved: (value) => _details[key] = value?.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lines = (widget.invoice['lines'] as List).cast<Map>();
    final gstin = RegExp(r'\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[A-Z0-9]');
    return AlertDialog(
      scrollable: true,
      title: const Text('Issue GST tax invoice'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the registered supplier and actual place of supply. '
                'Rates and amounts come from the completed sale.',
              ),
              const SizedBox(height: 16),
              _field('Supplier legal name', 'sellerName', maxLength: 200),
              _field(
                'Supplier GSTIN',
                'sellerGstin',
                maxLength: 15,
                pattern: gstin,
              ),
              _field(
                'Supplier registered address',
                'sellerAddress',
                maxLength: 1000,
                multiline: true,
              ),
              _field('Buyer name', 'buyerName', maxLength: 200),
              _field(
                'Buyer GSTIN (if registered)',
                'buyerGstin',
                maxLength: 15,
                pattern: gstin,
                optional: true,
              ),
              _field(
                'Buyer billing address',
                'buyerAddress',
                maxLength: 1000,
                multiline: true,
              ),
              _field(
                'Place of supply (two-digit GST state code)',
                'stateCode',
                maxLength: 2,
                pattern: RegExp(r'\d{2}'),
                numeric: true,
              ),
              _field(
                'Delivery address',
                'deliveryAddress',
                maxLength: 1000,
                multiline: true,
              ),
              for (var index = 0; index < lines.length; index++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    lines[index]['productName'].toString(),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                _field(
                  'HSN code',
                  'hsn$index',
                  maxLength: 8,
                  pattern: RegExp(r'\d{4}(\d{2}){0,2}'),
                  numeric: true,
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String>(
                    decoration: const InputDecoration(labelText: 'Unit'),
                    isExpanded: true,
                    items: [
                      for (final unit in _units.entries)
                        DropdownMenuItem(
                          value: unit.key,
                          child: Text(unit.value),
                        ),
                    ],
                    onChanged: (_) {},
                    onSaved: (value) => _details['unit$index'] = value,
                    validator: (value) =>
                        value == null ? 'Choose a unit.' : null,
                  ),
                ),
              ],
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _confirmedSupply,
                onChanged: (value) => setState(() {
                  _confirmedSupply = value ?? false;
                }),
                title: const Text(
                  'This is a domestic taxable goods sale under forward charge, '
                  'with no cess, SEZ supply or required IRP registration.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed: !_confirmedSupply
              ? null
              : () {
                  final form = _form.currentState!;
                  if (!form.validate()) return;
                  form.save();
                  Navigator.pop(context, {
                    for (final key in [
                      'sellerName',
                      'sellerGstin',
                      'sellerAddress',
                      'buyerName',
                      'buyerGstin',
                      'buyerAddress',
                      'stateCode',
                      'deliveryAddress',
                    ])
                      key: _details[key],
                    'domesticForwardCharge': true,
                    'lines': [
                      for (var index = 0; index < lines.length; index++)
                        {
                          'hsn': _details['hsn$index'],
                          'unit': _details['unit$index'],
                        },
                    ],
                  });
                },
          child: const Text('Issue tax invoice'),
        ),
      ],
    );
  }
}
