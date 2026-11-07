// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL STOCK OVERVIEW SCREEN
// ==============================================================================
//
// What this file does:
// Displays multi-tier inventory levels across State HQ, District warehouses,
// and Dhyana Kendras.
//
// Security & Role boundaries:
// - State Admin: Full statewide stock view and "Adjust / Add Stock" capabilities.
// - District Coordinator: View inventory in their assigned district only.
// - Center In-charge & Volunteer: View stock in their assigned center only.
//
// Highlights:
// - Visual low-stock alert badges whenever quantity <= minimum_stock_level.
// - Confirmation dialogs for all stock adjustments.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/material_model.dart';
import '../../../models/material_stock_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/materials_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class MaterialStockScreen extends ConsumerStatefulWidget {
  const MaterialStockScreen({super.key});

  @override
  ConsumerState<MaterialStockScreen> createState() => _MaterialStockScreenState();
}

class _MaterialStockScreenState extends ConsumerState<MaterialStockScreen> {
  final _searchController = TextEditingController();
  String _selectedDistrict = 'All Districts';
  bool _lowStockOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAdjustStockDialog(BuildContext context, MaterialStockModel? stockRow, List<MaterialModel> allMaterials) {
    final formKey = GlobalKey<FormState>();
    String selectedMatId = stockRow?.materialId ?? (allMaterials.isNotEmpty ? allMaterials.first.id : '');
    String selectedDistrict = stockRow?.district ?? 'State HQ';
    final qtyDeltaCtrl = TextEditingController(text: '10');
    final noteCtrl = TextEditingController();
    String transactionType = MaterialStockModel(id: '', materialId: '', district: '', quantityAvailable: 0, createdAt: DateTime.now(), updatedAt: DateTime.now()).isStateHq ? 'stock_added' : 'adjusted';
    bool isSaving = false;

    final districtOptions = ['State HQ', ...AppConstants.odishaDistricts];

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.tune, color: AppColors.saffronPrimary),
                  SizedBox(width: 8),
                  Text('Adjust Inventory Stock (ମହଜୁଦ ସଂଶୋଧନ)'),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'State Administrator stock adjustment tool. Adjustments update inventory and are permanently logged in the audit trail.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),

                        // 1. Material Selector
                        DropdownButtonFormField<String>(
                          initialValue: selectedMatId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Select Material (ସାମଗ୍ରୀ) *',
                            border: OutlineInputBorder(),
                          ),
                          items: allMaterials.map((m) {
                            return DropdownMenuItem(
                              value: m.id,
                              child: Text('${m.name} (${m.unitLabel})', overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => selectedMatId = val);
                          },
                        ),
                        const SizedBox(height: 12),

                        // 2. District Location
                        DropdownButtonFormField<String>(
                          initialValue: selectedDistrict,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Warehouse / District (ଭଣ୍ଡାର / ଜିଲ୍ଲା) *',
                            border: OutlineInputBorder(),
                          ),
                          items: districtOptions.map((d) {
                            return DropdownMenuItem(
                              value: d,
                              child: Text(d == 'State HQ' ? 'State HQ Warehouse (ଭୁବନେଶ୍ୱର)' : '$d District Warehouse'),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => selectedDistrict = val);
                          },
                        ),
                        const SizedBox(height: 12),

                        // 3. Transaction Type
                        DropdownButtonFormField<String>(
                          initialValue: transactionType,
                          decoration: const InputDecoration(
                            labelText: 'Adjustment Type (ପ୍ରକାର) *',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'stock_added', child: Text('Add New Stock (+ଭଣ୍ଡାର ଯୋଗ)')),
                            DropdownMenuItem(value: 'adjusted', child: Text('Audit Correction / Adjustment (ସଂଶୋଧନ)')),
                          ],
                          onChanged: (val) {
                            if (val != null) setDialogState(() => transactionType = val);
                          },
                        ),
                        const SizedBox(height: 12),

