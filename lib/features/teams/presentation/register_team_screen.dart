import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show WriteBatch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/core/connectivity/connectivity_provider.dart';
import 'package:gedfa_connect/core/constants/approval_status.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/files/picked_document.dart';
import 'package:gedfa_connect/core/layout/responsive.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/utils/short_name.dart';
import 'package:gedfa_connect/core/utils/team_name_key.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/features/auth/data/auth_repository.dart';
import 'package:gedfa_connect/features/league/data/league_settings_repository.dart';
import 'package:gedfa_connect/features/payments/data/payment_repository.dart';
import 'package:gedfa_connect/features/payments/domain/payment.dart';
import 'package:gedfa_connect/features/teams/data/team_request_repository.dart';
import 'package:gedfa_connect/features/teams/domain/club_status.dart';
import 'package:gedfa_connect/features/teams/domain/kit.dart';
import 'package:gedfa_connect/features/teams/domain/kit_photos.dart';
import 'package:gedfa_connect/features/teams/domain/kit_slot.dart';
import 'package:gedfa_connect/features/teams/domain/official.dart';
import 'package:gedfa_connect/features/teams/domain/team_colours.dart';
import 'package:gedfa_connect/features/teams/domain/team_request.dart';
import 'package:gedfa_connect/features/teams/presentation/kit_editor_screen.dart';
import 'package:gedfa_connect/features/teams/presentation/kit_photos_screen.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/club_status_step.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/club_step.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/colours_step.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/kits_step.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/officials_step.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/payment_step.dart';
import 'package:gedfa_connect/features/teams/presentation/steps/review_step.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/officials_editor.dart';
import 'package:gedfa_connect/features/players/domain/age_group.dart';
import 'package:gedfa_connect/features/teams/domain/competition.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/domain/juvenile_groups.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/home_ground_form.dart';
import 'package:gedfa_connect/core/widgets/one_line.dart';

/// The steps in order (2.13: officials before kits). The last one,
/// Review & submit, is not counted in "Step 2 of 4".
const _stepTitles = [
  'Club details',
  'Home ground',
  'Club status',
  'Officials',
  'Kits',
  'Colours',
  'Payment',
  'Review & submit',
];
const _countedSteps = 7;

// Step numbers, so the code reads clearly
const _clubStep = 0;
const _groundStep = 1;
const _statusStep = 2;
const _officialsStep = 3;
const _kitsStep = 4;
const _coloursStep = 5;
const _paymentStep = 6;

class RegisterTeamScreen extends ConsumerStatefulWidget {
  const RegisterTeamScreen({super.key});

  @override
  ConsumerState<RegisterTeamScreen> createState() =>
      _RegisterTeamScreenState();
}

class _RegisterTeamScreenState extends ConsumerState<RegisterTeamScreen> {
  int _step = 0;
  bool _busy = false;
  bool _editingFromReview = false;
  bool _checking = false; // checking the team name online (Next button only)
  bool _forward = true;   // which way the step slides
  final Set<int> _showErrors = {};

  final _clubFormKey = GlobalKey<FormState>();
  final _groundFormKey = GlobalKey<FormState>();
  final _statusFormKey = GlobalKey<FormState>();
  final _paymentFormKey = GlobalKey<FormState>();

  // Step 1: club details
  final _teamName = TextEditingController();
  final _shortName = TextEditingController();
  final _town = TextEditingController();
  final _homeGround = TextEditingController();
  final _directions = TextEditingController();
  final _yearFounded = TextEditingController();
  final _email = TextEditingController();
  bool _shortNameEdited = false;
  String? _nameTakenError;
  Uint8List? _logoBytes;
  String _logoType = 'image/jpeg';

  // Step 2: what the ground has (4d2), optional. Its name and directions
  // are step 1's, shown again.
  late final HomeGroundDraft _ground;

  /// "Skip for now": nothing from this step is sent.
  bool _groundSkipped = false;

  // Step 3: club status (2.13)
  ClubStatus _clubStatus = ClubStatus.existing;
  final _lastLeague = TextEditingController();
  PickedDocument? _letter;
  PickedDocument? _licence;

  // Step 4: officials
  late final List<OfficialDraft> _officials;

  // Step 5: kits. A club in both competitions also sets juvenile kits.
  final KitSet _kits = {for (final slot in KitSlot.values) slot: null};
  final KitSet _juvenileKits = {
    for (final slot in KitSlot.values) slot: null,
  };

