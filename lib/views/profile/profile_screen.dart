import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/location_provider.dart';
import '../../models/location_model.dart';
import '../../config/theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _queueAlerts = true;
  bool _favUpdates = true;
  bool _weeklyDigest = false;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _syncedControllers = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.userModel;
    if (!_syncedControllers && user != null) {
      _nameController.text = user.name;
      _phoneController.text = user.phone;
      _queueAlerts = user.notificationEnabled;
      _syncedControllers = true;
    }
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _queueAlerts = prefs.getBool('cp_notif_queue_alerts') ?? _queueAlerts;
        _favUpdates = prefs.getBool('cp_notif_fav_updates') ?? true;
        _weeklyDigest = prefs.getBool('cp_notif_weekly_digest') ?? false;
      });
    } catch (_) {}
  }

  Future<void> _savePref(String key, bool val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, val);
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (_isSaving) return;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isAuthenticated) return;

    setState(() => _isSaving = true);
    final ok = await authProvider.updateProfile(
      name: _nameController.text.trim().isEmpty
          ? (authProvider.userModel?.name ?? 'User')
          : _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      notificationEnabled: _queueAlerts,
    );
    if (!mounted) return;

    setState(() {
      _isSaving = false;
      _isEditing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Profile updated successfully!'
            : 'Unable to save profile right now.'),
        backgroundColor: ok ? AppTheme.crowdLow : AppTheme.crowdHigh,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final favoritesProvider = Provider.of<FavoritesProvider>(context);
    final locationProvider = Provider.of<LocationProvider>(context);

    final user = authProvider.userModel;
    final firebaseUser = authProvider.firebaseUser;

    if (!authProvider.isAuthenticated) {
      return Scaffold(
        backgroundColor: AppTheme.bgDark,
        appBar: AppBar(title: const Text('My Profile')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_circle_outlined,
                      size: 64,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sign In to Your Profile',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Manage your account, view submitted crowd reports, and sync notification preferences.',
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => context.push('/auth/login'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Sign In / Create Account',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final displayName = (user?.name.isNotEmpty == true)
        ? user!.name
        : (firebaseUser?.displayName?.isNotEmpty == true
            ? firebaseUser!.displayName!
            : 'CrowdPulse User');
    final displayEmail = user?.email ?? firebaseUser?.email ?? '';

    // Collect user-submitted reports across catalog venues
    final myReports = <({String venueId, String venueName, String crowd, int wait, DateTime ts})>[];
    for (final venue in locationProvider.allVenues) {
      for (final rep in venue.reports) {
        final matchName = rep.userName.toLowerCase() == displayName.toLowerCase();
        final matchId = rep.userId == firebaseUser?.uid;
        if (matchName || matchId) {
          myReports.add((
            venueId: venue.id,
            venueName: venue.name,
            crowd: rep.crowdLevel.label,
            wait: rep.waitingTime,
            ts: rep.timestamp,
          ));
        }
      }
    }

    final favCount = favoritesProvider.favoriteLocationIds.length;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppTheme.primaryBlue),
                ),
              ),
            )
          else
            IconButton(
              tooltip: _isEditing ? 'Save Profile' : 'Edit Profile',
              icon: Icon(_isEditing ? Icons.check_rounded : Icons.edit_outlined),
              onPressed: () {
                if (_isEditing) {
                  _saveProfile();
                } else {
                  setState(() => _isEditing = true);
                }
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Avatar + Badges + Stats Card matching Web Profile Layout
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: AppTheme.primaryBlue.withAlpha(45),
                    child: Text(
                      displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayEmail,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      const _ProfileBadge(
                        label: 'Verified',
                        icon: Icons.verified_rounded,
                        color: AppTheme.primaryBlue,
                      ),
                      if (myReports.length >= 5)
                        const _ProfileBadge(
                          label: 'Reporter',
                          icon: Icons.campaign_rounded,
                          color: AppTheme.crowdLow,
                        ),
                      if (myReports.length >= 20)
                        const _ProfileBadge(
                          label: 'Power User',
                          icon: Icons.bolt_rounded,
                          color: AppTheme.aiAccent,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _ProfileStatTile(
                          value: '${myReports.length}',
                          label: 'Reports',
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 34,
                        color: AppTheme.cardBorder,
                      ),
                      Expanded(
                        child: _ProfileStatTile(
                          value: '$favCount',
                          label: 'Favorites',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Edit Profile Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Edit Profile',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nameController,
                    enabled: _isEditing,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    enabled: _isEditing,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSaving
                          ? null
                          : () {
                              if (_isEditing) {
                                _saveProfile();
                              } else {
                                setState(() => _isEditing = true);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        _isEditing ? 'Save Changes' : 'Edit Profile Details',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Notification Preferences Card matching Web Toggles
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
                    child: Text(
                      'Notification Preferences',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SwitchListTile(
                    value: _queueAlerts,
                    activeThumbColor: AppTheme.primaryBlue,
                    title: const Text('Queue Drop Alerts',
                        style: TextStyle(fontSize: 14)),
                    subtitle: const Text(
                      'Notify when saved venue queues decrease',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    onChanged: (val) {
                      setState(() => _queueAlerts = val);
                      _savePref('cp_notif_queue_alerts', val);
                      authProvider.updateProfile(
                        name: displayName,
                        phone: _phoneController.text.trim(),
                        notificationEnabled: val,
                      );
                    },
                  ),
                  const Divider(height: 1, color: AppTheme.cardBorder),
                  SwitchListTile(
                    value: _favUpdates,
                    activeThumbColor: AppTheme.primaryBlue,
                    title: const Text('Favorite Venue Updates',
                        style: TextStyle(fontSize: 14)),
                    subtitle: const Text(
                      'Real-time crowd changes for saved places',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    onChanged: (val) {
                      setState(() => _favUpdates = val);
                      _savePref('cp_notif_fav_updates', val);
                    },
                  ),
                  const Divider(height: 1, color: AppTheme.cardBorder),
                  SwitchListTile(
                    value: _weeklyDigest,
                    activeThumbColor: AppTheme.primaryBlue,
                    title: const Text('Weekly Digest',
                        style: TextStyle(fontSize: 14)),
                    subtitle: const Text(
                      'Weekly summary of crowd trends in your area',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    onChanged: (val) {
                      setState(() => _weeklyDigest = val);
                      _savePref('cp_notif_weekly_digest', val);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // My Submitted Reports History Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Submitted Reports (${myReports.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (myReports.isEmpty)
                    const Text(
                      'No live crowd reports submitted under your name yet. Report a queue on any venue to build your contribution score.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
                    )
                  else
                    ...myReports.take(8).map((r) {
                      final c = AppTheme.getCrowdColor(r.crowd);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () => context.push('/location/${r.venueId}'),
                        leading: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(
                          r.venueName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '${r.crowd} Crowd • ~${r.wait}m wait • ${DateFormat.MMMd().add_jm().format(r.ts)}',
                          style: const TextStyle(
                              color: AppTheme.textMuted, fontSize: 11.5),
                        ),
                        trailing: const Icon(Icons.chevron_right,
                            color: AppTheme.textMuted, size: 18),
                      );
                    }),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Sign Out Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await authProvider.signOut();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Signed out.')),
                    );
                    context.go('/onboarding');
                  }
                },
                icon: const Icon(Icons.logout_rounded, color: AppTheme.crowdHigh),
                label: const Text(
                  'Sign Out',
                  style: TextStyle(
                    color: AppTheme.crowdHigh,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.crowdHigh),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _ProfileBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _ProfileBadge({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatTile extends StatelessWidget {
  final String value;
  final String label;

  const _ProfileStatTile({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.primaryBlue,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}
