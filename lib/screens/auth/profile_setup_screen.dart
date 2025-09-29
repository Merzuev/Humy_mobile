import 'dart:io';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:multi_select_flutter/multi_select_flutter.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/registration_service.dart';
import '../../services/api_client.dart';
import '../../services/storage_service.dart';
import '../../services/data_repository.dart';
import '../../core/utils.dart';
import '../home/home_screen.dart';

class ProfileSetupScreen extends StatefulWidget {
  final Map<String, dynamic> accountData; // из шага регистрации
  const ProfileSetupScreen({super.key, required this.accountData});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nicknameCtrl = TextEditingController();
  final _birthCtrl = TextEditingController(); // dd.MM.yyyy

  String? _country;
  String? _city;

  List<String> _allLanguages = [];
  List<String> _allInterests = [];
  List<String> _selectedLanguages = [];
  List<String> _selectedInterests = [];

  File? _avatar;
  bool _loadingLists = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadLists();
  }

  Future<void> _loadLists() async {
    try {
      final langs = await DataRepository.getLanguages();
      final ints = await DataRepository.getInterests();
      setState(() {
        _allLanguages = langs;
        _allInterests = ints;
        _loadingLists = false;
      });
    } catch (e) {
      setState(() => _loadingLists = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось загрузить списки: $e')),
      );
    }
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _birthCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (image != null) setState(() => _avatar = File(image.path));
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year - 12),
    );
    if (picked != null) {
      final dd = picked.day.toString().padLeft(2, '0');
      final mm = picked.month.toString().padLeft(2, '0');
      final yyyy = picked.year.toString();
      _birthCtrl.text = '$dd.$mm.$yyyy'; // показываем человеку dd.MM.yyyy
      setState(() {});
    }
  }

  Future<void> _onCountryChanged(String? value) async {
    setState(() {
      _country = value;
      _city = null;
    });
  }

  Future<List<String>> _fetchCountries(String filter) async {
    final all = await DataRepository.getCountries();
    if (filter.isEmpty) return all;
    return all.where((e) => e.toLowerCase().contains(filter.toLowerCase())).toList();
  }

  Future<List<String>> _fetchCities(String filter) async {
    if (_country == null) return [];
    final all = await DataRepository.getCities(_country!);
    if (filter.isEmpty) return all;
    return all.where((e) => e.toLowerCase().contains(filter.toLowerCase())).toList();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      final storage = StorageService();
      final api = ApiClient(storage: storage);
      final reg = RegistrationService(api);

      final profile = <String, dynamic>{
        'nickname': _nicknameCtrl.text.trim(),
        'birth_date': _birthCtrl.text.trim(), // здесь dd.MM.yyyy – сервис переведёт в ISO
        'country': _country,
        'city': _city,
        'languages': _selectedLanguages,   // сервис сконвертирует в коды
        'interests': _selectedInterests,   // сервис превратит в слаги
        'avatar': _avatar,
      };

      await reg.registerCombined(
        account: widget.accountData,
        profile: profile,
      );

      // авто-логин
      final authProvider = context.read<AuthProvider>();
      final login = (widget.accountData['email'] ?? widget.accountData['phone']) as String;
      final password = widget.accountData['password'] as String;
      final err = await authProvider.signIn(login: login, password: password);
      if (err != null) throw Exception(err);

      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(HomeScreen.routeName, (_) => false);
    } catch (e) {
      if (!mounted) return;
      // Печатаем ошибку сервера полностью (там будет, какие поля не прошли валидацию)
      final text = e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: SingleChildScrollView(child: Text(text)),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _validateNickname(String? v) {
    final t = v?.trim() ?? '';
    if (t.length < 2) return 'Минимум 2 символа';
    return null;
  }

  String? _validateBirth(String? v) {
    if (v == null || v.trim().isEmpty) return 'Укажите дату рождения';
    return null;
  }

  String? _validateCountry(String? v) {
    if (v == null || v.isEmpty) return 'Выберите страну';
    return null;
  }

  String? _validateCity(String? v) {
    if (v == null || v.isEmpty) return 'Выберите город';
    return null;
  }

  String? _validateLanguages() {
    if (_selectedLanguages.isEmpty) return 'Выберите хотя бы один язык';
    return null;
  }

  String? _validateInterests() {
    if (_selectedInterests.isEmpty) return 'Выберите хотя бы один интерес';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _avatar;

    return Scaffold(
      appBar: AppBar(title: const Text('Заполнение профиля')),
      body: _loadingLists
          ? const Center(child: CircularProgressIndicator())
          : Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundImage: avatar != null ? FileImage(avatar) : null,
                        child: avatar == null ? const Icon(Icons.person, size: 36) : null,
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: _pickAvatar,
                        icon: const Icon(Icons.photo),
                        label: const Text('Выбрать аватар'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _nicknameCtrl,
                    decoration: const InputDecoration(labelText: 'Никнейм'),
                    validator: _validateNickname,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _birthCtrl,
                    decoration: InputDecoration(
                      labelText: 'Дата рождения (дд.мм.гггг)',
                      suffixIcon: IconButton(
                        onPressed: _pickBirthDate,
                        icon: const Icon(Icons.calendar_month),
                      ),
                    ),
                    readOnly: true,
                    validator: _validateBirth,
                  ),
                  const SizedBox(height: 12),

                  DropdownSearch<String>(
                    asyncItems: (filter) => _fetchCountries(filter ?? ''),
                    selectedItem: _country,
                    popupProps: const PopupProps.menu(
                      showSearchBox: true,
                      searchFieldProps: TextFieldProps(
                        decoration: InputDecoration(hintText: 'Поиск страны'),
                      ),
                    ),
                    dropdownDecoratorProps: const DropDownDecoratorProps(
                      dropdownSearchDecoration: InputDecoration(labelText: 'Страна'),
                    ),
                    validator: _validateCountry,
                    onChanged: _onCountryChanged,
                  ),
                  const SizedBox(height: 12),

                  DropdownSearch<String>(
                    enabled: _country != null,
                    asyncItems: (filter) => _fetchCities(filter ?? ''),
                    selectedItem: _city,
                    popupProps: const PopupProps.menu(
                      showSearchBox: true,
                      searchFieldProps: TextFieldProps(
                        decoration: InputDecoration(hintText: 'Поиск города'),
                      ),
                    ),
                    dropdownDecoratorProps: const DropDownDecoratorProps(
                      dropdownSearchDecoration: InputDecoration(labelText: 'Город'),
                    ),
                    validator: _validateCity,
                    onChanged: (v) => setState(() => _city = v),
                  ),
                  const SizedBox(height: 16),

                  Text('Языки', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  MultiSelectDialogField<String>(
                    items: _allLanguages.map((e) => MultiSelectItem(e, e)).toList(),
                    initialValue: _selectedLanguages,
                    searchable: true,
                    title: const Text('Выберите языки'),
                    buttonText: const Text('Выбрать языки'),
                    confirmText: const Text('Готово'),
                    cancelText: const Text('Отмена'),
                    onConfirm: (values) => setState(() => _selectedLanguages = values),
                    validator: (_) => _validateLanguages(),
                    chipDisplay: MultiSelectChipDisplay(
                      onTap: (v) => setState(() => _selectedLanguages.remove(v)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Text('Интересы', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  MultiSelectDialogField<String>(
                    items: _allInterests.map((e) => MultiSelectItem(e, e)).toList(),
                    initialValue: _selectedInterests,
                    searchable: true,
                    title: const Text('Выберите интересы'),
                    buttonText: const Text('Выбрать интересы'),
                    confirmText: const Text('Готово'),
                    cancelText: const Text('Отмена'),
                    onConfirm: (values) => setState(() => _selectedInterests = values),
                    validator: (_) => _validateInterests(),
                    chipDisplay: MultiSelectChipDisplay(
                      onTap: (v) => setState(() => _selectedInterests.remove(v)),
                    ),
                  ),

                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check),
                      label: const Text('Завершить'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
