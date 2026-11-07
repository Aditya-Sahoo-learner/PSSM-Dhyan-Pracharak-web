// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIALS & DISTRIBUTION SERVICE
// ==============================================================================
//
// What this file does:
// Handles inventory tracking, literature catalogue management, distribution
// requisitions, dispatches, receipt confirmations, and low-stock alerts.
//
// Why it is needed:
// Enforces strict role-based access and atomic non-negative stock rules:
// - State Admin: Full catalogue and statewide inventory management, approval of requisitions.
// - District Coordinator: View district stock, submit requests, confirm receipts, view history.
// - Center In-charge: View center stock, submit requests, confirm receipts.
// - Master/Volunteer: View active catalogue and center stock (read-only).
//
// Security rules:
// - Direct table mutation on `material_stock` is completely blocked.
// - All inventory updates occur via atomic SECURITY DEFINER RPC functions.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/app_user.dart';
import '../models/material_model.dart';
import '../models/material_request_model.dart';
import '../models/material_stock_model.dart';
import '../models/material_transaction_model.dart';
import '../models/user_role.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Provider for MaterialsService
final materialsServiceProvider = Provider<MaterialsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return MaterialsService(client, ref);
});

/// Provider for the full materials catalogue
final materialsCatalogueProvider = FutureProvider<List<MaterialModel>>((ref) async {
  final service = ref.watch(materialsServiceProvider);
  return service.fetchMaterials();
});

/// Provider for material stock list (with optional district filter)
final materialStockListProvider = FutureProvider.family<List<MaterialStockModel>, String?>((ref, district) async {
  final service = ref.watch(materialsServiceProvider);
  return service.fetchStock(district: district);
});

/// Provider for material requests
final materialRequestsListProvider = FutureProvider.family<List<MaterialRequestModel>, String?>((ref, status) async {
  final service = ref.watch(materialsServiceProvider);
  return service.fetchMaterialRequests(status: status);
});

/// Provider for material transactions history
final materialTransactionsListProvider = FutureProvider<List<MaterialTransactionModel>>((ref) async {
  final service = ref.watch(materialsServiceProvider);
  return service.fetchTransactions();
});

/// Provider for low stock alert count
final lowStockCountProvider = FutureProvider<int>((ref) async {
  final service = ref.watch(materialsServiceProvider);
  return service.getLowStockCount();
});

class MaterialsService {
  final SupabaseClient? _client;
  final Ref _ref;

  // In-memory demo store for offline preview and automated testing
  static final List<MaterialModel> _demoMaterials = MaterialModel.demoMaterials();
  static final List<MaterialStockModel> _demoStock = MaterialStockModel.demoStockList(_demoMaterials);
  static final List<MaterialRequestModel> _demoRequests = MaterialRequestModel.demoRequests(_demoMaterials);
  static final List<MaterialTransactionModel> _demoTransactions = MaterialTransactionModel.demoTransactions(_demoMaterials);

  MaterialsService(this._client, this._ref);

  bool get isLiveSupabaseAvailable => _client != null && Env.hasValidSupabaseCredentials;

  /// Resets test state between test runs
  static void resetDemoStoreForTesting() {
    _demoMaterials.clear();
    _demoMaterials.addAll(MaterialModel.demoMaterials());

    _demoStock.clear();
    _demoStock.addAll(MaterialStockModel.demoStockList(_demoMaterials));

    _demoRequests.clear();
    _demoRequests.addAll(MaterialRequestModel.demoRequests(_demoMaterials));

    _demoTransactions.clear();
    _demoTransactions.addAll(MaterialTransactionModel.demoTransactions(_demoMaterials));
  }

