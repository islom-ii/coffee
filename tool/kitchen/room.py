"""In-memory kitchen for a classroom LAN. A single condition serializes commands and wakes listeners."""
import math
import secrets
import threading
import time
from collections import defaultdict

MENU = {
    '1': ('Пепперони', 590), '2': ('Бургер Smash', 460),
    '3': ('Дабл Чикен', 410), '4': ('Лимонад Мята', 180),
    '5': ('Чизкейк', 290), 'sushi_set': ('Суши-сет Филадельфия', 780),
    'samsa_meat': ('Самса с говядиной', 140), 'coffee_latte': ('Кофе Латте', 210),
    'cheesecake_ny': ('Чизкейк Нью-Йорк', 320), 'berry_pie': ('Пирог Ягодный', 280),
    'choco_cake': ('Торт Шоколадный', 340), 'tea_pot': ('Чай Авторский', 190),
    'orange_juice': ('Сок Апельсиновый', 170)
}


class Problem(Exception):
    def __init__(self, message, status=400):
        super().__init__(message)
        self.status = status


def require(ok, message='Проверьте данные', status=400):
    if not ok:
        raise Problem(message, status)


def position(data):
    result = {}
    for name, limit in [('latitude', 85), ('longitude', 180)]:
        n = data.get(name)
        require(type(n) in (int, float) and -limit <= n <= limit and math.isfinite(n))
        result[name] = n
    require(any(result.values()))
    for name, low in [('address', 4), ('details', 0)]:
        s = data.get(name, '')
        require(isinstance(s, str) and low <= len(s.strip()) <= 200, 'Проверьте адрес и комментарий')
        result[name] = s.strip()
    return result


