// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIALS CATALOGUE SCREEN
// ==============================================================================
//
// What this file does:
// Displays the official catalogue of PSSM Odisha meditation books, pamphlets,
// pyramid caps, posters, and banners.
//
// Features:
// - Search by material name
// - Filter by material category (Books, Pamphlets, Caps, Posters, Banners, etc.)
// - View unit of measure, language, and low-stock threshold
// - State Admins can add new materials to the statewide catalogue
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/material_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/materials_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class MaterialsCatalogueScreen extends ConsumerStatefulWidget {
  const MaterialsCatalogueScreen({super.key});

  @override
  ConsumerState<MaterialsCatalogueScreen> createState() => _MaterialsCatalogueScreenState();
}

class _MaterialsCatalogueScreenState extends ConsumerState<MaterialsCatalogueScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddMaterialDialog(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final thresholdCtrl = TextEditingController(text: '50');
    String selectedCategory = MaterialModel.categoryBooks;
    String selectedLanguage = MaterialModel.langOdia;
    String selectedUnit = MaterialModel.unitPieces;
    bool isSaving = false;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.library_books, color: AppColors.saffronPrimary),
                  SizedBox(width: 8),
                  Text('Add Material (ନୂତନ ସାମଗ୍ରୀ)'),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Material Name (ସାମଗ୍ରୀ ନାମ) *',
                            hintText: 'e.g. Dhyana O Manava Jeevana',
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty ? 'Please enter material name' : null,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedCategory,
                          decoration: const InputDecoration(
                            labelText: 'Category (ବିଭାଗ) *',
                            border: OutlineInputBorder(),
                          ),
                          items: MaterialModel.allCategories.map((c) {
                            return DropdownMenuItem(
                              value: c,
                              child: Text(MaterialModel(id: '', name: '', category: c, language: '', unitOfMeasure: '', createdAt: DateTime.now(), updatedAt: DateTime.now()).categoryLabel),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => selectedCategory = val);
                          },
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: selectedLanguage,
                                decoration: const InputDecoration(
                                  labelText: 'Language (ଭାଷା) *',
                                  border: OutlineInputBorder(),
                                ),
                                items: MaterialModel.allLanguages.map((l) {
                                  return DropdownMenuItem(
                                    value: l,
                                    child: Text(MaterialModel(id: '', name: '', category: '', language: l, unitOfMeasure: '', createdAt: DateTime.now(), updatedAt: DateTime.now()).languageLabel),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setDialogState(() => selectedLanguage = val);
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: selectedUnit,
                                decoration: const InputDecoration(
                                  labelText: 'Unit (ମାପ) *',
                                  border: OutlineInputBorder(),
                                ),
                                items: MaterialModel.allUnits.map((u) {
                                  return DropdownMenuItem(
                                    value: u,
                                    child: Text(MaterialModel(id: '', name: '', category: '', language: '', unitOfMeasure: u, createdAt: DateTime.now(), updatedAt: DateTime.now()).unitLabel),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setDialogState(() => selectedUnit = val);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: thresholdCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Minimum Alert Threshold (ନ୍ୟୁନତମ ସୀମା) *',
                            hintText: '50',
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) {
                            final n = int.tryParse(val ?? '');
                            if (n == null || n < 0) return 'Enter a valid positive number';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: descCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Description (ବିବରଣୀ - ଇଚ୍ଛାଧୀନ)',
                            border: OutlineInputBorder(),
                          ),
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
                          setDialogState(() => isSaving = true);
                          try {
                            await ref.read(materialsServiceProvider).createMaterial(
                                  name: nameCtrl.text,
                                  category: selectedCategory,
                                  language: selectedLanguage,
                                  unitOfMeasure: selectedUnit,
                                  minimumStockLevel: int.parse(thresholdCtrl.text),
                                  description: descCtrl.text,
                                );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ref.invalidate(materialsCatalogueProvider);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  backgroundColor: AppColors.meditationGreen,
                                  content: Text('Material added to catalogue successfully!'),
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
                      : const Text('Add Material'),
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

    final materialsAsync = ref.watch(materialsCatalogueProvider);

    return AppScaffold(
      title: 'Materials Catalogue (ସାମଗ୍ରୀ ତାଲିକା)',
      actions: [
        IconButton(
          icon: const Icon(Icons.inventory_2_outlined),
          tooltip: 'Stock Overview',
          onPressed: () => context.go(RoutePaths.materialStock),
        ),
        IconButton(
          icon: const Icon(Icons.outbox_outlined),
          tooltip: 'Material Requests',
          onPressed: () => context.go(RoutePaths.materialRequests),
        ),
      ],
      floatingActionButton: isStateAdmin
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.saffronPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add Material'),
              onPressed: () => _showAddMaterialDialog(context),
            )
          : null,
      child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(materialsCatalogueProvider),
        child: Column(
          children: [
            // Search and Category Filter
            Container(
              color: AppColors.surfaceLight,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search books, pamphlets, caps, posters...',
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
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('all', 'All (ସବୁ)'),
                        _buildFilterChip(MaterialModel.categoryBooks, 'Books (ପୁସ୍ତକ)'),
                        _buildFilterChip(MaterialModel.categoryPamphlets, 'Pamphlets (ପତ୍ରିକା)'),
                        _buildFilterChip(MaterialModel.categoryCaps, 'Caps (ଟୋପି)'),
                        _buildFilterChip(MaterialModel.categoryPosters, 'Posters (ପୋଷ୍ଟର)'),
                        _buildFilterChip(MaterialModel.categoryBanners, 'Banners (ବ୍ୟାନର)'),
                        _buildFilterChip(MaterialModel.categoryAudioVideo, 'Audio/Video'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Content List
            Expanded(
              child: materialsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading materials: $e')),
                data: (materials) {
                  final query = _searchController.text.trim().toLowerCase();
                  final filtered = materials.where((m) {
                    final matchesCat = _selectedCategory == 'all' || m.category == _selectedCategory;
                    final matchesQuery = query.isEmpty ||
                        m.name.toLowerCase().contains(query) ||
                        (m.description?.toLowerCase().contains(query) ?? false);
                    return matchesCat && matchesQuery;
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      padding: AppDimensions.screenPadding,
                      children: [
                        EmptyStateCard(
                          icon: Icons.menu_book_outlined,
                          title: 'No Materials Found',
                          message: query.isNotEmpty
                              ? 'No materials matched "$query".'
                              : 'No materials listed in this category yet.',
                          actionLabel: isStateAdmin ? 'Add First Material' : null,
                          onAction: isStateAdmin ? () => _showAddMaterialDialog(context) : null,
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _buildMaterialCard(item, isStateAdmin);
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
    final isSelected = _selectedCategory == key;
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
        onSelected: (selected) {
          setState(() {
            _selectedCategory = key;
          });
        },
      ),
    );
  }

  Widget _buildMaterialCard(MaterialModel item, bool isStateAdmin) {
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
                    color: AppColors.saffronContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _getCategoryIcon(item.category),
                    color: AppColors.saffronPrimary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Text(
                              item.categoryLabel,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '• ${item.languageLabel}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (item.description != null && item.description!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                item.description!,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.3),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  'Unit: ${item.unitLabel}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.amber),
                    const SizedBox(width: 4),
                    Text(
                      'Min Alert: ${item.minimumStockLevel}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add_shopping_cart, size: 16),
                  label: const Text('Request (ଅନୁରୋଧ)'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.saffronPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  onPressed: () {
                    context.go(RoutePaths.addMaterialRequest, extra: item);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case MaterialModel.categoryBooks:
        return Icons.menu_book;
      case MaterialModel.categoryPamphlets:
        return Icons.description;
      case MaterialModel.categoryCaps:
        return Icons.change_history;
      case MaterialModel.categoryPosters:
        return Icons.photo;
      case MaterialModel.categoryBanners:
        return Icons.view_carousel;
      case MaterialModel.categoryAudioVideo:
        return Icons.videocam;
      default:
        return Icons.inventory_2;
    }
  }
}
