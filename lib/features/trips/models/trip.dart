// Trip пайдаланушы жоспарлаған бір сапардың идентификаторын, маршрут байланысын және күйін сақтайды.
// trailId осы сапарды Trails каталогындағы нақты орынмен байланыстырады.
class Trip {
  // Constructor барлық сапарды бірдей міндетті байланыстармен жасайды, ал ескертпе optional болады.
  const Trip({
    required this.id,
    required this.trailId,
    required this.date,
    required this.status,
    this.notes,
    this.createdAt,
  });
  // id сервер/репозиторий жазбасын табады; trailId маршрут каталогына сілтейді.
  final String id, trailId, date, status;
  // createdAt серверден қайтқан бастапқы уақыт, copyWith арқылы өңдегенде сақталады.
  final String? notes, createdAt;
  // UI dropdown және parser осы рұқсат етілген үш күйді ортақ пайдаланады.
  static const statuses = ['Planned', 'Completed', 'Cancelled'];
  // MockAPI-ге жіберу не жауаптан оқу үшін Trip мәндерін JSON-ға айналдырады.
  Map<String, Object?> toJson() => {
    'id': id,
    'trailId': trailId,
    'date': date,
    'status': status,
    'notes': notes,
    'createdAt': createdAt,
  };
  // Сервер жауабын модельге оқиды; белгісіз status мәні Planned күйіне қалыпқа келтіріледі.
  factory Trip.fromJson(Map<String, Object?> json) {
    // MockAPI өрістерін типтерге оқып, таныс емес status-ты қауіпсіз әдепкі күйге түсіреді.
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
    // Тек берілген өрістер өзгереді; null берілмеген optional мәндерді де бұрынғыдай сақтау керек.
    id: id ?? this.id,
    trailId: trailId ?? this.trailId,
    date: date ?? this.date,
    status: status ?? this.status,
    notes: notes ?? this.notes,
    createdAt: createdAt,
  );
}
