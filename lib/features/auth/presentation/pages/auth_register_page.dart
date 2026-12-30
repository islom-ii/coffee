import 'package:foodpoint/core/widgets/depth_motion.dart';
import 'package:foodpoint/core/cafe_store.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/auth/user_session.dart';
import '../../../../core/localization/foodpoint_locale.dart';
import '../../../../core/widgets/glass_widgets.dart';
import '../../domain/kg_phone_validator.dart';

class AuthRegisterPage extends StatefulWidget {
  final VoidCallback? onRegistered;

  const AuthRegisterPage({super.key, this.onRegistered});

  @override
  State<AuthRegisterPage> createState() => _AuthRegisterPageState();
}

class _AuthRegisterPageState extends State<AuthRegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController(text: '+996');

  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    setState(() => _loading = true);

    final session = UserProfileSession(
      name: _nameController.text.trim(),
      phone: KgPhoneValidator.normalize(_phoneController.text),
    );
    currentUserSession.value = session;
    cafe.member['name'] = session.name;
    cafe.save();
    widget.onRegistered?.call();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: foodPointLanguage,
      builder: (context, language, _) {
        return Scaffold(
          appBar: AppBar(
            title: Text(switch (language) {
              AppLanguage.ru => 'Регистрация',
              AppLanguage.ky => 'Каттоо',
              AppLanguage.en => 'Sign up',
              AppLanguage.zh => '注册',
            }),
            actions: [
              PopupMenuButton<AppLanguage>(
                icon: const Icon(Icons.language),
                onSelected: (value) => foodPointLanguage.value = value,
                itemBuilder: (_) => AppLanguage.values
                    .map(
                      (item) => PopupMenuItem(
                        value: item,
                        child: Text(item.nativeName),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Center(
                  child: DepthEntrance(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Container(
                        margin: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface
                              .withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GlassPanel(
                              padding: const EdgeInsets.all(18),
                              child: const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'FoodPoint',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Локальный профиль · без проверки по SMS',
                                  ),
                                  Text(
                                    'Данные сохраняются на устройстве. Используйте тестовый номер.',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Name / Имя',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) =>
                                  value == null || value.trim().length < 2
                                  ? 'Enter a name'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              inputFormatters: KgPhoneValidator.formatters,
                              decoration: const InputDecoration(
                                labelText: 'Phone / Телефон',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                              validator: KgPhoneValidator.validate,
                            ),
                            const SizedBox(height: 14),
                            const SizedBox(height: 24),
                            GlassButton(
                              onPressed: _loading ? null : _submit,
                              icon: Icons.arrow_forward,
                              emphasized: true,
                              label: switch (language) {
                                AppLanguage.ru => 'Продолжить',
                                AppLanguage.ky => 'Улантуу',
                                AppLanguage.en => 'Continue',
                                AppLanguage.zh => '继续',
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
