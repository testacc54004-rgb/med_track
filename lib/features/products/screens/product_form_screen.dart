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
  final Map<String, String>? companyContext;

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
  late TextEditingController _qtyMeasureCtrl;

  String _measure = 'gm';
  String _dateSystem = 'AD';
  String? _mfgText;
  String? _expText;
  String? _companyId;
  String? _companyName;

  bool _trackStock = true;
  bool _saving = false;
  String? _imageBase64;
  String? _visualHash;

  static const _measures = [
    'gm',
    'kg',
    'ml',
    'L',
    'pack',
    'box',
    'bottle',
    'capsule',
    'tablet',
    'strip',
    'tube',
    'piece',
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
    _qtyMeasureCtrl = TextEditingController(text: p?.measureQty ?? '');
    _measure = p?.measure ?? 'gm';
    if (!_measures.contains(_measure)) _measure = 'gm';
    _dateSystem = p?.dateSystem ?? 'AD';
    _mfgText = p?.mfgDate;
    _expText = p?.expiryDate;
    _trackStock = p?.trackStock ?? true;
    _imageBase64 = p?.imageBase64;
    _visualHash = p?.visualHash;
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
    _qtyMeasureCtrl.dispose();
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final pricePaise = Money.fromRupeesString(_priceCtrl.text);
      final stockQty = int.tryParse(_stockCtrl.text.trim()) ?? 0;
      final low = int.tryParse(_lowCtrl.text.trim()) ?? 5;
      final mQty = _qtyMeasureCtrl.text.trim();

      if (widget.existing == null) {
        final p = await ProductDao.create(
          companyId: _companyId,
          companyName: _companyName,
          name: _nameCtrl.text,
          unit: _measure,
          measure: _measure,
          measureQty: mQty.isEmpty ? null : mQty,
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
          unit: _measure,
          measure: _measure,
          measureQty: mQty.isEmpty ? null : mQty,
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
      appBar: AppBar(title: Text(isEdit ? 'Edit Medicine' : 'Add Medicine')),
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
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.business, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(_companyName!, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            Row(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBase64 != null && _imageBase64!.isNotEmpty
                      ? Image.memory(
                          UriData.parse('data:image/jpeg;base64,$_imageBase64').contentAsBytes(),
                          fit: BoxFit.cover,
                        )
                      : const Icon(Icons.medication, size: 38, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickImage(true),
                          icon: const Icon(Icons.camera_alt, size: 18),
                          label: const Text('Camera'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        onPressed: () => _pickImage(false),
                        child: const Icon(Icons.photo_library, size: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Medicine Name',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.mic),
                  onPressed: _voiceName,
                ),
              ),
              validator: Validators.name,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _priceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Price (₹)',
                      prefixText: '₹ ',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
            const Text('Measure', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _measures.map((m) {
                return ChoiceChip(
                  label: Text(m),
                  selected: _measure == m,
                  onSelected: (_) => setState(() => _measure = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _qtyMeasureCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Amount / Size (optional)',
                hintText: 'e.g. 100 for 100 $_measure',
                prefixIcon: const Icon(Icons.straighten, size: 18),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Text('Date System:', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                ChoiceChip(
                  label: const Text('AD'),
                  selected: _dateSystem == 'AD',
                  onSelected: (_) => setState(() => _dateSystem = 'AD'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('BS'),
                  selected: _dateSystem == 'BS',
                  onSelected: (_) => setState(() => _dateSystem = 'BS'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _rackCtrl,
                    decoration: const InputDecoration(labelText: 'Rack (optional)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _colCtrl,
                    decoration: const InputDecoration(labelText: 'Column (optional)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _remarkCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Remark (private)'),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Track stock'),
              value: _trackStock,
              onChanged: (v) => setState(() => _trackStock = v),
            ),
            if (_trackStock)
              TextFormField(
                controller: _lowCtrl,
                decoration: const InputDecoration(labelText: 'Low stock alert'),
                keyboardType: TextInputType.number,
              ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_saving ? 'Saving...' : 'Save Medicine'),
            ),
          ],
        ),
      ),
    );
  }
}