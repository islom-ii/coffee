import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/lan/profile_orders.dart';
import '../cafe_store.dart';
import 'user_session.dart';
import '../../features/auth/domain/kg_phone_validator.dart';

enum LoginArea { guest, staff }

class LocalAccounts {
  // Restore only a previously signed-in guest on mobile. The secure
  // reference is tied to the account record, never a password or staff role.
  static const _device = FlutterSecureStorage();
  static const _remembered = 'foodpoint.guest.login.v2';
  static Future<void> restoreGuest() async {
    try {
      final id = await _device.read(key: _remembered);
      final row = all[id];
      if (id != null && row?['role'] == 'guest' && row['remember'] == true) {
        currentUserSession.value = sessionFor(id, row);
      }
    } on Exception {
      // A locked or unavailable device store must leave the login form visible.
    }
  }

  static Future<void> rememberGuest(String id) async {
    if (!Platform.isIOS && !Platform.isAndroid) return;
    try {
      final rows = all;
      if (rows[id]?['role'] != 'guest') return;
      await _device.write(key: _remembered, value: id);
      rows[id]['remember'] = true;
      await save(rows);
    } on Object {
      // Persistence is optional. A verified password still permits this session.
    }
  }

  static Future<void> logout() async {
    final id = currentUserSession.value?.login;
    if ((Platform.isIOS || Platform.isAndroid) && id != null) {
      final rows = all;
      rows[id]?.remove('remember');
      await cafe.prefs!.setString(key, jsonEncode(rows));
      try {
        await _device.delete(key: _remembered);
      } on Exception {
        // The local record already invalidated the reference.
      }
    }
    currentUserSession.value = null;
  }

