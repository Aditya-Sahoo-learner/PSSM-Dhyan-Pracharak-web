import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../models/user_role.dart';
import '../../services/supabase_service.dart';

/// Supported UI languages matching `profiles.preferred_language` in Supabase.
enum AppLanguage {
  english('english', 'en', 'EN', 'English'),
  odia('odia', 'or', 'ଓଡ଼ିଆ', 'ଓଡ଼ିଆ (Odia)'),
  hindi('hindi', 'hi', 'हिं', 'हिन्दी (Hindi)');

  final String dbValue;
  final String languageCode;
  final String shortLabel;
  final String displayName;

  const AppLanguage(this.dbValue, this.languageCode, this.shortLabel, this.displayName);

  Locale get locale => Locale(languageCode);

  static AppLanguage fromString(String? value) {
    switch (value?.toLowerCase().trim()) {
      case 'odia':
      case 'or':
        return AppLanguage.odia;
      case 'hindi':
      case 'hi':
        return AppLanguage.hindi;
      case 'english':
      case 'en':
      default:
        return AppLanguage.english;
    }
  }
}

const _prefLanguageKey = 'pssm_preferred_language';

final appLanguageProvider = StateNotifierProvider<AppLanguageNotifier, AppLanguage>((ref) {
  return AppLanguageNotifier(ref);
});

final appStringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(appLanguageProvider);
  return AppStrings(lang);
});

class AppLanguageNotifier extends StateNotifier<AppLanguage> {
  final Ref _ref;

  AppLanguageNotifier(this._ref) : super(AppLanguage.english) {
    _loadSavedLanguage();
  }

  Future<void> _loadSavedLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefLanguageKey);
      if (saved != null) {
        state = AppLanguage.fromString(saved);
      }
    } catch (_) {
      // Safe fallback to English
    }
  }

  /// Applies language from loaded profile without overwriting explicit local choice
  void syncFromProfile(String? dbLanguage) {
    if (dbLanguage == null || dbLanguage.trim().isEmpty) return;
    final parsed = AppLanguage.fromString(dbLanguage);
    if (state != parsed) {
      state = parsed;
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    state = language;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLanguageKey, language.dbValue);
    } catch (_) {}

    // Persist to Supabase `profiles.preferred_language` when signed in
    try {
      final client = _ref.read(supabaseClientProvider);
      final userId = client?.auth.currentUser?.id;
      if (client != null && userId != null) {
        await client
            .from('profiles')
            .update({'preferred_language': language.dbValue})
            .eq('id', userId);
      }
    } catch (_) {
      // Non-blocking: local preference is already saved
    }
  }
}

class AppStrings {
  final AppLanguage language;

  const AppStrings(this.language);

  String _pick({required String en, required String or, required String hi}) {
    switch (language) {
      case AppLanguage.odia:
        return or;
      case AppLanguage.hindi:
        return hi;
      case AppLanguage.english:
        return en;
    }
  }

  // Branding & Portal
  String get appTitle => _pick(
        en: 'PSSM Odisha',
        or: 'PSSM ଓଡ଼ିଶା',
        hi: 'PSSM ओडिशा',
      );
  String get publicPortalSubtitle => _pick(
        en: 'Public Discovery Portal',
        or: 'ସାର୍ବଜନୀନ ଧ୍ୟାନ କେନ୍ଦ୍ର ପୋର୍ଟାଲ୍',
        hi: 'सार्वजनिक ध्यान केंद्र पोर्टल',
      );
  String get portalHeadline => _pick(
        en: 'Pyramid Spiritual Societies Movement — Odisha',
        or: 'ପିରାମିଡ୍ ସ୍ପିରିଚୁଆଲ୍ ସୋସାଇଟିଜ୍ ମୁଭମେଣ୍ଟ — ଓଡ଼ିଶା',
        hi: 'पिरामिड स्पिरिचुअल सोसाइटीज मूवमेंट — ओडिशा',
      );
  String get portalDescription => _pick(
        en: 'Discover active Dhyana Kendras, upcoming meditation workshops, and district contacts across all 30 districts of Odisha.',
        or: 'ଓଡ଼ିଶାର ସମସ୍ତ ୩୦ଟି ଜିଲ୍ଲାରେ ସକ୍ରିୟ ଧ୍ୟାନ କେନ୍ଦ୍ର, ଆଗାମୀ ଧ୍ୟାନ ଶିବିର ଏବଂ ଜିଲ୍ଲା ଯୋଗାଯୋଗ ତଥ୍ୟ ଖୋଜନ୍ତୁ।',
        hi: 'ओडिशा के सभी 30 जिलों में सक्रिय ध्यान केंद्र, आगामी ध्यान कार्यशालाएं और जिला संपर्क खोजें।',
      );

