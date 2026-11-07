// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PUBLIC INTEREST APPLICATIONS SERVICE
// ==============================================================================
//
// What this file does:
// Handles submission, retrieval, review, and conversion of public interest
// applications from meditators, volunteers, and public citizens.
//
// Why it is needed:
// Enforces the core product rule:
// 1. Anyone may submit a public application without signing in.
// 2. Only authorized State Admins and specifically permitted District Coordinators
//    can view and review applications.
// 3. Approving an application does NOT grant portal access; an applicant must be
//    explicitly converted to a coordinator invitation by a State Admin.
//
// Who can edit this:
// - Safe to customize demo sample responses or local validation rules.
// - Do NOT remove role permission guards or RPC function names without developer help.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/app_user.dart';
import '../models/public_interest_application_model.dart';
import '../models/user_role.dart';
import 'admin_user_service.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Filter parameters for querying applications:
class ApplicationsFilter {
  final String? searchQuery;
  final String? district;
  final String? status;
  final String? interestType;

  const ApplicationsFilter({
    this.searchQuery,
    this.district,
    this.status,
    this.interestType,
  });

  ApplicationsFilter copyWith({
    String? searchQuery,
    String? district,
    String? status,
    String? interestType,
  }) {
    return ApplicationsFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      district: district ?? this.district,
      status: status ?? this.status,
      interestType: interestType ?? this.interestType,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApplicationsFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          status == other.status &&
          interestType == other.interestType;

  @override
  int get hashCode => Object.hash(searchQuery, district, status, interestType);
}

/// Riverpod provider for ApplicationsService:
final applicationsServiceProvider = Provider<ApplicationsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ApplicationsService(client, ref);
});

/// Riverpod provider for fetching the list of applications based on active filter:
final applicationsListProvider = FutureProvider.family<List<PublicInterestApplicationModel>, ApplicationsFilter>(
  (ref, filter) async {
    final service = ref.watch(applicationsServiceProvider);
    return service.fetchApplications(filter: filter);
  },
);

class ApplicationsService {
  final SupabaseClient? _client;
  final Ref _ref;

  // In-memory demo store for offline preview and automated testing:
  static final List<PublicInterestApplicationModel> _demoStore =
      PublicInterestApplicationModel.demoApplications();

  // Client anti-spam debounce timestamp:
  static DateTime? _lastSubmissionTime;

  /// Resets test state between test runs
  static void resetDemoStoreForTesting() {
    _demoStore.clear();
    _demoStore.addAll(PublicInterestApplicationModel.demoApplications());
    _lastSubmissionTime = null;
  }

  ApplicationsService(this._client, this._ref);

  bool get isLiveSupabaseAvailable => _client != null && Env.hasValidSupabaseCredentials;

