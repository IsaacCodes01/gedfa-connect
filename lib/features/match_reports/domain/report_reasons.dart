/// The reasons a referee picks from (4a1), from Law 12 of the Laws of the
/// Game until GEDFA's paper card form comes. Every list also takes a typed
/// reason (Isaac, 24 Dec 2026).
abstract final class ReportReasons {
  static const yellow = [
    'Unsporting behaviour',
    'Dissent by word or action',
    'Persistent offences',
    'Delaying the restart',
    'Not respecting the distance',
    'Entering or leaving the pitch without permission',
  ];

  static const red = [
    'Serious foul play',
    'Violent conduct',
    'Spitting or biting',
    'Denying an obvious goal-scoring opportunity',
    'Denying a goal by deliberate handball',
    'Offensive, insulting or abusive language or gestures',
  ];

  /// Team manager, coaches and the others on the bench.
  static const teamOfficial = [
    'Leaving the technical area',
    'Dissent',
    'Irresponsible behaviour',
  ];

  static const secondYellow = 'Second yellow card';

  /// Every reason for a card that can be picked; a typed one is [other].
  static const known = {...yellow, ...red, ...teamOfficial};
  static const other = 'Other';

  static const injury = 'Injury';

  /// Concussion: not one of the substitutions allowed, and the other team
  /// gets one extra each time.
  static const headInjury = 'Head injury';

  static const substitution = [injury, headInjury];

  static List<String> abandoned(int minPlayers) => [
    'Weather or floodlights',
    'Crowd trouble',
    'Fewer than $minPlayers players',
    'Unsafe pitch',
  ];
  static const noShow = ['Transport', 'Too few players', 'No reason given'];
  static const walkover = ['Refused to start', 'Left the pitch'];

  static const incidents = [
    'Late kick-off',
    'Crowd trouble',
    'Pitch or equipment',
    'Serious injury',
  ];

  static const maxLength = 60;
  static const maxNotes = 1000;

  /// A small line under a reason that needs one.
  static String? help(String reason) => switch (reason) {
    'Unsporting behaviour' =>
      'Also a tactical foul that stops a promising attack',
    'Not respecting the distance' => 'Free kick, corner or throw-in',
    'Denying an obvious goal-scoring opportunity' => '"Last man" foul',
    headInjury => 'Concussion. Not counted; the other team gets one extra',
    _ => null,
  };
}
