import 'package:flutter/material.dart';

import '../../services/auth.dart';
import '../theme.dart';

class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.onUnlocked});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String pin = '';
  String? err;
  int fails = 0;

  @override
  void initState() {
    super.initState();
    if (Auth.biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
    }
  }

  Future<void> _bio() async {
    if (await Auth.biometric()) widget.onUnlocked();
  }

  void _key(String k) {
    setState(() {
      err = null;
      if (k == '⌫') {
        if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
      } else if (pin.length < 8) {
        pin += k;
      }
    });
  }

  void _submit() {
    if (Auth.checkPin(pin)) {
      widget.onUnlocked();
    } else {
      setState(() {
        fails++;
        err = 'Hatalı PIN${fails >= 3 ? ' ($fails deneme)' : ''}';
        pin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBlack,
      body: SafeArea(
        child: Column(children: [
          const Spacer(),
          Image.asset('assets/images/logo.png', width: 90, height: 90),
          const SizedBox(height: 12),
          const Text('YILDIRIM HAFRİYAT PRO', style: TextStyle(color: kYellow, fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < (pin.length < 4 ? 4 : pin.length); i++)
              Container(
                margin: const EdgeInsets.all(6),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < pin.length ? kYellow : Colors.transparent,
                  border: Border.all(color: kYellow, width: 2),
                ),
              ),
          ]),
          SizedBox(height: 28, child: err == null ? null : Center(child: Text(err!, style: const TextStyle(color: Colors.redAccent)))),
          const SizedBox(height: 8),
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['bio', '0', '⌫'],
          ])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final k in row)
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: SizedBox(
                    width: 78,
                    height: 66,
                    child: k == 'bio'
                        ? (Auth.biometricEnabled ? IconButton(onPressed: _bio, icon: const Icon(Icons.fingerprint, color: kYellow, size: 36)) : const SizedBox())
                        : FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: kAnthracite, foregroundColor: Colors.white),
                            onPressed: () => _key(k),
                            child: Text(k, style: const TextStyle(fontSize: 26)),
                          ),
                  ),
                ),
            ]),
          const SizedBox(height: 14),
          SizedBox(
            width: 250,
            child: FilledButton(onPressed: pin.length >= 4 ? _submit : null, child: const Text('AÇ')),
          ),
          const Spacer(),
        ]),
      ),
    );
  }
}
