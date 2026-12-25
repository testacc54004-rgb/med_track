import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/validators.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/models/product.dart';
import '../../../data/sync/simple_sync.dart';
import '../../../services/image_utils.dart';
import '../../../services/voice_service.dart';
import '../providers/product_provider.dart';

class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.existing, this.companyContext});
  final Product? existing;
  final Map<String, String>? companyContext; // companyId, companyName

  @override
  ConsumerState<ProductFormScreen> createState() => _State();
}

class _State extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _stockCtrl;
  late TextEditingController _lowCtrl;
  late TextEditingController _remarkCtrl;
  late TextEditingController _rackCtrl;
  late TextEditingController _colCtrl;

  late String _unit;
  String _measure = 'box';
  String _dateSystem = 'AD'; // AD or BS
  String? _mfgText;
  String? _expText;
  String? _companyId;
  String? _companyName;

  bool _trackStock = true;
  bool _saving = false;
  String? _imageBase64;
  String? _visualHash;
  String? _keywords;

  static const _measures = [
    'box',
    'bottle',
    'capsule',
    'tablet',
    'strip',
    'pack',
    'individual',
    'tube',
    'ml',
    'gram',
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _companyId = p?.companyId ?? widget.companyContext?['companyId'];
    _companyName = p?.companyName ?? widget.companyContext?['companyName'];

    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _priceCtrl = TextEditingController(
      text: p != null && p.pricePaise > 0 ? Money.formatPlain(p.pricePaise) : '',
    );
    _stockCtrl = TextEditingController(text: p != null ? '${p.stockQty}' : '1');
    _lowCtrl = TextEditingController(text: p != null ? '${p.lowStockThreshold}' : '5');
    _remarkCtrl = TextEditingController(text: p?.remark ?? '');
    _rackCtrl = TextEditingController(text: p?.rack ?? '');
    _colCtrl = TextEditingController(text: p?.col ?? '');
    _unit = p?.unit ?? 'box';
    _measure = p?.measure ?? 'box';
    _dateSystem = p?.dateSystem ?? 'AD';
    _mfgText = p?.mfgDate;
    _expText = p?.expiryDate;
    _trackStock = p?.trackStock ?? true;
    _imageBase64 = p?.imageBase64;
    _visualHash = p?.visualHash;
    _keywords = p?.keywords;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _lowCtrl.dispose();
    _remarkCtrl.dispose();
    _rackCtrl.dispose();
    _colCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(bool camera) async {
    final picker = ImagePicker();
    final shot = await picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 80,
    );
    if (shot == null || !mounted) return;
    final bytes = await shot.readAsBytes();
    final comp = ImageUtils.compressAndHash(bytes);
    setState(() {
      _imageBase64 = comp.base64;
      _visualHash = comp.visualHash;
    });
  }

  Future<void> _voiceName() async {
    final text = await VoiceService.listenOnce();
    if (!mounted || text == null || text.isEmpty) return;
    _nameCtrl.text = text;
    setState(() {});
  }

  Future<void> _pickDate({required bool isMfg}) async {
    if (_dateSystem == 'AD') {
      final now = DateTime.now();
      final picked = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: DateTime(2020, 1, 1),
        lastDate: DateTime(now.year + 20, 12, 31),
      );
      if (picked != null && mounted) {
        final s = '${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}';
        setState(() {
          if (isMfg) {
            _mfgText = s;
          } else {
            _expText = s;
          }
        });
      }
    } else {
      // BS (Bikram Sambat) Year / Month / Day picker
      int year = 2081;
      int month = 1;
      int day = 1;
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSt) => AlertDialog(
            title: Text(isMfg ? 'Select Mfg Date (BS)' : 'Select Expiry Date (BS)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: year,
                  decoration: const InputDecoration(labelText: 'BS Year'),
                  items: List.generate(31, (i) => 2075 + i)
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y BS')))
                      .toList(),
                  onChanged: (v) => setSt(() => year = v ?? 2081),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: month,
                  decoration: const InputDecoration(labelText: 'Month'),
                  items: List.generate(12, (i) => i + 1)
                      .map((m) => DropdownMenuItem(value: m, child: Text('Month $m')))
                      .toList(),
                  onChanged: (v) => setSt(() => month = v ?? 1),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: day,
                  decoration: const InputDecoration(labelText: 'Day'),
                  items: List.generate(32, (i) => i + 1)
                      .map((d) => DropdownMenuItem(value: d, child: Text('$d')))
                      .toList(),
                  onChanged: (v) => setSt(() => day = v ?? 1),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Set'),
              ),
            ],
          ),
        ),
      );
      if (saved == true && mounted) {
        final s =
            '${day.toString().padLeft(2, '0')}-${month.toString().padLeft(2, '0')}-$year BS';
        setState(() {
          if (isMfg) {
            _mfgText = s;
          } else {
            _expText = s;
          }
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final pricePaise = Money.fromRupeesString(_priceCtrl.text);
      final stockQty = int.tryParse(_stockCtrl.text.trim()) ?? 0;
      final low = int.tryParse(_lowCtrl.text.trim()) ?? 5;

      if (widget.existing == null) {
        final p = await ProductDao.create(
          companyId: _companyId,
          companyName: _companyName,
          name: _nameCtrl.text,
          unit: _unit,
          measure: _measure,
          pricePaise: pricePaise,
          stockQty: stockQty,
          lowStockThreshold: low,
          trackStock: _trackStock,
          imageBase64: _imageBase64,
          dateSystem: _dateSystem,
          mfgDate: _mfgText,
          expiryDate: _expText,
          remark: _remarkCtrl.text.trim().isEmpty ? null : _remarkCtrl.text.trim(),
          rack: _rackCtrl.text.trim().isEmpty ? null : _rackCtrl.text.trim(),
          col: _colCtrl.text.trim().isEmpty ? null : _colCtrl.text.trim(),
          visualHash: _visualHash,
          keywords: '${_companyName ?? ''} ${_nameCtrl.text}',
        );
        await SimpleSync.pushProduct(p.toSupabaseMap(SimpleSync.ownerId ?? ''));
      } else {
        final p = await ProductDao.update(
          widget.existing!,
          companyId: _companyId,
          companyName: _companyName,
          name: _nameCtrl.text,
          unit: _unit,
          measure: _measure,
          pricePaise: pricePaise,
          stockQty: stockQty,
          lowStockThreshold: low,
          trackStock: _trackStock,
          imageBase64: _imageBase64,
          dateSystem: _dateSystem,
          mfgDate: _mfgText,
          expiryDate: _expText,
          remark: _remarkCtrl.text.trim().isEmpty ? null : _remarkCtrl.text.trim(),
          rack: _rackCtrl.text.trim().isEmpty ? null : _rackCtrl.text.trim(),
          col: _colCtrl.text.trim().isEmpty ? null : _colCtrl.text.trim(),
          visualHash: _visualHash,
          keywords: '${_companyName ?? ''} ${_nameCtrl.text}',
        );
        await SimpleSync.pushProduct(p.toSupabaseMap(SimpleSync.ownerId ?? ''));
      }

      if (!mounted) return;
      ref.invalidate(productListProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${_nameCtrl.text.trim()}')),
      );
      context.pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Medicine' : 'Add Medicine'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_companyName != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.business, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Company: $_companyName',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),

            // Photo Upload Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _imageBase64 != null && _imageBase64!.isNotEmpty
                        ? Image.memory(
                            UriData.parse('data:image/jpeg;base64,$_imageBase64')
                                .contentAsBytes(),
                            fit: BoxFit.cover,
                          )
                        : const Icon(Icons.medication, color: Colors.white, size: 40),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Medicine Image',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppColors.primaryDark,
                                ),
                                onPressed: () => _pickImage(true),
                                icon: const Icon(Icons.camera_alt, size: 18),
                                label: const Text('Take Pic'),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white.withValues(alpha: 0.2),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _pickImage(false),
                              icon: const Icon(Icons.photo_library),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Name
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Medicine Name *',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic),
                  onPressed: _voiceName,
                ),
              ),
              validator: Validators.name,
            ),
            const SizedBox(height: 12),

            // Price + Qty
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _priceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Price (₹) *',
                      prefixText: '₹ ',
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: Validators.price,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _stockCtrl,
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Measure Chips
            const Text(
              'Measure / Packaging Type',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _measures.map((m) {
                final selected = _measure == m;
                return ChoiceChip(
                  label: Text(m),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _measure = m;
                    _unit = m;
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // AD / BS Date System
            Row(
              children: [
                const Text(
                  'Date System:',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 12),
                ChoiceChip(
                  label: const Text('AD (English)'),
                  selected: _dateSystem == 'AD',
                  onSelected: (_) => setState(() => _dateSystem = 'AD'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('BS (Nepali)'),
                  selected: _dateSystem == 'BS',
                  onSelected: (_) => setState(() => _dateSystem = 'BS'),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Mfg + Expiry Optional
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.event_available,
                          color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _mfgText == null ? 'Mfg Date (optional)' : 'Mfg: $_mfgText',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _pickDate(isMfg: true),
                        child: const Text('Pick Mfg'),
                      ),
                    ],
                  ),
                  const Divider(),
                  Row(
                    children: [
                      const Icon(Icons.event_busy,
                          color: AppColors.warning, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _expText == null
                              ? 'Expiry Date (optional)'
                              : 'Expiry: $_expText',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _pickDate(isMfg: false),
                        child: const Text('Pick Exp'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Optional Location: Rack & Column
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _rackCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Rack (optional)',
                      hintText: 'e.g. Rack A',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _colCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Column (optional)',
                      hintText: 'e.g. Col 3',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Private Remark
            TextFormField(
              controller: _remarkCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Remark / Note (optional, private)',
                hintText: 'Shown only when you open this medicine',
              ),
            ),
            const SizedBox(height: 12),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Track stock'),
              value: _trackStock,
              onChanged: (v) => setState(() => _trackStock = v),
            ),
            if (_trackStock)
              TextFormField(
                controller: _lowCtrl,
                decoration: const InputDecoration(
                  labelText: 'Low stock alert threshold',
                ),
                keyboardType: TextInputType.number,
              ),
            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_saving ? 'Saving...' : 'Save Medicine'),
            ),
          ],
        ),
      ),
    );
  }
}