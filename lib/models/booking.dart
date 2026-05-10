class Booking {
  final String stageName;
  final String pickupLocation;
  final int passengers;
  final DateTime travelDate;
  final String name;
  final String phone;

  const Booking({
    required this.stageName,
    required this.pickupLocation,
    required this.passengers,
    required this.travelDate,
    required this.name,
    required this.phone,
  });

  String get whatsAppMessage =>
      'Hello E-Bus Xpress,%0A%0AI would like to book a seat:%0A'
      'From: $stageName%0A'
      'To: $pickupLocation%0A'
      'Passengers: $passengers%0A'
      'Date: ${travelDate.day}/${travelDate.month}/${travelDate.year}%0A'
      'Name: $name%0A'
      'Phone: $phone';
}
