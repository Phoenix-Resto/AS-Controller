import 'dart:io';
import 'package:flutter/material.dart';
import 'app_surface.dart';
import 'in_app_keyboard.dart';

class PairingDetails {
  const PairingDetails({required this.ip, required this.pin,
    required this.displayName});
  final String ip, pin, displayName;
}

enum PairingField { address, pin, displayName }

/// A single responsive route with a details panel and optional inline keyboard.
class DevicePairingDialog extends StatefulWidget {
  const DevicePairingDialog({super.key, required this.hostName,
    required this.initialIp, required this.initialDisplayName,
    this.pinLength = 6, this.displayNameMaxLength = 32,
    this.compactWidthFactor = .42, this.openWidthFactor = .82,
    this.detailsFlex = 10, this.keyboardFlex = 10,
    this.panelGapFactor = .045,
    this.panelHeightFactor = .72,
    this.horizontalInsetFactor = .035,
    this.verticalInsetFactor = .035});

  final String hostName, initialIp, initialDisplayName;
  final int pinLength, displayNameMaxLength;
  final double compactWidthFactor, openWidthFactor, panelGapFactor;
  final double panelHeightFactor, horizontalInsetFactor, verticalInsetFactor;
  final int detailsFlex, keyboardFlex;

  @override
  State<DevicePairingDialog> createState() => _DevicePairingDialogState();
}

class _DevicePairingDialogState extends State<DevicePairingDialog> {
  late String address;
  late String displayName;
  String pin = '';
  PairingField? editing;

  @override
  void initState() {
    super.initState();
    address = widget.initialIp;
    displayName = widget.initialDisplayName.toUpperCase();
  }

  String get activeValue => switch (editing) {
    PairingField.address => address,
    PairingField.pin => pin,
    PairingField.displayName => displayName,
    null => '',
  };

  void _update(String value) => setState(() {
    if (editing == PairingField.address) {
      address = value;
    } else if (editing == PairingField.pin) {
      pin = value;
    } else if (editing == PairingField.displayName) {
      displayName = value;
    }
  });

  bool get valid => InternetAddress.tryParse(address)?.type ==
      InternetAddressType.IPv4 && pin.length == widget.pinLength &&
      displayName.trim().isNotEmpty;

  Widget _field(PairingField field, String title, String value,
      IconData icon) => InkWell(
    key: Key('pairing-${field.name}'),
    borderRadius: BorderRadius.circular(12),
    onTap: () => setState(() => editing = editing == field ? null : field),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(children: [
        Flexible(
          flex: 5,
          child: Align(alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(title, maxLines: 1,
                style: Theme.of(context).textTheme.bodyMedium))),
        ),
        Expanded(
          flex: 6,
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Flexible(child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(value.isEmpty ? 'Tap to enter' : value,
                  maxLines: 1, softWrap: false,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.bodyMedium),
              ),
            )),
            const SizedBox(width: 10),
            Icon(icon, size: 19),
          ]),
        ),
      ]),
    ),
  );

  Widget _detailsPanel() => AppSurface(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: Alignment.centerLeft, child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(widget.hostName,
          maxLines: 1, style: Theme.of(context).textTheme.titleLarge))),
      const Spacer(),
      if (widget.initialIp.isEmpty) ...[
        _field(PairingField.address, 'IP address', address, Icons.edit_outlined),
        const Spacer(),
      ],
      // A pairing PIN is not a password. Show the entered digits for review.
      _field(PairingField.pin, 'PIN', pin, Icons.dialpad),
      const Spacer(),
      _field(PairingField.displayName, 'Display name',
        displayName, Icons.edit_outlined),
      const Spacer(),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        TextButton(key: const Key('pairing-cancel'),
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel')),
        const SizedBox(width: 8),
        FilledButton(key: const Key('pairing-connect'),
          onPressed: valid ? () => Navigator.pop(context,
            PairingDetails(ip: address, pin: pin,
              displayName: displayName.trim())) : null,
          child: const Text('Connect')),
      ]),
    ]),
  );

  Widget _keyboardPanel() => InAppKeyboardPanel(
    title: switch (editing!) {
      PairingField.address => 'IP address',
      PairingField.pin => '',
      PairingField.displayName => '',
    },
    value: activeValue,
    type: switch (editing!) {
      PairingField.address => InAppKeyboardType.address,
      PairingField.pin => InAppKeyboardType.numbers,
      PairingField.displayName => InAppKeyboardType.letters,
    },
    maxLength: switch (editing!) {
      PairingField.address => 15,
      PairingField.pin => widget.pinLength,
      PairingField.displayName => widget.displayNameMaxLength,
    },
    showActions: false,
    onChanged: (value) {
      _update(value);
      if (editing == PairingField.pin &&
          value.length == widget.pinLength) {
        setState(() => editing = null);
      }
    },
    onCancel: () => setState(() => editing = null),
    onEnter: () => setState(() => editing = null),
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: size.width * widget.horizontalInsetFactor,
        vertical: size.height * widget.verticalInsetFactor),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: LayoutBuilder(builder: (context, limits) {
        final hasKeyboard = editing != null;
        final isLetters = editing == PairingField.displayName;
        final panelHeight = limits.maxHeight * widget.panelHeightFactor;
        final usableWidth = limits.maxWidth;
        final gap = hasKeyboard ? usableWidth * widget.panelGapFactor : 0.0;

        // Preserve a readable, stable details card. The keyboard width is
        // derived independently from the number of keys in its widest row.
        // QWERTY may use far more width than a 3-column numeric pad.
        final desiredDetailsWidth = usableWidth * widget.compactWidthFactor;
        final desiredKeyboardWidth = !hasKeyboard ? 0.0 : isLetters
            ? panelHeight * 1.65
            : panelHeight * .78;
        final detailsWidth = desiredDetailsWidth.clamp(
          0.0, usableWidth - (hasKeyboard ? gap : 0.0)).toDouble();
        final keyboardWidth = hasKeyboard
            ? desiredKeyboardWidth.clamp(0.0,
                (usableWidth - detailsWidth - gap).clamp(0.0, usableWidth)).toDouble()
            : 0.0;
        final totalWidth = detailsWidth + gap + keyboardWidth;

        return Center(child: SingleChildScrollView(
          child: SizedBox(width: totalWidth,
            child: Row(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(width: detailsWidth, height: panelHeight,
                  child: _detailsPanel()),
                if (hasKeyboard) ...[
                  SizedBox(width: gap),
                  SizedBox(width: keyboardWidth, height: panelHeight,
                    child: _keyboardPanel()),
                ],
              ],
            ),
          ),
        ));
      }),
    );
  }
}

Future<PairingDetails?> showDevicePairingDialog(BuildContext context, {
    required String hostName, required String initialIp,
    required String initialDisplayName}) =>
  showDialog<PairingDetails>(context: context, builder: (_) =>
    DevicePairingDialog(hostName: hostName, initialIp: initialIp,
      initialDisplayName: initialDisplayName));