  /// Safely resolves the current user profile asynchronously or from cache
  Future<AppUser?> _getCurrentUser() async {
    final asyncVal = _ref.read(currentUserProfileProvider);
    if (asyncVal.hasValue) return asyncVal.value;
    try {
      return await _ref.read(currentUserProfileProvider.future);
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // 1. MATERIALS CATALOGUE
  // ---------------------------------------------------------------------------

  Future<List<MaterialModel>> fetchMaterials({String? category, bool? activeOnly}) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Access restricted to approved PSSM Odisha coordinators.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Fetching materials catalogue', 'MaterialsService');
      var list = List<MaterialModel>.from(_demoMaterials);
      if (category != null && category != 'all' && category.isNotEmpty) {
        list = list.where((m) => m.category == category).toList();
      }
      if (activeOnly == true) {
        list = list.where((m) => m.isActive).toList();
      }
      return list;
    }

    try {
      var query = _client!.from('materials').select();
      if (category != null && category != 'all' && category.isNotEmpty) {
        query = query.eq('category', category);
      }
      if (activeOnly == true) {
        query = query.eq('is_active', true);
      }
      final res = await query.order('name', ascending: true);
      return (res as List).map((row) => MaterialModel.fromMap(row as Map<String, dynamic>)).toList();
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e) {
      if (e is Failure) rethrow;
      throw const NetworkFailure('Failed to load materials catalogue.');
    }
  }

