// The three course plans, named "weeks x classes per week". Every plan has 16
// one-hour classes.

const Map<int, String> planLabels = {
  1: 'Normal: 16 x 1',
  2: 'Medium: 8 x 2',
  4: 'Fast: 4 x 4',
};

String planLabel(dynamic classesPerWeek) =>
    planLabels[int.tryParse('$classesPerWeek') ?? 1] ?? planLabels[1]!;
