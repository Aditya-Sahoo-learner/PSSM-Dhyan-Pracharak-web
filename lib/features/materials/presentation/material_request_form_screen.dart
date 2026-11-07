// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - SUBMIT MATERIAL REQUISITION SCREEN
// ==============================================================================
//
// What this file does:
// Allows authorized District Coordinators, Center In-charges, and State Admins
// to submit a requisition for meditation literature, banners, or pyramid materials.
//
// Security & Role boundaries:
// - District Coordinators are strictly locked to their assigned district.
// - Center In-charges are locked to their assigned Kendra.
// - State Admins can requisition materials for any district in Odisha.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/material_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/materials_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';

class MaterialRequestFormScreen extends ConsumerStatefulWidget {
  final MaterialModel? initialMaterial;

  const MaterialRequestFormScreen({super.key, this.initialMaterial});

  @override
  ConsumerState<MaterialRequestFormScreen> createState() => _MaterialRequestFormScreenState();
}

class _MaterialRequestFormScreenState extends ConsumerState<MaterialRequestFormScreen> {
  final _formKey = GlobalKey<FormState>();

  String? _selectedMaterialId;
  final _quantityController = TextEditingController(text: '20');
  final _purposeController = TextEditingController();
  late String _selectedDistrict;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedMaterialId = widget.initialMaterial?.id;
    final user = ref.read(currentUserProfileProvider).valueOrNull;
    _selectedDistrict = user?.assignedDistrict ?? AppConstants.odishaDistricts.first;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _purposeController.dispose();
    super.dispose();
  }

  Future<void> _submitRequest() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMaterialId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: AppColors.alertError, content: Text('Please select a material.')),
      );
      return;
    }

    // Confirmation dialog before submission
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Requisition (ଅନୁରୋଧ ନିଶ୍ଚିତ କରନ୍ତୁ)'),
        content: Text(
          'Submit request for ${_quantityController.text} units to $_selectedDistrict?\nThis requisition will be reviewed by the State Administration.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.saffronPrimary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Submit Request'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSubmitting = true);
    final user = ref.read(currentUserProfileProvider).valueOrNull;

    try {
      await ref.read(materialsServiceProvider).submitMaterialRequest(
            materialId: _selectedMaterialId!,
            requestedQuantity: int.parse(_quantityController.text),
            district: _selectedDistrict,
            centerId: user?.assignedCenterId,
            purpose: _purposeController.text.trim(),
          );

      if (!mounted) return;
      ref.invalidate(materialRequestsListProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.meditationGreen,
          content: Text('Material requisition submitted successfully!'),
        ),
      );
      context.go(RoutePaths.materialRequests);
    } on Failure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.valueOrNull;
    final materialsAsync = ref.watch(materialsCatalogueProvider);
    final materials = materialsAsync.valueOrNull ?? [];

    final isDistrictLocked = user != null && !user.isStateAdmin && user.assignedDistrict != null;

    return AppScaffold(
      title: 'Submit Material Request (ସାମଗ୍ରୀ ଅନୁରୋଧ)',
      child: ListView(
        padding: AppDimensions.screenPadding,
        children: [
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Requester Info Banner
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.saffronContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person_pin_outlined, color: AppColors.saffronPrimary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.fullName ?? 'Coordinator',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                                Text(
                                  '${user?.role?.displayName ?? "Coordinator"} • ${user?.assignedDistrict ?? "Odisha State Level"}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 1. Select Material
                    DropdownButtonFormField<String>(
                      initialValue: _selectedMaterialId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Material / Literature (ସାମଗ୍ରୀ ବାଛନ୍ତୁ) *',
                        prefixIcon: Icon(Icons.library_books_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: materials.map((m) {
                        return DropdownMenuItem(
                          value: m.id,
                          child: Text('${m.name} (${m.unitLabel})', overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _selectedMaterialId = val);
                      },
                      validator: (val) => val == null ? 'Please choose a material' : null,
                    ),
                    const SizedBox(height: 16),

                    // 2. Quantity
                    TextFormField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Quantity Requested (ଆବଶ୍ୟକ ସଂଖ୍ୟା) *',
                        hintText: 'e.g. 50',
                        prefixIcon: Icon(Icons.pin_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        final n = int.tryParse(val ?? '');
                        if (n == null || n <= 0) return 'Please enter a valid quantity of 1 or more';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 3. District (Locked for District Coordinators & Centers)
                    if (isDistrictLocked) ...[
                      TextFormField(
                        initialValue: _selectedDistrict,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Assigned District (ଆପଣଙ୍କ ଜିଲ୍ଲା)',
                          prefixIcon: Icon(Icons.location_city_outlined),
                          suffixIcon: Icon(Icons.lock_outline, size: 18),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ] else ...[
                      DropdownButtonFormField<String>(
                        initialValue: _selectedDistrict,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Target District (ଜିଲ୍ଲା) *',
                          prefixIcon: Icon(Icons.location_city_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: AppConstants.odishaDistricts.map((d) {
                          return DropdownMenuItem(value: d, child: Text(d));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedDistrict = val);
                        },
                      ),
                    ],
                    const SizedBox(height: 16),

                    // 4. Purpose / Meditation Camp Details
                    TextFormField(
                      controller: _purposeController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Outreach Purpose / Event Details (ଉଦ୍ଦେଶ୍ୟ) *',
                        hintText: 'Explain which village camp, school workshop, or kendra distribution this stock is for...',
                        prefixIcon: Icon(Icons.notes_outlined),
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please specify the outreach purpose' : null,
                    ),
                    const SizedBox(height: 24),

                    // Submit Button
                    AppButton(
                      label: 'Submit Requisition (ଅନୁରୋଧ ଦାଖଲ)',
                      icon: Icons.send_rounded,
                      isLoading: _isSubmitting,
                      onPressed: _submitRequest,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
