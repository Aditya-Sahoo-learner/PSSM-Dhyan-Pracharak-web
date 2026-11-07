// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL TRANSACTIONS & MOVEMENT AUDIT
// ==============================================================================
//
// What this file does:
// Displays the immutable chronological record of material stock movements across
// Odisha (initial additions, dispatches, receipt confirmations, and adjustments).
//
// Features:
// - Filter by movement type (All, Dispatched, Received, Stock Added, Adjusted)
// - Visual route display (Origin ➔ Destination)
// - "Confirm Receipt" action button for receiving coordinators
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/material_transaction_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/materials_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class MaterialTransactionsScreen extends ConsumerStatefulWidget {
  const MaterialTransactionsScreen({super.key});

  @override
  ConsumerState<MaterialTransactionsScreen> createState() => _MaterialTransactionsScreenState();
}

class _MaterialTransactionsScreenState extends ConsumerState<MaterialTransactionsScreen> {
  String _selectedType = 'all';

  void _showConfirmReceiptDialog(BuildContext context, MaterialTransactionModel dispatchTx) {
    final noteCtrl = TextEditingController(text: 'Received in good condition.');
    bool isProcessing = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.inventory_outlined, color: AppColors.meditationGreen),
                  SizedBox(width: 8),
                  Text('Confirm Material Receipt (ପ୍ରାପ୍ତି ସ୍ୱୀକାର)'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Confirm receipt of ${dispatchTx.quantity} units of ${dispatchTx.material?.name ?? "Material"} in ${dispatchTx.toDistrict}?'),
                  const SizedBox(height: 8),
                  const Text(
                    'Confirming receipt will automatically add these items to your available local inventory.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Receipt Note (ଇଚ୍ଛାଧୀନ)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isProcessing ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.meditationGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isProcessing
                      ? null
                      : () async {
                          setDialogState(() => isProcessing = true);
                          try {
                            final res = await ref.read(materialsServiceProvider).confirmReceipt(
                                  dispatchTransactionId: dispatchTx.id,
                                  note: noteCtrl.text.trim(),
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ref.invalidate(materialTransactionsListProvider);
                              ref.invalidate(materialStockListProvider);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.meditationGreen,
                                  content: Text(res['message'] as String? ?? 'Receipt confirmed successfully!'),
                                ),
                              );
                            }
                          } on Failure catch (e) {
                            setDialogState(() => isProcessing = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)),
                              );
                            }
                          }
                        },
                  child: isProcessing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Confirm Receipt'),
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

    final txAsync = ref.watch(materialTransactionsListProvider);

    return AppScaffold(
      title: 'Movement History (ଚଳନ ବିବରଣୀ)',
      actions: [
        IconButton(
          icon: const Icon(Icons.inventory_2_outlined),
          tooltip: 'Stock Overview',
          onPressed: () => context.go(RoutePaths.materialStock),
        ),
      ],
      child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(materialTransactionsListProvider),
        child: Column(
          children: [
            // Transaction Type Filters
            Container(
              color: AppColors.surfaceLight,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('all', 'All Movements (ସବୁ)'),
                    _buildFilterChip(MaterialTransactionModel.typeDispatched, 'Dispatched (ପଠାଗଲା)'),
                    _buildFilterChip(MaterialTransactionModel.typeReceived, 'Received (ପ୍ରାପ୍ତ)'),
                    _buildFilterChip(MaterialTransactionModel.typeStockAdded, 'Added (+ଯୋଗ)'),
                    _buildFilterChip(MaterialTransactionModel.typeAdjusted, 'Adjusted (ସଂଶୋଧିତ)'),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),

            // Transactions List
            Expanded(
              child: txAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading transactions: $e')),
                data: (transactions) {
                  final filtered = _selectedType == 'all'
                      ? transactions
                      : transactions.where((t) => t.transactionType == _selectedType).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      padding: AppDimensions.screenPadding,
                      children: [
                        EmptyStateCard(
                          icon: Icons.history_outlined,
                          title: 'No Movements Recorded',
                          message: _selectedType == 'all'
                              ? 'No material movements or dispatches recorded yet.'
                              : 'No movements in "$_selectedType" category.',
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _buildTransactionCard(item, user);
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

  Widget _buildFilterChip(String key, String label) {
    final isSelected = _selectedType == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: AppColors.saffronContainer,
        labelStyle: TextStyle(
          color: isSelected ? AppColors.saffronPrimary : AppColors.textPrimary,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12.5,
        ),
        onSelected: (_) => setState(() => _selectedType = key),
      ),
    );
  }

  Widget _buildTransactionCard(MaterialTransactionModel item, dynamic user) {
    final mat = item.material;

    // Check if current user is the recipient of a dispatched shipment
    final isDispatched = item.transactionType == MaterialTransactionModel.typeDispatched;
    final isRecipient = user != null &&
        (user.isStateAdmin == true ||
            (item.toCenterId != null && user.assignedCenterId == item.toCenterId) ||
            (item.toCenterId == null && user.assignedDistrict == item.toDistrict));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0.8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _getTypeColor(item.transactionType).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _getTypeIcon(item.transactionType),
                    color: _getTypeColor(item.transactionType),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mat?.name ?? 'Material Stock Movement',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.routeDescription,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.saffronPrimary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getTypeColor(item.transactionType).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _getTypeColor(item.transactionType)),
                  ),
                  child: Text(
                    item.transactionTypeLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _getTypeColor(item.transactionType),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Quantity: ${item.quantity} ${mat?.unitLabel ?? "units"}',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                ),
                Text(
                  'Recorded by: ${item.recordedByName ?? "Admin"}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                ),
              ],
            ),
            if (item.note != null && item.note!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Note: ${item.note}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  '${item.createdAt.day}/${item.createdAt.month}/${item.createdAt.year} ${item.createdAt.hour.toString().padLeft(2, "0")}:${item.createdAt.minute.toString().padLeft(2, "0")}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                ),
                if (isDispatched && isRecipient) ...[
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Confirm Receipt (ପ୍ରାପ୍ତି ସ୍ୱୀକାର)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.meditationGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    onPressed: () => _showConfirmReceiptDialog(context, item),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case MaterialTransactionModel.typeStockAdded:
        return AppColors.meditationGreen;
      case MaterialTransactionModel.typeDispatched:
        return AppColors.saffronPrimary;
      case MaterialTransactionModel.typeReceived:
        return Colors.blue.shade700;
      case MaterialTransactionModel.typeAdjusted:
        return Colors.purple.shade700;
      case MaterialTransactionModel.typeReturned:
        return Colors.amber.shade900;
      default:
        return Colors.grey.shade700;
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case MaterialTransactionModel.typeStockAdded:
        return Icons.add_box_outlined;
      case MaterialTransactionModel.typeDispatched:
        return Icons.local_shipping_outlined;
      case MaterialTransactionModel.typeReceived:
        return Icons.inventory_outlined;
      case MaterialTransactionModel.typeAdjusted:
        return Icons.tune;
      case MaterialTransactionModel.typeReturned:
        return Icons.replay;
      default:
        return Icons.swap_horiz;
    }
  }
}
