import 'dart:convert';
import 'package:http/http.dart' as http;

enum BookingStatus { success, failed, networkError }

class BookingResult {
  final BookingStatus status;
  final String message;

  const BookingResult({required this.status, required this.message});
}

class BookingService {
  // NOTE: must use the canonical domain (no www) to avoid a 301 redirect
  // that strips the POST body — confirmed working against the live site.
  static const String _ajaxUrl =
      'https://ebusxpress.com/wp-admin/admin-ajax.php';

  // Maps app location names to the exact option values on the website
  static const Map<String, String> _locationMap = {
    'Jinja': 'Jinja(Clive)',
    'Mbiko': 'Mbiiko',
    'Iganga': 'Iganga',
    'Buwenge': 'Buwenge',
  };

  static String _mapLocation(String appName) =>
      _locationMap[appName] ?? appName;

  Future<BookingResult> submitBooking({
    required String stageName,
    required String pickupLocation,
    required int passengers,
    required DateTime travelDate,
    required String name,
    required String phone,
  }) async {
    final dateStr =
        '${travelDate.year}-${travelDate.month.toString().padLeft(2, '0')}-${travelDate.day.toString().padLeft(2, '0')}';

    final body = {
      // Elementor Pro AJAX action
      'action': 'elementor_pro_forms_send_form',
      // Hidden fields from the form
      'post_id': '19',
      'form_id': 'ae0e763',
      'referer_title':
          "Home E-Bus Xpress - Uganda's Electric Mass Transit Service",
      'queried_id': '19',
      // Actual form field values (exact names from the website HTML)
      'form_fields[field_302ba33]': _mapLocation(stageName),
      'form_fields[car_type]': _mapLocation(pickupLocation),
      'form_fields[field_d101542]': passengers.toString(),
      'form_fields[pickup_date]': dateStr,
      'form_fields[field_40ab81e]': name,
      'form_fields[phone_number]': phone,
    };

    try {
      final response = await http
          .post(
            Uri.parse(_ajaxUrl),
            headers: {
              'Content-Type':
                  'application/x-www-form-urlencoded; charset=UTF-8',
              'X-Requested-With': 'XMLHttpRequest',
              'Referer': 'https://www.ebusxpress.com/',
              'Origin': 'https://www.ebusxpress.com',
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
              'Accept': 'application/json, text/javascript, */*; q=0.01',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        return _parseResponse(response.body);
      } else {
        return BookingResult(
          status: BookingStatus.failed,
          message:
              'Server returned status ${response.statusCode}. Please try again.',
        );
      }
    } on Exception catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('timeout') ||
          msg.contains('socket') ||
          msg.contains('network') ||
          msg.contains('connection')) {
        return const BookingResult(
          status: BookingStatus.networkError,
          message:
              'No internet connection. Please check your network and try again.',
        );
      }
      return const BookingResult(
        status: BookingStatus.networkError,
        message: 'Could not reach E-Bus Xpress. Please try again later.',
      );
    }
  }

  BookingResult _parseResponse(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final success = json['success'] as bool? ?? false;
      final data = json['data'] as Map<String, dynamic>? ?? {};
      final message = (data['message'] as String?)?.trim() ?? '';

      if (success) {
        return BookingResult(
          status: BookingStatus.success,
          message: message.isNotEmpty
              ? message
              : 'Your booking has been submitted successfully!',
        );
      } else {
        // Elementor sometimes returns errors inside data.message
        // or data.errors
        final errors = data['errors'];
        String errorMsg = message;
        if (errorMsg.isEmpty && errors != null) {
          if (errors is Map) {
            errorMsg = errors.values.join(', ');
          } else if (errors is List) {
            errorMsg = errors.join(', ');
          }
        }
        return BookingResult(
          status: BookingStatus.failed,
          message: errorMsg.isNotEmpty
              ? errorMsg
              : 'Booking could not be submitted. Please try again.',
        );
      }
    } catch (_) {
      // Non-JSON response or unexpected structure
      // If the body contains a success-like word, treat as success
      if (body.contains('"success":true') ||
          body.toLowerCase().contains('successfully')) {
        return const BookingResult(
          status: BookingStatus.success,
          message: 'Your booking has been submitted successfully!',
        );
      }
      return const BookingResult(
        status: BookingStatus.failed,
        message:
            'Unexpected response from server. Your booking may have been submitted — please check with E-Bus Xpress.',
      );
    }
  }
}
