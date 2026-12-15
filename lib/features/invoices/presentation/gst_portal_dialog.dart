import 'package:flutter/material.dart';

import '../../../core/widgets/app_widgets.dart';
import '../domain/gst_portal_request.dart';

class GstPortalDialog extends StatefulWidget {
  const GstPortalDialog({
    super.key,
    required this.invoice,
    this.standaloneEway = false,
  });

  final Map invoice;
  final bool standaloneEway;

  @override
  State<GstPortalDialog> createState() => _GstPortalDialogState();
}

class _GstPortalDialogState extends State<GstPortalDialog> {
  final _form = GlobalKey<FormState>();
  final _values = <String, String>{};
  bool _includeRoad = false;
  bool _oversize = false;
  String? _error;

  Widget _field(String label, {int length = 50, bool numeric = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        maxLength: length,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label, counterText: ''),
        validator: (value) {
          if (value == null || value.trim().isEmpty) return 'Required.';
          if (numeric && int.tryParse(value.trim()) == null) {
            return 'Enter a number.';
          }
          return null;
        },
        onSaved: (value) => _values[label] = value!.trim(),
      ),
    );
  }

  void _prepare() {
    final form = _form.currentState!;
    if (!form.validate()) return;
    form.save();
    try {
      final request = gstPortalRequest(
        widget.invoice,
        standaloneEway: widget.standaloneEway,
        seller: (
          locality: _values['Supplier locality']!,
          pin: int.parse(_values['Supplier PIN code']!),
        ),
        buyer: (
          locality: _values['Buyer locality']!,
          pin: int.parse(_values['Buyer PIN code']!),
        ),
        road: _includeRoad || widget.standaloneEway
            ? (
                vehicle: _values['Vehicle number']!,
                distance: int.parse(_values['Road distance (km)']!),
                overDimensional: _oversize,
              )
            : null,
      );
      Navigator.pop(context, request);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AppFormDialog(
    title: widget.standaloneEway
        ? 'Prepare e-way bill request'
        : 'Prepare IRP request',
    content: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.standaloneEway
                ? 'Save the invoice and transport data for the e-way bill service.'
                : 'Save the invoice data for registration through your IRP. '
                      'Use the billing and dispatch addresses from the original sale.',
          ),
          const SizedBox(height: 16),
          _field('Supplier locality'),
          _field('Supplier PIN code', length: 6, numeric: true),
          _field('Buyer locality'),
          _field('Buyer PIN code', length: 6, numeric: true),
          if (!widget.standaloneEway)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include road e-way bill details'),
              value: _includeRoad,
              onChanged: (value) =>
                  setState(() => _includeRoad = value ?? false),
            ),
          if (_includeRoad || widget.standaloneEway) ...[
            _field('Vehicle number', length: 15),
            _field('Road distance (km)', length: 4, numeric: true),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Over-dimensional vehicle'),
              value: _oversize,
              onChanged: (value) => setState(() => _oversize = value ?? false),
            ),
          ],
          if (_error case final String error)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(onPressed: _prepare, child: const Text('Prepare JSON')),
    ],
  );
}
