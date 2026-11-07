// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PRACHAR REPORTS DATA SERVICE
// ==============================================================================
//
// What this file does:
// Handles all database communication for field meditation outreach reports:
// 1. Fetching prachar reports with district, center, status, activity type, and text search.
// 2. Creating reports as Draft or Submitting for State Admin approval.
// 3. Updating existing drafts or reports returned for correction (`needs_correction`).
// 4. State Admin Approval Queue: approving, rejecting, or requesting corrections with notes.
// 5. Calculating aggregated monthly dashboard statistics (participants, first-timers).
// 6. Interactive Demo Mode storage so volunteers can test submitting and reviewing reports locally.
//
// Why it is needed:
// Centralizes all Prachar CRUD logic and enforces RLS boundaries. Only State Admins
// can approve or reject reports.
//
// Effect of changing this file:
// Can cause reports to fail submission, break approval workflows, or show incorrect
// meditation statistics on the dashboard.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/prachar_report_model.dart';
import '../models/user_role.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Aggregated monthly metrics calculated from prachar reports
class PracharDashboardStats {
  final int reportsThisMonth;
  final int approvedReports;
  final int totalParticipants;
  final int firstTimeMeditators;
  final int awaitingReviewCount;

  const PracharDashboardStats({
    this.reportsThisMonth = 0,
    this.approvedReports = 0,
    this.totalParticipants = 0,
    this.firstTimeMeditators = 0,
    this.awaitingReviewCount = 0,
  });
}

/// In-memory demo prachar reports notifier for interactive Demo Mode testing
class DemoPracharNotifier extends StateNotifier<List<PracharReportModel>> {
  DemoPracharNotifier() : super(PracharReportModel.demoReports());

  void addReport(PracharReportModel report) {
    state = [report, ...state];
  }

  void updateReport(PracharReportModel report) {
    state = state.map((r) => r.id == report.id ? report : r).toList();
  }

  void reviewReport(String reportId, String newStatus, String? comment) {
    state = state.map((r) {
      if (r.id == reportId) {
        return r.copyWith(
          status: newStatus,
          adminComment: comment,
          updatedAt: DateTime.now(),
        );
      }
      return r;
    }).toList();
  }

  void reset() {
    state = PracharReportModel.demoReports();
  }
}

final demoPracharProvider = StateNotifierProvider<DemoPracharNotifier, List<PracharReportModel>>((ref) {
  return DemoPracharNotifier();
});

/// Service class for Prachar reports operations
final pracharServiceProvider = Provider<PracharService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return PracharService(client, ref);
});

/// Filter parameters for querying prachar reports
class PracharFilter {
  final String? searchQuery;
  final String? district;
  final String? centerId;
  final String? activityType;
  final String? status;
  final DateTime? startDate;
  final DateTime? endDate;

