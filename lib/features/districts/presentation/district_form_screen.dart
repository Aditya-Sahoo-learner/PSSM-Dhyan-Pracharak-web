// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - ADD / EDIT DISTRICT FORM SCREEN
// ==============================================================================
//
// What this file does:
// Form to register a new district or update an existing district's operational info:
// - State Admin: Full access (create, rename, change code, headquarters, lead, status).
// - District Lead: Edit operational info (headquarters, contact number, email, notes)
//   for their assigned district only. Name, code, and status are locked.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/district_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/districts_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';

class DistrictFormScreen extends ConsumerStatefulWidget {
  final DistrictModel? initialDistrict;

  const DistrictFormScreen({super.key, this.initialDistrict});

  @override
  ConsumerState<DistrictFormScreen> createState() => _DistrictFormScreenState();
}

class _DistrictFormScreenState extends ConsumerState<DistrictFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _codeController;
  late TextEditingController _hqController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _notesController;

  late String _selectedStatus;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialDistrict != null;

  @override
  void initState() {
    super.initState();
    final d = widget.initialDistrict;

    _nameController = TextEditingController(text: d?.name ?? '');
    _codeController = TextEditingController(text: d?.code ?? '');
    _hqController = TextEditingController(text: d?.headquarters ?? '');
    _phoneController = TextEditingController(text: d?.contactNumber ?? '');
    _emailController = TextEditingController(text: d?.email ?? '');
    _notesController = TextEditingController(text: d?.notes ?? '');

    _selectedStatus = d?.status ?? 'active';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _hqController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _autoGenerateCode(String name) {
    if (_isEditing) return;
    final clean = name.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
    if (clean.length >= 3) {
      _codeController.text = 'OD-${clean.substring(0, 3)}';
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final name = _nameController.text.trim();
      final code = _codeController.text.trim().toUpperCase();
      final hq = _hqController.text.trim().isEmpty ? null : _hqController.text.trim();
      final phone = _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim();
      final email = _emailController.text.trim().isEmpty ? null : _emailController.text.trim();
      final notes = _notesController.text.trim().isEmpty ? null : _notesController.text.trim();

      final service = ref.read(districtsServiceProvider);

      if (_isEditing) {
        await service.updateDistrict(
          id: widget.initialDistrict!.id,
          name: name,
          code: code,
          headquarters: hq,
          contactNumber: phone,
          email: email,
          notes: notes,
          status: _selectedStatus,
        );
      } else {
        await service.createDistrict(
          name: name,
          code: code,
          headquarters: hq,
          contactNumber: phone,
          email: email,
          notes: notes,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditing
                ? 'District "$name" updated successfully.'
                : 'District "$name" registered successfully.'),
            backgroundColor: AppColors.alertSuccess,
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RoutePaths.districts);
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final isStateAdmin = currentUser?.isStateAdmin ?? false;

    // District Lead cannot alter name, code, or status
    final canEditAdminFields = isStateAdmin;

    return AppScaffold(
      title: _isEditing ? 'Edit District (${widget.initialDistrict!.name})' : 'Add New District',
      child: Form(
        key: _formKey,
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.alertError.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.alertError),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.alertError, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 13, color: AppColors.alertError),
                      ),
                    ),
                  ],
                ),
              ),

            // District Name
            TextFormField(
              controller: _nameController,
              enabled: canEditAdminFields,
              decoration: InputDecoration(
                labelText: 'District Name (ଜିଲ୍ଲା ନାମ) *',
                hintText: 'e.g. Khordha, Cuttack, Puri',
                prefixIcon: const Icon(Icons.map_outlined),
                suffixIcon: !canEditAdminFields ? const Icon(Icons.lock, size: 16) : null,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'District name is required';
                return null;
              },
              onChanged: (val) {
                if (!_isEditing && _codeController.text.isEmpty) {
                  _autoGenerateCode(val);
                }
              },
            ),
            const SizedBox(height: 14),

            // District Code
            TextFormField(
              controller: _codeController,
              enabled: canEditAdminFields,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'District Code (e.g. OD-KHO) *',
                hintText: 'Unique 3-6 char code',
                prefixIcon: const Icon(Icons.tag),
                suffixIcon: !canEditAdminFields ? const Icon(Icons.lock, size: 16) : null,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'District code is required';
                if (!v.toUpperCase().startsWith('OD-') && v.length < 3) {
                  return 'Please use format like OD-KHO';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Headquarters / Main Location
            TextFormField(
              controller: _hqController,
              decoration: const InputDecoration(
                labelText: 'Headquarters / Main Location (ମୁଖ୍ୟ କାର୍ଯ୍ୟାଳୟ)',
                hintText: 'e.g. Bhubaneswar, Cuttack City',
                prefixIcon: Icon(Icons.location_city),
              ),
            ),
            const SizedBox(height: 14),

            // Contact Number
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'District Helpline / Contact Number',
                hintText: '10-digit mobile number',
                prefixIcon: Icon(Icons.phone),
              ),
              validator: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  final clean = v.trim().replaceAll(RegExp(r'\D'), '');
                  if (clean.length < 10) return 'Enter a valid 10-digit phone number';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Email
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'District Official Email',
                hintText: 'e.g. khordha@pssmo.org',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  if (!v.contains('@') || !v.contains('.')) return 'Enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Status Dropdown
            DropdownButtonFormField<String>(
              initialValue: _selectedStatus,
              decoration: InputDecoration(
                labelText: 'District Status (ସ୍ଥିତି)',
                prefixIcon: const Icon(Icons.tune),
                suffixIcon: !canEditAdminFields ? const Icon(Icons.lock, size: 16) : null,
              ),
              items: const [
                DropdownMenuItem(value: 'active', child: Text('Active (କାର୍ଯ୍ୟକ୍ଷମ)')),
                DropdownMenuItem(value: 'inactive', child: Text('Inactive (ନିଷ୍କ୍ରିୟ)')),
              ],
              onChanged: canEditAdminFields
                  ? (val) {
                      if (val != null) setState(() => _selectedStatus = val);
                    }
                  : null,
            ),
            const SizedBox(height: 14),

            // Operational Notes
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Operational Notes (ମନ୍ତବ୍ୟ)',
                hintText: 'Notes on district coordination, coverage, or centers setup...',
                prefixIcon: Icon(Icons.note_alt_outlined),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),

            // Save Button
            AppButton(
              label: _isEditing ? 'Save District Changes' : 'Register District',
              isLoading: _isSaving,
              icon: Icons.check_circle_outline,
              onPressed: _handleSave,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

