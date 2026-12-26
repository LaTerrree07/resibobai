/// Category entity from the `categories` table.
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.sortOrder,
    this.isBuiltIn = true,
  });

  final int id;
  final String name;
  final int sortOrder;
  final bool isBuiltIn;

  static const int chatsId = 1;
  static const int receiptsId = 2;
  static const int workStudyId = 3;
  static const int notesId = 4;
  static const int othersId = 6;
  static const int gamingId = 8;
  static const int shoppingId = 9;
  static const int socialMediaId = 11;

  /// Built-in identifiers removed in schema v9. The migration moves their
  /// screenshots to Others and removes the rows by ID (never by name alone).
  static const List<int> removedBuiltInIds = <int>[5, 7, 10, 12];

  /// Built-in IDs retained in schema v9. Others (6) is displayed last but
  /// keeps its stable ID as the automatic fallback.
  static const List<Category> seeds = <Category>[
    Category(id: chatsId, name: 'Chats', sortOrder: 1),
    Category(id: receiptsId, name: 'Receipts', sortOrder: 2),
    Category(id: workStudyId, name: 'Work & Study', sortOrder: 3),
    Category(id: notesId, name: 'Notes', sortOrder: 4),
    Category(id: gamingId, name: 'Gaming', sortOrder: 5),
    Category(id: shoppingId, name: 'Shopping', sortOrder: 6),
    Category(id: socialMediaId, name: 'Social Media', sortOrder: 7),
    Category(id: othersId, name: 'Others', sortOrder: 8),
  ];

  static String nameForId(int id) =>
      seeds.firstWhere((c) => c.id == id, orElse: () => seeds.last).name;

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.id == id &&
      other.name == name &&
      other.sortOrder == sortOrder &&
      other.isBuiltIn == isBuiltIn;

  @override
  int get hashCode => Object.hash(id, name, sortOrder, isBuiltIn);
}
