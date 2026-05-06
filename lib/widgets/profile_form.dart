import 'package:flutter/material.dart';

class ProfileFormData {
  final int age;
  final String gender;
  final double heightCm;
  final double weightKg;
  final String goal;
  final String activityLevel;

  const ProfileFormData({
    required this.age,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.activityLevel,
  });
}

class ProfileForm extends StatefulWidget {
  final ProfileFormData? initialData;
  final String submitLabel;
  final bool isSaving;
  final Future<void> Function(ProfileFormData data) onSubmit;

  const ProfileForm({
    super.key,
    this.initialData,
    required this.submitLabel,
    required this.isSaving,
    required this.onSubmit,
  });

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  static const Map<String, String> _genderOptions = {
    'male': '男',
    'female': '女',
    'other': '其他',
  };

  static const Map<String, String> _goalOptions = {
    'fat_loss': '減脂',
    'muscle_gain': '增肌',
    'maintain': '維持體重',
  };

  static const Map<String, String> _activityOptions = {
    'sedentary': '久坐',
    'light': '輕量活動',
    'moderate': '中度活動',
    'active': '高度活動',
  };

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ageController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;

  late String _gender;
  late String _goal;
  late String _activityLevel;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialData;

    _ageController = TextEditingController(
      text: initial == null ? '' : initial.age.toString(),
    );
    _heightController = TextEditingController(
      text: initial == null ? '' : _formatNumber(initial.heightCm),
    );
    _weightController = TextEditingController(
      text: initial == null ? '' : _formatNumber(initial.weightKg),
    );

    final initialGender = initial?.gender;
    final initialGoal = initial?.goal;
    final initialActivity = initial?.activityLevel;

    _gender = _genderOptions.containsKey(initialGender)
      ? initialGender!
      : _genderOptions.keys.first;
    _goal = _goalOptions.containsKey(initialGoal)
      ? initialGoal!
      : _goalOptions.keys.first;
    _activityLevel = _activityOptions.containsKey(initialActivity)
      ? initialActivity!
      : _activityOptions.keys.first;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  String _formatNumber(num value) {
    final text = value.toString();
    if (text.endsWith('.0')) {
      return text.substring(0, text.length - 2);
    }
    return text;
  }

  String? _validateAge(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return '請輸入年齡';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return '請輸入整數';
    }
    if (parsed < 5 || parsed > 120) {
      return '請輸入合理年齡';
    }
    return null;
  }

  String? _validateHeight(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return '請輸入身高';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      return '請輸入數字';
    }
    if (parsed < 80 || parsed > 250) {
      return '請輸入合理身高';
    }
    return null;
  }

  String? _validateWeight(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return '請輸入體重';
    }
    final parsed = double.tryParse(trimmed);
    if (parsed == null) {
      return '請輸入數字';
    }
    if (parsed < 20 || parsed > 300) {
      return '請輸入合理體重';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final data = ProfileFormData(
      age: int.parse(_ageController.text.trim()),
      gender: _gender,
      heightCm: double.parse(_heightController.text.trim()),
      weightKg: double.parse(_weightController.text.trim()),
      goal: _goal,
      activityLevel: _activityLevel,
    );

    await widget.onSubmit(data);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: '年齡',
              border: OutlineInputBorder(),
            ),
            validator: _validateAge,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _gender,
            items: _genderOptions.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _gender = value;
              });
            },
            decoration: const InputDecoration(
              labelText: '性別',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _heightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: '身高 (cm)',
              border: OutlineInputBorder(),
            ),
            validator: _validateHeight,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: '體重 (kg)',
              border: OutlineInputBorder(),
            ),
            validator: _validateWeight,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _goal,
            items: _goalOptions.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _goal = value;
              });
            },
            decoration: const InputDecoration(
              labelText: '飲食目標',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _activityLevel,
            items: _activityOptions.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _activityLevel = value;
              });
            },
            decoration: const InputDecoration(
              labelText: '活動量',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: widget.isSaving ? null : _submit,
              icon: widget.isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(widget.isSaving ? '儲存中...' : widget.submitLabel),
            ),
          ),
        ],
      ),
    );
  }
}
