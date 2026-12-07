import 'dart:math';

/// Random display names for new enrollments, such as "Aruzhan 47".
class Names {
  static const _first = [
    'Aruzhan', 'Alikhan', 'Aigerim', 'Nursultan', 'Dana', 'Timur', 'Madina', 'Yerlan', //
    'Asel', 'Daniyar', 'Kamila', 'Arman', 'Zarina', 'Bekzat', 'Aliya', 'Sanzhar', //
    'Alex', 'Maria', 'David', 'Emma', 'Lucas', 'Sofia', 'Leo', 'Mia',
  ];
  static final _random = Random.secure();

  /// A random name not in [taken] (compared case-insensitively), so saving it creates a new
  /// person instead of adding a photo to an existing one.
  static String random(Iterable<String> taken) {
    final lower = taken.map((n) => n.toLowerCase()).toSet();
    while (true) {
      final name = '${_first[_random.nextInt(_first.length)]} ${10 + _random.nextInt(90)}';
      if (!lower.contains(name.toLowerCase())) return name;
    }
  }
}
