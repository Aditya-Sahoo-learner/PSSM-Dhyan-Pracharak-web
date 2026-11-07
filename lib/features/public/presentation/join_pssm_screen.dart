// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PUBLIC "JOIN PSSM ODISHA" SCREEN
// ==============================================================================
//
// What this file does:
// A public, unauthenticated registration screen for external seekers, meditators,
// and volunteer applicants to express interest in PSSM Odisha activities.
//
// Why it is needed:
// Preserves the strict separation between internal coordinator operations and
// public outreach. Public visitors can register interest here without ever
// obtaining access to internal data, prachar reports, or directories.
//
// Privacy rules:
// - Never collects Aadhaar, banking details, passwords, or medical records.
// - Features an embedded privacy notice explaining how information is used.
// - Includes zero-cost anti-spam bot traps and cooldown checks.
//
// Who can edit this:
// - Safe to customize Odia / English instructions, field helper hints, and layout.
// - Do NOT remove the consent checkbox or validation logic without technical help.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failure.dart';
import '../../../models/public_interest_application_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/applications_service.dart';

class JoinPssmScreen extends ConsumerStatefulWidget {
  const JoinPssmScreen({super.key});

  @override
  ConsumerState<JoinPssmScreen> createState() => _JoinPssmScreenState();
}

class _JoinPssmScreenState extends ConsumerState<JoinPssmScreen> {
  final _formKey = GlobalKey<FormState>();

  // Text editing controllers
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _cityVillageController = TextEditingController();
  final _messageController = TextEditingController();
  final _honeypotController = TextEditingController(); // Hidden trap for spam bots

  // Selection states
  String _selectedDistrict = AppConstants.odishaDistricts.first;
  String _selectedInterest = PublicInterestApplicationModel.interestMeditationLearner;
  String _selectedLanguage = PublicInterestApplicationModel.langOdia;
  bool _consentGiven = false;

  // Form progression state
  bool _isSubmitting = false;
  bool _isSubmitted = false;
  String? _submittedApplicantName;
  late final DateTime _pageLoadTime;

  @override
  void initState() {
    super.initState();
    _pageLoadTime = DateTime.now();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _cityVillageController.dispose();
    _messageController.dispose();
    _honeypotController.dispose();
    super.dispose();
  }