  static String? get legacyProfile {
    final info = cafe.prefs?.getString('foodpoint.guest.v1');
    if (info == null) return null;
    try {
      final phone = jsonDecode(info)['phone'];
      if (phone is String &&
          KgPhoneValidator.isValid(phone) &&
          !all.containsKey(phone) &&
          !all.values.any((row) => row['linkedPhone'] == phone)) {
        return phone;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static const channel = MethodChannel('foodpoint/local');
  static Future<bool> _confirmOwner() async {
    try {
      return await channel.invokeMethod<bool>('owner') == true;
    } on PlatformException catch (error) {
      if (error.code == 'no-screen-lock') {
        throw 'Настройте блокировку экрана в Android и повторите попытку.';
      }
      rethrow;
    }
  }

  static const owner = 'admin_foodpoint';
  // Keep the original storage key so pre-existing Mac profiles still work.
  static const key = 'foodpoint.mac.accounts.v1';
  static const reserved = {owner, 'chef_foodpoint', 'courier_foodpoint'};
  static String normalize(String login) {
    final id = login.trim().toLowerCase();
    // Resolve old phone-based logins only if a corresponding record exists.
    final phone = KgPhoneValidator.normalize(id);
    if (KgPhoneValidator.isValid(id) &&
        !all.containsKey(id) &&
        all.containsKey(phone)) {
      return phone;
    }
    return id;
  }

  static Map<String, dynamic> get all =>
      jsonDecode(cafe.prefs!.getString(key) ?? '{}') as Map<String, dynamic>;
  static Future<String> derive(String password, String salt) async {
    final hash = await channel.invokeMethod<String>('derive', {
      'password': password,
      'salt': salt,
    });
    if (hash == null || hash.isEmpty) throw 'Не удалось защитить пароль';
    return hash;
  }

  static Future<void> save(Map<String, dynamic> rows) async {
    if (!await cafe.prefs!.setString(key, jsonEncode(rows))) {
      throw 'Не удалось сохранить профиль';
    }
  }

  static void _validatePassword(String password) {
    if (password.trim().isEmpty) throw 'Введите пароль';
    if (password.length > 128) {
      throw 'Пароль должен быть не длиннее 128 символов';
    }
  }

  static Future<({String salt, String hash})> _credentials(
    String password,
  ) async {
    final rng = Random.secure();
    final salt = base64Encode(List.generate(24, (_) => rng.nextInt(256)));
    return (salt: salt, hash: await derive(password, salt));
  }

  static Future<void> create(
    String id,
    String name,
    String password,
    String role, {
    bool linkLegacy = false,
  }) async {
    id = id.trim().toLowerCase();
    if (!RegExp(r'^[a-zа-яёңөү0-9._-]{3,32}$').hasMatch(id)) {
      throw 'Логин от 3 до 32 символов. Можно использовать буквы, цифры, точку, дефис и _';
    }
    if (role == 'guest' && reserved.contains(id)) {
      throw 'Этот логин зарезервирован для сотрудника';
    }
    if (id == owner && role != 'admin') throw 'Логин занят';
    if (KgPhoneValidator.isValid(id)) {
      throw 'Выберите логин вместо номера телефона';
    }
    if (name.trim().isEmpty) throw 'Укажите имя';
    _validatePassword(password);
    if (all.containsKey(id)) throw 'Такой логин уже занят';
    if (role == 'admin') {
      if (currentUserSession.value != null) throw 'Доступ запрещён';
      if (id != owner || all.containsKey(owner) || !await _confirmOwner()) {
        throw 'Нужно подтверждение владельца устройства';
      }
    } else if (role != 'guest' &&
        (!['kitchen', 'courier'].contains(role) ||
            currentUserSession.value?.role != 'admin')) {
      throw 'Доступ запрещён';
    }
    final link = linkLegacy && role == 'guest' ? legacyProfile : null;
    if (link != null && !await _confirmOwner()) {
      throw 'Для переноса профиля подтвердите владение устройством';
    }
    final (:salt, :hash) = await _credentials(password);
    final rows = all;
    if (rows.containsKey(id)) throw 'Такой профиль уже есть';
    // The admin may have left the screen during the password check.
    if ((role == 'kitchen' || role == 'courier') &&
        currentUserSession.value?.role != 'admin') {
      throw 'Доступ запрещён';
    }
    if (link != null && legacyProfile != link) throw 'Профиль уже перенесён';
    rows[id] = {
      'name': name,
      'role': role,
      'salt': salt,
      'hash': hash,
      'linkedPhone': ?link,
    };
    await save(rows);
  }

  // Only the device owner who can provision the local administrator may
  // replace its password. Never create a new account through recovery.
  static Future<void> resetOwnerPassword(String password) async {
    final original = all[owner];
    if (currentUserSession.value != null || original?['role'] != 'admin') {
      throw 'Доступ запрещён';
    }
    _validatePassword(password);
    if (!await _confirmOwner()) {
      throw 'Подтвердите смену пароля на устройстве';
    }
    final (:salt, :hash) = await _credentials(password);
    final rows = all;
    final row = rows[owner];
    if (currentUserSession.value != null ||
        row?['role'] != 'admin' ||
        row['hash'] != original['hash'] ||
        row['salt'] != original['salt']) {
      throw 'Профиль изменился. Повторите вход.';
    }
    row['salt'] = salt;
    row['hash'] = hash;
    row.remove('errors');
    row.remove('until');
    await save(rows);
  }

  static Future<UserProfileSession> login(
    String id,
    String password, {
    LoginArea area = LoginArea.guest,
  }) async {
    id = normalize(id);
    const error = 'Неверный логин или пароль';
    final row = all[id];
    if (row == null) {
      if (id == owner) {
        throw 'На этом устройстве откройте «Сотрудник» и нажмите «Настроить администратора».';
      }
      throw error;
    }
    final hash = await derive(password, row['salt']);
    final rows = all;
    final current = rows[id];
    if (current?['hash'] != row['hash'] ||
        current['salt'] != row['salt'] ||
        current['role'] != row['role']) {
      throw 'Профиль изменился. Повторите вход.';
    }
    if (hash != current['hash']) {
      if (password != password.trim()) {
        throw 'Проверьте пробелы в начале и конце пароля.';
      }
      throw error;
    }
    // A correct password only opens the account through its own entrance.
    final expected = switch (row['role']) {
      'guest' => LoginArea.guest,
      'admin' || 'kitchen' || 'courier' => LoginArea.staff,
      _ => throw error,
    };
    if (area != expected) {
      throw expected == LoginArea.staff
          ? 'Для этого профиля выберите «Сотрудник».'
          : 'Для этого профиля выберите «Гость».';
    }
    // Older versions saved a retry timer. Ignore it even on the first try.
    if (current.containsKey('errors') || current.containsKey('until')) {
      current.remove('errors');
      current.remove('until');
      await save(rows);
    }
    return sessionFor(id, current);
  }

  static UserProfileSession sessionFor(String id, Map<String, dynamic> row) {
    final legacy = id.startsWith('+');
    final account = UserProfileSession(
      name: row['name'],
      phone: legacy ? id : row['linkedPhone'] ?? '',
      login: legacy ? null : id,
      role: row['role'],
    );
    final savedName = cafe.data['profiles']?[account.accountId]?['name'];
    return account.role == 'guest' &&
            savedName is String &&
            savedName.isNotEmpty
        ? account.copyWith(name: savedName)
        : account;
  }
}

Widget field(TextEditingController c, String label, {bool secret = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: c,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );

class StaffAccounts extends StatefulWidget {
  const StaffAccounts({super.key});
  @override
  State<StaffAccounts> createState() => _StaffAccountsState();
}

class _StaffAccountsState extends State<StaffAccounts> {
  final name = TextEditingController(),
      nick = TextEditingController(
        text: LocalAccounts.all.containsKey('chef_foodpoint')
            ? ''
            : 'chef_foodpoint',
      ),
      pass = TextEditingController(),
      repeat = TextEditingController();
  String role = 'kitchen', message = '';
  bool busy = false;
  @override
  void dispose() {
    for (final c in [name, nick, pass, repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> create() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final id = nick.text.trim().toLowerCase();
      if (pass.text != repeat.text) throw 'Пароли не совпали';
      await LocalAccounts.create(id, name.text.trim(), pass.text, role);
      if (!mounted) return;
      message = 'Профиль $id создан. Передайте логин и пароль лично.';
      for (final c in [name, nick, pass, repeat]) {
        c.clear();
      }
    } catch (e) {
      message = e is String ? e : 'Не удалось сохранить';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (currentUserSession.value?.role != 'admin') {
      return const Scaffold(body: Text('Доступ запрещён'));
    }
    final rows = LocalAccounts.all;
    return Scaffold(
      appBar: AppBar(title: const Text('Сотрудники')),
      body: Center(
        child: SizedBox(
          width: 510,
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              Text(
                'Новый сотрудник',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Text('Вход на этом устройстве по логину и паролю'),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'kitchen', label: Text('Повар')),
                  ButtonSegment(value: 'courier', label: Text('Курьер')),
                ],
                selected: {role},
                onSelectionChanged: busy
                    ? null
                    : (v) => setState(() {
                        role = v.first;
                        final id = role == 'kitchen'
                            ? 'chef_foodpoint'
                            : 'courier_foodpoint';
                        nick.text = rows.containsKey(id) ? '' : id;
                        message = '';
                        pass.clear();
                        repeat.clear();
                      }),
              ),
              field(name, 'Имя сотрудника'),
              field(nick, 'Логин сотрудника'),
              field(pass, 'Пароль', secret: true),
              field(repeat, 'Повторите пароль', secret: true),
              FilledButton(
                onPressed: busy ? null : create,
                child: const Text('Создать профиль'),
              ),
              Text(message),
              const Divider(),
              for (final entry in rows.entries)
                if (['kitchen', 'courier'].contains(entry.value['role']))
                  ListTile(
                    leading: Icon(
                      entry.value['role'] == 'kitchen'
                          ? Icons.restaurant
                          : Icons.delivery_dining,
                    ),
                    title: Text(entry.value['name']),
                    subtitle: Text(entry.key),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Mode {
  guest(LoginArea.guest),
  staff(LoginArea.staff),
  register(LoginArea.guest),
  owner(LoginArea.staff),
  recovery(LoginArea.staff);

  const _Mode(this.area);
  final LoginArea area;
}

class LocalLogin extends StatefulWidget {
  const LocalLogin({super.key});
  @override
  State<LocalLogin> createState() => _LocalLoginState();
}

class _LocalLoginState extends State<LocalLogin> {
  final login = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  _Mode mode = _Mode.guest;
  bool busy = false, visible = false, linkLegacy = false;
  String? error;
  bool get creating => mode == _Mode.register || setup;
  bool get recovering => mode == _Mode.recovery;
  bool get setup => mode == _Mode.owner || recovering;
  bool get ownerExists => LocalAccounts.all.containsKey(LocalAccounts.owner);

  @override
  void dispose() {
    login.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void change(_Mode next) {
    if (busy || mode == next) return;
    FocusScope.of(context).unfocus();
    TextInput.finishAutofillContext(shouldSave: false);
    setState(() {
      error = null;
      visible = false;
      password.clear();
      confirmation.clear();
      if (next == _Mode.owner || next == _Mode.recovery) {
        login.text = LocalAccounts.owner;
      } else if (next.area != mode.area || setup) {
        login.clear();
      }
      linkLegacy = false;
      mode = next;
    });
  }

  Future<void> submit() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final id = login.text.trim();
      final secret = password.text;
      if (id.isEmpty || secret.isEmpty) throw 'Введите логин и пароль';
      if (creating && secret != confirmation.text) throw 'Пароли не совпадают';
      if (recovering) {
        await LocalAccounts.resetOwnerPassword(secret);
      } else if (creating) {
        await LocalAccounts.create(
          id,
          setup ? 'Администратор' : id,
          secret,
          setup ? 'admin' : 'guest',
          linkLegacy: linkLegacy,
        );
      }
      final remote =
          service.staffRemote &&
          mode.area == LoginArea.staff &&
          LocalAccounts.normalize(id) != LocalAccounts.owner;
      final session = remote
          ? await service.staffLogin(id, secret)
          : await LocalAccounts.login(id, secret, area: mode.area);
      if (session.role == 'guest' && session.login != null) {
        await LocalAccounts.rememberGuest(session.login!);
      }
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: true);
      password.clear();
      confirmation.clear();
      currentUserSession.value = session;
      if (session.role == 'guest') {
        cafe.member['name'] = session.name;
        cafe.save();
      }
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              error = e is String ? e : 'Не удалось войти. Повторите попытку.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget input(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool last = false,
  }) {
    final secret = controller != login;
    const accent = Color(0xffffca81);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        key: ValueKey(label),
        enabled: !busy,
        readOnly: !secret && setup,
        controller: controller,
        obscureText: secret && !visible,
        autocorrect: false,
        enableSuggestions: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        onChanged: (_) {
          if (error != null) setState(() => error = null);
        },
        autofillHints: [
          !secret
              ? AutofillHints.username
              : creating
              ? AutofillHints.newPassword
              : AutofillHints.password,
        ],
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => submit() : null,
        style: const TextStyle(color: Colors.white),
        cursorColor: accent,
        decoration: InputDecoration(
          filled: true,
          fillColor: const Color(0xff29231f),
          prefixIcon: Icon(icon, color: accent, size: 21),
          suffixIcon: controller == password
              ? IconButton(
                  tooltip: visible ? 'Скрыть пароль' : 'Показать пароль',
                  onPressed: busy
                      ? null
                      : () => setState(() => visible = !visible),
                  icon: Icon(
                    visible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: Colors.white70,
                    size: 20,
                  ),
                )
              : null,
          labelText: label,
          labelStyle: const TextStyle(color: Color(0xffe6d8c9)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xff463d35)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: accent),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xffffca81);
    final title = switch (mode) {
      _Mode.guest || _Mode.staff => 'Вход в FoodPoint',
      _Mode.register => 'Регистрация гостя',
      _Mode.owner => 'Первый администратор',
      _Mode.recovery => 'Новый пароль администратора',
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xf82e2119), Color(0xfa110f0e)],
                  ),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0x55eabe82)),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black38,
                      blurRadius: 32,
                      offset: Offset(0, 14),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
                  child: AutofillGroup(
                    key: ValueKey(mode),
                    onDisposeAction: AutofillContextAction.cancel,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.asset(
                              'assets/brand_icon.png',
                              height: 78,
                              width: 78,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (!creating) ...[
                          const SizedBox(height: 18),
                          _LoginTabs(
                            area: mode.area,
                            onSelect: busy ? null : change,
                          ),
                          if (mode == _Mode.staff)
                            const Padding(
                              padding: EdgeInsets.only(top: 14),
                              child: Text(
                                'Войдите с логином и паролем, которые выдал администратор кафе на Mac.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xffe4d6c6),
                                  height: 1.4,
                                ),
                              ),
                            ),
                        ],
                        if (creating) ...[
                          const SizedBox(height: 8),
                          Text(
                            recovering
                                ? 'Дважды введите новый пароль и подтвердите смену на этом устройстве. Профиль и заказы сохранятся.'
                                : setup
                                ? 'Придумайте пароль. Устройство запросит подтверждение владельца.'
                                : 'Придумайте логин от 3 символов и пароль. Профиль сохранится на этом устройстве.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        input(login, 'Логин', Icons.person_outline_rounded),
                        input(
                          password,
                          'Пароль',
                          Icons.lock_outline_rounded,
                          last: !creating,
                        ),
                        if (creating)
                          input(
                            confirmation,
                            'Повторите пароль',
                            Icons.lock_outline_rounded,
                            last: true,
                          ),
                        if (mode == _Mode.register &&
                            LocalAccounts.legacyProfile != null)
                          CheckboxListTile(
                            value: linkLegacy,
                            onChanged: busy
                                ? null
                                : (v) => setState(() => linkLegacy = v == true),
                            title: const Text(
                              'Перенести мои заказы и бонусы из прежнего профиля на этом устройстве',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                error!,
                                style: const TextStyle(
                                  color: Color(0xffffac9d),
                                ),
                              ),
                            ),
                          ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: const Color(0xff241709),
                            minimumSize: const Size(0, 52),
                            textStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          onPressed: busy ? null : submit,
                          child: busy
                              ? const SizedBox.square(
                                  dimension: 19,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  recovering
                                      ? 'Сменить пароль и войти'
                                      : creating
                                      ? 'Создать профиль'
                                      : 'Войти',
                                ),
                        ),
                        if (creating)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () =>
                                      change(setup ? _Mode.staff : _Mode.guest),
                            child: const Text(
                              'Вернуться ко входу',
                              style: TextStyle(color: accent),
                            ),
                          )
                        else if (mode == _Mode.guest)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              alignment: WrapAlignment.center,
                              children: [
                                const Text(
                                  'Нет профиля?',
                                  style: TextStyle(color: Colors.white70),
                                ),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => change(_Mode.register),
                                  child: const Text(
                                    'Регистрация гостя',
                                    style: TextStyle(color: accent),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (!ownerExists)
                          TextButton(
                            onPressed: busy ? null : () => change(_Mode.owner),
                            child: const Text(
                              'Настроить администратора',
                              style: TextStyle(color: accent),
                            ),
                          )
                        else
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => change(_Mode.recovery),
                            child: const Text(
                              'Забыли пароль администратора?',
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
        ),
      ),
    );
  }
}

class _LoginTabs extends StatelessWidget {
  const _LoginTabs({required this.area, required this.onSelect});
  final LoginArea area;
  final ValueChanged<_Mode>? onSelect;

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xffffca81);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xff140f0c),
        border: Border.all(color: const Color(0xff514032)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment: area == LoginArea.guest
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: .5,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: const Color(0xff523921),
                      border: Border.all(color: const Color(0xffa47742)),
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: Row(
                children: [
                  for (final tab in [_Mode.guest, _Mode.staff])
                    Expanded(
                      child: Semantics(
                        selected: area == tab.area,
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: onSelect == null ? null : () => onSelect!(tab),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (MediaQuery.textScalerOf(context)
                                              .scale(14) <=
                                          17 &&
                                      MediaQuery.sizeOf(context).width >=
                                          350) ...[
                                    Icon(
                                      tab == _Mode.guest
                                          ? Icons.person_outline_rounded
                                          : Icons.badge_outlined,
                                      size: 18,
                                      color: area == tab.area
                                          ? accent
                                          : Colors.white70,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      tab == _Mode.guest
                                          ? 'Гость'
                                          : 'Сотрудник',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: area == tab.area
                                            ? accent
                                            : Colors.white70,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}
