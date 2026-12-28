import 'package:flutter/material.dart';
import 'package:gedfa_connect/app/routes.dart';
import 'package:gedfa_connect/app/theme.dart';
import 'package:gedfa_connect/features/notifications/domain/app_notification.dart';
import 'package:gedfa_connect/core/widgets/app_icon.dart';

/// The colour of a note's round icon: good news, bad news, from the FA,
/// from a team, from a person (referee, official).
enum NoteLook { ok, no, fa, team, ref }

/// The icon and its two colours for [look], in light and dark. [icon]
/// replaces the look's own icon (each kind has its own, [noteKindIcon]);
/// the colours stay the look's.
(IconData, Color, Color) noteIcon(
  BuildContext context,
  NoteLook look, {
  IconData? icon,
}) {
  final (own, bg, ink) = _lookIcon(context, look);
  return (icon ?? own, bg, ink);
}

/// Each kind of note has its own icon (Isaac, 11 Nov 2026: "players
/// approved" and "payment confirmed" both showed the same tick). The
/// colour still says good news, bad news, from the FA or from a team.
/// No two kinds share one (tested).
IconData noteKindIcon(NotificationKind kind) => switch (kind) {
  NotificationKind.playersApproved => Icons.how_to_reg_rounded,
  NotificationKind.playersRejected => Icons.person_off_rounded,
  NotificationKind.juvenilePassed => Icons.child_care_rounded,
  NotificationKind.juvenileNotEligible => Icons.no_accounts_rounded,
  NotificationKind.juvenileToCorrect => Icons.assignment_return_rounded,
  NotificationKind.teamApproved => Icons.verified_rounded,
  NotificationKind.paymentConfirmed => Icons.payments_rounded,
  NotificationKind.paymentNotFound => Icons.money_off_rounded,
  NotificationKind.feeReminder => Icons.alarm_rounded,
  NotificationKind.changeApproved => Icons.published_with_changes_rounded,
  NotificationKind.changeRefused => Icons.unpublished_rounded,
  NotificationKind.teamCorrected => Icons.spellcheck_rounded,
  NotificationKind.ageGroupsChanged => Icons.diversity_3_rounded,
  NotificationKind.correctionAsked => Icons.rate_review_rounded,
  NotificationKind.correctionDone => Icons.task_alt_rounded,
  NotificationKind.teamSuspended => Icons.gpp_bad_rounded,
  NotificationKind.suspensionLifted => Icons.gpp_good_rounded,
  NotificationKind.fixtureAdded => Icons.event_available_rounded,
  NotificationKind.fixtureChanged => Icons.edit_calendar_rounded,
  NotificationKind.fixturePostponed => Icons.update_rounded,
  NotificationKind.fixtureCancelled => Icons.event_busy_rounded,
  NotificationKind.leaguePostponed => Icons.event_repeat_rounded,
  NotificationKind.leagueCancelled => Icons.free_cancellation_rounded,
  NotificationKind.playerSuspended => Icons.block_rounded,
  NotificationKind.playerSuspensionLifted => Icons.lock_open_rounded,
  NotificationKind.appointed => Icons.sports_rounded,
  NotificationKind.appointmentRemoved => Icons.person_remove_rounded,
  NotificationKind.cantMakeIt => Icons.do_not_disturb_on_rounded,
  NotificationKind.canComeAfterAll => Icons.thumb_up_alt_rounded,
  NotificationKind.officialsChanged => Icons.manage_accounts_rounded,
  NotificationKind.playerMismatch => Icons.face_retouching_off_rounded,
  NotificationKind.sheetReminder => Icons.notifications_active_rounded,
  NotificationKind.reportReminder => Icons.notification_important_rounded,
  NotificationKind.teamRequest => AppIcons.teamCrest,
  NotificationKind.playersSubmitted => Icons.person_add_alt_1_rounded,
  NotificationKind.playersResubmitted => Icons.restart_alt_rounded,
  NotificationKind.juvenileSubmitted => Icons.escalator_warning_rounded,
  NotificationKind.teamUpdated => Icons.edit_rounded,
  NotificationKind.changeRequested => Icons.swap_horiz_rounded,
  NotificationKind.correctionSentBack => Icons.reply_rounded,
  NotificationKind.inviteAccepted => Icons.mark_email_read_rounded,
  NotificationKind.paymentSent => Icons.send_to_mobile_rounded,
  NotificationKind.divisionJuveniles => Icons.group_add_rounded,
  NotificationKind.registrationChanged => Icons.app_registration_rounded,
  NotificationKind.payAccountChanged => Icons.account_balance_rounded,
  NotificationKind.reportToWrite => Icons.history_edu_rounded,
  NotificationKind.reportDueSoon => Icons.hourglass_bottom_rounded,
  NotificationKind.reportLate => Icons.running_with_errors_rounded,
  NotificationKind.reportReturned => Icons.undo_rounded,
  NotificationKind.reportLateFa => Icons.assignment_late_rounded,
  NotificationKind.commissionerReminder => Icons.notification_add_rounded,
  NotificationKind.commissionerToWrite => Icons.description_rounded,
  NotificationKind.commissionerDueSoon => Icons.hourglass_top_rounded,
  NotificationKind.commissionerLate => Icons.timer_off_rounded,
  NotificationKind.commissionerLateFa => Icons.content_paste_off_rounded,
  NotificationKind.groupPhotoNeeded => Icons.add_a_photo_rounded,
  NotificationKind.groupPhotoDueSoon => Icons.photo_camera_front_rounded,
  NotificationKind.groupPhotoLate => Icons.image_not_supported_rounded,
  NotificationKind.groupPhotoLateFa => Icons.no_photography_rounded,
};

