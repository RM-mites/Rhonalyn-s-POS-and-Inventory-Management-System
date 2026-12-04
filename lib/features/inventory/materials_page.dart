import 'package:flutter/material.dart';
import 'package:postgres/postgres.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/inventory.dart';
import '../../repositories/inventory_repository.dart';

class MaterialsPage extends StatefulWidget {
  const MaterialsPage({super.key});

  @override
  State<MaterialsPage> createState() => _MaterialsPageState();
}

class _MaterialsPageState extends State<MaterialsPage> {
  final _repository = InventoryRepository();
  late Future<List<WoodMaterial>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.listMaterials();
  }

  void _reload() {
    setState(() => _future = _repository.listMaterials());
  }

  Future<void> _openEditor([WoodMaterial? material]) async {
    final form = await showDialog<_MaterialForm>(
      context: context,
      builder: (_) => _MaterialDialog(material: material),
    );
    if (form == null) return;

    try {
      if (material == null) {
        await _repository.createMaterial(
          name: form.name,
          materialType: form.materialType,
          unit: form.unit,
          quantity: form.quantity,
          reorderLevel: form.reorderLevel,
          unitCost: form.unitCost,
          supplier: form.supplier,
          storageLocation: form.storageLocation,
          notes: form.notes,
        );
      } else {
        await _repository.updateMaterial(
          id: material.id,
          name: form.name,
          materialType: form.materialType,
          unit: form.unit,
          quantity: form.quantity,
          reorderLevel: form.reorderLevel,
          unitCost: form.unitCost,
          supplier: form.supplier,
          storageLocation: form.storageLocation,
          notes: form.notes,
        );
      }
      if (!mounted) return;
      showSnack(context, material == null ? 'Material added.' : 'Material updated.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not save material. $error', error: true);
    }
  }

  Future<void> _delete(WoodMaterial material) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${material.name}?',
      message: 'This removes the material from inventory.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await _repository.deleteMaterial(material.id);
      if (!mounted) return;
      showSnack(context, 'Material deleted.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not delete material. $error', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Wood materials',
            subtitle: 'Track lumber, boards and finishes against reorder levels.',
            actions: [
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Add material'),
              ),
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
          Expanded(
            child: FutureBuilder<List<WoodMaterial>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingView(message: 'Loading materials…');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load materials.\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                final materials = snapshot.data ?? const <WoodMaterial>[];
                if (materials.isEmpty) {
                  return AppCard(
                    child: EmptyView(
                      icon: Icons.forest_outlined,
                      title: 'No materials yet',
                      message: 'Add lumber and finishes to start tracking stock.',
                      action: FilledButton.icon(
                        onPressed: () => _openEditor(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add material'),
                      ),
                    ),
                  );
                }
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: TableSurface(
                    child: DataTable(
                      columnSpacing: 26,
                      horizontalMargin: 20,
                      headingRowColor: WidgetStatePropertyAll(
                        AppColors.cream.withValues(alpha: 0.6),
                      ),
                      columns: const [
                        DataColumn(label: Text('Material')),
                        DataColumn(label: Text('Type')),
                        DataColumn(label: Text('On hand')),
                        DataColumn(label: Text('Reorder at')),
                        DataColumn(label: Text('Unit cost')),
                        DataColumn(label: Text('Supplier')),
                        DataColumn(label: Text('')),
                      ],
                      rows: [
                        for (final material in materials)
                          DataRow(
                            color: material.isLowStock
                                ? WidgetStatePropertyAll(
                                    AppColors.danger.withValues(alpha: 0.04),
                                  )
                                : null,
                            cells: [
                              DataCell(
                                Row(
                                  children: [
                                    if (material.isLowStock)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 6),
                                        child: Icon(
                                          Icons.warning_amber_outlined,
                                          size: 16,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    Text(
                                      material.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DataCell(Text(material.materialType ?? '—')),
                              DataCell(
                                Text(
                                  '${Fmt.number(material.quantity)} ${material.unit}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: material.isLowStock
                                        ? AppColors.danger
                                        : AppColors.textDark,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '${Fmt.number(material.reorderLevel)} ${material.unit}',
                                ),
                              ),
                              DataCell(Text(Fmt.peso(material.unitCost))),
                              DataCell(Text(material.supplier ?? '—')),
                              DataCell(
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () => _openEditor(material),
                                      icon: const Icon(Icons.edit_outlined),
                                      tooltip: 'Edit',
                                      color: AppColors.blue,
                                    ),
                                    IconButton(
                                      onPressed: () => _delete(material),
                                      icon: const Icon(Icons.delete_outline),
                                      tooltip: 'Delete',
                                      color: AppColors.danger,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialForm {
  const _MaterialForm({
    required this.name,
    required this.unit,
    required this.quantity,
    required this.reorderLevel,
    required this.unitCost,
    this.materialType,
    this.supplier,
    this.storageLocation,
    this.notes,
  });

  final String name;
  final String? materialType;
  final String unit;
  final double quantity;
  final double reorderLevel;
  final double unitCost;
  final String? supplier;
  final String? storageLocation;
  final String? notes;
}

class _MaterialDialog extends StatefulWidget {
  const _MaterialDialog({this.material});

  final WoodMaterial? material;

  @override
  State<_MaterialDialog> createState() => _MaterialDialogState();
}

class _MaterialDialogState extends State<_MaterialDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _type;
  late final TextEditingController _unit;
  late final TextEditingController _quantity;
  late final TextEditingController _reorder;
  late final TextEditingController _cost;
  late final TextEditingController _supplier;
  late final TextEditingController _location;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    final material = widget.material;
    _name = TextEditingController(text: material?.name ?? '');
    _type = TextEditingController(text: material?.materialType ?? '');
    _unit = TextEditingController(text: material?.unit ?? 'pc');
    _quantity = TextEditingController(
      text: material == null ? '0' : Fmt.number(material.quantity),
    );
    _reorder = TextEditingController(
      text: material == null ? '0' : Fmt.number(material.reorderLevel),
    );
    _cost = TextEditingController(
      text: material == null ? '0' : Fmt.number(material.unitCost),
    );
    _supplier = TextEditingController(text: material?.supplier ?? '');
    _location = TextEditingController(text: material?.storageLocation ?? '');
    _notes = TextEditingController(text: material?.notes ?? '');
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _type,
      _unit,
      _quantity,
      _reorder,
      _cost,
      _supplier,
      _location,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static String? _numberValidator(String? value) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0) return 'Enter a valid number';
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _MaterialForm(
        name: _name.text.trim(),
        materialType: _type.text,
        unit: _unit.text.trim().isEmpty ? 'pc' : _unit.text.trim(),
        quantity: double.parse(_quantity.text.trim()),
        reorderLevel: double.parse(_reorder.text.trim()),
        unitCost: double.parse(_cost.text.trim()),
        supplier: _supplier.text,
        storageLocation: _location.text,
        notes: _notes.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.material != null;
    return AlertDialog(
      title: Text(editing ? 'Edit material' : 'Add material'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) =>
                      (value == null || value.trim().isEmpty)
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _type,
                        decoration: const InputDecoration(
                          labelText: 'Type (optional)',
                          hintText: 'e.g. Plywood, Narra',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 130,
                      child: TextFormField(
                        controller: _unit,
                        decoration: const InputDecoration(labelText: 'Unit'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Quantity on hand',
                        ),
                        validator: _numberValidator,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _reorder,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Reorder level',
                        ),
                        validator: _numberValidator,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _cost,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Unit cost',
                          prefixText: '₱ ',
                        ),
                        validator: _numberValidator,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _supplier,
                        decoration: const InputDecoration(
                          labelText: 'Supplier (optional)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _location,
                        decoration: const InputDecoration(
                          labelText: 'Storage location (optional)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notes,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(editing ? 'Save changes' : 'Add material'),
        ),
      ],
    );
  }
}
