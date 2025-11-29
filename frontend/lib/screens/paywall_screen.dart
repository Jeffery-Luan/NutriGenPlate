import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';    // for CupertinoIcons.creditcard
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'main_screen.dart';

/// Enum for subscription plan types
enum Plan { monthly, annual }

/// Step 1 - Subscription Plan Selection Screen
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallPlanState();
}

class _PaywallPlanState extends State<PaywallScreen> {
  Plan _selected = Plan.monthly;

  /// A single plan tile
  Widget _planTile(Plan plan, String title, String price, {String? sub}) {
    final selected = _selected == plan;
    return InkWell(
      onTap: () => setState(() => _selected = plan),
      child: Container(
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? Colors.green : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? Colors.green : Colors.grey,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style:
                          const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  if (sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub,
                          style:
                              const TextStyle(fontSize: 12, color: Colors.black45)),
                    ),
                ],
              ),
            ),
            Text(price,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        title: const Text('Unlock all features', style: TextStyle(color: Colors.black)),
        actions: [
          TextButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Restore purchases not implemented yet')),
              );
            },
            child: const Text('Restore',
                style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Trial badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                color: const Color(0xFFE5F6EA), borderRadius: BorderRadius.circular(8)),
            child: const Text('7-day free trial',
                style: TextStyle(color: Color(0xFF1E8E3E), fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 14),

          // Benefits
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration:
                BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("You'll get:",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text(
                  '• AI nutrition advice (daily / weekly)\n'
                  '• Trend & goals tracking\n'
                  '• Health data integration\n'
                  '• Genetic data analysis',
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          const Text('Choose a plan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),

          _planTile(Plan.monthly, 'Monthly', r'$ 4.99 / month', sub: 'Cancel anytime'),
          _planTile(Plan.annual, 'Annual', r'$ 49.99 / year', sub: r'~ $ 4.17 / month'),
          const SizedBox(height: 12),

          // Trial info
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE5F6EA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Free for 7 days, then auto-renews to your selected plan. '
              'Cancel anytime during the trial to avoid charges.',
              style: TextStyle(color: Color(0xFF1E8E3E)),
            ),
          ),
          const SizedBox(height: 20),

          // Next
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => PaywallPaymentScreen(selected: _selected)),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Next',
                  style: TextStyle(fontSize: 17, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 28),

          const Text(
            'By continuing you agree to the Terms and Privacy Policy. '
            'Prices may vary by region and include taxes.\n\n'
            '• Cancel at least 24 hours before trial ends to avoid being charged.\n'
            '• Manage subscriptions in Settings > Subscriptions.\n'
            '• Supports Apple/Google in-app purchases and restore.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black45, fontSize: 12, height: 1.45),
          ),
        ]),
      ),
    );
  }
}

/// Step 2 - Payment Screen (Start Free Trial)
class PaywallPaymentScreen extends StatefulWidget {
  final Plan selected;
  const PaywallPaymentScreen({super.key, required this.selected});

  @override
  State<PaywallPaymentScreen> createState() => _PaywallPaymentScreenState();
}

class _PaywallPaymentScreenState extends State<PaywallPaymentScreen> {
  bool _busy = false;

  // Credit card form controllers
  final _nameCtrl = TextEditingController();
  final _numCtrl = TextEditingController();
  final _expCtrl = TextEditingController();
  final _cvcCtrl = TextEditingController();

