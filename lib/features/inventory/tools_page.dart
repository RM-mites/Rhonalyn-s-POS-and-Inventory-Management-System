import 'package:flutter/material.dart';
import 'package:postgres/postgres.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/inventory.dart';
import '../../repositories/inventory_repository.dart';

class ToolsPage extends StatefulWidget {
  const ToolsPage({super.key});

  @override
  State<ToolsPage> createState() => _ToolsPageState();
}

class _ToolsPageState extends State<ToolsPage> {
  final _repository = InventoryRepository();
  late Future<List<ToolEquipment>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.listTools();
  }

  void _reload() {
    setState(() => _future = _repository.listTools());
  }

  Future<void> _openEditor([ToolEquipment? tool]) async {
    final form = await showDialog<_ToolForm>(
      context: context,
      builder: (_) => _ToolDialog(tool: tool),
    );
    if (form == null) return;

    try {
      if (tool == null) {
        await _repository.createTool(
          name: form.name,
          category: form.category,
          quantity: form.quantity,
          condition: form.condition,
          status: form.status,
          purchaseDate: form.purchaseDate,
          lastMaintenance: form.lastMaintenance,
          notes: form.notes,
        );
      } else {
        await _repository.updateTool(
          id: tool.id,
          name: form.name,
          category: form.category,
          quantity: form.quantity,
          condition: form.condition,
          status: form.status,
          purchaseDate: form.purchaseDate,
          lastMaintenance: form.lastMaintenance,
          notes: form.notes,
        );
      }
      if (!mounted) return;
      showSnack(context, tool == null ? 'Tool added.' : 'Tool updated.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not save tool. $error', error: true);
    }
  }

  Future<void> _delete(ToolEquipment tool) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${tool.name}?',
      message: 'This removes the tool from the workshop register.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await _repository.deleteTool(tool.id);
      if (!mounted) return;
      showSnack(context, 'Tool deleted.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not delete tool. $error', error: true);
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
            title: 'Tools & equipment',
            subtitle: 'Keep the workshop tools accounted for and maintained.',
            actions: [
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Add tool'),
              ),
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
          Expanded(
            child: FutureBuilder<List<ToolEquipment>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingView(message: 'Loading tools…');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load tools.\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                final tools = snapshot.data ?? const <ToolEquipment>[];
                if (tools.isEmpty) {
                  return AppCard(
                    child: EmptyView(
                      icon: Icons.handyman_outlined,
                      title: 'No tools yet',
                      message: 'Register the workshop tools and equipment.',
                      action: FilledButton.icon(
                        onPressed: () => _openEditor(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add tool'),
                      ),
                    ),
                  );
                }
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: TableSurface(
                    child: DataTable(
                      columnSpacing: 24,
                      horizontalMargin: 20,
                      headingRowColor: WidgetStatePropertyAll(
                        AppColors.cream.withValues(alpha: 0.6),
                      ),
                      columns: const [
                        DataColumn(label: Text('Tool')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Qty')),
                        DataColumn(label: Text('Condition')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Last maintenance')),
                        DataColumn(label: Text('')),
                      ],
                      rows: [
                        for (final tool in tools)
                          DataRow(
                            cells: [
                              DataCell(
                                Text(
                                  tool.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                              DataCell(Text(tool.category ?? '—')),
                              DataCell(Text('${tool.quantity}')),
                              DataCell(
                                ToolConditionChip(condition: tool.condition),
                              ),
                              DataCell(
                                StatusPill(
                                  label: tool.status.label,
                                  color: _statusColor(tool.status),
                                ),
                              ),
                              DataCell(
                                Text(Fmt.date(tool.lastMaintenance)),
                              ),
                              DataCell(
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () => _openEditor(tool),
                                      icon: const Icon(Icons.edit_outlined),
                                      tooltip: 'Edit',
                                      color: AppColors.blue,
                                    ),
                                    IconButton(
                                      onPressed: () => _delete(tool),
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

  static Color _statusColor(ToolStatus status) {
    return switch (status) {
      ToolStatus.available => AppColors.success,
      ToolStatus.inUse => AppColors.info,
      ToolStatus.maintenance => AppColors.warning,
      ToolStatus.retired => AppColors.textMuted,
    };
  }
}

class _ToolForm {
  const _ToolForm({
    required this.name,
    required this.quantity,
    required this.condition,
    required this.status,
    this.category,
    this.purchaseDate,
    this.lastMaintenance,
    this.notes,
  });

  final String name;
  final String? category;
  final int quantity;
  final ToolCondition condition;
  final ToolStatus status;
  final DateTime? purchaseDate;
  final DateTime? lastMaintenance;
  final String? notes;
}

class _ToolDialog extends StatefulWidget {
  const _ToolDialog({this.tool});

  final ToolEquipment? tool;

  @override
  State<_ToolDialog> createState() => _ToolDialogState();
}

class _ToolDialogState extends State<_ToolDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _category;
  late final TextEditingController _quantity;
  late final TextEditingController _notes;
  late ToolCondition _condition;
  late ToolStatus _status;
  DateTime? _purchaseDate;
  DateTime? _maintenanceDate;

  @override
  void initState() {
    super.initState();
    final tool = widget.tool;
    _name = TextEditingController(text: tool?.name ?? '');
    _category = TextEditingController(text: tool?.category ?? '');
    _quantity = TextEditingController(text: '${tool?.quantity ?? 1}');
    _notes = TextEditingController(text: tool?.notes ?? '');
    _condition = tool?.condition ?? ToolCondition.good;
    _status = tool?.status ?? ToolStatus.available;
    _purchaseDate = tool?.purchaseDate;
    _maintenanceDate = tool?.lastMaintenance;
  }

  @override
  void dispose() {
    for (final controller in [_name, _category, _quantity, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _ToolForm(
        name: _name.text.trim(),
        category: _category.text,
        quantity: int.parse(_quantity.text.trim()),
        condition: _condition,
        status: _status,
        purchaseDate: _purchaseDate,
        lastMaintenance: _maintenanceDate,
        notes: _notes.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.tool != null;
    return AlertDialog(
      title: Text(editing ? 'Edit tool' : 'Add tool'),
      content: SizedBox(
        width: 520,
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
                        controller: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category (optional)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 120,
                      child: TextFormField(
                        controller: _quantity,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Quantity',
                        ),
                        validator: (value) {
                          final parsed = int.tryParse(value?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Invalid';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<ToolCondition>(
                        initialValue: _condition,
                        decoration: const InputDecoration(
                          labelText: 'Condition',
                        ),
                        items: [
                          for (final condition in ToolCondition.values)
                            DropdownMenuItem(
                              value: condition,
                              child: Text(condition.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _condition = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<ToolStatus>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: [
                          for (final status in ToolStatus.values)
                            DropdownMenuItem(
                              value: status,
                              child: Text(status.label),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _status = value);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DateField(
                        label: 'Purchase date',
                        value: _purchaseDate,
                        onChanged: (value) =>
                            setState(() => _purchaseDate = value),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DateField(
                        label: 'Last maintenance',
                        value: _maintenanceDate,
                        onChanged: (value) =>
                            setState(() => _maintenanceDate = value),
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
          child: Text(editing ? 'Save changes' : 'Add tool'),
        ),
      ],
    );
  }
}
