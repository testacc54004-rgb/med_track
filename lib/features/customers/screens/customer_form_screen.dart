import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../data/models/customer.dart';
import '../../../services/voice_service.dart';
import '../../../shared/widgets/modern_widgets.dart';
import '../providers/customer_provider.dart';

class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.existing});
  final Customer? existing;

  @override
  ConsumerState<CustomerFormScreen> createState() => _State();
}

class _State extends ConsumerState<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _notesCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _phoneCtrl = TextEditingController(text: c?.phone ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _notesCtrl = TextEditingController(text: c?.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _voiceFill(
    TextEditingController ctrl, {
    bool digitsOnly = false,
  }) async {
    final text = await VoiceService.listenOnce();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No speech detected')),
      );
      return;
    }
    if (digitsOnly) {
      final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length >= 10) {
        ctrl.text = digits;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Heard: $text')),
        );
      }
    } else {
      ctrl.text = text;
    }
    setState(() {});
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      Customer result;
      if (widget.existing == null) {
        result = await createCustomerAndSync(
          name: _nameCtrl.text,
          phone: _phoneCtrl.text,
          address: _addressCtrl.text,
          notes: _notesCtrl.text,
        );
      } else {
        result = await updateCustomerAndSync(
          widget.existing!,
          name: _nameCtrl.text,
          phone: _phoneCtrl.text,
          address: _addressCtrl.text,
          notes: _notesCtrl.text,
        );
      }
      if (!mounted) return;
      ref.invalidate(customerListProvider);
      ref.invalidate(customerRowsProvider);
      context.pop(result);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Customer' : 'Add Customer')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  NameAvatar(name: _nameCtrl.text, size: 76),
                  const SizedBox(height: 8),
                  Text(
                    isEdit ? 'Edit customer' : 'New customer',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Name *',
                prefixIcon: const Icon(Icons.person_outline),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic_none),
                  tooltip: 'Speak name',
                  onPressed: () => _voiceFill(_nameCtrl),
                ),
              ),
              textCapitalization: TextCapitalization.words,
              validator: Validators.name,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              decoration: InputDecoration(
                labelText: 'Phone *',
                prefixIcon: const Icon(Icons.phone_outlined),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic_none),
                  tooltip: 'Speak phone number',
                  onPressed: () => _voiceFill(_phoneCtrl, digitsOnly: true),
                ),
              ),
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressCtrl,
              decoration: InputDecoration(
                labelText: 'Address (optional)',
                prefixIcon: const Icon(Icons.location_on_outlined),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic_none),
                  tooltip: 'Speak address',
                  onPressed: () => _voiceFill(_addressCtrl),
                ),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: 'Notes (optional)',
                prefixIcon: const Icon(Icons.notes_outlined),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic_none),
                  tooltip: 'Speak note',
                  onPressed: () => _voiceFill(_notesCtrl),
                ),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_saving ? 'Saving...' : (isEdit ? 'Update' : 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}