// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - AUTHENTICATION & SESSION SERVICE
// ==============================================================================
//
// What this file does:
// Manages coordinator authentication:
// 1. Passwordless Email Magic-Link sign-in (`signInWithMagicLink`).
// 2. Auth session tracking via Supabase `onAuthStateChange`.
// 3. Loading the authenticated user's `profiles` record (including role and district).
// 4. Safe Demo Mode fallback when Supabase keys are not configured or when
//    testing offline.
// 5. Secure sign-out.
//
// Why it is needed:
// Guarantees that only authorized PSSM coordinators access district data, and
// ensures users are never stuck if internet is down or keys are placeholders.
//
// Effect of changing this file:
// Incorrect edits can break login, fail to detect expired sessions, or fail
// to load coordinator permissions.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/app_user.dart';
import '../models/center_model.dart';
import '../models/user_role.dart';
import 'centers_service.dart';
import 'district_lead_service.dart';
import 'supabase_service.dart';

/// Provider for AuthService singleton
final authServiceProvider = Provider<AuthService>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthService(supabase, ref);
});

/// Stream of Supabase Auth state events (Signed in, Signed out, Token refreshed)
final authStateChangesProvider = StreamProvider<AuthState?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return Stream.value(null);
  }
  return client.auth.onAuthStateChange;
});

/// Flag indicating whether the app is currently running in local Demo Preview mode
final isDemoModeProvider = StateProvider<bool>((ref) {
  // CRITICAL SECURITY RULE: Demo Mode must NEVER be entered in a release/production build
  if (kReleaseMode) return false;
  // If no valid live Supabase credentials exist in debug/dev, default to demo mode
  return !Env.hasValidSupabaseCredentials;
});

/// Active preview role when running in Demo Mode
final demoUserRoleProvider = StateProvider<UserRole>((ref) {
  return UserRole.districtCoordinator;
});

/// Active user profile provider.
/// Resolves the authenticated user's profile from the Supabase `profiles` table,
/// or provides the appropriate mock profile when in Demo Mode.
final currentUserProfileProvider = FutureProvider<AppUser?>((ref) async {
  final isDemo = ref.watch(isDemoModeProvider);
  final demoRole = ref.watch(demoUserRoleProvider);

  // If in demo mode, return mock profile matching selected preview role
  if (isDemo) {
    switch (demoRole) {
      case UserRole.stateAdmin:
        return AppUser.mockStateAdmin();
      case UserRole.districtCoordinator:
        return AppUser.mockGuest();
      case UserRole.centerInCharge:
        return const AppUser(
          id: 'demo-incharge-001',
          email: 'incharge@pssm-odisha.org',
          fullName: 'Bhubaneswar Kendra In-Charge',
          phoneNumber: '+91 94371 44556',
          role: UserRole.centerInCharge,
          assignedDistrict: 'Khordha (Bhubaneswar)',
          assignedCenterId: 'demo-center-001',
        );
      case UserRole.volunteerMaster:
        return AppUser.mockVolunteer();
    }
  }

  // Live Supabase Mode
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;

  final session = client.auth.currentSession;
  final user = session?.user;
  if (user == null) return null;

  try {
    final response = await client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (response != null) {
      return AppUser.fromMap(response, email: user.email);
    }

    // =========================================================================
    // STRICT SECURITY RULE FOR UNINVITED / UNSYNCED USERS:
    // If no profile row exists in the database yet, we DO NOT assign any role
    // or active status. The user is strictly treated as unapproved until an
    // active State Admin invites them and their record is verified.
    // =========================================================================
    return AppUser.unapproved(
      id: user.id,
      email: user.email ?? '',
      fullName: user.userMetadata?['full_name'] as String? ?? 'PSSM Member',
    );
  } catch (e, stack) {
    AppLogger.error('Failed to load user profile from Supabase', e, stack, 'AuthService');
    return null;
  }
});

class AuthService {
  final SupabaseClient? _client;
  final Ref _ref;