  /// Handles form submission with anti-spam duration check
  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_consentGiven) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.alertError,
          content: Text('Please check the consent box so we may contact you.'),
        ),
      );
      return;
    }

    final fillDuration = DateTime.now().difference(_pageLoadTime);

    setState(() => _isSubmitting = true);

    try {
      final service = ref.read(applicationsServiceProvider);
      final result = await service.submitPublicApplication(
        fullName: _nameController.text,
        phone: _phoneController.text,
        email: _emailController.text,
        district: _selectedDistrict,
        cityOrVillage: _cityVillageController.text,
        interestType: _selectedInterest,
        preferredLanguage: _selectedLanguage,
        message: _messageController.text,
        consentGiven: _consentGiven,
        honeypot: _honeypotController.text,
        fillDuration: fillDuration,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          _isSubmitted = true;
          _submittedApplicantName = _nameController.text.trim();
        });
      }
    } on Failure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.alertError,
            content: Text(e.message),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.alertError,
            content: Text('Failed to submit: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text('Join PSSM Odisha (ଯୋଗଦାନ)'),
        backgroundColor: AppColors.surfaceLight,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          tooltip: 'Return to Login / ପୋର୍ଟାଲ୍ ଫେରନ୍ତୁ',
          onPressed: () => context.go(RoutePaths.login),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: _isSubmitted ? _buildSuccessCard() : _buildFormCard(),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Success Confirmation Screen
  // ---------------------------------------------------------------------------
  Widget _buildSuccessCard() {
    return Card(
      elevation: 1,
      color: AppColors.surfaceLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.meditationGreenContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                size: 52,
                color: AppColors.meditationGreen,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Enquiry Submitted Successfully!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'ଆପଣଙ୍କ ଅନୁରୋଧ ସଫଳତାର ସହ ଗ୍ରହଣ କରାଯାଇଛି।',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.saffronPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Thank you, ${_submittedApplicantName ?? 'dear seeker'}!\n\n'
              'Your request has been forwarded to the PSSM Odisha district coordination team. '
              'A coordinator will reach out to you on your mobile number to guide you with meditation centers, books, or seva opportunities.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: () => context.go(RoutePaths.login),
              icon: const Icon(Icons.home_outlined),
              label: const Text('Return to Portal Login (ପୋର୍ଟାଲ୍ ଫେରନ୍ତୁ)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.saffronPrimary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Public Interest Form
  // ---------------------------------------------------------------------------
  Widget _buildFormCard() {
    return Card(
      elevation: 1,
      color: AppColors.surfaceLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with Pyramid Logo
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.saffronContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.change_history_rounded,
                      size: 40,
                      color: AppColors.saffronPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Join PSSM Odisha',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'ପିରାମିଡ୍ ସ୍ପିରିଚୁଆଲ୍ ସୋସାଇଟିଜ୍ ମୁଭମେଣ୍ଟ - ଓଡ଼ିଶା',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.saffronPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Express your interest in learning meditation, volunteering for seva, or connecting with local Dhyana Kendras across Odisha.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 24),

              // ---------------------------------------------------------------
              // Anti-Spam Honeypot Field (Invisible to legitimate human users)
              // ---------------------------------------------------------------
              Visibility(
                visible: false,
                maintainState: true,
                child: TextField(
                  controller: _honeypotController,
                  decoration: const InputDecoration(labelText: 'Website (leave blank)'),
                ),
              ),

              // 1. Full Name (Required)
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name (ପୂରା ନାମ) *',
                  hintText: 'e.g. Ramesh Chandra Jena',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 2) {
                    return 'Please enter your full name (at least 2 letters).';
                  }
                  if (val.trim().length > 100) {
                    return 'Full name must not exceed 100 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 2. Mobile Phone (Required)
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number (ମୋବାଇଲ୍ ନମ୍ବର) *',
                  hintText: 'e.g. 94370 12345',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  final digits = val?.trim().replaceAll(RegExp(r'[^0-9]'), '') ?? '';
                  if (digits.length < 10) {
                    return 'Please enter a valid 10-digit mobile number.';
                  }
                  if (digits.length > 15) {
                    return 'Mobile number must not exceed 15 digits.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 3. Email (Optional)
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address (ଇମେଲ୍ - ଇଚ୍ଛାଧୀନ)',
                  hintText: 'e.g. name@example.com (optional)',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  if (val != null && val.trim().isNotEmpty) {
                    if (!val.contains('@') || !val.contains('.')) {
                      return 'Please enter a valid email address or leave blank.';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 4. District in Odisha (Required)
              DropdownButtonFormField<String>(
                initialValue: _selectedDistrict,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Your District in Odisha (ଜିଲ୍ଲା) *',
                  prefixIcon: Icon(Icons.location_city_outlined),
                  border: OutlineInputBorder(),
                ),
                items: AppConstants.odishaDistricts.map((d) {
                  return DropdownMenuItem<String>(
                    value: d,
                    child: Text(d, style: const TextStyle(fontSize: 13.5), overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedDistrict = val);
                },
              ),
              const SizedBox(height: 16),

              // 5. City or Village (Optional)
              TextFormField(
                controller: _cityVillageController,
                decoration: const InputDecoration(
                  labelText: 'City / Village / Block (ସହର / ଗ୍ରାମ - ଇଚ୍ଛାଧୀନ)',
                  hintText: 'e.g. Konark, Nimapada Block',
                  prefixIcon: Icon(Icons.home_work_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),

              // 6. Interest Type
              const Text(
                'How would you like to connect? (ଆପଣଙ୍କ ରୁଚି) *',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _selectedInterest,
                isExpanded: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.spa_outlined),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: PublicInterestApplicationModel.interestMeditationLearner,
                    child: Text('Learn Meditation (ଧ୍ୟାନ ଶିକ୍ଷାର୍ଥୀ)'),
                  ),
                  DropdownMenuItem(
                    value: PublicInterestApplicationModel.interestEventUpdates,
                    child: Text('Event & Retreat Updates (କାର୍ଯ୍ୟକ୍ରମ ସୂଚନା)'),
                  ),
                  DropdownMenuItem(
                    value: PublicInterestApplicationModel.interestVolunteerSeva,
                    child: Text('Volunteer / Seva (ସ୍ୱେଚ୍ଛାସେବକ / ସେବା)'),
                  ),
                  DropdownMenuItem(
                    value: PublicInterestApplicationModel.interestMasterEnquiry,
                    child: Text('Meditation Master Enquiry (ମାଷ୍ଟର ଅନୁସନ୍ଧାନ)'),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedInterest = val);
                },
              ),
              const SizedBox(height: 20),

              // 7. Preferred Language
              const Text(
                'Preferred Language for Contact (ଯୋଗାଯୋଗ ଭାଷା) *',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Odia (ଓଡ଼ିଆ)'),
                    selected: _selectedLanguage == PublicInterestApplicationModel.langOdia,
                    selectedColor: AppColors.saffronContainer,
                    onSelected: (val) {
                      if (val) setState(() => _selectedLanguage = PublicInterestApplicationModel.langOdia);
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Hindi (हिन्दी)'),
                    selected: _selectedLanguage == PublicInterestApplicationModel.langHindi,
                    selectedColor: AppColors.saffronContainer,
                    onSelected: (val) {
                      if (val) setState(() => _selectedLanguage = PublicInterestApplicationModel.langHindi);
                    },
                  ),
                  ChoiceChip(
                    label: const Text('English'),
                    selected: _selectedLanguage == PublicInterestApplicationModel.langEnglish,
                    selectedColor: AppColors.saffronContainer,
                    onSelected: (val) {
                      if (val) setState(() => _selectedLanguage = PublicInterestApplicationModel.langEnglish);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 8. Short Message (Optional)
              TextFormField(
                controller: _messageController,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Short Message or Question (ସଂକ୍ଷିପ୍ତ ବାର୍ତ୍ତା - ଇଚ୍ଛାଧୀନ)',
                  hintText: 'Tell us about your meditation journey or any specific guidance needed...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),

              // 9. Privacy Notice Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, size: 20, color: AppColors.meditationGreen),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Privacy Notice (ଗୋପନୀୟତା ସୂଚନା)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'PSSM Odisha collects only your contact information to respond to your spiritual enquiry. '
                            'We never collect Aadhaar numbers, banking details, passwords, or financial data. '
                            'Your details are never shared with external or commercial third parties.',
                            style: TextStyle(fontSize: 11, height: 1.4, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 10. Consent Checkbox (Mandatory)
              CheckboxListTile(
                value: _consentGiven,
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.saffronPrimary,
                title: const Text(
                  'I consent to PSSM Odisha contacting me regarding my meditation request.\n'
                  '(ମୁଁ ମୋର ଅନୁରୋଧ ସମ୍ପର୍କରେ PSSM ଓଡ଼ିଶା ମୋତେ ଯୋଗାଯୋଗ କରିବାକୁ ସମ୍ମତି ଦେଉଛି)',
                  style: TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textPrimary),
                ),
                onChanged: (val) {
                  setState(() => _consentGiven = val ?? false);
                },
              ),
              const SizedBox(height: 20),

              // Submit Button
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _handleSubmit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(
                  _isSubmitting
                      ? 'Submitting...'
                      : 'Submit Expression of Interest (ଅନୁରୋଧ ଦାଖଲ କରନ୍ତୁ)',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.saffronPrimary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),

              // Back to Portal
              TextButton(
                onPressed: () => context.go(RoutePaths.login),
                child: const Text('Already an appointed Coordinator? Sign In here (ଲଗ୍ ଇନ୍)'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
