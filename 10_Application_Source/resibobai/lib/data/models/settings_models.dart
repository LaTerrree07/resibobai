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
  static const int memesId = 5;
  static const int othersId = 6;
  static const int placesTravelId = 7;
  static const int gamingId = 8;
  static const int shoppingId = 9;
  static const int foodDrinksId = 10;
  static const int socialMediaId = 11;
  static const int inspirationId = 12;

  /// Built-in IDs reserved before custom categories. Others (6) is displayed
  /// last but keeps its stable ID as the automatic fallback.
  static const List<Category> seeds = <Category>[
    Category(id: chatsId, name: 'Chats', sortOrder: 1),
    Category(id: receiptsId, name: 'Receipts', sortOrder: 2),
    Category(id: workStudyId, name: 'Work & Study', sortOrder: 3),
    Category(id: notesId, name: 'Notes', sortOrder: 4),
    Category(id: memesId, name: 'Memes', sortOrder: 5),
    Category(id: placesTravelId, name: 'Places & Travel', sortOrder: 6),
    Category(id: gamingId, name: 'Gaming', sortOrder: 7),
    Category(id: shoppingId, name: 'Shopping', sortOrder: 8),
    Category(id: foodDrinksId, name: 'Food & Drinks', sortOrder: 9),
    Category(id: socialMediaId, name: 'Social Media', sortOrder: 10),
    Category(id: inspirationId, name: 'Inspiration', sortOrder: 11),
    Category(id: othersId, name: 'Others', sortOrder: 12),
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