  // Navigation
  String get navDiscover => _pick(en: 'Discover', or: 'ଖୋଜନ୍ତୁ', hi: 'खोजें');
  String get navHome => _pick(en: 'Home', or: 'ମୁଖ୍ୟ ପୃଷ୍ଠା', hi: 'होम');
  String get navDashboard => _pick(en: 'Dashboard', or: 'ଡ୍ୟାସବୋର୍ଡ', hi: 'डैशबोर्ड');
  String get navKendras => _pick(en: 'Kendras', or: 'କେନ୍ଦ୍ର', hi: 'केंद्र');
  String get navKendrasFull => _pick(en: 'Dhyana Kendras (Centers)', or: 'ଧ୍ୟାନ କେନ୍ଦ୍ର ସମୂହ', hi: 'ध्यान केंद्र');
  String get navDistricts => _pick(en: 'Districts', or: 'ଜିଲ୍ଲା', hi: 'जिले');
  String get navDistrictsFull => _pick(en: 'Districts (30)', or: 'ଜିଲ୍ଲା ସଂଯୋଜନା (୩୦)', hi: 'जिले (30)');
  String get navPrachar => _pick(en: 'Prachar', or: 'ପ୍ରଚାର', hi: 'प्रचार');
  String get navPracharFull => _pick(en: 'Prachar & Reports', or: 'ଧ୍ୟାନ ପ୍ରଚାର ରିପୋର୍ଟ', hi: 'प्रचार रिपोर्ट');
  String get navEvents => _pick(en: 'Events', or: 'କାର୍ଯ୍ୟକ୍ରମ', hi: 'कार्यक्रम');
  String get navEventsFull => _pick(en: 'Events & Workshops', or: 'ଧ୍ୟାନ ଶିବିର ଓ କାର୍ଯ୍ୟକ୍ରମ', hi: 'कार्यक्रम और कार्यशालाएं');
  String get navPeople => _pick(en: 'People', or: 'ସଦସ୍ୟ', hi: 'सदस्य');
  String get navPeopleFull => _pick(en: 'Masters & Volunteers', or: 'ମାଷ୍ଟର ଓ ସ୍ୱେଚ୍ଛାସେବୀ', hi: 'मास्टर्स और स्वयंसेवक');
  String get navProfile => _pick(en: 'My Profile', or: 'ମୋ ପ୍ରୋଫାଇଲ୍', hi: 'मेरी प्रोफ़ाइल');
  String get navIdCard => _pick(en: 'My PSSM ID Card', or: 'ମୋ ପରିଚୟ ପତ୍ର', hi: 'मेरा PSSM पहचान पत्र');

  // Auth & Actions
  String get signIn => _pick(en: 'Sign In', or: 'ସାଇନ୍ ଇନ୍', hi: 'साइन इन');
  String get coordinatorSignIn => _pick(en: 'Coordinator Sign In', or: 'ସଂଯୋଜକ ସାଇନ୍ ଇନ୍', hi: 'समन्वयक साइन इन');
  String get signUp => _pick(en: 'Sign Up', or: 'ପଞ୍ଜୀକରଣ', hi: 'साइन अप');
  String get signOut => _pick(en: 'Sign Out', or: 'ସାଇନ୍ ଆଉଟ୍', hi: 'साइन आउट');
  String get browseKendras => _pick(en: 'Browse Kendras', or: 'କେନ୍ଦ୍ର ଦେଖନ୍ତୁ', hi: 'केंद्र देखें');
  String get upcomingEvents => _pick(en: 'Upcoming Events', or: 'ଆଗାମୀ କାର୍ଯ୍ୟକ୍ରମ', hi: 'आगामी कार्यक्रम');
  String get saveDraft => _pick(en: 'Save Draft', or: 'ଖସଡ଼ା ସାଇତନ୍ତୁ', hi: 'ड्राफ्ट सहेजें');
  String get submitForReview => _pick(en: 'Submit for Review', or: 'ସମୀକ୍ଷା ପାଇଁ ପଠାନ୍ତୁ', hi: 'समीक्षा के लिए भेजें');
  String get languageLabel => _pick(en: 'Language', or: 'ଭାଷା', hi: 'भाषा');

