/// Category entity from the `categories` table.
class Category {
  const Category({required this.id, required this.name, required this.sortOrder});

  final int id;
  final String name;
  final int sortOrder;

  static const int chatsId = 1;
  static const int receiptsId = 2;
  static const int workStudyId = 3;
  static const int notesId = 4;
  static const int memesId = 5;
  static const int othersId = 6;

  static const List<Category> seeds = <Category>[
    Category(id: chatsId, name: 'Chats', sortOrder: 1),
    Category(id: receiptsId, name: 'Receipts', sortOrder: 2),
    Category(id: workStudyId, name: 'Work & Study', sortOrder: 3),
    Category(id: notesId, name: 'Notes', sortOrder: 4),
    Category(id: memesId, name: 'Memes', sortOrder: 5),
    Category(id: othersId, name: 'Others', sortOrder: 6),
  ];

  static String nameForId(int id) =>
      seeds.firstWhere((c) => c.id == id, orElse: () => seeds.last).name;

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.id == id &&
      other.name == name &&
      other.sortOrder == sortOrder;

  @override
  int get hashCode => Object.hash(id, name, sortOrder);
}