  // Step 6: team colours, suggested from the kits when first opened
  TeamColours? _colours;

  // Step 7: the season fee (2.13c)
  PaymentMethod _payMethod = PaymentMethod.momo;
  final _payReference = TextEditingController();
  final _payAmount = TextEditingController();
  final _payWhen = TextEditingController();
  final _payTo = TextEditingController();
  DateTime? _paidOn;
  PickedDocument? _proof;

  /// When editing a registration that already has payments, a new one
  /// is optional.
  bool _addAnotherPayment = false;

  // Review: declaration
  bool _agreed = false;

  // Competitions (step 1)
  Set<Competition> _competitions = {Competition.division};

  /// The juvenile age groups ticked (HT3); none by default
  Set<AgeGroup> _ageGroups = {};

  // Juvenile side's name (JSb): "B" (false) or its own name, clubs in both
  bool _juvenileOwnName = false;
  final _juvenileName = TextEditingController();
  final _juvenileShortName = TextEditingController();
  String? _juvenileNameTakenError;

  // Editing an existing request: the files already uploaded
  TeamRequest? _existing;
  String? _existingLogoUrl;
  String? _existingLetterUrl;
  String? _existingLicenceUrl;
  bool _existingLicenceIsPdf = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(myTeamRequestProvider).value;
    _ground = HomeGroundDraft(
      existing != null && existing.canEdit ? existing.homeGroundDetails : null,
    );

