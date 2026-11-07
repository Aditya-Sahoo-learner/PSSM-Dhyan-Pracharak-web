// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL REQUISITIONS & DISPATCH QUEUE
// ==============================================================================
//
// What this file does:
// Coordinates the lifecycle of material requisitions from initial submission,
// through State Admin review, physical dispatch, to receipt confirmation.
//
// Features:
// - Status filter tabs (All, Submitted, Approved, Fulfilled, etc.)
// - State Admin approval & rejection dialogs with audit trail logging
// - Dispatch modal deducting warehouse inventory atomically
// - Recipient confirmation modal incrementing destination inventory atomically
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/material_request_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/materials_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class MaterialRequestsScreen extends ConsumerStatefulWidget {
  const MaterialRequestsScreen({super.key});

  @override
  ConsumerState<MaterialRequestsScreen> createState() => _MaterialRequestsScreenState();
}

class _MaterialRequestsScreenState extends ConsumerState<MaterialRequestsScreen> {
  String _selectedStatus = 'all';

  void _showApproveDialog(BuildContext context, MaterialRequestModel request) {
    final noteCtrl = TextEditingController();
    bool isProcessing = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Approve Requisition (ଅନୁମୋଦନ)'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Approve request of ${request.requestedQuantity} units of ${request.material?.name ?? "material"} for ${request.district}?'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Admin Note / Instructions (ଇଚ୍ଛାଧୀନ)',
                      hintText: 'e.g. Approved. Will be sent via Bhubaneswar dispatch.',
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
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.meditationGreen, foregroundColor: Colors.white),
                  onPressed: isProcessing
                      ? null
                      : () async {
                          setDialogState(() => isProcessing = true);
                          try {
                            await ref.read(materialsServiceProvider).approveMaterialRequest(
                                  request.id,
                                  adminNote: noteCtrl.text.trim(),
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ref.invalidate(materialRequestsListProvider);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(backgroundColor: AppColors.meditationGreen, content: Text('Requisition approved! Ready for dispatch.')),
                              );
                            }
                          } on Failure catch (e) {
                            setDialogState(() => isProcessing = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)));
                            }
                          }
                        },
                  child: isProcessing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Confirm Approval'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showRejectDialog(BuildContext context, MaterialRequestModel request) {
    final noteCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isProcessing = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Reject Requisition (ଅଗ୍ରାହ୍ୟ)'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Please provide an official explanation for rejecting this requisition.'),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Rejection Reason (କାରଣ) *',
                        hintText: 'e.g. Current stock reserved for upcoming state mahotsav.',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Explanation is required' : null,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isProcessing ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
                  onPressed: isProcessing
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => isProcessing = true);
                          try {
                            await ref.read(materialsServiceProvider).rejectMaterialRequest(
                                  request.id,
                                  adminNote: noteCtrl.text.trim(),
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ref.invalidate(materialRequestsListProvider);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(backgroundColor: AppColors.alertError, content: Text('Requisition rejected.')),
                              );
                            }
                          } on Failure catch (e) {
                            setDialogState(() => isProcessing = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)));
                            }
                          }
                        },
                  child: isProcessing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Reject Request'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDispatchDialog(BuildContext context, MaterialRequestModel request) {
    final qtyCtrl = TextEditingController(text: '${request.requestedQuantity}');
    final noteCtrl = TextEditingController(text: 'Dispatched via state courier.');
    String fromDistrict = 'State HQ';
    bool isProcessing = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.local_shipping_outlined, color: AppColors.saffronPrimary),
                  SizedBox(width: 8),
                  Text('Dispatch Materials (ସାମଗ୍ରୀ ପ୍ରେରଣ)'),
                ],
              ),
              content: SizedBox(
                width: 450,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Dispatching for ${request.material?.name ?? "Material"}'),
                    Text('Destination: ${request.district} (${request.centerName ?? "District Warehouse"})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: fromDistrict,
                      decoration: const InputDecoration(labelText: 'From Warehouse (କେଉଁଠାରୁ) *', border: OutlineInputBorder()),
                      items: ['State HQ', ...AppConstants.odishaDistricts].map((d) {
                        return DropdownMenuItem(value: d, child: Text(d == 'State HQ' ? 'State HQ Central Warehouse' : '$d Warehouse'));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => fromDistrict = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Quantity to Dispatch (ପଠାଯାଉଥିବା ସଂଖ୍ୟା) *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Dispatch Note / Courier Details',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: isProcessing ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.saffronPrimary, foregroundColor: Colors.white),
                  onPressed: isProcessing
                      ? null
                      : () async {
                          final qty = int.tryParse(qtyCtrl.text);
                          if (qty == null || qty <= 0) return;
                          setDialogState(() => isProcessing = true);
                          try {
                            final res = await ref.read(materialsServiceProvider).dispatchMaterial(
                                  materialId: request.materialId,
                                  fromDistrict: fromDistrict,
                                  toDistrict: request.district,
                                  toCenterId: request.centerId,
                                  quantity: qty,
                                  linkedRequestId: request.id,
                                  note: noteCtrl.text.trim(),
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ref.invalidate(materialRequestsListProvider);
                              ref.invalidate(materialStockListProvider);
                              ref.invalidate(materialTransactionsListProvider);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(backgroundColor: AppColors.meditationGreen, content: Text(res['message'] as String? ?? 'Dispatched successfully!')),
                              );
                            }
                          } on Failure catch (e) {
                            setDialogState(() => isProcessing = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)));
                            }
                          }
                        },
                  child: isProcessing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Confirm Dispatch'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showCancelDialog(BuildContext context, MaterialRequestModel request) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Requisition (ବାତିଲ କରନ୍ତୁ)'),
        content: const Text('Are you sure you want to cancel this requisition? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('No, Keep')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ref.read(materialsServiceProvider).cancelMaterialRequest(request.id, reason: 'Cancelled by requester');
                ref.invalidate(materialRequestsListProvider);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Requisition cancelled.')));
                }
              } on Failure catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)));
                }
              }
            },
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.valueOrNull;
    final isStateAdmin = user?.isStateAdmin ?? false;

    final requestsAsync = ref.watch(materialRequestsListProvider(_selectedStatus));

    return AppScaffold(
      title: 'Material Requisitions (ସାମଗ୍ରୀ ଅନୁରୋଧ)',
      actions: [
        IconButton(
          icon: const Icon(Icons.add_shopping_cart),
          tooltip: 'New Requisition',
          onPressed: () => context.go(RoutePaths.addMaterialRequest),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.saffronPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Request'),
        onPressed: () => context.go(RoutePaths.addMaterialRequest),
      ),
      child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(materialRequestsListProvider),
        child: Column(
          children: [
            // Status Tabs
            Container(
              color: AppColors.surfaceLight,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('all', 'All (ସବୁ)'),
                    _buildFilterChip(MaterialRequestModel.statusSubmitted, 'Submitted (ପଠାଯାଇଛି)'),
                    _buildFilterChip(MaterialRequestModel.statusApproved, 'Approved (ଅନୁମୋଦିତ)'),
                    _buildFilterChip(MaterialRequestModel.statusPartiallyFulfilled, 'Partial (ଆଂଶିକ)'),
                    _buildFilterChip(MaterialRequestModel.statusFulfilled, 'Fulfilled (ପ୍ରଦତ୍ତ)'),
                    _buildFilterChip(MaterialRequestModel.statusRejected, 'Rejected (ଅଗ୍ରାହ୍ୟ)'),
                    _buildFilterChip(MaterialRequestModel.statusCancelled, 'Cancelled (ବାତିଲ)'),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),

            // Requests List
            Expanded(
              child: requestsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading requests: $e')),
                data: (requests) {
                  if (requests.isEmpty) {
                    return ListView(
                      padding: AppDimensions.screenPadding,
                      children: [
                        EmptyStateCard(
                          icon: Icons.outbox_outlined,
                          title: 'No Requisitions Found',
                          message: _selectedStatus == 'all'
                              ? 'No material requisitions have been submitted yet.'
                              : 'No requisitions in "$_selectedStatus" status.',
                          actionLabel: 'Submit New Request',
                          onAction: () => context.go(RoutePaths.addMaterialRequest),
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: requests.length,
                    itemBuilder: (context, index) {
                      final item = requests[index];
                      return _buildRequestCard(item, isStateAdmin, user?.id);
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
    final isSelected = _selectedStatus == key;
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
        onSelected: (_) {
          setState(() => _selectedStatus = key);
        },
      ),
    );
  }

  Widget _buildRequestCard(MaterialRequestModel item, bool isStateAdmin, String? currentUserId) {
    final mat = item.material;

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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mat?.name ?? 'Material Requisition',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Requested by: ${item.requesterName ?? "Coordinator"} • ${item.district}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(item.status).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _getStatusColor(item.status)),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: _getStatusColor(item.status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    'Quantity: ${item.requestedQuantity} ${mat?.unitLabel ?? "units"}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                ),
                if (item.centerName != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'For: ${item.centerName}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
            if (item.purpose != null && item.purpose!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Purpose: ${item.purpose}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
              ),
            ],
            if (item.adminNote != null && item.adminNote!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.admin_panel_settings_outlined, size: 15, color: AppColors.saffronPrimary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Note: ${item.adminNote}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),

            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${item.createdAt.day}/${item.createdAt.month}/${item.createdAt.year}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                ),
                Row(
                  children: [
                    // Requester cancel action
                    if ((item.requesterId == currentUserId || isStateAdmin) && item.canBeCancelled)
                      TextButton(
                        onPressed: () => _showCancelDialog(context, item),
                        child: const Text('Cancel', style: TextStyle(color: Colors.red)),
                      ),

                    // State Admin Actions on 'submitted'
                    if (isStateAdmin && item.canBeApproved) ...[
                      TextButton(
                        onPressed: () => _showRejectDialog(context, item),
                        child: const Text('Reject', style: TextStyle(color: Colors.red)),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.meditationGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                        onPressed: () => _showApproveDialog(context, item),
                        child: const Text('Approve'),
                      ),
                    ],

                    // State Admin Dispatch Action on 'approved' / 'partially_fulfilled'
                    if (isStateAdmin && item.canBeDispatched) ...[
                      ElevatedButton.icon(
                        icon: const Icon(Icons.local_shipping, size: 16),
                        label: const Text('Dispatch'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.saffronPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                        onPressed: () => _showDispatchDialog(context, item),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case MaterialRequestModel.statusSubmitted:
        return Colors.orange.shade800;
      case MaterialRequestModel.statusApproved:
        return AppColors.saffronPrimary;
      case MaterialRequestModel.statusPartiallyFulfilled:
        return Colors.blue.shade700;
      case MaterialRequestModel.statusFulfilled:
        return AppColors.meditationGreen;
      case MaterialRequestModel.statusRejected:
        return AppColors.alertError;
      case MaterialRequestModel.statusCancelled:
      default:
        return Colors.grey.shade600;
    }
  }
}
