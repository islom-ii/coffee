"""Run python3 -m unittest discover -s tool/kitchen -v."""
import unittest
from concurrent.futures import ThreadPoolExecutor
from room import Room, Problem


class RoomTest(unittest.TestCase):
    def join(self, role):
        return self.r.handle('/join', '', {'code': self.r.codes[role]})['token']

    def setUp(self):
        self.r = Room('192.168.1.5')
        self.g = self.join('guest')
        self.k = self.join('kitchen')
        self.c = self.join('courier')
        self.place = dict(mode='delivery', request='1234567890aa', cart={'1': 2, '4': 1},
                          address='Тестовая 11', details='Подъезд 2', latitude=40.51, longitude=72.8)

    def rows(self, token):
        return self.r.handle('/watch', token, {})['orders']

    def act(self, token, stage):
        self.r.handle('/act', token, dict(number=1, stage=stage))

    def test_private_delivery_and_repeat(self):
        for _ in range(2):
            self.r.handle('/place', self.g, self.place)
        self.assertEqual(len(self.rows(self.k)), 1)
        self.assertEqual(self.rows(self.g)[0]['total'], 1360)
        self.assertEqual(self.rows(self.join('guest')), [])
        for role in (self.k, self.c):
            self.assertNotIn('address', self.rows(role)[0])
            self.assertNotIn('latitude', self.rows(role)[0])
            self.assertNotIn('details', self.rows(role)[0])
            self.assertNotIn('codes', self.r.handle('/watch', role, {}))
        self.assertIsNone(self.rows(self.c)[0]['action'])
        for bad in (self.g, self.c):
            with self.assertRaises(Problem):
                self.act(bad, 0)
        for stage in range(3):
            self.act(self.k, stage)
        self.assertNotIn('address', self.rows(self.c)[0])
        other = self.join('courier')
        def accept(token):
            try:
                self.act(token, 3)
                return token
            except Problem:
                return None
        with ThreadPoolExecutor(max_workers=2) as tasks:
            winners = list(filter(bool, tasks.map(accept, [self.c, other])))
        self.assertEqual(len(winners), 1)
        winner = winners[0]
        loser = other if winner == self.c else self.c
        self.assertEqual(self.rows(loser), [])
        self.assertEqual(self.rows(winner)[0]['details'], self.place['details'])
        with self.assertRaises(Problem):
            self.act(loser, 4)
        for stage in range(4,7):
            self.act(winner, stage)
        self.assertEqual(self.rows(self.g)[0]['stage'], 7)
        self.assertNotIn('address', self.rows(winner)[0])

    def test_concurrent_booking_table_service_and_release(self):
        other = self.join('guest')
        def reserve(token):
            try:
                self.r.handle('/book', token, dict(seat=17))
                return token
            except Problem:
                return None
        with ThreadPoolExecutor(max_workers=2) as tasks:
            winners = list(filter(bool, tasks.map(reserve, [self.g, other])))
        self.assertEqual(len(winners), 1)
        owner = winners[0]
        self.r.handle('/place', owner, dict(self.place, mode='table', seat=17))
        self.assertIsNone(reserve(owner))
        self.assertEqual(self.rows(self.k)[0]['seat'], 17)
        for stage in range(3):
            self.act(self.k, stage)
            self.assertEqual(self.rows(self.c), [])
        self.assertEqual(self.rows(owner)[0]['stage'], 7)
        self.assertEqual(reserve(other), other)

    def test_expiry_and_wrong_seat(self):
        self.r.handle('/book', self.g, dict(seat=1))
        with self.assertRaises(Problem):
            self.r.handle('/place', self.g, dict(self.place, mode='table', seat=2))
        self.r.holds[self.g]['until'] = 1
        with self.assertRaises(Problem):
            self.r.handle('/place', self.g, dict(self.place, mode='table', seat=1))
        self.assertEqual(self.rows(self.k), [])

    def test_pickup_and_stale_button(self):
        self.r.handle('/place', self.g, dict(self.place, mode='pickup'))
        self.act(self.k, 0)
        with self.assertRaises(Problem):
            self.act(self.k, 0)
        for stage in [1, 2]:
            self.act(self.k, stage)
            self.assertEqual(self.rows(self.c), [])
        self.assertEqual(self.rows(self.g)[0]['stage'], 7)

    def test_validation(self):
        for changes in [{'latitude': 300}, {'latitude': float('nan')}, {'mode': 'bad'},
                        {'cart': {'1': -4}}, {'cart': {'missing': 1}}, {'cart': {'2': True}}]:
            with self.assertRaises(Problem):
                self.r.handle('/place', self.g, dict(self.place, **changes))
        for path, token in [('/watch', ''), ('/book', self.c), ('/place', self.k), ('/act', self.g)]:
            with self.assertRaises(Problem):
                self.r.handle(path, token, {})
        self.assertEqual(self.rows(self.k), [])

    def test_pairing_rate_limit(self):
        for _ in range(8):
            with self.assertRaises(Problem):
                self.r.handle('/join','',dict(code='bad'))
        with self.assertRaises(Problem) as err:
            self.join('guest')
        self.assertEqual(err.exception.status,429)