  const PracharFilter({
    this.searchQuery,
    this.district,
    this.centerId,
    this.activityType,
    this.status,
    this.startDate,
    this.endDate,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PracharFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          centerId == other.centerId &&
          activityType == other.activityType &&
          status == other.status &&
          startDate == other.startDate &&
          endDate == other.endDate;

  @override
  int get hashCode =>
      searchQuery.hashCode ^
      district.hashCode ^
      centerId.hashCode ^
      activityType.hashCode ^
      status.hashCode ^
      startDate.hashCode ^
      endDate.hashCode;
}

/// Provider that fetches prachar reports based on active filters and user role permissions
final pracharListProvider = FutureProvider.family<List<PracharReportModel>, PracharFilter>((ref, filter) async {
  ref.watch(demoPracharProvider);
  final service = ref.watch(pracharServiceProvider);
  return service.fetchReports(filter: filter);
});

/// Provider that calculates monthly dashboard statistics from prachar reports
final pracharStatsProvider = FutureProvider<PracharDashboardStats>((ref) async {
  ref.watch(demoPracharProvider);
  final service = ref.watch(pracharServiceProvider);
  return service.fetchDashboardStats();
});

/// Provider that fetches submitted reports awaiting State Admin review
final adminPendingReportsProvider = FutureProvider<List<PracharReportModel>>((ref) async {
  ref.watch(demoPracharProvider);
  final service = ref.watch(pracharServiceProvider);
  const filter = PracharFilter(status: AppConstants.reportSubmitted);
  return service.fetchReports(filter: filter);
});

class PracharService {
  final SupabaseClient? _client;
  final Ref _ref;

  PracharService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Fetches reports matching the filter with strict role-based visibility rules:
  Future<List<PracharReportModel>> fetchReports({required PracharFilter filter}) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final currentUserId = currentUser?.id ?? '';
    final myDistrict = currentUser?.assignedDistrict;
    final myCenterId = currentUser?.assignedCenterId;

    // -------------------------------------------------------------------------
    // 1. DEMO MODE PATH
    // -------------------------------------------------------------------------
    if (_isDemoMode || _client == null) {
      AppLogger.info('Fetching prachar reports from Demo store', 'PracharService');
      final allReports = _ref.read(demoPracharProvider);

      return allReports.where((report) {
        // Role Scoping:
        // - Master/Volunteer: sees only their own reports
        if (userRole == UserRole.volunteerMaster) {
          if (report.authorId != currentUserId && report.authorId != 'demo-volunteer-001') {
            return false;
          }
        }
        // - Center In-Charge: sees reports for their center or their own
        else if (userRole == UserRole.centerInCharge) {
          final isMyCenter = myCenterId != null && report.centerId == myCenterId;
          final isMyReport = report.authorId == currentUserId;
          if (!isMyCenter && !isMyReport) return false;
        }
        // - District Coordinator: sees reports in their assigned district
        else if (userRole == UserRole.districtCoordinator) {
          if (myDistrict != null && report.district != myDistrict) {
            return false;
          }
        }
        // - State Admin: sees all reports across Odisha

        // Filter: District
        if (filter.district != null && filter.district != 'All Districts') {
          if (report.district != filter.district) return false;
        }

        // Filter: Center
        if (filter.centerId != null && filter.centerId!.isNotEmpty) {
          if (report.centerId != filter.centerId) return false;
        }

        // Filter: Activity Type
        if (filter.activityType != null && filter.activityType != 'All Types') {
          if (report.activityType != filter.activityType) return false;
        }

        // Filter: Status
        if (filter.status != null && filter.status != 'all') {
          if (report.status != filter.status) return false;
        }

        // Filter: Date Range
        if (filter.startDate != null) {
          if (report.activityDate.isBefore(filter.startDate!)) return false;
        }
        if (filter.endDate != null) {
          if (report.activityDate.isAfter(filter.endDate!)) return false;
        }

        // Search text: location, author name, lead master, or activity type
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchLoc = report.locationName.toLowerCase().contains(q);
          final matchMaster = report.leadMasterName?.toLowerCase().contains(q) ?? false;
          final matchAuthor = report.authorName?.toLowerCase().contains(q) ?? false;
          final matchType = report.activityType.toLowerCase().contains(q);
          final matchSummary = report.summary?.toLowerCase().contains(q) ?? false;

          if (!matchLoc && !matchMaster && !matchAuthor && !matchType && !matchSummary) {
            return false;
          }
        }

        return true;
      }).toList();
    }

    // -------------------------------------------------------------------------
    // 2. LIVE SUPABASE DATABASE PATH (Row Level Security enforced)
    // -------------------------------------------------------------------------
    try {
      AppLogger.info('Fetching prachar reports from Supabase', 'PracharService');

      var query = _client.from('prachar_reports').select();

      // District filter
      if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
        query = query.eq('district', filter.district!);
      }

      // Center filter
      if (filter.centerId != null && filter.centerId!.isNotEmpty) {
        query = query.eq('center_id', filter.centerId!);
      }

      // Status filter
      if (filter.status != null && filter.status != 'all' && filter.status!.isNotEmpty) {
        query = query.eq('status', filter.status!);
      }

      // Activity Type filter
      if (filter.activityType != null && filter.activityType != 'All Types' && filter.activityType!.isNotEmpty) {
        query = query.eq('activity_type', filter.activityType!);
      }

      final response = await query.order('activity_date', ascending: false);
      final List<dynamic> data = response as List<dynamic>;
      var results = data.map((json) => PracharReportModel.fromMap(json as Map<String, dynamic>)).toList();

      // In-memory text search for fast response
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        results = results.where((report) {
          final matchLoc = report.locationName.toLowerCase().contains(q);
          final matchMaster = report.leadMasterName?.toLowerCase().contains(q) ?? false;
          final matchAuthor = report.authorName?.toLowerCase().contains(q) ?? false;
          final matchType = report.activityType.toLowerCase().contains(q);
          final matchSummary = report.summary?.toLowerCase().contains(q) ?? false;
          return matchLoc || matchMaster || matchAuthor || matchType || matchSummary;
        }).toList();
      }

