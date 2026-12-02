class Hotel {
  const Hotel({
    this.id,
    required this.name,
    required this.location,
    required this.description,
    required this.nightlyRate,
  });

  final String? id;
  final String name;
  final String location;
  final String description;
  final int nightlyRate;
}
