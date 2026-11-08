// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - ASSIGN CENTER IN-CHARGE DIALOG
// ==============================================================================
//
// What this file does:
// Modal dialog allowing authorized coordinators (State Admin or District Lead)
// to assign or unassign a Centre In-charge for a meditation center:
// - Validates that the selected candidate holds the `center_incharge` role.
// - Enforces that a candidate cannot be assigned to multiple active centers.
// - Records the assignment history atomically with timestamp, assigner, & notes.
// - Prevents self-assignment.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../models/center_model.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../shared/widgets/app_button.dart';

class AssignInchargeDialog extends ConsumerStatefulWidget {
  final CenterModel center;

  const AssignInchargeDialog({super.key, required this.center});

  static Future<bool?> show(BuildContext context, CenterModel center) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AssignInchargeDialog(center: center),
    );
  }

  @override
  ConsumerState<AssignInchargeDialog> createState() => _AssignInchargeDialogState();
}

class _AssignInchargeDialogState extends ConsumerState<AssignInchargeDialog> {
  final _notesController = TextEditingController();
  String? _selectedUserId;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleAssign() async {
    if (_selectedUserId == null) {
      setState(() => _errorMessage = 'Please select a Centre In-charge candidate.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(centersServiceProvider).assignCenterIncharge(
            centerId: widget.center.id,
            inchargeId: _selectedUserId!,
            notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Centre In-charge assigned successfully!'),
            backgroundColor: AppColors.alertSuccess,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleRemove() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Centre In-charge?'),
        content: Text(
          'Are you sure you want to unassign ${widget.center.inchargeName ?? 'the current in-charge'} from "${widget.center.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertError,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(centersServiceProvider).removeCenterIncharge(
            centerId: widget.center.id,
            reason: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Centre In-charge removed from this center.'),
            backgroundColor: AppColors.alertSuccess,
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProfileProvider).valueOrNull;
    final currentUserId = currentUser?.id;

    // Fetch eligible incharge candidates for this district
    final eligibleAsync = ref.watch(eligibleInchargesProvider(widget.center.district));

    final hasCurrentIncharge = widget.center.inchargeId != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.saffronContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.manage_accounts_rounded, color: AppColors.saffronPrimary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Assign Centre In-Charge',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                        Text(
                          widget.center.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const Divider(height: 24),

              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.alertError.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.alertError),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: AppColors.alertError, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(fontSize: 12, color: AppColors.alertError),
                        ),
                      ),
                    ],
                  ),
                ),

              // Current In-charge Display
              if (hasCurrentIncharge) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.person, color: AppColors.saffronPrimary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current Centre In-Charge:',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            Text(
                              widget.center.inchargeName ?? 'Assigned In-charge',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.person_remove_outlined, size: 16, color: AppColors.alertError),
                        label: const Text('Unassign', style: TextStyle(color: AppColors.alertError, fontSize: 12)),
                        onPressed: _isSubmitting ? null : _handleRemove,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Select New In-Charge
              const Text(
                'Select Centre In-Charge (କେନ୍ଦ୍ର ଦାୟିତ୍ୱଧାରୀ):',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),

              eligibleAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => Text(
                  'Error loading candidates: ${err.toString().replaceAll('Exception: ', '')}',
                  style: const TextStyle(color: AppColors.alertError, fontSize: 12),
                ),
                data: (candidates) {
                  // Filter out candidates that shouldn't be selected:
                  // 1. Current incharge of this center
                  // 2. Self if logged in user is center incharge
                  final validCandidates = candidates.where((c) {
                    if (c.id == widget.center.inchargeId) return false;
                    if (c.id == currentUserId && currentUser?.isCenterInCharge == true) return false;
                    return true;
                  }).toList();

                  if (validCandidates.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'No other available candidates with role "Centre In-charge" found for this district.',
                        style: TextStyle(fontSize: 12, color: Colors.brown),
                      ),
                    );
                  }

                  return DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _selectedUserId,
                    hint: const Text('Choose eligible Centre In-charge...'),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.person_search),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: validCandidates.map((c) {
                      return DropdownMenuItem<String>(
                        value: c.id,
                        child: Text(
                          '${c.fullName} (${c.phoneNumber ?? c.email})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedUserId = val;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 14),

              // Assignment Notes
              TextField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Assignment Notes (Optional)',
                  hintText: 'e.g. Appointed as per District Committee decision',
                  prefixIcon: Icon(Icons.note_alt_outlined),
                ),
              ),
              const SizedBox(height: 20),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    label: hasCurrentIncharge ? 'Reassign In-Charge' : 'Assign In-Charge',
                    isLoading: _isSubmitting,
                    icon: Icons.check,
                    onPressed: _selectedUserId == null ? null : _handleAssign,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