  bool _isCardValid() =>
      _nameCtrl.text.trim().isNotEmpty &&
      _numCtrl.text.trim().isNotEmpty &&
      _expCtrl.text.trim().isNotEmpty &&
      _cvcCtrl.text.trim().isNotEmpty;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _numCtrl.dispose();
    _expCtrl.dispose();
    _cvcCtrl.dispose();
    super.dispose();
  }

  /// Start trial & save to Firestore
  Future<void> _startFreeTrial() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _busy = true);
    try {
      final ref = FirebaseFirestore.instance.collection('users').doc(uid);
      final snap = await ref.get();
      final data = snap.data();
      final hasTrial = data != null && data['trialStartedAt'] != null;

      if (!hasTrial) {
        await ref.set({
          'trialStartedAt': FieldValue.serverTimestamp(),
          'plan': widget.selected == Plan.monthly ? 'monthly' : 'annual',
          'subscriptionStatus': 'trial',
        }, SetOptions(merge: true));
      }

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainScreen()),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to start trial. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Apple Pay style button (UI only)
  Widget _applePayButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        icon: const Icon(CupertinoIcons.creditcard, color: Colors.white, size: 22),
        label: const Text('Pay with Apple Pay',
            style: TextStyle(fontSize: 17, color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () {
          // UI demo only
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Apple Pay UI demo only (not connected)')),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = 'Start 7-day Free Trial';
    final price =
        widget.selected == Plan.monthly ? r'$ 4.99 / month' : r'$ 49.99 / year';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F5F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0.5,
        title: Text(title, style: const TextStyle(color: Colors.black)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Trial badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
                color: const Color(0xFFE5F6EA), borderRadius: BorderRadius.circular(8)),
            child: const Text('7-day free trial',
                style: TextStyle(color: Color(0xFF1E8E3E), fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 14),

          // Benefits
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration:
                BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("You'll get:",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                SizedBox(height: 8),
                Text(
                  '• AI nutrition advice (daily/weekly)\n'
                  '• Trend & goals tracking\n'
                  '• Health data integration\n'
                  '• Genetic data analysis',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Payment method (visual only)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration:
                BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Select Payment Method',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.radio_button_checked, color: Colors.green),
                  const SizedBox(width: 8),
                  const Text('Credit Card',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(6)),
                    child: const Text('Visa / Master',
                        style: TextStyle(fontSize: 12, color: Colors.black54)),
                  ),
                ]),
                const SizedBox(height: 10),
                _textField(controller: _nameCtrl, hint: 'Name on card'),
                const SizedBox(height: 10),
                _textField(
                    controller: _numCtrl,
                    hint: 'Card number',
                    keyboard: TextInputType.number),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: _textField(
                          controller: _expCtrl,
                          hint: 'Expiration date (MM/YY)',
                          keyboard: TextInputType.number)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _textField(
                          controller: _cvcCtrl,
                          hint: 'Security code',
                          keyboard: TextInputType.number)),
                ]),
                const SizedBox(height: 12),
                // Secondary action for card path
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _isCardValid()
                        ? () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Card info captured (UI demo).')),
                            );
                          }
                        : null,
                    child: const Text('Continue with card'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // OR separator
          Row(children: const [
            Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('OR', style: TextStyle(color: Colors.black54)),
            ),
            Expanded(child: Divider()),
          ]),
          const SizedBox(height: 12),

          // Apple Pay style button (UI only)
          _applePayButton(),
          const SizedBox(height: 14),

          // Trial reminder
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE5F6EA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Free for 7 days, then auto-renews to your selected plan ($price). '
              'Cancel anytime during the trial to avoid charges.',
              style: const TextStyle(color: Color(0xFF1E8E3E)),
            ),
          ),
          const SizedBox(height: 20),

          // Main CTA
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _busy ? null : _startFreeTrial,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: _busy
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Start 7-day free trial',
                      style: TextStyle(fontSize: 17, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 12),

          const Text(
            'By continuing you agree to the Terms and Privacy Policy. '
            'Prices may vary by region and include taxes.\n\n'
            '• Cancel at least 24 hours before trial ends to avoid being charged.\n'
            '• Manage subscriptions in Settings > Subscriptions.\n'
            '• Supports Apple/Google in-app purchases and restore.',
            style: TextStyle(color: Colors.black45, fontSize: 12, height: 1.45),
          ),

          if (kDebugMode) ...[
            const SizedBox(height: 24),
            TextButton(
              onPressed: () async {
                final uid = FirebaseAuth.instance.currentUser?.uid;
                if (uid == null) return;
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .set({'trialStartedAt': FieldValue.delete()},
                        SetOptions(merge: true));
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Trial reset for this user (debug only).')),
                  );
                }
              },
              child: const Text('[DEBUG] Reset trial for this user'),
            ),
          ],
        ]),
      ),
    );
  }

  /// Reusable TextField
  static Widget _textField({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFF2F3F5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }
}