  // Offline & Sync
  String get offlineBanner => _pick(
        en: 'Working Offline. Changes are saved locally and will sync when online.',
        or: 'ଅଫଲାଇନ୍ ମୋଡ୍: ତଥ୍ୟ ସ୍ଥାନୀୟ ଭାବେ ସାଇତା ଯାଇଛି, ନେଟୱାର୍କ ଆସିଲେ ସିଙ୍କ୍ ହେବ।',
        hi: 'ऑफ़लाइन मोड: डेटा स्थानीय रूप से सहेजा गया है, नेटवर्क आने पर सिंक होगा।',
      );
  String get weakBanner => _pick(
        en: 'Weak Connection. Syncing might take longer.',
        or: 'ଦୁର୍ବଳ ନେଟୱାର୍କ। ସିଙ୍କ୍ ହେବାକୁ ଅଧିକ ସମୟ ଲାଗିପାରେ।',
        hi: 'कमज़ोर नेटवर्क। सिंक होने में अधिक समय लग सकता है।',
      );
  String queuedReportsBanner(int count) => _pick(
        en: '$count report(s) queued offline — tap Sync Now when connected',
        or: '$countଟି ରିପୋର୍ଟ ଅଫଲାଇନରେ ଅଛି — ନେଟୱାର୍କ ଆସିଲେ ସିଙ୍କ୍ କରନ୍ତୁ',
        hi: '$count रिपोर्ट ऑफ़लाइन कतार में हैं — नेटवर्क आने पर सिंक करें',
      );
  String get syncNow => _pick(en: 'Sync Now', or: 'ସିଙ୍କ୍ କରନ୍ତୁ', hi: 'अभी सिंक करें');

  // Role & Status Labels
  String roleLabel(UserRole role) {
    switch (role) {
      case UserRole.stateAdmin:
        return _pick(en: 'State Admin', or: 'ରାଜ୍ୟ ପ୍ରଶାସକ', hi: 'राज्य प्रशासक');
      case UserRole.districtCoordinator:
        return _pick(en: 'District Lead', or: 'ଜିଲ୍ଲା ସଂଯୋଜକ', hi: 'जिला प्रमुख');
      case UserRole.centerInCharge:
        return _pick(en: 'Centre In-charge', or: 'କେନ୍ଦ୍ର ପ୍ରଭାରୀ', hi: 'केंद्र प्रभारी');
      case UserRole.volunteerMaster:
        return _pick(en: 'Master / Volunteer', or: 'ଧ୍ୟାନ ପ୍ରଚାରକ', hi: 'मास्टर / स्वयंसेवक');
    }
  }

  String reportStatusLabel(String status) {
    switch (status) {
      case AppConstants.reportApproved:
        return _pick(en: 'Approved', or: 'ଅନୁମୋଦିତ', hi: 'स्वीकृत');
      case AppConstants.reportSubmitted:
        return _pick(en: 'Submitted', or: 'ଦାଖଲ ହୋଇଛି', hi: 'प्रस्तुत');
      case AppConstants.reportNeedsCorrection:
        return _pick(en: 'Needs Correction', or: 'ସଂଶୋଧନ ଆବଶ୍ୟକ', hi: 'सुधार आवश्यक');
      case AppConstants.reportRejected:
        return _pick(en: 'Rejected', or: 'ଅଗ୍ରାହ୍ୟ', hi: 'अस्वीकृत');
      case AppConstants.reportDraft:
      default:
        return _pick(en: 'Draft', or: 'ଖସଡ଼ା', hi: 'ड्राफ्ट');
    }
  }