      return results;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching prachar reports', e, null, 'PracharService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching prachar reports', e, stack, 'PracharService');
      throw const DatabaseFailure('Unable to load prachar reports. Please check your network.');
    }
  }

  /// Creates a new prachar report as either Draft or Submitted:
  Future<PracharReportModel> createReport(PracharReportModel report) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final currentUserId = currentUser?.id ?? '';
    final authorName = currentUser?.fullName ?? 'Volunteer';

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final newReport = report.copyWith(
        id: 'demo-report-${DateTime.now().millisecondsSinceEpoch}',
        authorId: currentUserId.isNotEmpty ? currentUserId : 'demo-volunteer-001',
        authorName: authorName,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _ref.read(demoPracharProvider.notifier).addReport(newReport);
      _invalidateProviders();
      return newReport;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Inserting prachar report at ${report.locationName}', 'PracharService');
      final insertData = report.toMap();
      insertData['author_id'] = _client.auth.currentUser!.id; // Guarantee author is authenticated user

      final response = await _client
          .from('prachar_reports')
          .insert(insertData)
          .select()
          .single();

      _invalidateProviders();
      return PracharReportModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error creating prachar report', e, null, 'PracharService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You can only submit reports under your own account.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error creating prachar report', e, stack, 'PracharService');
      throw const DatabaseFailure('Failed to save prachar report. Please try again.');
    }
  }

  /// Updates an existing draft or reports returned for correction:
  Future<PracharReportModel> updateReport(PracharReportModel report) async {
    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final updated = report.copyWith(updatedAt: DateTime.now());
      _ref.read(demoPracharProvider.notifier).updateReport(updated);
      _invalidateProviders();
      return updated;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Updating prachar report ID: ${report.id}', 'PracharService');
      final updateData = report.toMap();

      final response = await _client
          .from('prachar_reports')
          .update(updateData)
          .eq('id', report.id)
          .select()
          .single();

      _invalidateProviders();
      return PracharReportModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating prachar report', e, null, 'PracharService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: Submitted or approved reports cannot be edited.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating prachar report', e, stack, 'PracharService');
      throw const DatabaseFailure('Failed to update prachar report. Please try again.');
    }
  }

  /// State Admin approval action: approves, rejects, or requests corrections:
  Future<void> reviewReport({
    required String reportId,
    required String newStatus,
    String? adminComment,
  }) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    if (currentUser?.role != UserRole.stateAdmin) {
      throw const PermissionFailure('Access denied: Only State Admins can approve or reject reports.');
    }

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      _ref.read(demoPracharProvider.notifier).reviewReport(reportId, newStatus, adminComment);
      _invalidateProviders();
      return;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('State Admin reviewing report $reportId -> $newStatus', 'PracharService');

      await _client.from('prachar_reports').update({
        'status': newStatus,
        'admin_comment': adminComment?.trim().isEmpty == true ? null : adminComment?.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', reportId);

      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error reviewing prachar report', e, null, 'PracharService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error reviewing report', e, stack, 'PracharService');
      throw const DatabaseFailure('Failed to record review action. Please try again.');
    }
  }

  /// Calculates real monthly metrics for coordinator dashboard:
  Future<PracharDashboardStats> fetchDashboardStats() async {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);

    // Fetch reports for the current user's scope
    final reports = await fetchReports(filter: const PracharFilter());

    int thisMonthCount = 0;
    int approvedCount = 0;
    int totalParticipants = 0;
    int firstTimers = 0;
    int awaitingReview = 0;

    for (final r in reports) {
      if (!r.activityDate.isBefore(startOfMonth)) {
        thisMonthCount++;
      }
      if (r.status == AppConstants.reportApproved) {
        approvedCount++;
        totalParticipants += r.attendeeCount;
        firstTimers += r.firstTimeMeditatorCount;
      }
      if (r.status == AppConstants.reportSubmitted) {
        awaitingReview++;
      }
    }

    return PracharDashboardStats(
      reportsThisMonth: thisMonthCount,
      approvedReports: approvedCount,
      totalParticipants: totalParticipants,
      firstTimeMeditators: firstTimers,
      awaitingReviewCount: awaitingReview,
    );
  }

  void _invalidateProviders() {
    _ref.invalidate(pracharStatsProvider);
    _ref.invalidate(adminPendingReportsProvider);
  }
}
