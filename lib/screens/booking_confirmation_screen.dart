import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/booking.dart';
import '../services/booking_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

class BookingConfirmationScreen extends StatelessWidget {
  final Booking booking;
  final BookingResult? result;

  const BookingConfirmationScreen({
    super.key,
    required this.booking,
    this.result,
  });

  Future<void> _openWebsite() async {
    final uri = Uri.parse('https://www.ebusxpress.com');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _dialUssd() async {
    final uri = Uri.parse('tel:*165*22%23');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _openWhatsApp() async {
    // Try WhatsApp with a pre-filled message (update number as needed)
    final msg = booking.whatsAppMessage;
    final uri = Uri.parse('https://wa.me/256?text=$msg');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Booking Confirmed'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.home_rounded),
            onPressed: () => Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const HomeScreen()),
              (_) => false,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildSuccessBanner(),
            const SizedBox(height: 20),
            _buildBookingSummary(context),
            const SizedBox(height: 20),
            _buildCompleteSection(context),
            const SizedBox(height: 20),
            _buildNewBookingButton(context),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessBanner() {
    final status = result?.status ?? BookingStatus.success;
    final isSuccess = status == BookingStatus.success;
    final isNetwork = status == BookingStatus.networkError;

    final gradientColors = isSuccess
        ? [AppTheme.primary, AppTheme.primaryLight]
        : isNetwork
            ? [const Color(0xFF1565C0), const Color(0xFF1E88E5)]
            : [const Color(0xFFB71C1C), const Color(0xFFE53935)];

    final icon = isSuccess
        ? Icons.check_circle_rounded
        : isNetwork
            ? Icons.wifi_off_rounded
            : Icons.error_rounded;

    final title = isSuccess
        ? 'Booking Submitted!'
        : isNetwork
            ? 'Network Error'
            : 'Submission Failed';

    final subtitle = result?.message ??
        (isSuccess
            ? 'Your booking was sent to E-Bus Xpress.'
            : 'Please try again or use one of the options below.');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 48),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 14,
              height: 1.4,
            ),
          ),
          if (isSuccess) ...[
            const SizedBox(height: 10),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '✓ Sent directly to ebusxpress.com',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBookingSummary(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded,
                  color: AppTheme.primary, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Booking Summary',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  final text =
                      'E-Bus Xpress Booking\n'
                      'From: ${booking.stageName}\n'
                      'To: ${booking.pickupLocation}\n'
                      'Passengers: ${booking.passengers}\n'
                      'Date: ${DateFormat('d MMM y').format(booking.travelDate)}\n'
                      'Name: ${booking.name}\n'
                      'Phone: ${booking.phone}';
                  Clipboard.setData(ClipboardData(text: text));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Booking details copied!'),
                      backgroundColor: AppTheme.primary,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  );
                },
                child: const Icon(Icons.copy_rounded,
                    size: 18, color: AppTheme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppTheme.divider),
          const SizedBox(height: 14),
          _SummaryRow(
            icon: Icons.location_on_rounded,
            label: 'From',
            value: booking.stageName,
          ),
          _SummaryRow(
            icon: Icons.flag_rounded,
            label: 'To',
            value: booking.pickupLocation,
          ),
          _SummaryRow(
            icon: Icons.people_rounded,
            label: 'Passengers',
            value: '${booking.passengers}',
          ),
          _SummaryRow(
            icon: Icons.calendar_today_rounded,
            label: 'Date',
            value: DateFormat('EEEE, d MMMM y').format(booking.travelDate),
          ),
          _SummaryRow(
            icon: Icons.person_rounded,
            label: 'Name',
            value: booking.name,
          ),
          _SummaryRow(
            icon: Icons.phone_rounded,
            label: 'Phone',
            value: booking.phone,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCompleteSection(BuildContext context) {
    final isSuccess = result?.status == BookingStatus.success;
    final sectionTitle =
        isSuccess ? 'Complete Payment' : 'Alternative Options';
    final sectionSubtitle = isSuccess
        ? 'Your booking is registered. Complete payment on travel day:'
        : 'Use these options to reach E-Bus Xpress directly:';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.payments_rounded,
                  color: AppTheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                sectionTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            sectionSubtitle,
            style:
                const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 14),
          if (!isSuccess) ...[
            _ActionButton(
              icon: Icons.language_rounded,
              label: 'Book on Website',
              subtitle: 'Complete booking at ebusxpress.com',
              color: AppTheme.primary,
              onTap: _openWebsite,
            ),
            const SizedBox(height: 10),
            _ActionButton(
              icon: Icons.chat_rounded,
              label: 'WhatsApp E-Bus',
              subtitle: 'Send booking details via WhatsApp',
              color: const Color(0xFF25D366),
              onTap: _openWhatsApp,
            ),
            const SizedBox(height: 10),
          ],
          _ActionButton(
            icon: Icons.dialpad_rounded,
            label: 'Pay via Mobile Money',
            subtitle: 'Dial *165*22# to complete payment',
            color: AppTheme.accent,
            onTap: _dialUssd,
          ),
        ],
      ),
    );
  }

  Widget _buildNewBookingButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.bookmark_add_rounded),
        label: const Text('Make Another Booking'),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primary),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1, color: AppTheme.divider),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
