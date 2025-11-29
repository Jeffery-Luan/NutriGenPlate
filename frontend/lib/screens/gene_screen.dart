import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:food_science_app/screens/edit_profile_screen.dart'; 
import 'package:food_science_app/screens/paywall_screen.dart'; 

class GeneScreen extends StatelessWidget {
  const GeneScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff6f7f9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xfff6f7f9),
        automaticallyImplyLeading: false,
        title: null,
        centerTitle: false,
        actions: [
          _roundIconButton(icon: Icons.workspace_premium_outlined,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PaywallScreen()),
            );
          },
          ),
          const SizedBox(width: 8),
          _roundIconButton(icon: Icons.settings_outlined, onTap: () {}),
          const SizedBox(width: 8),
          _roundIconButton(icon: Icons.ios_share, onTap: () {}),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: const [
          _ProfileLoaderCard(),
          SizedBox(height: 20),
          _UploadCard(),
          SizedBox(height: 20),
          _NoticeCard(),
          SizedBox(height: 24),
          _CancerRiskCard(),
          SizedBox(height: 20),
          _ExpandableList(),
          SizedBox(height: 24),
          _BottomPrimaryButton(text: 'Edit Genetic Risk'),
        ],
      ),
    );
  }

  static Widget _roundIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.06),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: Colors.black87),
        ),
      ),
    );
  }
}

// =============== Profile：Firestore first, fallback Auth ===============
class _ProfileLoaderCard extends StatelessWidget {
  const _ProfileLoaderCard();

  Future<Map<String, String>> _readProfile(User user) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = doc.data() ?? {};
      final name = (data['displayName'] ?? data['username'] ?? data['name'])
          ?.toString()
          .trim();
      final email = (data['email'])?.toString().trim();
      return {
        'name': (name != null && name.isNotEmpty)
            ? name
            : (user.displayName ?? 'User'),
        'email': (email != null && email.isNotEmpty)
            ? email
            : (user.email ?? 'unknown@example.com'),
      };
    } catch (_) {
      return {
        'name': user.displayName ?? 'User',
        'email': user.email ?? 'unknown@example.com',
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, authSnap) {
        final user = authSnap.data;
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const _CardShell(child: _ProfileSkeleton());
        }
        if (user == null) {
          return const _CardShell(child: _ProfileEmpty());
        }
        return FutureBuilder<Map<String, String>>(
          future: _readProfile(user),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const _CardShell(child: _ProfileSkeleton());
            }
            final name = snap.data?['name'] ?? 'User';
            final email = snap.data?['email'] ?? 'unknown@example.com';

            return _CardShell(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _avatar(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Genetic Profile',
                          style: TextStyle(
                            fontSize: 22, 
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const _EditButton(),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static Widget _avatar() => Container(
        width: 72,
        height: 72,
        decoration: const BoxDecoration(
          color: Color(0xffe9edf2),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.person, size: 40, color: Colors.black54),
      );
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(
            color: Color(0xffe9edf2),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 22, width: 160, color: const Color(0xffe9edf2)),
              const SizedBox(height: 8),
              Container(height: 16, width: 110, color: const Color(0xffe9edf2)),
              const SizedBox(height: 6),
              Container(height: 16, width: 180, color: const Color(0xffe9edf2)),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileEmpty extends StatelessWidget {
  const _ProfileEmpty();
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(
            color: Color(0xffe9edf2),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'Not signed in',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(onPressed: () {}, child: const Text('Sign in')),
      ],
    );
  }
}

// ======================= Generic card appearance =======================
class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, this.color = Colors.white});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            spreadRadius: -2,
            offset: Offset(0, 4),
            color: Color(0x1A000000),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ======================= Upload Card =======================
class _UploadCard extends StatelessWidget {
  const _UploadCard();