  AuthService(this._client, this._ref);

  /// Checks whether a live Supabase connection is currently active
  bool get isLiveSupabaseAvailable => _client != null && Env.hasValidSupabaseCredentials;

  /// Current authenticated Supabase user (if signed in)
  User? get currentAuthUser => _client?.auth.currentUser;

  /// Signs in using Email or Mobile Number and Password.
  /// - Email login uses Supabase Auth `signInWithPassword`.
  /// - Mobile login uses the `mobile-login` Edge Function so phone-to-email
  ///   resolution happens strictly server-side without exposing user emails.
  Future<void> signInWithEmailOrPhone({
    required String identifier,
    required String password,
  }) async {
    final cleanIdentifier = identifier.trim();
    final cleanPassword = password;

    if (cleanIdentifier.isEmpty) {
      throw const AuthFailure('Please enter your email address or mobile number.');
    }
    if (cleanPassword.isEmpty) {
      throw const AuthFailure('Please enter your password.');
    }

    final isEmail = cleanIdentifier.contains('@');
    if (isEmail) {
      final cleanEmail = cleanIdentifier.toLowerCase();
      if (!cleanEmail.contains('.')) {
        throw const AuthFailure('Please enter a valid email address.');
      }
      await signInWithPassword(email: cleanEmail, password: cleanPassword);
      return;
    }

    // Mobile number validation
    final digits = cleanIdentifier.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      throw const AuthFailure('Please enter a valid 10-digit mobile number or email address.');
    }

    if (!isLiveSupabaseAvailable) {
      if (kReleaseMode) {
        throw const AuthFailure('Live backend connection is not configured.');
      }
      AppLogger.info('Demo Mode active: Simulating mobile login for $digits', 'AuthService');
      _ref.read(isDemoModeProvider.notifier).state = true;
      return;
    }

