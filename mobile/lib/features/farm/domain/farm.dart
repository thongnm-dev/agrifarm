class Farm {
  const Farm({
    required this.id,
    required this.name,
    required this.role,
    this.version,
  });

  final String id;
  final String name;
  final String role;
  final int? version;

  factory Farm.fromJson(Map<String, dynamic> j) => Farm(
        id: j['id'] as String,
        name: j['name'] as String,
        role: j['role'] as String? ?? 'OWNER',
        version: (j['version'] as num?)?.toInt(),
      );
}
