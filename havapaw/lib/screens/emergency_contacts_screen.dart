import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../services/emergency_contacts_service.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';

// Add, edit or remove emergency contacts
class EmergencyContactsScreen extends StatelessWidget {
  const EmergencyContactsScreen({super.key});

  // Add or edit a contact
  static Future<void> _edit(BuildContext context, List<EmergencyContact> all, {int? index}) async {
    final result = await showDialog<EmergencyContact>(
      context: context,
      builder: (_) => _ContactDialog(initial: index == null ? null : all[index]),
    );
    if (result == null || !context.mounted) return;
    final next = [...all];
    if (index == null) {
      next.add(result);
    } else {
      next[index] = result;
    }
    await _save(context, next);
  }

  // Remove a contact
  static Future<void> _remove(BuildContext context, List<EmergencyContact> all, int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ec_remove_title'.tr()),
        content: Text('ec_remove_body'.tr(namedArgs: {'name': all[index].name})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('cancel'.tr())),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('remove'.tr(), style: const TextStyle(color: AppColors.alertRed)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _save(context, [...all]..removeAt(index));
  }

  // Save the contacts
  static Future<void> _save(BuildContext context, List<EmergencyContact> list) async {
    try {
      await EmergencyContactsService.save(list);
    } catch (e) {
      debugPrint('Emergency contacts: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ec_save_failed'.tr())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('emergency_contacts'.tr())),
      backgroundColor: AppColors.background,
      body: StreamBuilder<List<EmergencyContact>>(
        stream: EmergencyContactsService.stream(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryTeal));
          }
          final contacts = snap.data!;
          final canAdd = contacts.length < EmergencyContactsService.maxContacts;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('ec_intro'.tr(), style: const TextStyle(fontSize: 14, color: AppColors.textGrey, height: 1.4)),
              const SizedBox(height: 16),
              if (contacts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.contact_phone_rounded, size: 44, color: AppColors.textGrey.withValues(alpha: 0.6)),
                      const SizedBox(height: 10),
                      Text('ec_none'.tr(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: AppColors.slateDark)),
                    ],
                  ),
                ),
              for (var i = 0; i < contacts.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.lightTeal,
                      child: Text(
                        contacts[i].name.isEmpty ? '?' : contacts[i].name[0].toUpperCase(),
                        style: const TextStyle(color: AppColors.primaryTeal, fontWeight: FontWeight.w800),
                      ),
                    ),
                    title: Text(contacts[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(contacts[i].phone),
                    onTap: () => _edit(context, contacts, index: i),
                    trailing: IconButton(
                      tooltip: 'remove'.tr(),
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.alertRed),
                      onPressed: () => _remove(context, contacts, i),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: canAdd ? () => _edit(context, contacts) : null,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: Text(canAdd ? 'ec_add'.tr() : 'ec_max'.tr(namedArgs: {'n': '${EmergencyContactsService.maxContacts}'})),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryTeal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// Contact form popup
class _ContactDialog extends StatefulWidget {
  final EmergencyContact? initial;
  const _ContactDialog({this.initial});

  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

// Name and phone boxes
class _ContactDialogState extends State<_ContactDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _phone = TextEditingController(text: widget.initial?.phone ?? '');

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'ec_add'.tr() : 'ec_edit'.tr()),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'ec_name'.tr(), hintText: 'ec_name_hint'.tr()),
              validator: (v) => Validators.text(v, max: 50),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'phone_number'.tr(),
                hintText: '+60 12-345 6789',
                helperText: 'ec_phone_help'.tr(),
                helperMaxLines: 2,
              ),
              validator: (v) => Validators.required(v) ?? Validators.phone(v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text('cancel'.tr())),
        ElevatedButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, EmergencyContact(name: _name.text.trim(), phone: _phone.text.trim()));
          },
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryTeal, foregroundColor: Colors.white),
          child: Text('save'.tr()),
        ),
      ],
    );
  }
}