    try {
      AppLogger.info('Attempting mobile sign-in via Edge Function', 'AuthService');
      final response = await _client!.functions.invoke(
        'mobile-login',
        body: {'phone': cleanIdentifier, 'password': cleanPassword},
      );

      final data = response.data;
      if (response.status != 200 || data is! Map) {
        throw const AuthFailure('Invalid mobile number or password. Please check your credentials and try again.');
      }

      final sessionMap = data['session'];
      final refreshToken = sessionMap is Map ? sessionMap['refresh_token'] as String? : null;
      if (refreshToken == null || refreshToken.isEmpty) {
        throw const AuthFailure('Invalid mobile number or password. Please check your credentials and try again.');
      }

      await _client.auth.setSession(refreshToken);
      _ref.read(isDemoModeProvider.notifier).state = false;
      _ref.invalidate(currentUserProfileProvider);
    } on AuthFailure {
      rethrow;
    } on FunctionException catch (e) {
      AppLogger.error('Edge Function error during mobile login', e, null, 'AuthService');
      throw const AuthFailure('Invalid mobile number or password. Please check your credentials and try again.');
    } on AuthException catch (e) {
      AppLogger.error('Supabase AuthException during mobile login', e, null, 'AuthService');
      throw AuthFailure(e.message, code: e.statusCode);
    } catch (e, stack) {
      AppLogger.error('Unexpected error during mobile login', e, stack, 'AuthService');
      throw const AuthFailure('Failed to sign in. Please check your internet connection and try again.');
    }
  }

  /// Signs in using official email address and password.
  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = password;

    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const AuthFailure('Please enter a valid email address.');
    }
    if (cleanPassword.isEmpty) {
      throw const AuthFailure('Please enter your password.');
    }

    if (!isLiveSupabaseAvailable) {
      if (kReleaseMode) {
        throw const AuthFailure('Live backend connection is not configured.');
      }
      AppLogger.info('Demo Mode active: Simulating password login for $cleanEmail', 'AuthService');
      _ref.read(isDemoModeProvider.notifier).state = true;
      return;
    }

    try {
      AppLogger.info('Attempting password sign-in for $cleanEmail', 'AuthService');
      await _client!.auth.signInWithPassword(
        email: cleanEmail,
        password: cleanPassword,
      );

      // Disable demo mode when using real Supabase
      _ref.read(isDemoModeProvider.notifier).state = false;
      _ref.invalidate(currentUserProfileProvider);
    } on AuthException catch (e) {
      AppLogger.error('Supabase AuthException during password login', e, null, 'AuthService');
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid login credentials') || msg.contains('invalid grant')) {
        throw const AuthFailure('Invalid email or password. Please check your credentials and try again.');
      } else if (msg.contains('email not confirmed')) {
        throw const AuthFailure('Please verify your email address before signing in.');
      }
      throw AuthFailure(e.message, code: e.statusCode);
    } catch (e, stack) {
      AppLogger.error('Unexpected error during password login', e, stack, 'AuthService');
      throw const AuthFailure('Failed to sign in. Please check your internet connection and try again.');
    }
  }

  /// Registers a new coordinator account with email and password.
  /// Strict Security Rule: Even after signup, the account remains unapproved
  /// until an active PSSM Odisha State Admin verifies and activates the user.
  Future<AuthResponse?> signUpWithPassword({
    required String email,
    required String password,
    String? fullName,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = password.trim();

    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const AuthFailure('Please enter a valid email address.');
    }
    if (cleanPassword.length < 8) {
      throw const AuthFailure('Password must be at least 8 characters long.');
    }

    if (!isLiveSupabaseAvailable) {
      if (kReleaseMode) {
        throw const AuthFailure('Live backend connection is not configured.');
      }
      AppLogger.info('Demo Mode active: Simulating signup for $cleanEmail', 'AuthService');
      _ref.read(isDemoModeProvider.notifier).state = true;
      return null;
    }

    try {
      AppLogger.info('Registering new coordinator account for $cleanEmail', 'AuthService');
      final response = await _client!.auth.signUp(
        email: cleanEmail,
        password: cleanPassword,
        data: fullName != null && fullName.trim().isNotEmpty
            ? {'full_name': fullName.trim()}
            : null,
      );

      _ref.read(isDemoModeProvider.notifier).state = false;
      _ref.invalidate(currentUserProfileProvider);
      return response;
    } on AuthException catch (e) {
      AppLogger.error('Supabase AuthException during signup', e, null, 'AuthService');
      final msg = e.message.toLowerCase();
      if (msg.contains('already registered') || msg.contains('user already exists')) {
        throw const AuthFailure('An account with this email already exists. Please sign in instead.');
      } else if (msg.contains('weak password') || msg.contains('at least 6 characters') || msg.contains('at least 8 characters')) {
        throw const AuthFailure('Please choose a stronger password (minimum 8 characters).');
      }
      throw AuthFailure(e.message, code: e.statusCode);
    } catch (e, stack) {
      AppLogger.error('Unexpected error during signup', e, stack, 'AuthService');
      throw const AuthFailure('Failed to register account. Please check your connection and try again.');
    }
  }

  /// Sends a password reset email using Supabase resetPasswordForEmail.
  Future<void> sendPasswordResetEmail({required String email}) async {
    final cleanEmail = email.trim().toLowerCase();

    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const AuthFailure('Please enter a valid email address.');
    }

    if (!isLiveSupabaseAvailable) {
      if (kReleaseMode) {
        throw const AuthFailure('Live backend connection is not configured.');
      }
      AppLogger.info('Demo Mode active: Simulating password reset email to $cleanEmail', 'AuthService');
      return;
    }

    try {
      AppLogger.info('Sending password reset email to $cleanEmail', 'AuthService');
      await _client!.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: kIsWeb ? null : 'org.pssm.odisha.hub://reset-callback',
      );
    } on AuthException catch (e) {
      AppLogger.error('Supabase AuthException during password reset', e, null, 'AuthService');
      throw AuthFailure(e.message, code: e.statusCode);
    } catch (e, stack) {
      AppLogger.error('Unexpected error during password reset', e, stack, 'AuthService');
      throw const AuthFailure('Failed to send password reset email. Please try again.');
    }
  }

  /// Fetches active Dhyana Kendras in a district for the Sign Up form.
  Future<List<Map<String, dynamic>>> fetchRegistrationCenters(String district) async {
    final cleanDistrict = district.trim();
    if (cleanDistrict.isEmpty) return [];

    if (!isLiveSupabaseAvailable) {
      final demoCenters = _ref.read(demoCentersProvider);
      return demoCenters
          .where((c) => c.district.toLowerCase() == cleanDistrict.toLowerCase())
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'district': c.district,
                'has_incharge': c.inchargeId != null && c.inchargeId!.isNotEmpty,
              })
          .toList();
    }

    try {
      final res = await _client!.rpc<dynamic>(
        'get_centers_for_registration',
        params: {'p_district': cleanDistrict},
      );
      if (res is List) {
        return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      return [];
    } catch (e, stack) {
      AppLogger.error('Failed to fetch registration centers', e, stack, 'AuthService');
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // [BEGINNER GUIDE: CLAIMING AN INVITATION]
  // What this does:
  //   Calls the secure database function `claim_my_invitation()` to link an
  //   invitation that was added after the coordinator first signed in.
  // Why it is needed:
  //   If a coordinator logs in before their State Admin adds their invitation,
  //   their account starts in an unapproved state. Once the State Admin adds
  //   them, clicking "Check Approval Status" invokes this function to claim
  //   the pending invite and activate their role without needing database access.
  // What may safely be changed:
  //   The error logging or user-facing message formatting.
  // What should NOT be changed without developer help:
  //   The RPC call name `claim_my_invitation` which maps to the PostgreSQL function.
  // ---------------------------------------------------------------------------
  Future<Map<String, dynamic>> claimPendingInvitation() async {
    if (!isLiveSupabaseAvailable) {
      return {'success': false, 'message': 'Demo Mode active. No live invitation to claim.'};
    }

    try {
      final res = await _client!.rpc<dynamic>('claim_my_invitation');
      // Invalidate the current profile so Riverpod fetches the newly assigned role
      _ref.invalidate(currentUserProfileProvider);
      return Map<String, dynamic>.from(res as Map);
    } catch (e, stack) {
      AppLogger.error('Failed to claim pending invitation', e, stack, 'AuthService');
      return {'success': false, 'message': e.toString()};
    }
  }

  /// Registers a newly signed-up user as a Master / Volunteer (Instant Activation).
  Future<Map<String, dynamic>> registerMasterVolunteer({
    required String fullName,
    required String phone,
    required String district,
    String? centerId,
  }) async {
    final cleanName = fullName.trim();
    final cleanDistrict = district.trim();

    if (cleanName.isEmpty) throw const AuthFailure('Full name is required.');
    if (cleanDistrict.isEmpty) throw const AuthFailure('District is required.');

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode active: Simulating Master / Volunteer registration for $cleanName', 'AuthService');
      enterDemoMode(UserRole.volunteerMaster);
      _ref.invalidate(currentUserProfileProvider);
      return {
        'success': true,
        'role': 'master_volunteer',
        'status': 'ACTIVE',
        'message': 'Master / Volunteer registration successful.',
      };
    }

    try {
      final res = await _client!.rpc<dynamic>('register_master_volunteer', params: {
        'p_full_name': cleanName,
        'p_phone': phone.trim(),
        'p_district': cleanDistrict,
        'p_center_id': centerId,
      });
      _ref.invalidate(currentUserProfileProvider);
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error registering master volunteer', e, null, 'AuthService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error registering master volunteer', e, stack, 'AuthService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Registers a newly signed-up user as a Centre In-Charge (Instant Activation with Kendra record).
  Future<Map<String, dynamic>> registerCenterIncharge({
    required String fullName,
    required String phone,
    required String district,
    String? centerName,
    String? centerAddress,
    String? additionalInfo,
    String? existingCenterId,
  }) async {
    final cleanName = fullName.trim();
    final cleanDistrict = district.trim();
    final cleanCenterName = centerName?.trim() ?? '';

    if (cleanName.isEmpty) throw const AuthFailure('Full name is required.');
    if (cleanDistrict.isEmpty) throw const AuthFailure('District is required.');
    if (existingCenterId == null && cleanCenterName.isEmpty) {
      throw const AuthFailure('Centre name is required.');
    }

    if (!isLiveSupabaseAvailable) {
      AppLogger.info('Demo Mode active: Simulating Centre In-Charge registration for $cleanName', 'AuthService');
      String assignedCenterId;
      if (existingCenterId != null) {
        assignedCenterId = existingCenterId;
        final existingCenter = _ref.read(demoCentersProvider).where((c) => c.id == existingCenterId).firstOrNull;
        if (existingCenter != null) {
          _ref.read(demoCentersProvider.notifier).updateCenter(
            existingCenter.copyWith(inchargeId: 'demo-incharge-001'),
          );
        }
      } else {
        final newCenter = CenterModel(
          id: 'demo-center-${DateTime.now().millisecondsSinceEpoch}',
          name: cleanCenterName,
          district: cleanDistrict,
          address: centerAddress?.trim() ?? '',
          inchargeId: 'demo-incharge-001',
          status: 'active',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _ref.read(demoCentersProvider.notifier).addCenter(newCenter);
        assignedCenterId = newCenter.id;
      }
      enterDemoMode(UserRole.centerInCharge);
      _ref.invalidate(currentUserProfileProvider);
      return {
        'success': true,
        'role': 'center_incharge',
        'status': 'ACTIVE',
        'center_id': assignedCenterId,
        'message': 'Centre In-charge registration successful.',
      };
    }

    try {
      final res = await _client!.rpc<dynamic>('register_center_incharge', params: {
        'p_full_name': cleanName,
        'p_phone': phone.trim(),
        'p_district': cleanDistrict,
        'p_center_name': cleanCenterName,
        'p_center_address': centerAddress?.trim() ?? '',
        'p_additional_info': additionalInfo?.trim(),
        if (existingCenterId != null) 'p_existing_center_id': existingCenterId,
      });
      _ref.invalidate(currentUserProfileProvider);
      return Map<String, dynamic>.from(res as Map);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error registering center in-charge', e, null, 'AuthService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error registering center in-charge', e, stack, 'AuthService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Submits an application for District Lead (Status: PENDING_APPROVAL).
  Future<Map<String, dynamic>> submitDistrictLeadApplication({
    required String fullName,
    required String phone,
    required String requestedDistrict,
    required String organizationalExperience,
    required String applicationReason,
    String? additionalInfo,
    String state = 'Odisha',
  }) async {
    return _ref.read(districtLeadServiceProvider).submitApplication(
      fullName: fullName,
      phone: phone,
      requestedDistrict: requestedDistrict,
      organizationalExperience: organizationalExperience,
      applicationReason: applicationReason,
      additionalInfo: additionalInfo,
      state: state,
    );
  }

  /// Switches the app into interactive Demo Mode for a specific role (Debug/Testing only)
  void enterDemoMode(UserRole role) {
    if (kReleaseMode) {
      AppLogger.warn('Demo Mode is disabled in production release builds', 'AuthService');
      return;
    }
    _ref.read(demoUserRoleProvider.notifier).state = role;
    _ref.read(isDemoModeProvider.notifier).state = true;
  }

  /// Signs the user out of their session safely
  Future<void> signOut() async {
    try {
      if (_client != null && _client.auth.currentSession != null) {
        await _client.auth.signOut();
      }
    } catch (e) {
      AppLogger.warn('Error during Supabase signOut: $e', 'AuthService');
    } finally {
      // Reset demo flag to allow fresh login
      _ref.read(isDemoModeProvider.notifier).state = false;
      _ref.invalidate(currentUserProfileProvider);
    }
  }
}

