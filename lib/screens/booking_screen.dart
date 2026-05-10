import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/booking.dart';
import '../providers/schedule_provider.dart';
import '../services/booking_service.dart';
import '../theme/app_theme.dart';
import 'booking_confirmation_screen.dart';

class BookingScreen extends StatefulWidget {
  final String? preselectedOrigin;
  final String? preselectedDestination;

  const BookingScreen({
    super.key,
    this.preselectedOrigin,
    this.preselectedDestination,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String? _stageName;
  String? _pickupLocation;
  int _passengers = 1;
  DateTime _travelDate = DateTime.now().add(const Duration(days: 1));
  bool _submitting = false;

  // These match exactly the option values expected by the ebusxpress.com form
  static const List<String> _locations = [
    'Jinja',
    'Iganga',
    'Mbiko',
    'Buwenge',
  ];

  final _bookingService = BookingService();

  @override
  void initState() {
    super.initState();
    _stageName = widget.preselectedOrigin;
    _pickupLocation = widget.preselectedDestination;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _travelDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _travelDate = picked);
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_stageName == null) {
      _showSnack('Please select a departure stage.');
      return;
    }
    if (_pickupLocation == null) {
      _showSnack('Please select a destination.');
      return;
    }
    if (_stageName == _pickupLocation) {
      _showSnack('Departure and destination cannot be the same.');
      return;
    }

    setState(() => _submitting = true);

    final booking = Booking(
      stageName: _stageName!,
      pickupLocation: _pickupLocation!,
      passengers: _passengers,
      travelDate: _travelDate,
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
    );

    final result = await _bookingService.submitBooking(
      stageName: _stageName!,
      pickupLocation: _pickupLocation!,
      passengers: _passengers,
      travelDate: _travelDate,
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => BookingConfirmationScreen(
          booking: booking,
          result: result,
        ),
      ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Book a Seat')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionCard(
                title: 'Journey Details',
                icon: Icons.route_rounded,
                children: [
                  _buildDropdown(
                    label: 'Stage Name (Departure)',
                    value: _stageName,
                    items: _locations,
                    onChanged: (v) => setState(() {
                      _stageName = v;
                      if (_pickupLocation == v) _pickupLocation = null;
                    }),
                    icon: Icons.location_on_rounded,
                  ),
                  const SizedBox(height: 14),
                  _buildDropdown(
                    label: 'Pickup Location (Destination)',
                    value: _pickupLocation,
                    items: _locations
                        .where((l) => l != _stageName)
                        .toList(),
                    onChanged: (v) => setState(() => _pickupLocation = v),
                    icon: Icons.flag_rounded,
                  ),
                  const SizedBox(height: 14),
                  _buildFarePreview(),
                ],
              ),
              const SizedBox(height: 16),
              _buildSectionCard(
                title: 'Trip Info',
                icon: Icons.info_outline_rounded,
                children: [
                  _buildPassengersSelector(),
                  const SizedBox(height: 14),
                  _buildDatePicker(),
                ],
              ),
              const SizedBox(height: 16),
              _buildSectionCard(
                title: 'Your Details',
                icon: Icons.person_rounded,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Your Name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_rounded),
                      hintText: '07XX XXX XXX',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Phone number is required';
                      }
                      if (v.trim().length < 9) {
                        return 'Enter a valid phone number';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildSubmitButton(),
              const SizedBox(height: 12),
              _buildDisclaimerText(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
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
              Icon(icon, size: 18, color: AppTheme.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppTheme.divider),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required IconData icon,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20.sp),
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
      ),
      items: items
          .map(
            (loc) => DropdownMenuItem(
              value: loc,
              child: Text(
                loc,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14.sp),
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
      hint: Text('Select', style: TextStyle(fontSize: 14.sp)),
      validator: (v) => v == null ? 'Please select a $label' : null,
    );
  }

  Widget _buildFarePreview() {
    if (_stageName == null || _pickupLocation == null) return const SizedBox();
    final provider = context.read<ScheduleProvider>();
    final route = provider.findRoute(_stageName!, _pickupLocation!);
    if (route == null) return const SizedBox();

    final totalFare = route.fareUGX * _passengers;
    final fmtTotal =
        'UGX ${totalFare.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.payments_rounded, color: AppTheme.primary, size: 18.sp),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              'Fare: ${route.formattedFare} × $_passengers = $fmtTotal',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPassengersSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Number of Passengers',
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _CounterBtn(
              icon: Icons.remove_rounded,
              onPressed: _passengers > 1
                  ? () => setState(() => _passengers--)
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Center(
                child: Text(
                  '$_passengers',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            _CounterBtn(
              icon: Icons.add_rounded,
              onPressed: _passengers < 10
                  ? () => setState(() => _passengers++)
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: Wrap(
            spacing: 6,
            children: List.generate(
              10,
              (i) => ChoiceChip(
                label: Text('${i + 1}'),
                selected: _passengers == i + 1,
                onSelected: (_) => setState(() => _passengers = i + 1),
                selectedColor: AppTheme.primary,
                labelStyle: TextStyle(
                  color: _passengers == i + 1 ? Colors.white : null,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDatePicker() {
    return GestureDetector(
      onTap: _pickDate,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded,
                color: AppTheme.primary, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Travel Date',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  Text(
                    DateFormat('EEEE, d MMMM y').format(_travelDate),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_drop_down_rounded,
                color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _submitting ? null : _submit,
        child: _submitting
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2.5),
              )
            : const Text('Confirm Booking'),
      ),
    );
  }

  Widget _buildDisclaimerText() {
    return const Text(
      'By confirming, you agree to complete payment via E-Bus Xpress Card '
      'or mobile money (*165*22#) on the day of travel.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.5),
    );
  }
}

class _CounterBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;

  const _CounterBtn({required this.icon, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onPressed != null
          ? AppTheme.primary.withValues(alpha: 0.1)
          : Colors.grey.shade100,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: Icon(
            icon,
            color: onPressed != null ? AppTheme.primary : AppTheme.textSecondary,
            size: 22,
          ),
        ),
      ),
    );
  }
}