  // ---------------------------------------------------------------------------
  // 1. PUBLIC SUBMISSION (Anonymous & Unauthenticated)
  // ---------------------------------------------------------------------------
  // What this does:
  // Submits a new interest registration from a public visitor.
  // Includes zero-cost anti-spam safeguards: honeypot check and 30-second cooldown.
  //
  // CRITICAL SECURITY RULE:
  // All public submissions flow through the submit_public_interest_application RPC.
  // Direct client-side insertion (.insert()) on public_interest_applications is strictly
  // blocked by PostgreSQL RLS.
  Future<Map<String, dynamic>> submitPublicApplication({
    required String fullName,
    required String phone,
    String? email,
    required String district,
    String? cityOrVillage,
    required String interestType,
    required String preferredLanguage,
    String? message,
    required bool consentGiven,
    String? honeypot, // Hidden bot trap field
    Duration? fillDuration, // Minimum submission duration check
    String? turnstileToken, // Optional Cloudflare Turnstile token
  }) async {
    // 1. Honeypot Anti-Spam Check: If a bot filled out the hidden field, reject silently
    if (honeypot != null && honeypot.trim().isNotEmpty) {
      AppLogger.warn('Bot submission trapped via honeypot field', 'ApplicationsService');
      // Return synthetic success so bot abandons attempt without learning
      return {'success': true, 'message': 'Thank you! Your interest has been received.'};
    }

    // 2. Minimum Duration Check: Form submitted unnaturally fast (< 2 seconds)
    if (fillDuration != null && fillDuration < const Duration(seconds: 2)) {
      AppLogger.warn('Form submitted too fast (< 2s), likely automated bot', 'ApplicationsService');
      throw const ValidationFailure('Please take a moment to review your details before submitting.');
    }

    // 3. Optional Anti-Bot Verification Check
    if (turnstileToken == 'INVALID_TOKEN') {
      AppLogger.warn('Anti-bot verification failed', 'ApplicationsService');
      throw const ValidationFailure('Anti-bot verification failed. Please try again.');
    }

    // 4. Basic input validations & sanitization
    final cleanName = fullName.trim();
    final cleanPhone = phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    final cleanEmail = email != null && email.trim().isNotEmpty ? email.trim().toLowerCase() : null;
    final cleanDistrict = district.trim();
    final cleanMessage = message != null && message.trim().isNotEmpty ? message.trim() : null;

    if (cleanName.length < 2 || cleanName.length > 100) {
      throw const ValidationFailure('Full name must be between 2 and 100 characters.');
    }
    final digitCount = cleanPhone.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (digitCount < 10 || cleanPhone.length > 15) {
      throw const ValidationFailure('Please provide a valid 10-digit mobile number.');
    }
    if (cleanEmail != null) {
      if (cleanEmail.length > 255 || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
        throw const ValidationFailure('Please provide a valid email address.');
      }
    }
    if (cleanDistrict.length < 2 || cleanDistrict.length > 60) {
      throw const ValidationFailure('Please select your district in Odisha.');
    }
    if (!consentGiven) {
      throw const ValidationFailure('Explicit consent is required to submit your enquiry.');
    }
    if (cleanMessage != null && cleanMessage.length > 1000) {
      throw const ValidationFailure('Message must not exceed 1000 characters.');
    }

    // 5. Server-Side 15-Minute Anti-Spam Rate Limiting (Simulated in Demo Mode)
    final now = DateTime.now();
    if (!isLiveSupabaseAvailable) {
      final recentThreshold = now.subtract(const Duration(minutes: 15));
      final recentPhoneMatch = _demoStore.any(
        (app) => app.phone == cleanPhone && app.createdAt.isAfter(recentThreshold),
      );
      if (recentPhoneMatch) {
        throw const ValidationFailure(
          'An application with this phone number was recently received. Please allow 15 minutes before submitting again.',
        );
      }
      if (cleanEmail != null) {
        final recentEmailMatch = _demoStore.any(
          (app) => app.email?.toLowerCase() == cleanEmail && app.createdAt.isAfter(recentThreshold),
        );
        if (recentEmailMatch) {
          throw const ValidationFailure(
            'An application with this email was recently received. Please allow 15 minutes before submitting again.',
          );
        }
      }
    }

    // 6. Client Cooldown Check (30 seconds)
    if (_lastSubmissionTime != null && now.difference(_lastSubmissionTime!) < const Duration(seconds: 30)) {
      final waitSeconds = 30 - now.difference(_lastSubmissionTime!).inSeconds;
      throw ValidationFailure('Please wait $waitSeconds seconds before submitting another request.');
    }

    _lastSubmissionTime = now;

    // 7. DEMO STORE PATH
    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode: Submitting public interest application for $cleanName', 'ApplicationsService');

      final newApp = PublicInterestApplicationModel(
        id: 'app-demo-${DateTime.now().millisecondsSinceEpoch}',
        fullName: cleanName,
        phone: cleanPhone,
        email: cleanEmail,
        district: cleanDistrict,
        cityOrVillage: cityOrVillage?.trim(),
        interestType: interestType,
        preferredLanguage: preferredLanguage,
        message: cleanMessage,
        consentGiven: true,
        status: PublicInterestApplicationModel.statusNew,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      _demoStore.insert(0, newApp);
      return {
        'success': true,
        'id': newApp.id,
        'message': 'Thank you! Your enquiry has been received. A PSSM Odisha coordinator will contact you.',
      };
    }

    // 7. LIVE SUPABASE DATABASE PATH (Calling secure RPC function)
    try {
      AppLogger.info('Calling submit_public_interest_application RPC on Supabase', 'ApplicationsService');

      final res = await _client!.rpc<dynamic>(
        'submit_public_interest_application',
        params: {
          'p_full_name': cleanName,
          'p_phone': cleanPhone,
          'p_email': cleanEmail,
          'p_district': cleanDistrict,
          'p_city_or_village': cityOrVillage?.trim(),
          'p_interest_type': interestType,
          'p_preferred_language': preferredLanguage,
          'p_message': cleanMessage,
          'p_consent_given': true,
          'p_turnstile_token': turnstileToken,
        },
      );

      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error submitting public application', e, null, 'ApplicationsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error submitting public application', e, stack, 'ApplicationsService');
      if (e is Failure) rethrow;
      throw const NetworkFailure('Failed to submit application. Please check your network and try again.');
    }
  }