/// Announcements from the FA (not a note kind).
const announcementIcon = Icons.campaign_rounded;

(IconData, Color, Color) _lookIcon(BuildContext context, NoteLook look) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return switch (look) {
    NoteLook.ok => (
      Icons.check_rounded,
      isDark ? AppColors.darkApprovedBg : AppColors.approvedBg,
      isDark ? AppColors.darkApprovedText : AppColors.approvedText,
    ),
    NoteLook.no => (
      Icons.close_rounded,
      isDark ? AppColors.darkRejectedBg : AppColors.rejectedBg,
      isDark ? AppColors.darkRejectedText : AppColors.rejectedText,
    ),
    NoteLook.fa => (
      Icons.campaign_outlined,
      isDark ? AppColors.darkInfoBg : AppColors.infoBg,
      isDark ? AppColors.darkLink : AppColors.deepBlue,
    ),
    NoteLook.team => (
      AppIcons.teamCrest,
      isDark ? AppColors.darkPendingBg : AppColors.pendingBg,
      isDark ? AppColors.darkPendingText : AppColors.pendingText,
    ),
    NoteLook.ref => (
      Icons.how_to_reg_outlined,
      isDark ? AppColors.darkVioletBg : AppColors.violetBg,
      isDark ? AppColors.darkVioletInk : AppColors.violetInk,
    ),
  };
}

