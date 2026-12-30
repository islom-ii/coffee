part of 'shell.dart';

final _nickPattern = RegExp(r'^[a-zA-Z0-9._-]{3,32}$');
const _profiles = {
  'guest': ('Гость', Icons.restaurant_rounded),
  'kitchen': ('Кухня', Icons.soup_kitchen_outlined),
  'courier': ('Курьер', Icons.delivery_dining_rounded),
  'admin': ('Администратор', Icons.admin_panel_settings_outlined),
};

enum _Step { phone, sms, access }

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final phone = TextEditingController(text: '+996'),
      sms = TextEditingController(),
      nick = TextEditingController(),
      secret = TextEditingController(),
      confirm = TextEditingController();
  String role = 'guest', verification = '', error = '';
  bool get guest => role == 'guest';
  bool busy = false, first = false, verified = false;
  _Step step = _Step.phone;
  int seconds = 0;
  Timer? countdown;
  @override
  void dispose() {
    countdown?.cancel();
    for (final c in [phone, sms, nick, secret, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void fail(String message) => setState(() => error = message);
  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await work();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      sms.clear();
      fail(switch (e.code) {
        'invalid-verification-code' =>
          'Неверный код из SMS. Попробуйте ещё раз.',
        'invalid-verification-id' ||
        'session-expired' ||
        'code-expired' => 'Код истёк. Запросите новое SMS.',
        'invalid-phone-number' => 'Проверьте номер и код страны.',
        'too-many-requests' ||
        'quota-exceeded' => 'Лимит SMS исчерпан. Повторите позже.',
        'network-request-failed' => 'Проверьте интернет и повторите.',
        _ => 'Не удалось подтвердить вход. Проверьте настройки SMS в Firebase.',
      });
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      secret.clear();
      confirm.clear();
      fail(switch (e.code) {
        'permission-denied' =>
          step == _Step.sms
              ? 'Нет доступа к этому профилю. Проверьте номер и роль.'
              : guest
              ? 'Неверный PIN. Попробуйте ещё раз.'
              : 'Проверьте ник и пароль.',
        'resource-exhausted' =>
          'Слишком много попыток. Повторите через 15 минут.',
        'unauthenticated' => 'Время входа истекло. Подтвердите номер заново.',
        _ => 'Сервис входа недоступен. Повторите позже.',
      });
    } catch (e) {
      if (mounted) {
        fail(e is String ? e : 'Не удалось подключиться. Попробуйте ещё раз.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send() => run(() async {
    final number = phone.text.replaceAll(RegExp(r'[\s()-]'), '');
    if (!number.validPhone) {
      fail('Введите номер с кодом страны, например +996 700 123 456.');
      return;
    }
    final id = await api.requestSms(
      number,
      resend: step == _Step.sms ? api.resendToken : null,
    );
    if (!mounted) return;
    verification = id;
    sms.clear();
    step = _Step.sms;
    seconds = 60;
    countdown?.cancel();
    countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => seconds--);
      if (seconds == 0) timer.cancel();
    });
  });

  Future<void> checkSms() => run(() async {
    if (!verified) {
      if (sms.text.length != 6) {
        fail('Введите 6 цифр из SMS.');
        return;
      }
      await api.verify(verification, sms.text);
      if (!mounted) return;
      sms.clear();
      verified = true;
      countdown?.cancel();
    }
    first = await api.beginAccess(role);
    if (mounted) step = _Step.access;
  });

  Future<void> enter() => run(() async {
    if (!guest && !_nickPattern.hasMatch(nick.text.trim())) {
      fail('Введите ник из приглашения.');
      return;
    }
    if (guest ? secret.text.length != 6 : secret.text.trim().length < 12) {
      fail(
        guest
            ? 'PIN должен содержать 6 цифр.'
            : 'Пароль должен содержать минимум 12 символов.',
      );
      return;
    }
    if (first && secret.text != confirm.text) {
      fail(guest ? 'PIN-коды не совпадают.' : 'Пароли не совпадают.');
      return;
    }
    await api.finishAccess(role, nick.text.trim(), secret.text, first);
    if (!mounted) return;
    secret.clear();
    confirm.clear();
    Navigator.of(context).popUntil((r) => r.isFirst);
  });

  Future<void> reset() => run(() async {
    countdown?.cancel();
    if (verified) await api.discardProof();
    if (!mounted) return;
    for (final c in [sms, nick, secret, confirm]) {
      c.clear();
    }
    first = false;
    verified = false;
    step = _Step.phone;
  });

  Widget field(
    TextEditingController c,
    String label, {
    bool digits = false,
    bool hidden = false,
    bool isPhone = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        key: ValueKey(label),
        controller: c,
        enabled: !busy,
        autofillHints: c == sms ? const [AutofillHints.oneTimeCode] : null,
        autocorrect: false,
        enableSuggestions: false,
        obscureText: hidden,
        keyboardType: isPhone
            ? TextInputType.phone
            : digits
            ? TextInputType.number
            : TextInputType.text,
        inputFormatters: [
          if (digits) FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(
            digits
                ? 6
                : isPhone
                ? 24
                : 128,
          ),
        ],
        style: TextStyle(
          color: Colors.white,
          fontSize: 18,
          letterSpacing: digits ? 6 : 0,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(
            color: Color(0xffd9cec0),
            letterSpacing: 0,
            fontSize: 15,
          ),
          filled: true,
          fillColor: const Color(0xff24211f),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          prefixIcon: Icon(
            isPhone
                ? Icons.phone_outlined
                : hidden
                ? Icons.lock_outline
                : digits
                ? Icons.sms_outlined
                : Icons.person_outline,
            color: const Color(0xffffc97c),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xffffca81);
    final action = switch (step) {
      _Step.phone => 'Получить код',
      _Step.sms => verified ? 'Повторить проверку' : 'Подтвердить код',
      _Step.access => first ? 'Сохранить и войти' : 'Войти',
    };
    final title = switch (step) {
      _Step.phone => 'Вход в FoodPoint',
      _Step.sms => verified ? 'Номер подтверждён' : 'Код из SMS',
      _Step.access =>
        guest
            ? (first ? 'Придумайте PIN' : 'Введите PIN')
            : _profiles[role]!.$1,
    };
    return Scaffold(
      backgroundColor: const Color(0xff100d0c),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.8),
            radius: .9,
            colors: [Color(0xff4c2a10), Color(0xff100d0c)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(25),
                        child: Image.asset(
                          'assets/brand_icon.png',
                          width: 92,
                          height: 92,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    AnimatedSwitcher(
                      duration: Duration(
                        milliseconds: MediaQuery.disableAnimationsOf(context)
                            ? 0
                            : 250,
                      ),
                      child: Text(
                        title,
                        key: ValueKey(title),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (step == _Step.phone) ...[
                      LayoutBuilder(
                        builder: (_, bounds) {
                          final stack =
                              bounds.maxWidth < 310 ||
                              MediaQuery.textScalerOf(context).scale(14) > 17;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final entry in _profiles.entries)
                                SizedBox(
                                  width: stack
                                      ? bounds.maxWidth
                                      : (bounds.maxWidth - 8) / 2,
                                  child: Semantics(
                                    selected: role == entry.key,
                                    button: true,
                                    child: Material(
                                      animationDuration:
                                          MediaQuery.disableAnimationsOf(
                                            context,
                                          )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 220),
                                      color: role == entry.key
                                          ? accent
                                          : const Color(0xff2b241e),
                                      borderRadius: BorderRadius.circular(15),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(15),
                                        onTap: busy
                                            ? null
                                            : () => setState(() {
                                                role = entry.key;
                                                error = '';
                                              }),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 15,
                                            horizontal: 9,
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                entry.value.$2,
                                                size: 19,
                                                color: role == entry.key
                                                    ? Colors.black
                                                    : accent,
                                              ),
                                              const SizedBox(width: 7),
                                              Flexible(
                                                child: Text(
                                                  entry.value.$1,
                                                  style: TextStyle(
                                                    color: role == entry.key
                                                        ? Colors.black
                                                        : Colors.white,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      Text(
                        guest
                            ? 'Подтвердите номер по SMS. При первом входе создайте личный PIN.'
                            : 'Введите номер, на который вас пригласили. После SMS понадобятся ник и личный пароль.',
                        style: const TextStyle(
                          color: Colors.white70,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      field(phone, 'Телефон с кодом страны', isPhone: true),
                      const Text(
                        'Для проверки номера он будет отправлен в Firebase. Оператор может взимать плату за SMS.',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ] else ...[
                      Text(
                        '${_profiles[role]!.$1} · ${phone.text}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: accent),
                      ),
                      const SizedBox(height: 18),
                      if (step == _Step.sms && !verified)
                        field(sms, '6 цифр из SMS', digits: true),
                      if (step == _Step.access) ...[
                        if (!guest) field(nick, 'Ник из приглашения'),
                        field(
                          secret,
                          guest
                              ? 'Личный PIN'
                              : first
                              ? 'Придумайте пароль'
                              : 'Пароль',
                          digits: guest,
                          hidden: true,
                        ),
                        if (first)
                          field(
                            confirm,
                            guest ? 'Повторите PIN' : 'Повторите пароль',
                            digits: guest,
                            hidden: true,
                          ),
                        Text(
                          guest
                              ? '6 цифр. Выберите свой PIN, не используйте код из SMS.'
                              : 'Не менее 12 символов. Используйте отдельный пароль для этого профиля.',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ],
                    if (error.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            error,
                            style: const TextStyle(color: Color(0xffffa396)),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(0, 54),
                      ),
                      onPressed: busy
                          ? null
                          : switch (step) {
                              _Step.phone => send,
                              _Step.sms => checkSms,
                              _Step.access => enter,
                            },
                      child: busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(action),
                    ),
                    if (step == _Step.sms && !verified)
                      TextButton(
                        onPressed: busy || seconds > 0 ? null : send,
                        child: Text(
                          seconds > 0
                              ? 'Новое SMS через $seconds с'
                              : 'Отправить код ещё раз',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                    if (step != _Step.phone)
                      TextButton(
                        onPressed: busy ? null : reset,
                        child: const Text(
                          'Изменить номер или профиль',
                          style: TextStyle(color: accent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
