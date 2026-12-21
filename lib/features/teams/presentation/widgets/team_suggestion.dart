import 'package:flutter/widgets.dart';
import 'package:gedfa_connect/core/utils/initials.dart';
import 'package:gedfa_connect/core/widgets/floating_search.dart';
import 'package:gedfa_connect/features/teams/presentation/widgets/team_logo.dart';

/// A team on the floating search card (MT-k): its square logo, the name
/// and a small line such as "RUF · Apam".
SearchSuggestion teamSuggestion({
  required String name,
  required Color color,
  required VoidCallback onTap,
  String? url,
  String? subtitle,
  String? group,
}) => SearchSuggestion(
  title: name,
  subtitle: subtitle,
  leading: TeamLogo(
    label: initialsFor(name),
    color: color,
    url: url,
    size: 34,
    square: true,
  ),
  group: group,
  onTap: onTap,
);
