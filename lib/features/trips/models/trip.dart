class Trip {
  const Trip({
    required this.id,
    required this.trailId,
    required this.date,
    required this.status,
    this.notes,
    this.createdAt,
  });
  final String id, trailId, date, status;
  final String? notes, createdAt;
  static const statuses = ['Planned', 'Completed', 'Cancelled'];
  Map<String, Object?> toJson() => {
    'id': id,
    'trailId': trailId,
    'date': date,
    'status': status,
    'notes': notes,
    'createdAt': createdAt,
  };
  factory Trip.fromJson(Map<String, Object?> json) {
    final status = json['status'] as String? ?? 'Planned';
    return Trip(
      id: json['id'] as String? ?? '',
      trailId: json['trailId'] as String? ?? '',
      date: json['date'] as String? ?? '',
      status: statuses.contains(status) ? status : 'Planned',
      notes: json['notes'] as String?,
      createdAt: json['createdAt'] as String?,
    );
  }
  Trip copyWith({
    String? id,
    String? trailId,
    String? date,
    String? status,
    String? notes,
  }) => Trip(
    id: id ?? this.id,
    trailId: trailId ?? this.trailId,
    date: date ?? this.date,
    status: status ?? this.status,
    notes: notes ?? this.notes,
    createdAt: createdAt,
  );
}