/// How a note looks, where its details button goes, and the button's
/// name ("Open Squad", "Review players"…). [requestUid] is the club account
/// of the note's team (the FA's team page), when known.
({NoteLook look, String target, String button}) noteTarget(
  AppNotification n, {
  String? requestUid,
  // Where an appointment opens: the referee's area, or the FA's for an FA
  // official appointed as commissioner
  String Function(String fixtureId) officialMatchRoute = Routes.refereeMatch,
  String officialHome = Routes.refereeMatches,
}) {
  const squad = 'Open Squad';
  const fee = 'Open Season fee';
  const fixtures = 'Open Fixtures';
  const profile = 'Open Team profile';
  const changes = 'Open Changes';
  final (look, target, button) = switch (n.kind) {
    NotificationKind.playersApproved => (NoteLook.ok, Routes.team, squad),
    NotificationKind.playersRejected => (NoteLook.no, Routes.team, squad),
    NotificationKind.juvenilePassed => (NoteLook.ok, Routes.team, squad),
    NotificationKind.juvenileNotEligible => (NoteLook.no, Routes.team, squad),
    NotificationKind.juvenileToCorrect => (NoteLook.no, Routes.team, squad),
    NotificationKind.teamApproved => (NoteLook.team, Routes.team, squad),
    // One club: its request. Several (grouped): the list of requests.
    NotificationKind.teamRequest =>
      n.people == 1
          ? (NoteLook.team, Routes.adminRequest(n.teamId), 'Open the request')
          : (NoteLook.team, Routes.admin, 'Open Teams'),
    NotificationKind.playersSubmitted => (
      NoteLook.ok,
      Routes.adminTeamPlayers(n.teamId),
      'Review players',
    ),
    NotificationKind.playersResubmitted => (
      NoteLook.no,
      Routes.adminTeamPlayers(n.teamId),
      'Review players',
    ),
    // The FA's team page (2.11b), found by the club's account
    NotificationKind.teamUpdated => switch (requestUid) {
      final uid? => (NoteLook.fa, Routes.adminRequest(uid), 'Open the team'),
      null => (NoteLook.fa, Routes.adminTeamPlayers(n.teamId), 'Open the team'),
    },
    // Players › Juvenile › that team's children
    NotificationKind.juvenileSubmitted => (
      NoteLook.fa,
      Routes.adminTeamJuvenile(n.teamId),
      'Open Juvenile',
    ),
    NotificationKind.divisionJuveniles => (
      NoteLook.team,
      Routes.adminTeamPlayers(n.teamId),
      'Open the squad',
    ),
    NotificationKind.inviteAccepted => (
      NoteLook.ref,
      Routes.adminPeople,
      'Open People',
    ),
    NotificationKind.paymentConfirmed => (NoteLook.ok, Routes.teamFee, fee),
    NotificationKind.paymentNotFound => (NoteLook.no, Routes.teamFee, fee),
    NotificationKind.feeReminder => (NoteLook.fa, Routes.teamFee, fee),
    NotificationKind.paymentSent => (
      NoteLook.team,
      Routes.adminTeamFee(n.teamId),
      'Open the payment',
    ),
    NotificationKind.registrationChanged ||
    NotificationKind.payAccountChanged => (
      NoteLook.fa,
      Routes.adminLeagueSettings,
      'Open League settings',
    ),
    // Change requests (2.10b): Teams › Changes, and the team's page
    NotificationKind.changeRequested => (
      NoteLook.team,
      Routes.adminChanges,
      changes,
    ),
    NotificationKind.changeApproved => (NoteLook.ok, Routes.teamClub, profile),
    NotificationKind.changeRefused => (NoteLook.no, Routes.teamClub, profile),
    NotificationKind.teamCorrected => (NoteLook.fa, Routes.teamClub, profile),
    NotificationKind.ageGroupsChanged => (
      NoteLook.fa,
      Routes.teamClub,
      profile,
    ),
    // Ask the team to correct (2.11b): the banner on the Squad tab
    NotificationKind.correctionAsked => (NoteLook.no, Routes.team, squad),
    NotificationKind.correctionDone => (NoteLook.ok, Routes.team, squad),
    NotificationKind.correctionSentBack => (
      NoteLook.team,
      Routes.adminChanges,
      changes,
    ),
    // Suspensions (2.11c): the red banner on the Squad tab
    NotificationKind.teamSuspended => (NoteLook.no, Routes.team, squad),
    NotificationKind.suspensionLifted => (NoteLook.ok, Routes.team, squad),
    NotificationKind.fixtureAdded => (
      NoteLook.fa,
      Routes.teamFixtures,
      fixtures,
    ),
    NotificationKind.fixtureChanged => (
      NoteLook.fa,
      Routes.teamFixtures,
      fixtures,
    ),
    NotificationKind.fixturePostponed => (
      NoteLook.no,
      Routes.teamFixtures,
      fixtures,
    ),
    NotificationKind.fixtureCancelled => (
      NoteLook.no,
      Routes.teamFixtures,
      fixtures,
    ),
    // MT-h: another match of the league; one match opens it
    NotificationKind.leaguePostponed ||
    NotificationKind.leagueCancelled => switch (n.targetId) {
      final id? when n.people == 1 => (
        n.kind == NotificationKind.leaguePostponed ? NoteLook.no : NoteLook.fa,
        Routes.teamMatch(id),
        'Open the match',
      ),
      _ => (
        n.kind == NotificationKind.leaguePostponed ? NoteLook.no : NoteLook.fa,
        Routes.teamFixtures,
        fixtures,
      ),
    },
    // Player suspensions (3.1e1, SP5): one player opens their page
    NotificationKind.playerSuspended => switch (n.targetId) {
      final id? when n.people == 1 => (
        NoteLook.no,
        Routes.player(id),
        'Open the player',
      ),
      _ => (NoteLook.no, Routes.team, squad),
    },
    NotificationKind.playerSuspensionLifted => switch (n.targetId) {
      final id? when n.people == 1 => (
        NoteLook.ok,
        Routes.player(id),
        'Open the player',
      ),
      _ => (NoteLook.ok, Routes.team, squad),
    },
    // Appointments (3.5): the match, in the person's own area
    NotificationKind.appointed => (
      NoteLook.ref,
      n.people == 1 && n.targetId != null
          ? officialMatchRoute(n.targetId!)
          : officialHome,
      n.people == 1 ? 'Open the match' : 'Open my matches',
    ),
    NotificationKind.appointmentRemoved => (
      NoteLook.no,
      officialHome,
      'Open my matches',
    ),
    NotificationKind.cantMakeIt => (
      NoteLook.no,
      n.people == 1 && n.targetId != null
          ? Routes.adminMatch(n.targetId!)
          : Routes.adminFixtures,
      n.people == 1 ? 'Open the match' : 'Open Fixtures',
    ),
    NotificationKind.canComeAfterAll => (
      NoteLook.ok,
      n.people == 1 && n.targetId != null
          ? Routes.adminMatch(n.targetId!)
          : Routes.adminFixtures,
      n.people == 1 ? 'Open the match' : 'Open Fixtures',
    ),
    // HT2: the match, at its officials
    NotificationKind.officialsChanged => switch (n.targetId) {
      final id? when n.people == 1 => (
        NoteLook.fa,
        Routes.teamMatch(id, at: MatchSpot.officials),
        'Open the match',
      ),
      _ => (NoteLook.fa, Routes.teamFixtures, fixtures),
    },
    // HT6: the FA's Remind opens the thing to do
    NotificationKind.sheetReminder => (
      NoteLook.fa,
      Routes.teamSheet(n.targetId!),
      'Make team sheet',
    ),
    NotificationKind.reportReminder || NotificationKind.commissionerReminder =>
      (NoteLook.no, officialMatchRoute(n.targetId!), 'Open the match'),
    // 4b2: the match, where the report is
    NotificationKind.reportToWrite ||
    NotificationKind.reportDueSoon ||
    NotificationKind.commissionerToWrite ||
    NotificationKind.commissionerDueSoon => (
      NoteLook.ref,
      officialMatchRoute(n.targetId!),
      'Open the match',
    ),
    NotificationKind.reportLate ||
    NotificationKind.commissionerLate ||
    NotificationKind.groupPhotoNeeded ||
    NotificationKind.groupPhotoDueSoon ||
    NotificationKind.groupPhotoLate ||
    NotificationKind.reportReturned => (
      NoteLook.no,
      officialMatchRoute(n.targetId!),
      'Open the match',
    ),
    NotificationKind.reportLateFa || NotificationKind.groupPhotoLateFa => (
      NoteLook.no,
      Routes.adminMatch(n.targetId!),
      'Open the match',
    ),
    NotificationKind.commissionerLateFa => (
      NoteLook.no,
      Routes.adminReportReview(n.targetId!, commissioner: true),
      'Open the report',
    ),
    // 3.6c: the match, where the players check shows
    NotificationKind.playerMismatch => (
      NoteLook.no,
      n.people == 1 && n.targetId != null
          ? Routes.adminMatch(n.targetId!)
          : Routes.adminFixtures,
      n.people == 1 ? 'Open the match' : 'Open Fixtures',
    ),
  };
  return (look: look, target: target, button: button);
}
