import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../repository/user_profile_repository.dart';
import '../widgets/profile_form.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final UserProfileRepository _repository = UserProfileRepository();
  bool _saving = false;
  int _reloadToken = 0;

  void _reload() {
    setState(() {
      _reloadToken++;
    });
  }

  Future<void> _handleSubmit(ProfileFormData data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('尚未登入，無法儲存');
      return;
    }

    setState(() {
      _saving = true;
    });

    final profile = UserProfile(
      uid: user.uid,
      displayName: user.displayName?.trim() ?? '',
      age: data.age,
      gender: data.gender,
      heightCm: data.heightCm,
      weightKg: data.weightKg,
      goal: data.goal,
      activityLevel: data.activityLevel,
    );

    try {
      final existing = await _repository.fetchProfile(user.uid);
      if (existing == null) {
        await _repository.createProfile(profile);
      } else {
        await _repository.updateProfile(profile);
      }
      if (!mounted) return;
      _showMessage('已儲存設定');
      _reload();
    } catch (_) {
      if (!mounted) return;
      _showMessage('儲存失敗，請稍後再試');
    } finally {
      if (!mounted) return;
      setState(() {
        _saving = false;
      });
    }
  }

  Future<void> _deleteProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('尚未登入，無法刪除');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除基本資料'),
        content: const Text('刪除後需要重新設定才能使用。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _repository.deleteProfile(user.uid);
      if (!mounted) return;
      _showMessage('已刪除資料');
      _reload();
    } catch (_) {
      if (!mounted) return;
      _showMessage('刪除失敗，請稍後再試');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Center(child: Text('請先登入以設定基本資料。'));
    }

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: FutureBuilder<UserProfile?>(
        key: ValueKey(_reloadToken),
        future: _repository.fetchProfile(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('載入失敗，請稍後再試。'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _reload,
                    child: const Text('重新載入'),
                  ),
                ],
              ),
            );
          }

          final profile = snapshot.data;
          final initial = profile == null
              ? null
              : ProfileFormData(
                  age: profile.age,
                  gender: profile.gender,
                  heightCm: profile.heightCm,
                  weightKg: profile.weightKg,
                  goal: profile.goal,
                  activityLevel: profile.activityLevel,
                );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '使用者基本資料',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      ProfileForm(
                        initialData: initial,
                        submitLabel: profile == null ? '建立基本資料' : '更新資料',
                        isSaving: _saving,
                        onSubmit: _handleSubmit,
                      ),
                    ],
                  ),
                ),
              ),
              if (profile != null) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: _deleteProfile,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('刪除基本資料'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
