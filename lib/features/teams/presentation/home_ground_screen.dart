import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/core/errors/app_error_messages.dart';
import 'package:gedfa_connect/core/widgets/app_toast.dart';
import 'package:gedfa_connect/core/widgets/back_to_home.dart';
import 'package:gedfa_connect/core/widgets/gedfa_app_bar.dart';
import 'package:gedfa_connect/core/widgets/sending.dart';
import 'package:gedfa_connect/core/widgets/state_views.dart';
import 'package:gedfa_connect/features/auth/data/app_user_repository.dart';
import 'package:gedfa_connect/features/teams/data/home_ground_repository.dart';
import 'package:gedfa_connect/features/teams/data/team_profile_repository.dart';
import 'package:gedfa_connect/features/teams/domain/home_ground.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/home_ground_form.dart';

/// Home ground (4d2): the club fills it in or changes it any time, from
/// Team profile or the reminder on Home; the FA from the team's page.
class HomeGroundScreen extends ConsumerWidget {
  const HomeGroundScreen({super.key, this.teamId});

  /// The FA: which club. Null: the signed-in admin's own.
  final String? teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = teamId;
    final me = ref.watch(appUserProvider).value;
    final team = ref.watch(
      id == null ? myTeamDetailsProvider : teamDetailsProvider(id),
    );
    final ground = ref.watch(
      id == null ? myHomeGroundProvider : homeGroundProvider(id),
    );
    final clubId = id ?? me?.teamId;
    final details = team.value;

    if (me != null && clubId != null && details != null && ground.hasValue) {
      return _Editor(
        teamId: clubId,
        team: details,
        saved: ground.value,
        uid: me.uid,
        byFa: id != null,
      );
    }
    final error = team.error ?? ground.error;
    return Scaffold(
      appBar: GedfaAppBar(
        title: 'Home ground',
        leading: AppBackButton(
          fallback: id == null ? Routes.teamClub : Routes.admin,
        ),
      ),
      body: error == null
          ? const LoadingView(message: 'Loading the home ground…')
          : ErrorView(
              message: appErrorMessage(error),
              onRetry: () {
                ref.invalidate(
                  id == null ? myTeamDetailsProvider : teamDetailsProvider(id),
                );
                ref.invalidate(
                  id == null ? myHomeGroundProvider : homeGroundProvider(id),
                );
              },
            ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({
    required this.teamId,
    required this.team,
    required this.saved,
    required this.uid,
    required this.byFa,
  });

  final String teamId;
  final TeamDetails team;
  final HomeGround? saved;
  final String uid;
  final bool byFa;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _formKey = GlobalKey<FormState>();
  late final _draft = HomeGroundDraft(widget.saved);
  late final _name = TextEditingController(text: widget.team.homeGround);
  late final _directions = TextEditingController(
    text: widget.team.homeGroundDirections ?? '',
  );
  bool _busy = false;

  @override
  void dispose() {
    _draft.dispose();
    _name.dispose();
    _directions.dispose();
    super.dispose();
  }

  void _back() =>
      context.goBack(widget.byFa ? Routes.admin : Routes.teamClub);

  /// The ground's name and directions, only when they changed.
  Map<String, dynamic> get _teamChanges {
    final name = _name.text.trim();
    final where = _directions.text.trim();
    return {
      if (name != widget.team.homeGround.trim()) 'homeGround': name,
      if (where != (widget.team.homeGroundDirections ?? '').trim())
        'homeGroundDirections': where.isEmpty ? null : where,
    };
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      AppToast.warning(context, 'Check the fields in red.');
      return;
    }
    final repository = ref.read(homeGroundRepositoryProvider);
    final ground = _draft.toGround();
    setState(() => _busy = true);
    try {
      if (widget.byFa) {
        await repository.saveByFa(
          teamId: widget.teamId,
          ground: ground,
          groundName: widget.team.homeGround,
          by: widget.uid,
        );
      } else {
        final changes = _teamChanges;
        await repository.saveByTeam(
          teamId: widget.teamId,
          teamName: widget.team.teamName,
          ground: ground,
          groundName:
              changes['homeGround'] as String? ?? widget.team.homeGround,
          teamChanges: changes,
          by: widget.uid,
        );
      }
      if (!mounted) return;
      AppToast.success(
        context,
        widget.byFa ? 'Saved.' : 'Saved. The FA has been told.',
      );
      _back();
    } catch (error) {
      if (mounted) AppToast.error(context, appErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: GedfaAppBar(
          title: 'Home ground',
          subtitle: widget.team.teamName,
          leading: BackButton(onPressed: _busy ? null : _back),
        ),
        body: HomeGroundForm(
          formKey: _formKey,
          draft: _draft,
          enabled: !_busy,
          groundName: widget.byFa ? null : _name,
          directions: widget.byFa ? null : _directions,
          intro: 'The match commissioner checks it on match day.',
          onChanged: () => setState(() {}),
        ),
        bottomNavigationBar: DecoratedBox(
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
                  child: BusyButton(
                    label: 'Save',
                    busyLabel: 'Saving…',
                    busy: _busy,
                    onPressed: _save,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