class Room:
    def __init__(self, host):
        self.host = host
        self.codes = {}
        for role in ['guest', 'courier', 'kitchen']:
            while True:
                code = str(secrets.randbelow(900000) + 100000)
                if code not in self.codes.values():
                    self.codes[role] = code
                    break
        self.lock = threading.Condition()
        self.admin = secrets.token_urlsafe(32)
        self.roles = {self.admin: 'kitchen'}
        self.attempts = defaultdict(list)
        self.orders = []
        self.holds = {}
        self.seen = {}
        self.version = 0

    def changed(self):
        self.version += 1
        self.lock.notify_all()

    def expire(self):
        expired = [k for k, v in self.holds.items() if v['until'] and v['until'] <= time.time()]
        for k in expired:
            del self.holds[k]
        if expired:
            self.changed()

    def join(self, data, ip):
        now = time.monotonic()
        attempts = self.attempts[ip] = [a for a in self.attempts[ip] if now-a < 60]
        require(len(attempts) < 8, 'Слишком много попыток. Подождите минуту.', 429)
        role = next((k for k, v in self.codes.items() if data.get('code') == v), None)
        if not role:
            attempts.append(now)
            raise Problem('Проверьте шестизначный код на Mac')
        require(len(self.roles) < 100, 'Смена заполнена. Перезапустите кухню.')
        token = secrets.token_urlsafe(32)
        self.roles[token] = role
        self.changed()
        return token

    def book(self, token, seat):
        require(type(seat) is int and 0 <= seat <= 32)
        held = self.holds.get(token)
        require(not held or held['until'], 'Дождитесь подачи заказа', 409)
        if seat:
            require(not any(v['seat'] == seat for k, v in self.holds.items() if k != token),
                    'Это место уже занято. Выберите другое.', 409)
            self.holds[token] = dict(seat=seat, until=int(time.time()) + 1800)
        else:
            self.holds.pop(token, None)
        self.changed()

    def place(self, token, data):
        request = data.get('request')
        require(isinstance(request, str) and 12 <= len(request) <= 64)
        if any(o['owner'] == token and o['request'] == request for o in self.orders):
            return
        require(len(self.orders) < 200, 'Смена заполнена. Перезапустите кухню.')
        cart = data.get('cart')
        require(type(cart) is dict and cart, 'Добавьте блюда')
        lines, total = [], 0
        for item, count in cart.items():
            require(item in MENU and type(count) is int and 1 <= count <= 20)
            name, price = MENU[item]
            lines.append(f'{count} × {name}')
            total += count * price
        mode = data.get('mode')
        require(mode in ('delivery', 'table', 'pickup'))
        seat = None
        if mode == 'table':
            hold = self.holds.get(token)
            require(hold and hold['until'] and hold['seat'] == data.get('seat'),
                    'Сначала забронируйте свободное место', 409)
            seat = hold['seat']
            hold['until'] = 0
        self.orders.append(dict(number=len(self.orders)+1, owner=token, request=request,
                                mode=mode, seat=seat, lines=lines, total=total, stage=0,
                                ts=int(time.time()), courier=None,
                                location=position(data) if mode == 'delivery' else {}))
        self.changed()

    @staticmethod
    def action(o, token, role):
        delivery = o['mode'] == 'delivery'
        if role == 'kitchen':
            return {0: 'Начать готовить', 1: 'Готово',
                    2: 'Вызвать курьера' if delivery else
                    ('Подано к столу' if o['seat'] else 'Выдано гостю')}.get(o['stage'])
        if role == 'courier' and delivery and o['courier'] in (None, token):
            return {3: 'Принять доставку', 4: 'Забрал, выезжаю', 5: 'Я у гостя',
                    6: 'Доставлено'}.get(o['stage'])

    def advance(self, token, role, data):
        n = data.get('number')
        require(type(n) is int and 1 <= n <= len(self.orders))
        order = self.orders[n-1]
        require(self.action(order, token, role) and order['stage'] == data.get('stage'),
                'Заказ уже изменился', 409)
        if order['stage'] == 3:
            order['courier'] = token
        if order['stage'] == 2 and order['mode'] != 'delivery':
            order['stage'] = 7
            if order['seat']:
                self.holds.pop(order['owner'], None)
        else:
            order['stage'] += 1
        if order['stage'] == 7:
            order['location'] = {}
        self.changed()

    def snapshot(self, token, role):
        rows = []
        for o in reversed(self.orders):
            if role == 'guest' and o['owner'] != token:
                continue
            if role == 'courier' and (o['mode'] != 'delivery' or o['courier'] not in (None, token)):
                continue
            row = {k: o[k] for k in ['number','stage','mode','seat','total','ts']}
            if role != 'courier' or o['courier'] == token:
                row['lines'] = o['lines']
            if token in (o['owner'], o['courier']):
                row.update(o['location'])
            if token == o['owner']:
                row['request'] = o['request']
            row['action'] = self.action(o, token, role)
            rows.append(row)
        state = dict(version=self.version, role=role, orders=rows)
        if role == 'guest':
            state.update(booking=self.holds.get(token), occupied=[v['seat'] for v in self.holds.values()])
        if token == self.admin:
            state.update(host=self.host, codes=self.codes, seats=[v['seat'] for v in self.holds.values()],
                         online={r: sum(self.roles[k] == r and time.monotonic()-v < 26
                                        for k, v in self.seen.items()) for r in self.codes})
        return state

    def handle(self, path, token, data, ip='test'):
        with self.lock:
            self.expire()
            if path == '/join':
                token = self.join(data, ip)
            require(token in self.roles, 'Смена закончилась. Подключитесь заново.', 401)
            role = self.roles[token]
            if token != self.admin:
                self.seen[token] = time.monotonic()
            if path == '/watch':
                if data.get('version') == self.version:
                    self.lock.wait_for(lambda: self.version != data.get('version'), timeout=12)
                    self.expire()
            elif path == '/book' and role == 'guest':
                self.book(token, data.get('seat'))
            elif path == '/place' and role == 'guest':
                self.place(token, data)
            elif path == '/act' and role != 'guest':
                self.advance(token, role, data)
            elif path != '/join':
                raise Problem('Действие недоступно', 403)
            state = self.snapshot(token, role)
            if path == '/join':
                state.update(token=token, menu=MENU if role == 'guest' else {})
            return state
