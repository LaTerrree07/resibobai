/// Reusable screenshot tag from the `tags` table.
class Tag {
  const Tag({required this.id, required this.name});

  final int id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Tag && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Tag with the number of screenshots linked to it (all lifecycle states).
class TagCount {
  const TagCount({required this.tag, required this.count});

  final Tag tag;
  final int count;
}