    if (existing != null && existing.canEdit) {
      _existing = existing;
      _teamName.text = existing.teamName;
      _shortName.text = existing.shortName;
      _town.text = existing.town;
      _homeGround.text = existing.homeGround;
      _directions.text = existing.homeGroundDirections ?? '';
      _yearFounded.text = existing.yearFounded?.toString() ?? '';
      _email.text = existing.email ?? '';
      _shortNameEdited = true;
      _existingLogoUrl = existing.logoUrl;
      _competitions = {...existing.categories};
      // A request from before HT3 meant all three
      _ageGroups = {...existing.ageGroups};
      _juvenileOwnName = existing.hasOwnJuvenileName;
      _juvenileName.text = existing.juvenileName ?? '';
      _juvenileShortName.text = existing.juvenileShortName ?? '';
      _clubStatus = existing.clubStatus;
      _lastLeague.text = existing.lastLeague ?? '';
      _existingLetterUrl = existing.letterUrl;
      _existingLicenceUrl = existing.licenceUrl;
      _existingLicenceIsPdf = existing.licenceIsPdf;
      _kits[KitSlot.home] = existing.homeKit;
      _kits[KitSlot.away] = existing.awayKit;
      _kits[KitSlot.goalkeeper] = existing.goalkeeperKit;
      _kits[KitSlot.third] = existing.thirdKit;
      _kits[KitSlot.goalkeeper2] = existing.goalkeeperKit2;
      _juvenileKits.addAll(existing.juvenileKits);
      _colours = existing.colours;
      _officials =
          existing.officials.map(OfficialDraft.fromOfficial).toList();
    } else {
      final myName = ref.read(authStateProvider).value?.displayName ?? '';
      _officials = [
        OfficialDraft(OfficialRole.teamManager, name: myName),
        OfficialDraft(OfficialRole.headCoach),
      ];
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _teamName,
      _shortName,
      _town,
      _homeGround,
      _directions,
      _yearFounded,
      _email,
      _lastLeague,
      _payReference,
      _payAmount,
      _payWhen,
      _payTo,
      _juvenileName,
      _juvenileShortName,
    ]) {
      controller.dispose();
    }
    for (final draft in _officials) {
      draft.dispose();
    }
    _ground.dispose();
    super.dispose();
  }

  bool get _isOnline => switch (ref.read(isOnlineProvider)) {
        AsyncData(:final value) => value,
        _ => true,
      };

  Color get _logoColor =>
      _colours?.home.main ?? _kits[KitSlot.home]?.primary ?? AppColors.brandBlue;

  // ---------- Step 1 helpers ----------

  void _onTeamNameChanged(String value) {
    setState(() {
      _nameTakenError = null;
      if (!_shortNameEdited) _shortName.text = suggestShortName(value);
    });
  }

  String? _validateTeamName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter the team name';
    if (teamNameKey(name).length < 2) return 'The team name is too short';
    if (name.length > 60) return 'Keep the team name under 60 characters';
    return _nameTakenError;
  }

  Future<bool> _isNameAvailable() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return false;
    try {
      final available = await ref
          .read(teamRequestRepositoryProvider)
          .isNameAvailable(_teamName.text, uid: uid);
      if (!available && mounted) {
        setState(() => _nameTakenError = 'Another team already uses this name');
        _clubFormKey.currentState?.validate();
      }
      return available;
    } catch (_) {
      // Can't check right now (e.g. offline). Submit checks again.
      return true;
    }
  }

  /// A club in both with its own juvenile name: is the name free? (JSb)
  Future<bool> _isJuvenileNameAvailable() async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null || !_bothCompetitions || !_juvenileOwnName) return true;
    try {
      final available = await ref
          .read(teamRequestRepositoryProvider)
          .isNameAvailable(_juvenileName.text, uid: uid);
      if (!available && mounted) {
        setState(
          () => _juvenileNameTakenError =
              'Another club already uses this name',
        );
        _clubFormKey.currentState?.validate();
      }
      return available;
    } catch (_) {
      // Can't check right now (e.g. offline). Submit checks again.
      return true;
    }
  }

  bool get _hasLogo =>
      _logoBytes != null || (_existingLogoUrl ?? '').isNotEmpty;

  // ---------- Step 3 helpers (club status) ----------

  bool get _hasLetter => _letter != null || _existingLetterUrl != null;

  Future<void> _pickLetter() async {
    final file = await pickDocument(context, allowPhoto: false);
    if (file != null && mounted) setState(() => _letter = file);
  }

  // ---------- Step 7 helpers (payment) ----------

  /// Payments already sent with this registration (when editing).
  List<Payment> get _sentPayments {
    final uid = ref.read(authStateProvider).value?.uid;
    if (_existing == null || uid == null) return const [];
    return ref.read(clubPaymentsProvider(uid)).value ?? const [];
  }

  /// A new payment is required unless one is still waiting or confirmed
  /// (a "not found" one doesn't count).
  bool get _hasActivePayment => _sentPayments.any((p) => p.isActive);

  bool get _sendsPayment => !_hasActivePayment || _addAnotherPayment;

  Future<void> _pickPaidOn() async {
    final picked = await pickPaymentDate(context, _paidOn);
    if (picked != null && mounted) setState(() => _paidOn = picked);
  }

  Future<void> _pickProof() async {
    final proof = await pickPaymentProof(context);
    if (proof != null && mounted) setState(() => _proof = proof);
  }

  PaymentDraft get _paymentDraft => PaymentDraft(
        method: _payMethod,
        amount: _payMethod == PaymentMethod.before
            ? null
            : int.tryParse(_payAmount.text.trim()),
        reference:
            _payMethod == PaymentMethod.momo ? _payReference.text : null,
        paidOn: _payMethod == PaymentMethod.momo ? _paidOn : null,
        paidWhen: _payMethod == PaymentMethod.cash ? _payWhen.text : null,
        paidTo: _payMethod == PaymentMethod.cash ? _payTo.text : null,
      );

  Future<void> _pickLicence() async {
    final file = await pickDocument(context, allowPhoto: true);
    if (file != null && mounted) setState(() => _licence = file);
  }

  void _removeLicence() => setState(() {
        _licence = null;
        _existingLicenceUrl = null;
      });

  // ---------- Step 4 helpers (officials) ----------

  void _addOfficial(OfficialDraft draft) {
    setState(() {
      _officials
        ..add(draft)
        // Same order as the list of roles; "Other" ones stay last
        ..sort((a, b) => a.role.index.compareTo(b.role.index));
    });
  }

  void _removeOfficial(OfficialDraft draft) {
    setState(() => _officials.remove(draft));
    draft.dispose();
  }

  // ---------- Step 5 helpers (kits) ----------

  bool get _bothCompetitions => _competitions.length > 1;

  /// The kit sets the Kits step shows: one, or Division and Juvenile.
  Map<Competition, KitSet> get _kitSets => _bothCompetitions
      ? {Competition.division: _kits, Competition.juvenile: _juvenileKits}
      : {_competitions.first: _kits};

  KitSet _setFor(Competition competition) =>
      _bothCompetitions && competition == Competition.juvenile
          ? _juvenileKits
          : _kits;

  /// "Home kit", or "Juvenile home kit" for a club in both.
  String _kitTitle(Competition competition, KitSlot slot) =>
      _bothCompetitions && competition == Competition.juvenile
          ? 'Juvenile ${slot.label.toLowerCase()}'
          : slot.label;

  bool get _kitsComplete =>
      kitSetComplete(_kits) &&
      (!_bothCompetitions || kitSetComplete(_juvenileKits));

  Future<void> _uploadKit(Competition competition, KitSlot slot) async {
    final kits = _setFor(competition);
    final result = await KitPhotosScreen.open(
      context,
      title: _kitTitle(competition, slot),
      initial: kits[slot]?.photos,
    );
    if (result != null && mounted) {
      setState(() => kits[slot] = Kit.fromPhotos(result));
    }
  }

  Future<void> _designKit(Competition competition, KitSlot slot) async {
    final kits = _setFor(competition);
    final current = kits[slot];
    final result = await KitEditorScreen.open(
      context,
      title: _kitTitle(competition, slot),
      // A photo kit starts the design from blank
      initial: current == null || current.isPhotos ? null : current,
    );
    if (result != null && mounted) setState(() => kits[slot] = result);
  }

  void _removeKit(Competition competition, KitSlot slot) =>
      setState(() => _setFor(competition)[slot] = null);

  // ---------- Navigation ----------

  Future<bool> _validateCurrentStep() async {
    switch (_step) {
      case _clubStep:
        final fieldsOk = _clubFormKey.currentState!.validate();
        if (!fieldsOk || !_hasLogo) return false;
        return await _isNameAvailable() && await _isJuvenileNameAvailable();
      case _groundStep:
        return _groundFormKey.currentState!.validate();
      case _statusStep:
        final fieldsOk = _statusFormKey.currentState!.validate();
        return fieldsOk &&
            (_clubStatus == ClubStatus.existing || _hasLetter);
      case _officialsStep:
        return _officials.every((draft) => draft.isComplete);
      case _kitsStep:
        return _kitsComplete;
      case _paymentStep:
        return !_sendsPayment || _paymentFormKey.currentState!.validate();
      default:
        return true;
    }
  }

  Future<void> _next() async {
    FocusScope.of(context).unfocus();

    // Only step 1 waits for the internet (team name check).
    // The other steps check instantly, so nothing turns grey.
    if (_step == _clubStep) setState(() => _checking = true);
    final ok = await _validateCurrentStep();
    if (!mounted) return;
    if (_step == _clubStep) setState(() => _checking = false);

    if (!ok) {
      setState(() => _showErrors.add(_step));
      AppToast.warning(context, switch (_step) {
        _clubStep when !_hasLogo => 'Add your team logo to continue.',
        _statusStep when _clubStatus == ClubStatus.newClub && !_hasLetter =>
          'Upload your letter to the chairman to continue.',
        _officialsStep =>
          'Add the name and phone of every official (tap a row).',
        _kitsStep => _bothCompetitions
            ? 'Set the home, away and goalkeeper kits for Division and '
                'Juvenile.'
            : 'Set the home, away and goalkeeper kits to continue.',
        _ => 'Please fix the highlighted fields.',
      });
      return;
    }
    setState(() {
      _forward = true;
      if (_step == _groundStep) _groundSkipped = false;
      // Team colours start from the designed kits, once they are set
      if (_step == _kitsStep) {
        _colours ??= TeamColours.suggested(
          homeKit: _kits[KitSlot.home],
          awayKit: _kits[KitSlot.away],
        );
      }
      if (_editingFromReview) {
        _editingFromReview = false;
        _step = _stepTitles.length - 1;
      } else {
        _step++;
      }
    });
  }

  /// "Skip for now" (4d2): on to the next step. What an earlier sending
  /// already said stays.
  void _skipGround() {
    FocusScope.of(context).unfocus();
    // Only the ground's name is needed (step 1 asked for it)
    if (_homeGround.text.trim().length < 2) {
      AppToast.warning(context, 'Enter the name of your home ground.');
      return;
    }
    setState(() {
      _forward = true;
      _groundSkipped = true;
      _step++;
    });
  }

  HomeGround? get _groundToSend =>
      _groundSkipped ? _existing?.homeGroundDetails : _ground.toGround();

  void _back() {
    FocusScope.of(context).unfocus();
    if (_editingFromReview) {
      _next();
    } else if (_step == _clubStep) {
      context.go(Routes.welcome);
    } else {
      setState(() {
        _forward = false;
        _step--;
      });
    }
  }

  // ---------- Submit ----------

  TeamRequest _buildRequest(
    String uid, {
    required KitSet kits,
    required KitSet juvenileKits,
    required String? logoUrl,
    required String? letterUrl,
    required String? licenceUrl,
    required bool licenceIsPdf,
  }) {
    return TeamRequest(
      uid: uid,
      teamName: _teamName.text,
      shortName: _shortName.text,
      town: _town.text,
      homeGround: _homeGround.text,
      homeGroundDirections: _directions.text,
      homeGroundDetails: _groundToSend,
      yearFounded: int.tryParse(_yearFounded.text.trim()),
      email: _email.text,
      logoUrl: logoUrl,
      categories: _competitions,
      juvenileCategories: _competitions.contains(Competition.juvenile)
          ? JuvenileGroups.inOrder(_ageGroups)
          : null,
      juvenileName: _bothCompetitions && _juvenileOwnName
          ? _juvenileName.text
          : null,
      juvenileShortName: _bothCompetitions && _juvenileOwnName
          ? _juvenileShortName.text
          : null,
      clubStatus: _clubStatus,
      lastLeague: _lastLeague.text,
      letterUrl: letterUrl,
      licenceUrl: licenceUrl,
      licenceIsPdf: licenceIsPdf,
      homeKit: kits[KitSlot.home]!,
      awayKit: kits[KitSlot.away]!,
      goalkeeperKit: kits[KitSlot.goalkeeper]!,
      thirdKit: kits[KitSlot.third],
      goalkeeperKit2: kits[KitSlot.goalkeeper2],
      juvenileKits: _bothCompetitions
          ? {
                for (final entry in juvenileKits.entries)
                entry.key: ?entry.value,
            }
          : const {},
      colours: _colours,
      officials: _officials.map((draft) => draft.toOfficial()).toList(),
      status: ApprovalStatus.pending,
    );
  }

  /// Uploads every kit photo picked on this phone and returns the kits
  /// with download links in their place. [set] is 'division' or
  /// 'juvenile' (part of the file name).
  Future<KitSet> _uploadKitPhotos(
    TeamRequestRepository repository,
    String uid,
    KitSet kits, {
    required String set,
  }) async {
    final result = <KitSlot, Kit?>{};
    for (final MapEntry(key: slot, value: kit) in kits.entries) {
      final photos = kit?.photos;
      if (kit == null || photos == null || !photos.hasNewPhotos) {
        result[slot] = kit;
        continue;
      }
      var uploaded = photos;
      for (final part in KitPart.values) {
        final bytes = photos[part].bytes;
        if (bytes == null) continue;
        final url = await repository.uploadKitPhoto(
          uid: uid,
          set: set,
          slot: slot.name,
          part: part.name,
          bytes: bytes,
        );
        uploaded = uploaded.withPart(part, KitPhoto(url: url));
      }
      result[slot] = Kit.fromPhotos(uploaded);
    }
    return result;
  }

  Future<void> _submit() async {
    if (!_agreed) {
      AppToast.warning(context, 'Tick the declaration to submit.');
      return;
    }
    // The FA can close team registration (2.13d). Edits stay possible.
    final open =
        ref.read(leagueSettingsProvider).value?.teamRegistrationOpen ?? true;
    if (_existing == null && !open) {
      AppToast.warning(
        context,
        'Team registration is closed. The FA will open it again.',
      );
      return;
    }
    if (!_isOnline) {
      AppToast.warning(
        context,
        "You're offline. Connect to the internet to submit.",
      );
      return;
    }
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;

    setState(() => _busy = true);
    try {
      final repository = ref.read(teamRequestRepositoryProvider);

      String? logoUrl = _existingLogoUrl;
      final logo = _logoBytes;
      if (logo != null) {
        logoUrl = await repository.uploadLogo(
          uid: uid,
          bytes: logo,
          contentType: _logoType,
        );
      }

      // The letter only matters for a new club
      String? letterUrl;
      if (_clubStatus == ClubStatus.newClub) {
        letterUrl = _existingLetterUrl;
        final letter = _letter;
        if (letter != null) {
          letterUrl = await repository.uploadFile(
            uid: uid,
            fileName: 'letter.pdf',
            bytes: letter.bytes,
            contentType: letter.contentType,
          );
        }
      }

      String? licenceUrl = _existingLicenceUrl;
      var licenceIsPdf = _existingLicenceIsPdf;
      final licence = _licence;
      if (licence != null) {
        licenceUrl = await repository.uploadFile(
          uid: uid,
          fileName: licence.isPdf ? 'licence.pdf' : 'licence.jpg',
          bytes: licence.bytes,
          contentType: licence.contentType,
        );
        licenceIsPdf = licence.isPdf;
      }

      // New kit photos go up now; the kits then keep their links
      final kits = await _uploadKitPhotos(
        repository,
        uid,
        _kits,
        set: _bothCompetitions || _competitions.contains(Competition.division)
            ? 'division'
            : 'juvenile',
      );
      final juvenileKits = _bothCompetitions
          ? await _uploadKitPhotos(
              repository,
              uid,
              _juvenileKits,
              set: 'juvenile',
            )
          : _juvenileKits;

      final request = _buildRequest(
        uid,
        kits: kits,
        juvenileKits: juvenileKits,
        logoUrl: logoUrl,
        letterUrl: letterUrl,
        licenceUrl: licenceUrl,
        licenceIsPdf: licenceIsPdf,
      );
      // The payment goes in the same batch as the request (2.13c)
      final payments = ref.read(paymentRepositoryProvider);
      final sendsPayment = _sendsPayment;
      final proof = _proof;
      String? proofUrl;
      if (sendsPayment && _payMethod == PaymentMethod.momo && proof != null) {
        proofUrl = await payments.uploadProof(uid: uid, bytes: proof.bytes);
      }
      void addPayment(WriteBatch batch) {
        if (!sendsPayment) return;
        payments.addInBatch(
          batch,
          requestUid: uid,
          teamName: request.teamName,
          draft: _paymentDraft,
          proofUrl: proofUrl,
        );
      }

      final existing = _existing;
      if (existing == null) {
        await repository.create(request, alsoInBatch: addPayment);
      } else {
        await repository.update(
          request,
          previousNameKey: teamNameKey(existing.teamName),
          previousJuvenileNameKey: existing.hasOwnJuvenileName
              ? teamNameKey(existing.juvenileName!)
              : null,
          alsoInBatch: addPayment,
        );
      }

      if (!mounted) return;
      AppToast.success(
        context,
        existing == null
            ? 'Registration sent! The FA will review it soon.'
            : 'Changes sent. The FA will review them.',
      );
      context.go(Routes.welcome);
    } on TeamNameTakenException {
      if (!mounted) return;
      setState(() {
        _nameTakenError = 'Another team already uses this name';
        _showErrors.add(_clubStep);
        _step = _clubStep;
      });
      AppToast.error(context, appErrorMessage(const TeamNameTakenException()));
    } on JuvenileNameTakenException {
      if (!mounted) return;
      setState(() {
        _juvenileNameTakenError = 'Another club already uses this name';
        _showErrors.add(_clubStep);
        _step = _clubStep;
      });
      AppToast.error(
        context,
        appErrorMessage(const JuvenileNameTakenException()),
      );
    } catch (error) {
      if (!mounted) return;
      AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- Build ----------

  Widget _buildStep() {
    final enabled = !_busy;
    return switch (_step) {
      _clubStep => ClubStep(
          formKey: _clubFormKey,
          showErrors: _showErrors.contains(_clubStep),
          enabled: enabled,
          teamName: _teamName,
          shortName: _shortName,
          town: _town,
          homeGround: _homeGround,
          directions: _directions,
          yearFounded: _yearFounded,
          email: _email,
          logoBytes: _logoBytes,
          logoColor: _logoColor,
          teamNameValidator: _validateTeamName,
          onTeamNameChanged: _onTeamNameChanged,
          onShortNameEdited: () => _shortNameEdited = true,
          onLogoPicked: (bytes, type) => setState(() {
            _logoBytes = bytes;
            _logoType = type;
          }),
          logoUrl: _existingLogoUrl,
          onLogoRemoved: () => setState(() {
            _logoBytes = null;
            _existingLogoUrl = null;
          }),
          competitions: _competitions,
          ageGroups: _ageGroups,
          onCompetitionsChanged: (value) => setState(() {
            _competitions = value.competitions;
            _ageGroups = value.groups;
          }),
          juvenileOwnName: _juvenileOwnName,
          onJuvenileOwnNameChanged: (value) =>
              setState(() => _juvenileOwnName = value),
          juvenileName: _juvenileName,
          juvenileShortName: _juvenileShortName,
          juvenileNameError: _juvenileNameTakenError,
          onJuvenileNameChanged: (_) {
            if (_juvenileNameTakenError != null) {
              setState(() => _juvenileNameTakenError = null);
            }
          },
        ),
      _groundStep => HomeGroundForm(
          formKey: _groundFormKey,
          draft: _ground,
          enabled: enabled,
          groundName: _homeGround,
          directions: _directions,
          intro:
              'You fill this in once. The match commissioner checks it on '
              'match day.',
          onChanged: () => setState(() {}),
        ),
      _statusStep => ClubStatusStep(
          formKey: _statusFormKey,
          showErrors: _showErrors.contains(_statusStep),
          enabled: enabled,
          status: _clubStatus,
          onStatusChanged: (value) => setState(() => _clubStatus = value),
          lastLeague: _lastLeague,
          letter: _letter,
          letterUrl: _existingLetterUrl,
          onPickLetter: _pickLetter,
          licence: _licence,
          licenceUrl: _existingLicenceUrl,
          licenceIsPdf: _existingLicenceIsPdf,
          onPickLicence: _pickLicence,
          onRemoveLicence: _removeLicence,
        ),
      _officialsStep => OfficialsStep(
          showErrors: _showErrors.contains(_officialsStep),
          enabled: enabled,
          drafts: _officials,
          onAdd: _addOfficial,
          onRemove: _removeOfficial,
          onChanged: () => setState(() {}),
        ),
      _kitsStep => KitsStep(
          competitions: _competitions,
          kits: _kitSets,
          showErrors: _showErrors.contains(_kitsStep),
          enabled: enabled,
          onUpload: _uploadKit,
          onDesign: _designKit,
          onRemove: _removeKit,
        ),
      _coloursStep => ColoursStep(
          colours: _colours ??
              TeamColours.suggested(
                homeKit: _kits[KitSlot.home],
                awayKit: _kits[KitSlot.away],
              ),
          initials: initialsFor(_teamName.text),
          enabled: enabled,
          onChanged: (value) => setState(() => _colours = value),
        ),
      _paymentStep => PaymentStep(
          formKey: _paymentFormKey,
          showErrors: _showErrors.contains(_paymentStep),
          enabled: enabled,
          method: _payMethod,
          onMethodChanged: (value) => setState(() => _payMethod = value),
          reference: _payReference,
          amount: _payAmount,
          paidOn: _paidOn,
          onPickDate: _pickPaidOn,
          paidWhen: _payWhen,
          paidTo: _payTo,
          proof: _proof,
          onPickProof: _pickProof,
          onRemoveProof: () => setState(() => _proof = null),
          sent: _sentPayments,
          canSkip: _hasActivePayment,
          addAnother: _addAnotherPayment,
          onAddAnotherChanged: (value) =>
              setState(() => _addAnotherPayment = value),
          teamName: _teamName.text.trim(),
        ),
      _ => ReviewStep(
          teamName: _teamName.text.trim(),
          shortName: _shortName.text.trim().toUpperCase(),
          town: _town.text.trim(),
          homeGround: _homeGround.text.trim(),
          groundDetails: _groundToSend,
          yearFounded: _yearFounded.text.trim(),
          logoBytes: _logoBytes,
          logoColor: _logoColor,
          kitSets: _kitSets,
          colours: _colours,
          payment: _sendsPayment ? _paymentDraft : null,
          officials: _officials,
          logoUrl: _existingLogoUrl,
          competitions: _competitions,
          ageGroups: _ageGroups,
          juvenileSide: _bothCompetitions
              ? (_juvenileOwnName
                    ? '${_juvenileName.text.trim()} · '
                          '${_juvenileShortName.text.trim().toUpperCase()}'
                    : '${_teamName.text.trim()} B · '
                          '${_shortName.text.trim().toUpperCase()} B')
              : null,
          clubStatus: _clubStatus,
          lastLeague: _lastLeague.text.trim(),
          letterName: _letter?.name ??
              (_existingLetterUrl != null ? 'Uploaded' : null),
          licenceName: _licence?.name ??
              (_existingLicenceUrl != null ? 'Uploaded' : null),
          agreed: _agreed,
          directions: _directions.text.trim(),
          email: _email.text.trim(),
          enabled: enabled,
          onAgreedChanged: (value) => setState(() => _agreed = value),
          onEdit: (step) => setState(() {
            _forward = false;
            _step = step;
            _editingFromReview = true;
          }),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _step == _stepTitles.length - 1;
    // Editing: load the payments already sent (shown on the Payment step)
    final uid = ref.watch(authStateProvider).value?.uid;
    if (_existing != null && uid != null) {
      ref.watch(clubPaymentsProvider(uid));
    }

    return PopScope(
      canPop: _step == 0 && !_busy && !_editingFromReview,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _busy) return;
        if (_editingFromReview || _step > 0) _back();
      },
      child: Scaffold(
        appBar: GedfaAppBar(
          title: _existing == null ? 'Register your team' : 'Edit registration',
          // "Step 2 of 4 · Club status"
          subtitle: _step < _countedSteps
              ? 'Step ${_step + 1} of $_countedSteps · ${_stepTitles[_step]}'
              : _stepTitles[_step],
        ),
        body: Column(
          children: [
            _ProgressHeader(step: _step),
            Expanded(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  // Remove the old step immediately, so two steps never overlap
                  layoutBuilder: (current, previous) =>
                      current ?? const SizedBox.shrink(),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween(
                      begin: Offset(_forward ? 0.08 : -0.08, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: _buildStep(),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _BottomBar(
          backLabel: _step == 0 && !_editingFromReview ? 'Cancel' : 'Back',
          nextLabel: isLast
              ? (_existing == null ? 'Submit registration' : 'Send changes')
              : _editingFromReview
                  ? 'Save & review'
                  : _step + 1 == _countedSteps
                      ? 'Review and submit'
                      : 'Next: ${_stepTitles[_step + 1].toLowerCase()}',
          busy: _busy || _checking,
          busyLabel: _busy ? 'Sending to GEDFA…' : 'Checking…',
          onBack: _back,
          onNext: isLast ? (_agreed ? _submit : null) : _next,
          onSkip: _step == _groundStep && !_editingFromReview
              ? _skipGround
              : null,
        ),
      ),
    );
  }
}

/// Board R1: the step bars, then "Club details › **Club status** › …".
class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final emptyBar =
        isDark ? AppColors.darkSurface : AppColors.segmentTrack;
    final style = textTheme.bodySmall
        ?.copyWith(fontSize: 12, color: scheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ResponsiveCenter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < _countedSteps; i++)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: i < _countedSteps - 1 ? 6 : 0,
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          height: 5,
                          decoration: BoxDecoration(
                            color: i <= step ? scheme.primary : emptyBar,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text.rich(
                TextSpan(
                  children: [
                    for (var i = 0; i < _countedSteps; i++) ...[
                      if (i > 0) const TextSpan(text: ' › '),
                      TextSpan(
                        text: _stepTitles[i],
                        style: i == step
                            ? TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              )
                            : null,
                      ),
                    ],
                  ],
                ),
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.backLabel,
    required this.nextLabel,
    required this.busy,
    required this.busyLabel,
    required this.onBack,
    required this.onNext,
    this.onSkip,
  });

  final String backLabel;
  final String nextLabel;
  final bool busy;

  /// "Checking…" or "Sending to GEDFA…" (M2).
  final String busyLabel;
  final VoidCallback onBack;
  final VoidCallback? onNext;

  /// Home ground (4d2): "Skip for now" under the buttons.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: busy ? null : onBack,
                    child: OneLine(Text(backLabel)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: BusyButton(
                    label: nextLabel,
                    busyLabel: busyLabel,
                    busy: busy,
                    onPressed: onNext,
                    showSlowNote: false,
                  ),
                ),
              ],
            ),
                if (onSkip != null) ...[
                  TextButton(
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                    ),
                    child: const Text('Skip for now'),
                  ),
                  Text(
                    'Add later in Team profile',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}