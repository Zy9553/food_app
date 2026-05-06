import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../repository/user_profile_repository.dart';
import '../widgets/profile_form.dart';

class ProfileSetupPage extends StatefulWidget {
  final VoidCallback? onSaved;

  const ProfileSetupPage({super.key, this.onSaved});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final UserProfileRepository _repository = UserProfileRepository();
  bool _saving = false;

  Future<void> _saveProfile(ProfileFormData data) async {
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
      await _repository.createProfile(profile);
      widget.onSaved?.call();
      if (!mounted) return;
      _showMessage('已建立基本資料');
    } catch (error) {
      if (!mounted) return;
      _showMessage('儲存失敗，請稍後再試');
    } finally {
      if (!mounted) return;
      setState(() {
        _saving = false;
      });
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
    return Scaffold(
      appBar: AppBar(title: const Text('使用者基本資料設定')),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ProfileForm(
                  submitLabel: '儲存設定',
                  isSaving: _saving,
                  onSubmit: _saveProfile,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '完成基本資料後即可開始紀錄飲食。',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