  @override
  Widget build(BuildContext context) {
    const iconGap = 10.0;
    const iconSize = 28.0;
    const leftPaddingUnderIcon = iconSize + iconGap;

    return _CardShell(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.view_list_rounded, size: 28, color: Colors.black87),
              SizedBox(width: iconGap),
              Text(
                'Genetic Data Upload',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Padding(
            padding: EdgeInsets.only(left: leftPaddingUnderIcon),
            child: Text(
              'Upload your genetic test results for personalized nutrition.\n'
              'Supported formats: .txt, .csv, .vcf, .bam, .cram',
              style: TextStyle(
                fontSize: 14,
                color: Colors.black54,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 260),
              child: _PrimaryButton(
                text: 'Upload Genetic Data',
                onPressed: _noop,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _noop() {
  /* TODO: file picker + upload */
}

// ======================= Notice Card =======================
class _NoticeCard extends StatelessWidget {
  const _NoticeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xfffff5d9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xfff2d27a)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.warning_amber_rounded,
              size: 22,
              color: Colors.black87,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Important Notice',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 6),
                Text(
                  'This information helps provide personalized nutrition recommendations. '
                  'Consult healthcare professionals for medical decisions.',
                  style: TextStyle(fontSize: 14, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =================== Cancer Risk Factors ===================
class _CancerRiskCard extends StatefulWidget {
  const _CancerRiskCard();
  @override
  State<_CancerRiskCard> createState() => _CancerRiskCardState();
}

class _CancerRiskCardState extends State<_CancerRiskCard> {
  final Map<String, double> _values = {
    'Breast': 15,
    'Colorectal': 20,
    'Lung': 10,
    'Prostate': 25,
  };

  @override
  Widget build(BuildContext context) {
    final entries = _values.entries.toList();
    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.biotech_rounded, size: 26, color: Colors.black87),
              SizedBox(width: 8),
              Text(
                'Cancer Risk Factors',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              Spacer(),
            ],
          ),
          const SizedBox(height: 8),
          ...List.generate(entries.length, (i) {
            final e = entries[i];
            return Column(
              children: [
                _RiskRow(
                  label: e.key,
                  value: e.value,
                  onChanged: (v) => setState(() => _values[e.key] = v),
                ),
                if (i != entries.length - 1)
                  const Padding(
                    padding: EdgeInsets.only(top: 8, bottom: 4),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0x11000000),
                    ),
                  ),
              ],
            );
          }),
          Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
              child: _EditButton(), // TODO: Editing page
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskRow extends StatelessWidget {
  const _RiskRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${value.toInt()}%',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 12,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xff5fd17b),
                      Color(0xfff6d65b),
                      Color(0xfff39b4a),
                      Color(0xffef5350),
                    ],
                  ),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 12,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                  overlayShape: SliderComponentShape.noOverlay,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 12,
                  ),
                  inactiveTickMarkColor: Colors.transparent,
                  activeTickMarkColor: Colors.transparent,
                ),
                child: Slider(
                  value: value,
                  min: 0,
                  max: 100,
                  divisions: 100,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('Low', style: TextStyle(fontSize: 12.5, color: Colors.black54)),
              Text('High', style: TextStyle(fontSize: 12.5, color: Colors.black54)),
            ],
          ),
        ],
      ),
    );
  }
}

// =================== Expandable list (allergies/medications/restrictions) ===================
class _ExpandableList extends StatelessWidget {
  const _ExpandableList();

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      child: Column(
        children: const [
          _OneTile(
            title: 'Allergies',
            icon: Icons.healing_outlined,
            children: ['Peanuts', 'Shellfish', 'Lactose'],
          ),
          Divider(height: 1),
          _OneTile(
            title: 'Current Medications',
            icon: Icons.medication_liquid_outlined,
            children: ['Metformin', 'Atorvastatin'],
          ),
          Divider(height: 1),
          _OneTile(
            title: 'Dietary Restrictions',
            icon: Icons.restaurant_rounded,
            children: ['Vegetarian', 'Low sodium'],
          ),
        ],
      ),
    );
  }
}

class _OneTile extends StatefulWidget {
  const _OneTile({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<String> children;

  @override
  State<_OneTile> createState() => _OneTileState();
}

class _OneTileState extends State<_OneTile> {
  bool _open = false;
  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      initiallyExpanded: false,
      tilePadding: const EdgeInsets.symmetric(horizontal: 0),
      childrenPadding: const EdgeInsets.only(left: 40, right: 8, bottom: 12),
      onExpansionChanged: (v) => setState(() => _open = v),
      leading: Icon(widget.icon, color: Colors.black87),
      title: Text(
        widget.title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      trailing: Icon(_open ? Icons.expand_less : Icons.expand_more),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: widget.children
              .map<Widget>(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 16,
                        color: Color(0xff18a558),
                      ),
                      const SizedBox(width: 8),
                      Text(e, style: const TextStyle(fontSize: 14.5)),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

// =================== Main button at the bottom (same as Upload) ===================
class _BottomPrimaryButton extends StatelessWidget {
  const _BottomPrimaryButton({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 260),
        child: _PrimaryButton(text: text, onPressed: _noop),
      ),
    );
  }
}

// Unified green home button
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.text, required this.onPressed});
  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xff1fb45b),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 3,
      ),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
    );
  }
}

// Edit widget
class _EditButton extends StatelessWidget {
  const _EditButton();
  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const EditProfileScreen(),
          ),
        );
      },
      child: const Text(
        'Edit',
        style: TextStyle(color: Color(0xff18a558), fontWeight: FontWeight.w700),
      ),
    );
  }
}