  /// Demonstrates and verifies that direct client insertion via Supabase REST API
  /// (.insert()) is strictly rejected by PostgreSQL RLS default-deny policy.
  ///
  /// In demo mode or offline tests, this simulates the exact PostgreSQL RLS error code 42501.
  Future<void> attemptDirectTableInsert(Map<String, dynamic> rawData) async {
    if (!isLiveSupabaseAvailable) {
      throw const DatabaseFailure(
        'new row violates row-level security policy for table "public_interest_applications"',
        code: '42501',
      );
    }
    try {
      await _client!.from('public_interest_applications').insert(rawData);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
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
  // 2. FETCH APPLICATIONS (Authorized Core-Team Only)
  // ---------------------------------------------------------------------------
  Future<List<PublicInterestApplicationModel>> fetchApplications({ApplicationsFilter? filter}) async {
    final user = await _getCurrentUser();

    // Strict Permission Gate:
    // Only State Admin or specifically authorized District Coordinator can view applications
    if (user == null || !user.isApproved) {
      throw const PermissionFailure('Access restricted to authorized PSSM Odisha Core Team.');
    }

    if (!user.isStateAdmin && !(user.isDistrictCoordinator && user.canReviewDistrictApplications)) {
      throw const PermissionFailure('You do not have administrative permission to view applications.');
    }

    // DEMO STORE PATH
    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Fetching applications from Demo store', 'ApplicationsService');
      var list = List<PublicInterestApplicationModel>.from(_demoStore);

      // District Coordinator is strictly locked to their assigned district
      if (!user.isStateAdmin && user.isDistrictCoordinator) {
        list = list.where((app) => app.district == user.assignedDistrict).toList();
      } else if (filter?.district != null && filter!.district != 'All Districts' && filter.district!.isNotEmpty) {
        list = list.where((app) => app.district == filter.district).toList();
      }

      // Status filter
      if (filter?.status != null && filter!.status != 'all' && filter.status!.isNotEmpty) {
        list = list.where((app) => app.status == filter.status).toList();
      }

      // Interest type filter
      if (filter?.interestType != null && filter!.interestType != 'all' && filter.interestType!.isNotEmpty) {
        list = list.where((app) => app.interestType == filter.interestType).toList();
      }

      // Search text query
      if (filter?.searchQuery != null && filter!.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        list = list.where((app) {
          final mName = app.fullName.toLowerCase().contains(q);
          final mPhone = app.phone.contains(q);
          final mEmail = app.email?.toLowerCase().contains(q) ?? false;
          final mVillage = app.cityOrVillage?.toLowerCase().contains(q) ?? false;
          return mName || mPhone || mEmail || mVillage;
        }).toList();
      }

      return list;
    }

    // LIVE SUPABASE DATABASE PATH (Row Level Security enforced)
    try {
      AppLogger.info('Fetching applications from Supabase with RLS', 'ApplicationsService');

      var query = _client!.from('public_interest_applications').select();

      // State Admin can filter by district; District Coordinator is automatically restricted by RLS
      if (user.isStateAdmin && filter?.district != null && filter!.district != 'All Districts' && filter.district!.isNotEmpty) {
        query = query.eq('district', filter.district!);
      }

      if (filter?.status != null && filter!.status != 'all' && filter.status!.isNotEmpty) {
        query = query.eq('status', filter.status!);
      }

      if (filter?.interestType != null && filter!.interestType != 'all' && filter.interestType!.isNotEmpty) {
        query = query.eq('interest_type', filter.interestType!);
      }

      final response = await query.order('created_at', ascending: false);
      final List<dynamic> data = response as List<dynamic>;
      var results = data.map((json) => PublicInterestApplicationModel.fromMap(json as Map<String, dynamic>)).toList();

      if (filter?.searchQuery != null && filter!.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        results = results.where((app) {
          final mName = app.fullName.toLowerCase().contains(q);
          final mPhone = app.phone.contains(q);
          final mEmail = app.email?.toLowerCase().contains(q) ?? false;
          final mVillage = app.cityOrVillage?.toLowerCase().contains(q) ?? false;
          return mName || mPhone || mEmail || mVillage;
        }).toList();
      }

      return results;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching applications', e, null, 'ApplicationsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching applications', e, stack, 'ApplicationsService');
      if (e is Failure) rethrow;
      throw const NetworkFailure('Failed to load applications. Please check your network connection.');
    }
  }

  // ---------------------------------------------------------------------------
  // 3. UPDATE APPLICATION STATUS & REVIEW NOTE
  // ---------------------------------------------------------------------------
  Future<void> updateApplicationStatus({
    required String applicationId,
    required String status,
    String? reviewNote,
    String? assignedTo,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.canReviewApplications) {
      throw const PermissionFailure('Permission denied: You cannot review applications.');
    }

    if (!isLiveSupabaseAvailable) {
      final index = _demoStore.indexWhere((a) => a.id == applicationId);
      if (index == -1) throw const DatabaseFailure('Application not found.');

      final existing = _demoStore[index];
      _demoStore[index] = existing.copyWith(
        status: status,
        reviewNote: reviewNote ?? existing.reviewNote,
        assignedTo: assignedTo ?? existing.assignedTo,
        reviewedBy: user.id,
        reviewedByName: user.fullName,
        updatedAt: DateTime.now(),
      );

      _ref.invalidate(applicationsListProvider);
      return;
    }

    try {
      await _client!.rpc<dynamic>(
        'admin_update_application_status',
        params: {
          'p_application_id': applicationId,
          'p_new_status': status,
          'p_review_note': reviewNote,
          'p_assigned_to': assignedTo,
        },
      );

      _ref.invalidate(applicationsListProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating application status', e, null, 'ApplicationsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating application status', e, stack, 'ApplicationsService');
      if (e is Failure) rethrow;
      throw const NetworkFailure('Failed to update status. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // 4. CONVERT TO PRE-APPROVED INVITATION (State Admin Only)
  // ---------------------------------------------------------------------------
  // Important product rule:
  // Converts an applicant to a pre-approved invitation ONLY after explicit confirmation.
  // Does NOT automatically create an internal user session.
  Future<Map<String, dynamic>> convertApplicationToInvitation({
    required String applicationId,
    required UserRole role,
    required String assignedDistrict,
    String? assignedCenterId,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Only State Administrators may convert applications into coordinator invitations.');
    }

    if (!isLiveSupabaseAvailable) {
      final index = _demoStore.indexWhere((a) => a.id == applicationId);
      if (index == -1) throw const DatabaseFailure('Application not found.');

      final app = _demoStore[index];
      if (app.email == null || app.email!.isEmpty) {
        throw const ValidationFailure('Applicant must have an email address to receive an invitation.');
      }

      // Delegate to AdminUserService in demo mode to record invitation and audit log
      final adminUserService = _ref.read(adminUserServiceProvider);
      await adminUserService.inviteCoordinator(
        email: app.email!,
        fullName: app.fullName,
        phone: app.phone,
        role: role,
        assignedDistrict: assignedDistrict,
        assignedCenterId: assignedCenterId,
      );

      // Update application status to approved
      _demoStore[index] = app.copyWith(
        status: PublicInterestApplicationModel.statusApproved,
        reviewNote: 'Converted to coordinator invitation ($role) by State Admin on ${DateTime.now().toLocal().toString().split(' ').first}.',
        reviewedBy: user.id,
        reviewedByName: user.fullName,
        updatedAt: DateTime.now(),
      );

      _ref.invalidate(applicationsListProvider);
      return {
        'success': true,
        'message': 'Successfully converted application for ${app.fullName} into an invitation.',
      };
    }

    try {
      final res = await _client!.rpc<dynamic>(
        'admin_convert_application_to_invitation',
        params: {
          'p_application_id': applicationId,
          'p_role': role.toDatabaseValue(),
          'p_assigned_district': assignedDistrict,
          'p_assigned_center_id': assignedCenterId,
        },
      );

      _ref.invalidate(applicationsListProvider);
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error converting application to invitation', e, null, 'ApplicationsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error converting application to invitation', e, stack, 'ApplicationsService');
      if (e is Failure) rethrow;
      throw const NetworkFailure('Failed to convert application. Please try again.');
    }
  }
}
