// Prime Heaven Admin — Delivery & courier.
//
// Delivery zones are editable forms (charge, free-above threshold and
// delivery time per zone). The zone slug itself is shown read-only: it is
// the key the storefront matches on ('dhaka' / 'outside'), so renaming
// it here would break checkout.
//
// Couriers are not connected in this build: both cards say so, and the
// note explains that courier + tracking number are set per order on the
// Orders screen. The screen returns page content only — main.dart wraps
// it in an AdminScaffold.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _ZoneEditors {
  final TextEditingController charge;
  final TextEditingController freeAbove;
  final TextEditingController timeText;
  bool saving = false;

  _ZoneEditors(DeliveryZone zone)
      : charge = TextEditingController(text: zone.charge.toString()),
        freeAbove =
            TextEditingController(text: zone.freeThreshold.toString()),
        timeText = TextEditingController(text: zone.timeText);
}

class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  bool _loading = true;
  String? _error;
  List<DeliveryZone> _zones = [];
  final Map<int, _ZoneEditors> _editors = {};
  bool _creatingDefaults = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _disposeEditors() {
    for (final e in _editors.values) {
      e.charge.dispose();
      e.freeAbove.dispose();
      e.timeText.dispose();
    }
    _editors.clear();
  }

  @override
  void dispose() {
    _disposeEditors();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final zones = await AdminApi.listDeliveryZones();
      if (!mounted) return;
      _disposeEditors();
      setState(() {
        _zones = zones;
        for (final z in zones) {
          if (z.id != null) _editors[z.id!] = _ZoneEditors(z);
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _zoneLabel(String zone) {
    switch (zone) {
      case 'dhaka':
        return 'Dhaka';
      case 'outside':
        return 'Outside Dhaka';
      default:
        return zone;
    }
  }

  Future<void> _saveZone(DeliveryZone zone) async {
    final editors = zone.id == null ? null : _editors[zone.id!];
    if (editors == null) return;
    final charge = int.tryParse(editors.charge.text.trim());
    final freeAbove = int.tryParse(editors.freeAbove.text.trim());
    final timeText = editors.timeText.text.trim();
    if (charge == null || charge < 0 || freeAbove == null || freeAbove < 0) {
      showError(context, 'Charge and free-above must be whole taka amounts.');
      return;
    }
    setState(() => editors.saving = true);
    try {
      await AdminApi.saveDeliveryZone(DeliveryZone(
        id: zone.id,
        zone: zone.zone,
        charge: charge,
        timeText: timeText,
        freeThreshold: freeAbove,
      ));
      if (!mounted) return;
      showSuccess(context, '${_zoneLabel(zone.zone)} delivery saved');
      await _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => editors.saving = false);
    }
  }

  /// Creates the two standard zones, only when the admin taps the button
  /// on the empty state. Nothing is seeded automatically — the database
  /// starts empty.
  Future<void> _createStandardZones() async {
    setState(() => _creatingDefaults = true);
    try {
      await AdminApi.saveDeliveryZone(const DeliveryZone(
        zone: 'dhaka',
        charge: 60,
        timeText: '24–48 hours',
        freeThreshold: 2000,
      ));
      await AdminApi.saveDeliveryZone(const DeliveryZone(
        zone: 'outside',
        charge: 120,
        timeText: '2–3 days',
        freeThreshold: 2000,
      ));
      if (!mounted) return;
      showSuccess(context, 'Delivery zones added');
      await _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _creatingDefaults = false);
    }
  }

  Widget _iconTile(IconData icon) {
    return Container(
      width: AppIcons.tile,
      height: AppIcons.tile,
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
      child: Icon(icon, size: AppIcons.size, color: AppColors.accent),
    );
  }

  Widget _courierCard({
    required String name,
    required String note,
  }) {
    return AdminCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconTile(PhosphorIconsFill.truck),
          const SizedBox(width: AppSpacing.s100),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppText.cardTitle),
                const SizedBox(height: AppSpacing.s50),
                const StatusChip('not connected'),
                const SizedBox(height: AppSpacing.s75),
                Text(note, style: AppText.bodySm),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _load);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Delivery zones',
          subtitle: 'Delivery charge, free-delivery limit and delivery time.',
        ),
        if (_zones.isEmpty)
          EmptyState(
            icon: PhosphorIconsFill.truck,
            title: 'No delivery zones yet',
            subtitle:
                'Add the two standard zones: Dhaka ৳60 / 24–48 hours and outside Dhaka ৳120 / 2–3 days, free over ৳2,000.',
            actionLabel: _creatingDefaults ? 'Adding…' : 'Add delivery zones',
            onAction: _creatingDefaults ? null : _createStandardZones,
          )
        else
          for (final zone in _zones) ...[
            Builder(
              builder: (context) {
                final editors =
                    zone.id == null ? null : _editors[zone.id!];
                if (editors == null) return const SizedBox.shrink();
                return AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          _iconTile(PhosphorIconsFill.mapPin),
                          const SizedBox(width: AppSpacing.s100),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_zoneLabel(zone.zone),
                                    style: AppText.cardTitle),
                                Text(
                                  'Now: ${formatTaka(zone.charge)} · free over ${formatTaka(zone.freeThreshold)} · ${zone.timeText}',
                                  style: AppText.bodySecondary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s200),
                      Text(
                        'Zone: ${_zoneLabel(zone.zone)} (${zone.zone}) — the zone name is fixed, it is the key checkout matches on.',
                        style: AppText.bodySecondary,
                      ),
                      const SizedBox(height: AppSpacing.s200),
                      const FieldLabel('Delivery charge (৳)', required: true),
                      AppTextField(
                        controller: editors.charge,
                        hint: '60',
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: AppSpacing.s200),
                      const FieldLabel('Free delivery above (৳)',
                          required: true),
                      AppTextField(
                        controller: editors.freeAbove,
                        hint: '2000',
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: AppSpacing.s200),
                      const FieldLabel('Delivery time', required: true),
                      AppTextField(
                        controller: editors.timeText,
                        hint: '24–48 hours',
                      ),
                      const SizedBox(height: AppSpacing.s200),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: editors.saving
                              ? null
                              : () => _saveZone(zone),
                          child: Text(editors.saving
                              ? 'Saving…'
                              : 'Save ${_zoneLabel(zone.zone)}'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.s100),
          ],
        const SizedBox(height: AppSpacing.s200),
        const SectionHeader(
          title: 'Couriers',
          subtitle: 'Courier tracking is manual in this build.',
        ),
        _courierCard(
          name: 'Pathao',
          note:
              'Not connected yet. Courier and tracking number are set per order on the Orders screen.',
        ),
        const SizedBox(height: AppSpacing.s100),
        _courierCard(
          name: 'Steadfast',
          note:
              'Not connected yet. Courier and tracking number are set per order on the Orders screen.',
        ),
        const SizedBox(height: AppSpacing.s200),
        AdminCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _iconTile(PhosphorIconsFill.info),
              const SizedBox(width: AppSpacing.s100),
              const Expanded(
                child: Text(
                  'Couriers are connected later via the Admin App API, not in this build.',
                  style: AppText.bodySm,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
