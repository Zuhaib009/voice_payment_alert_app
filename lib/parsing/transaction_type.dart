/// Direction of a money movement, from the device owner's point of view.
enum TransactionType {
  received,
  sent;

  String get wireName => name;

  static TransactionType? fromWire(String? value) {
    for (final type in TransactionType.values) {
      if (type.name == value) return type;
    }
    return null;
  }
}