  // Community Feed
  String get communityFeed => _pick(
        en: 'Community Feed',
        or: 'ସମୁଦାୟ ଫିଡ୍',
        hi: 'सामुदायिक फ़ीड',
      );
  String get viewFullFeed => _pick(
        en: 'View Full Feed',
        or: 'ସମ୍ପୂର୍ଣ୍ଣ ଫିଡ୍ ଦେଖନ୍ତୁ',
        hi: 'पूरा फ़ीड देखें',
      );
  String get allOdisha => _pick(en: 'All Odisha', or: 'ସାରା ଓଡ଼ିଶା', hi: 'पूरा ओडिशा');
  String get myDistrict => _pick(en: 'My District', or: 'ମୋ ଜିଲ୍ଲା', hi: 'मेरा जिला');
  String get filterAll => _pick(en: 'All', or: 'ସବୁ', hi: 'सभी');
  String get filterAnnouncements => _pick(en: 'Announcements', or: 'ଘୋଷଣା', hi: 'घोषणाएं');
  String get filterOnlineEvents => _pick(en: 'Online Events', or: 'ଅନଲାଇନ୍ କାର୍ଯ୍ୟକ୍ରମ', hi: 'ऑनलाइन कार्यक्रम');
  String get filterOfflineKendras => _pick(en: 'Offline Kendras', or: 'ଅଫଲାଇନ୍ କେନ୍ଦ୍ର', hi: 'ऑफ़लाइन केंद्र');
  String get filterPrachar => _pick(en: 'Prachar Stories', or: 'ପ୍ରଚାର କାହାଣୀ', hi: 'प्रचार कहानियां');
  String get pinnedLabel => _pick(en: 'Pinned', or: 'ପିନ୍ ହୋଇଛି', hi: 'पिन किया गया');
  String get atmavandan => _pick(en: 'Atmavandan', or: 'ଆତ୍ମବନ୍ଦନ', hi: 'आत्मवंदन');
  String get imAttending => _pick(en: "I'm Attending", or: 'ମୁଁ ଯୋଗଦେବି', hi: 'मैं भाग लूंगा');
  String get attendingLabel => _pick(en: 'Attending', or: 'ଯୋଗଦେଉଛନ୍ତି', hi: 'भाग ले रहे हैं');
  String get whosAttending => _pick(en: "Who's Attending", or: 'କିଏ ଯୋଗଦେଉଛନ୍ତି', hi: 'कौन भाग ले रहा है');
  String get shareWhatsApp => _pick(en: 'Share', or: 'ସେୟାର', hi: 'शेयर');
  String get joinOnline => _pick(en: 'Join Online', or: 'ଅନଲାଇନ୍ ଯୋଗଦିଅନ୍ତୁ', hi: 'ऑनलाइन जुड़ें');
  String get loadMore => _pick(en: 'Load More', or: 'ଆହୁରି ଦେଖନ୍ତୁ', hi: 'और देखें');
  String get feedEmpty => _pick(
        en: 'No updates match this filter yet.',
        or: 'ଏହି ଫିଲ୍ଟର୍ ପାଇଁ କୌଣସି ଅପଡେଟ୍ ନାହିଁ।',
        hi: 'इस फ़िल्टर के लिए अभी कोई अपडेट नहीं है।',
      );
  String get cachedFeedNotice => _pick(
        en: 'Showing offline cached feed. Connect to refresh.',
        or: 'ଅଫଲାଇନ୍ କ୍ୟାସ୍ ଫିଡ୍ ଦେଖାଯାଉଛି। ରିଫ୍ରେସ୍ କରିବାକୁ ଇଣ୍ଟରନେଟ୍ ସଂଯୋଗ କରନ୍ତୁ।',
        hi: 'ऑफ़लाइन कैश फ़ीड दिखाया जा रहा है। रिफ्रेश करने के लिए इंटरनेट से जुड़ें।',
      );
}