  Future<MaterialModel> createMaterial({
    required String name,
    required String category,
    required String language,
    required String unitOfMeasure,
    int minimumStockLevel = 50,
    String? description,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Only State Administrators may add new materials to the catalogue.');
    }

    if (name.trim().isEmpty) {
      throw const ValidationFailure('Material name cannot be empty.');
    }
    if (minimumStockLevel < 0) {
      throw const ValidationFailure('Minimum stock level cannot be negative.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Adding new material $name', 'MaterialsService');
      final newMat = MaterialModel(
        id: 'mat-demo-${DateTime.now().millisecondsSinceEpoch}',
        name: name.trim(),
        category: category,
        language: language,
        unitOfMeasure: unitOfMeasure,
        minimumStockLevel: minimumStockLevel,
        description: description?.trim(),
        isActive: true,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _demoMaterials.insert(0, newMat);
      return newMat;
    }

    try {
      final res = await _client!.from('materials').insert({
        'name': name.trim(),
        'category': category,
        'language': language,
        'unit_of_measure': unitOfMeasure,
        'minimum_stock_level': minimumStockLevel,
        'description': description?.trim(),
        'is_active': true,
      }).select().single();

      return MaterialModel.fromMap(res);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  // ---------------------------------------------------------------------------
  // 2. INVENTORY & STOCK LEVELS
  // ---------------------------------------------------------------------------

  Future<List<MaterialStockModel>> fetchStock({String? district, String? centerId, bool? lowStockOnly}) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Access restricted to approved PSSM Odisha coordinators.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Fetching material stock', 'MaterialsService');
      var list = List<MaterialStockModel>.from(_demoStock);

      // Role boundary check
      if (user.isDistrictCoordinator) {
        list = list.where((s) => s.district == user.assignedDistrict).toList();
      } else if (user.isCenterInCharge || user.role == UserRole.volunteerMaster) {
        if (user.assignedCenterId != null) {
          list = list.where((s) => s.centerId == user.assignedCenterId).toList();
        } else {
          list = list.where((s) => s.district == user.assignedDistrict).toList();
        }
      } else if (district != null && district != 'All Districts' && district.isNotEmpty) {
        list = list.where((s) => s.district == district).toList();
      }

      if (centerId != null && centerId.isNotEmpty) {
        list = list.where((s) => s.centerId == centerId).toList();
      }

      if (lowStockOnly == true) {
        list = list.where((s) => s.isLowStock).toList();
      }

      return list;
    }

    try {
      var query = _client!.from('material_stock').select('*, materials(*)');

      // State Admin can filter by district; coordinators are auto-bounded by RLS
      if (user.isStateAdmin && district != null && district != 'All Districts' && district.isNotEmpty) {
        query = query.eq('district', district);
      }

      if (centerId != null && centerId.isNotEmpty) {
        query = query.eq('center_id', centerId);
      }

      final res = await query.order('quantity_available', ascending: true);
      var list = (res as List).map((row) => MaterialStockModel.fromMap(row as Map<String, dynamic>)).toList();

      if (lowStockOnly == true) {
        list = list.where((s) => s.isLowStock).toList();
      }

      return list;
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  /// Calculates total low stock alerts visible to current user
  Future<int> getLowStockCount() async {
    try {
      final stock = await fetchStock(lowStockOnly: true);
      return stock.length;
    } catch (_) {
      return 0;
    }
  }

  /// Atomic Stock Adjustment / Addition (State Admin Only)
  Future<Map<String, dynamic>> addOrAdjustStock({
    required String materialId,
    required String district,
    String? centerId,
    required int quantityChange,
    required String transactionType,
    String? note,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Only State Administrators may add or adjust inventory stock.');
    }

    if (quantityChange == 0) {
      throw const ValidationFailure('Stock change amount cannot be zero.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Adjusting stock for $materialId by $quantityChange', 'MaterialsService');

      final mat = _demoMaterials.firstWhere((m) => m.id == materialId);
      final idx = _demoStock.indexWhere((s) => s.materialId == materialId && s.district == district && s.centerId == centerId);

      int newQty;
      if (idx >= 0) {
        newQty = _demoStock[idx].quantityAvailable + quantityChange;
        if (newQty < 0) {
          throw ValidationFailure('Insufficient stock: Available quantity is ${_demoStock[idx].quantityAvailable}, cannot change by $quantityChange.');
        }
        _demoStock[idx] = _demoStock[idx].copyWith(
          quantityAvailable: newQty,
          updatedAt: DateTime.now(),
        );
      } else {
        if (quantityChange < 0) {
          throw const ValidationFailure('Cannot create initial stock with negative quantity.');
        }
        newQty = quantityChange;
        _demoStock.add(
          MaterialStockModel(
            id: 'stock-demo-${DateTime.now().millisecondsSinceEpoch}',
            materialId: materialId,
            district: district,
            centerId: centerId,
            quantityAvailable: newQty,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            material: mat,
          ),
        );
      }

      // Record transaction
      _demoTransactions.insert(
        0,
        MaterialTransactionModel(
          id: 'tx-demo-${DateTime.now().millisecondsSinceEpoch}',
          materialId: materialId,
          fromDistrict: null,
          fromCenterId: null,
          toDistrict: district,
          toCenterId: centerId,
          quantity: quantityChange.abs(),
          transactionType: transactionType,
          note: note,
          recordedBy: user.id,
          recordedByName: user.fullName,
          createdAt: DateTime.now(),
          material: mat,
        ),
      );

      return {
        'success': true,
        'new_quantity': newQty,
        'message': 'Stock updated successfully.',
      };
    }

    try {
      final res = await _client!.rpc<dynamic>(
        'admin_add_or_adjust_stock',
        params: {
          'p_material_id': materialId,
          'p_district': district,
          'p_center_id': centerId,
          'p_quantity_change': quantityChange,
          'p_transaction_type': transactionType,
          'p_note': note,
        },
      );
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  // ---------------------------------------------------------------------------
  // 3. REQUISITIONS & MATERIAL REQUESTS
  // ---------------------------------------------------------------------------

  Future<List<MaterialRequestModel>> fetchMaterialRequests({String? status, String? district}) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Access restricted to approved PSSM Odisha coordinators.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Fetching material requests', 'MaterialsService');
      var list = List<MaterialRequestModel>.from(_demoRequests);

      // District Coordinator is locked to their district
      if (user.isDistrictCoordinator) {
        list = list.where((r) => r.district == user.assignedDistrict).toList();
      } else if (user.isCenterInCharge) {
        list = list.where((r) => r.centerId == user.assignedCenterId || r.requesterId == user.id).toList();
      } else if (user.role == UserRole.volunteerMaster) {
        list = list.where((r) => r.requesterId == user.id).toList();
      } else if (district != null && district != 'All Districts' && district.isNotEmpty) {
        list = list.where((r) => r.district == district).toList();
      }

      if (status != null && status != 'all' && status.isNotEmpty) {
        list = list.where((r) => r.status == status).toList();
      }

      return list;
    }

    try {
      var query = _client!.from('material_requests').select('*, materials(*), profiles(full_name)');
      if (status != null && status != 'all' && status.isNotEmpty) {
        query = query.or('request_status.eq.$status,status.eq.$status');
      }
      if (user.isStateAdmin && district != null && district != 'All Districts' && district.isNotEmpty) {
        query = query.eq('district', district);
      }

      final res = await query.order('created_at', ascending: false);
      return (res as List).map((row) => MaterialRequestModel.fromMap(row as Map<String, dynamic>)).toList();
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  Future<MaterialRequestModel> submitMaterialRequest({
    required String materialId,
    required int requestedQuantity,
    required String district,
    String? centerId,
    String? purpose,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('You must be signed in as an approved coordinator to request materials.');
    }

    if (requestedQuantity <= 0) {
      throw const ValidationFailure('Requested quantity must be at least 1.');
    }

    // Role check: coordinator can only request for their own district/center
    if (!user.isStateAdmin) {
      if (user.isDistrictCoordinator && district != user.assignedDistrict) {
        throw const PermissionFailure('District Coordinators may only submit material requests for their assigned district.');
      }
      if (user.isCenterInCharge && centerId != user.assignedCenterId) {
        throw const PermissionFailure('Center In-charges may only request materials for their assigned Kendra.');
      }
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Submitting material request', 'MaterialsService');
      final mat = _demoMaterials.firstWhere((m) => m.id == materialId);
      final newReq = MaterialRequestModel(
        id: 'req-demo-${DateTime.now().millisecondsSinceEpoch}',
        requesterId: user.id,
        requesterName: user.fullName,
        district: district,
        centerId: centerId,
        materialId: materialId,
        requestedQuantity: requestedQuantity,
        purpose: purpose?.trim(),
        status: MaterialRequestModel.statusSubmitted,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        material: mat,
      );
      _demoRequests.insert(0, newReq);
      return newReq;
    }

    try {
      final res = await _client!.from('material_requests').insert({
        'requester_id': user.id,
        'district': district,
        'center_id': centerId,
        'material_id': materialId,
        'requested_quantity': requestedQuantity,
        'purpose': purpose?.trim(),
        'status': MaterialRequestModel.statusSubmitted,
        'request_status': MaterialRequestModel.statusSubmitted,
      }).select('*, materials(*)').single();

      return MaterialRequestModel.fromMap(res);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  Future<void> approveMaterialRequest(String requestId, {String? adminNote}) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Only State Administrators may approve material requests.');
    }

    if (!isLiveSupabaseAvailable) {
      final idx = _demoRequests.indexWhere((r) => r.id == requestId);
      if (idx >= 0) {
        _demoRequests[idx] = _demoRequests[idx].copyWith(
          status: MaterialRequestModel.statusApproved,
          adminNote: adminNote?.trim(),
          updatedAt: DateTime.now(),
        );
      }
      return;
    }

    try {
      await _client!.rpc<dynamic>(
        'admin_approve_material_request',
        params: {
          'p_request_id': requestId,
          'p_admin_note': adminNote?.trim(),
        },
      );
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  Future<void> rejectMaterialRequest(String requestId, {required String adminNote}) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Only State Administrators may reject material requests.');
    }

    if (adminNote.trim().isEmpty) {
      throw const ValidationFailure('Please provide an explanation for rejecting this request.');
    }

    if (!isLiveSupabaseAvailable) {
      final idx = _demoRequests.indexWhere((r) => r.id == requestId);
      if (idx >= 0) {
        _demoRequests[idx] = _demoRequests[idx].copyWith(
          status: MaterialRequestModel.statusRejected,
          adminNote: adminNote.trim(),
          updatedAt: DateTime.now(),
        );
      }
      return;
    }

    try {
      await _client!.rpc<dynamic>(
        'admin_reject_material_request',
        params: {
          'p_request_id': requestId,
          'p_admin_note': adminNote.trim(),
        },
      );
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  Future<void> cancelMaterialRequest(String requestId, {String? reason}) async {
    final user = await _getCurrentUser();
    if (user == null) throw const PermissionFailure('Sign in required.');

    if (!isLiveSupabaseAvailable) {
      final idx = _demoRequests.indexWhere((r) => r.id == requestId);
      if (idx >= 0) {
        final req = _demoRequests[idx];
        if (!user.isStateAdmin && req.requesterId != user.id) {
          throw const PermissionFailure('You can only cancel your own requests.');
        }
        _demoRequests[idx] = req.copyWith(
          status: MaterialRequestModel.statusCancelled,
          adminNote: reason,
          updatedAt: DateTime.now(),
        );
      }
      return;
    }

    try {
      await _client!.rpc<dynamic>(
        'user_cancel_material_request',
        params: {
          'p_request_id': requestId,
          'p_reason': reason,
        },
      );
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  // ---------------------------------------------------------------------------
  // 4. DISPATCH & RECEIPT CONFIRMATION WORKFLOW
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> dispatchMaterial({
    required String materialId,
    required String fromDistrict,
    String? fromCenterId,
    required String toDistrict,
    String? toCenterId,
    required int quantity,
    String? linkedRequestId,
    String? note,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Unauthorized.');
    }

    if (!user.isStateAdmin && !(user.isDistrictCoordinator && user.assignedDistrict == fromDistrict)) {
      throw const PermissionFailure('You can only dispatch materials from your authorized warehouse.');
    }

    if (quantity <= 0) {
      throw const ValidationFailure('Dispatch quantity must be greater than zero.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Dispatching $quantity of $materialId from $fromDistrict to $toDistrict', 'MaterialsService');

      // Verify and deduct source stock
      final srcIdx = _demoStock.indexWhere(
        (s) => s.materialId == materialId && s.district == fromDistrict && s.centerId == fromCenterId,
      );

      if (srcIdx < 0 || _demoStock[srcIdx].quantityAvailable < quantity) {
        final avail = srcIdx >= 0 ? _demoStock[srcIdx].quantityAvailable : 0;
        throw ValidationFailure('Insufficient stock: Available at $fromDistrict is $avail, requested to dispatch $quantity.');
      }

      _demoStock[srcIdx] = _demoStock[srcIdx].copyWith(
        quantityAvailable: _demoStock[srcIdx].quantityAvailable - quantity,
        updatedAt: DateTime.now(),
      );

      final mat = _demoMaterials.firstWhere((m) => m.id == materialId);
      final txId = 'tx-demo-${DateTime.now().millisecondsSinceEpoch}';

      // Insert dispatch transaction
      _demoTransactions.insert(
        0,
        MaterialTransactionModel(
          id: txId,
          materialId: materialId,
          fromDistrict: fromDistrict,
          fromCenterId: fromCenterId,
          toDistrict: toDistrict,
          toCenterId: toCenterId,
          quantity: quantity,
          transactionType: MaterialTransactionModel.typeDispatched,
          linkedRequestId: linkedRequestId,
          note: note,
          recordedBy: user.id,
          recordedByName: user.fullName,
          createdAt: DateTime.now(),
          material: mat,
        ),
      );

      // Update linked request status if present
      if (linkedRequestId != null) {
        final reqIdx = _demoRequests.indexWhere((r) => r.id == linkedRequestId);
        if (reqIdx >= 0) {
          final req = _demoRequests[reqIdx];
          final totalDispatched = _demoTransactions
              .where((t) => t.linkedRequestId == linkedRequestId && t.transactionType == MaterialTransactionModel.typeDispatched)
              .fold<int>(0, (sum, t) => sum + t.quantity);

          final newStatus = totalDispatched >= req.requestedQuantity
              ? MaterialRequestModel.statusFulfilled
              : MaterialRequestModel.statusPartiallyFulfilled;

          _demoRequests[reqIdx] = req.copyWith(status: newStatus, updatedAt: DateTime.now());
        }
      }

      return {
        'success': true,
        'transaction_id': txId,
        'message': 'Materials dispatched successfully.',
      };
    }

    try {
      final res = await _client!.rpc<dynamic>(
        'dispatch_material_stock',
        params: {
          'p_material_id': materialId,
          'p_from_district': fromDistrict,
          'p_from_center_id': fromCenterId,
          'p_to_district': toDistrict,
          'p_to_center_id': toCenterId,
          'p_quantity': quantity,
          'p_linked_request_id': linkedRequestId,
          'p_note': note,
        },
      );
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  Future<Map<String, dynamic>> confirmReceipt({
    required String dispatchTransactionId,
    String? note,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Unauthorized.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Confirming receipt for dispatch $dispatchTransactionId', 'MaterialsService');

      final tx = _demoTransactions.firstWhere((t) => t.id == dispatchTransactionId);

      // Verify recipient authorization
      if (!user.isStateAdmin) {
        final isOwnCenter = tx.toCenterId != null && tx.toCenterId == user.assignedCenterId;
        final isDistrictCoordinatorForTarget = user.isDistrictCoordinator && tx.toDistrict == user.assignedDistrict;
        if (!isOwnCenter && !isDistrictCoordinatorForTarget) {
          throw const PermissionFailure('You are not authorized to confirm receipt for this location.');
        }
      }

      // Increment target stock
      final tgtIdx = _demoStock.indexWhere(
        (s) => s.materialId == tx.materialId && s.district == tx.toDistrict && s.centerId == tx.toCenterId,
      );

      int newQty;
      if (tgtIdx >= 0) {
        newQty = _demoStock[tgtIdx].quantityAvailable + tx.quantity;
        _demoStock[tgtIdx] = _demoStock[tgtIdx].copyWith(
          quantityAvailable: newQty,
          updatedAt: DateTime.now(),
        );
      } else {
        newQty = tx.quantity;
        _demoStock.add(
          MaterialStockModel(
            id: 'stock-demo-${DateTime.now().millisecondsSinceEpoch}',
            materialId: tx.materialId,
            district: tx.toDistrict ?? 'General',
            centerId: tx.toCenterId,
            quantityAvailable: newQty,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
            material: tx.material,
          ),
        );
      }

      // Record received transaction
      _demoTransactions.insert(
        0,
        MaterialTransactionModel(
          id: 'tx-rx-${DateTime.now().millisecondsSinceEpoch}',
          materialId: tx.materialId,
          fromDistrict: tx.fromDistrict,
          fromCenterId: tx.fromCenterId,
          toDistrict: tx.toDistrict,
          toCenterId: tx.toCenterId,
          quantity: tx.quantity,
          transactionType: MaterialTransactionModel.typeReceived,
          linkedRequestId: tx.linkedRequestId,
          note: 'Confirmed receipt of dispatch $dispatchTransactionId. ${note ?? ""}',
          recordedBy: user.id,
          recordedByName: user.fullName,
          createdAt: DateTime.now(),
          material: tx.material,
        ),
      );

      return {
        'success': true,
        'new_stock_quantity': newQty,
        'message': 'Material receipt confirmed successfully.',
      };
    }

    try {
      final res = await _client!.rpc<dynamic>(
        'confirm_material_receipt',
        params: {
          'p_dispatch_transaction_id': dispatchTransactionId,
          'p_note': note,
        },
      );
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  // ---------------------------------------------------------------------------
  // 5. TRANSACTION HISTORY
  // ---------------------------------------------------------------------------

  Future<List<MaterialTransactionModel>> fetchTransactions({String? materialId, String? district, String? type}) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Unauthorized.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Fetching material transactions', 'MaterialsService');
      var list = List<MaterialTransactionModel>.from(_demoTransactions);

      if (user.isDistrictCoordinator) {
        list = list.where((t) => t.fromDistrict == user.assignedDistrict || t.toDistrict == user.assignedDistrict).toList();
      } else if (user.isCenterInCharge) {
        list = list.where((t) => t.fromCenterId == user.assignedCenterId || t.toCenterId == user.assignedCenterId).toList();
      } else if (district != null && district != 'All Districts' && district.isNotEmpty) {
        list = list.where((t) => t.fromDistrict == district || t.toDistrict == district).toList();
      }

      if (materialId != null && materialId.isNotEmpty) {
        list = list.where((t) => t.materialId == materialId).toList();
      }

      if (type != null && type != 'all' && type.isNotEmpty) {
        list = list.where((t) => t.transactionType == type).toList();
      }

      return list;
    }

    try {
      var query = _client!.from('material_transactions').select('*, materials(*), profiles(full_name)');
      if (materialId != null && materialId.isNotEmpty) {
        query = query.eq('material_id', materialId);
      }
      if (type != null && type != 'all' && type.isNotEmpty) {
        query = query.eq('transaction_type', type);
      }

      final res = await query.order('created_at', ascending: false);
      return (res as List).map((row) => MaterialTransactionModel.fromMap(row as Map<String, dynamic>)).toList();
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }
}