                        // 4. Quantity Change
                        TextFormField(
                          controller: qtyDeltaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(signed: true),
                          decoration: const InputDecoration(
                            labelText: 'Quantity Change (+/- ସଂଖ୍ୟା) *',
                            hintText: 'e.g. 50 to add, or -5 to write off damaged',
                            helperText: 'Use positive number to add stock, negative to deduct.',
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) {
                            final n = int.tryParse(val ?? '');
                            if (n == null || n == 0) return 'Enter a valid non-zero integer';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // 5. Audit Note
                        TextFormField(
                          controller: noteCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Audit Note / Reason (କାରଣ) *',
                            hintText: 'e.g. Printing delivery received, damaged count write-off',
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty ? 'Please provide a note for the audit log' : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.saffronPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          final delta = int.parse(qtyDeltaCtrl.text);

                          setDialogState(() => isSaving = true);
                          try {
                            final res = await ref.read(materialsServiceProvider).addOrAdjustStock(
                                  materialId: selectedMatId,
                                  district: selectedDistrict,
                                  quantityChange: delta,
                                  transactionType: transactionType,
                                  note: noteCtrl.text.trim(),
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ref.invalidate(materialStockListProvider);
                              ref.invalidate(lowStockCountProvider);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.meditationGreen,
                                  content: Text(res['message'] as String? ?? 'Stock updated successfully!'),
                                ),
                              );
                            }
                          } on Failure catch (e) {
                            setDialogState(() => isSaving = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)),
                              );
                            }
                          }
                        },
                  child: isSaving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Confirm Adjustment'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.valueOrNull;
    final isStateAdmin = user?.isStateAdmin ?? false;

    final stockAsync = ref.watch(materialStockListProvider(_selectedDistrict));
    final materialsAsync = ref.watch(materialsCatalogueProvider);
    final allMaterials = materialsAsync.valueOrNull ?? [];

    return AppScaffold(
      title: 'Material Stock (ମହଜୁଦ ସାମଗ୍ରୀ)',
      actions: [
        IconButton(
          icon: const Icon(Icons.history_outlined),
          tooltip: 'Movement Transactions',
          onPressed: () => context.go(RoutePaths.materialTransactions),
        ),
        IconButton(
          icon: const Icon(Icons.outbox_outlined),
          tooltip: 'Requisitions Queue',
          onPressed: () => context.go(RoutePaths.materialRequests),
        ),
      ],
      floatingActionButton: isStateAdmin
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.saffronPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.tune),
              label: const Text('Adjust Stock'),
              onPressed: () => _showAdjustStockDialog(context, null, allMaterials),
            )
          : null,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(materialStockListProvider);
          ref.invalidate(lowStockCountProvider);
        },
        child: Column(
          children: [
            // Filter Bar
            Container(
              color: AppColors.surfaceLight,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Search
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search stock by material name...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      if (isStateAdmin) ...[
                        const SizedBox(width: 10),
                        // District Dropdown for State Admin
                        DropdownButton<String>(
                          value: _selectedDistrict,
                          underline: const SizedBox(),
                          items: ['All Districts', 'State HQ', ...AppConstants.odishaDistricts].map((d) {
                            return DropdownMenuItem(
                              value: d,
                              child: Text(d, style: const TextStyle(fontSize: 13)),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedDistrict = val);
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilterChip(
                        avatar: const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.amber),
                        label: const Text('Low Stock Alerts Only (ନ୍ୟୁନତମ ଚେତାବନୀ)'),
                        selected: _lowStockOnly,
                        selectedColor: Colors.amber.shade100,
                        onSelected: (val) => setState(() => _lowStockOnly = val),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.library_books_outlined, size: 16),
                        label: const Text('Catalogue'),
                        onPressed: () => context.go(RoutePaths.materials),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Stock Cards List
            Expanded(
              child: stockAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading inventory: $e')),
                data: (stockList) {
                  final query = _searchController.text.trim().toLowerCase();
                  final filtered = stockList.where((s) {
                    final matName = s.material?.name.toLowerCase() ?? '';
                    final matchesQuery = query.isEmpty || matName.contains(query);
                    final matchesLowStock = !_lowStockOnly || s.isLowStock;
                    return matchesQuery && matchesLowStock;
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      padding: AppDimensions.screenPadding,
                      children: [
                        EmptyStateCard(
                          icon: Icons.inventory_2_outlined,
                          title: 'No Inventory Found',
                          message: _lowStockOnly
                              ? 'All materials are well-stocked above minimum thresholds!'
                              : 'No stock records registered for the selected filter.',
                          actionLabel: isStateAdmin ? 'Add Initial Stock' : null,
                          onAction: isStateAdmin ? () => _showAdjustStockDialog(context, null, allMaterials) : null,
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _buildStockCard(item, isStateAdmin, allMaterials);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStockCard(MaterialStockModel item, bool isStateAdmin, List<MaterialModel> allMaterials) {
    final mat = item.material;
    final isLow = item.isLowStock;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0.8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isLow ? BorderSide(color: Colors.amber.shade600, width: 1.5) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mat?.name ?? 'Unknown Material',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            item.isStateHq ? Icons.warehouse : Icons.location_on_outlined,
                            size: 15,
                            color: item.isStateHq ? AppColors.saffronPrimary : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.locationLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: item.isStateHq ? FontWeight.bold : FontWeight.w500,
                                color: item.isStateHq ? AppColors.saffronDark : AppColors.textSecondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Quantity Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isLow ? Colors.amber.shade50 : AppColors.saffronContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isLow ? Colors.amber.shade500 : AppColors.saffronPrimary.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${item.quantityAvailable}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isLow ? Colors.amber.shade900 : AppColors.saffronPrimary,
                        ),
                      ),
                      Text(
                        mat?.unitLabel ?? 'units',
                        style: TextStyle(fontSize: 11, color: isLow ? Colors.brown.shade800 : AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (isLow) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 16, color: Colors.amber.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Low Stock Alert! Below minimum threshold (${mat?.minimumStockLevel ?? 50} ${mat?.unitOfMeasure ?? "pcs"}). Restock advised.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.amber.shade900),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'Updated: ${item.updatedAt.day}/${item.updatedAt.month}/${item.updatedAt.year}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isStateAdmin)
                      TextButton.icon(
                        icon: const Icon(Icons.edit_note, size: 16),
                        label: const Text('Adjust'),
                        onPressed: () => _showAdjustStockDialog(context, item, allMaterials),
                      ),
                    TextButton.icon(
                      icon: const Icon(Icons.send_outlined, size: 16),
                      label: const Text('Dispatch'),
                      onPressed: () {
                        context.go(RoutePaths.materialRequests);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
