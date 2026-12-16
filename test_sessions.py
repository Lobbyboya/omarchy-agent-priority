import itertools
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import sessions as s


class Migration(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.pref = Path(folder.name) / 'second'
        self.pref.write_text('agy\n')
        self.old = {'codex': (('0x1', 1, 2), s.MAIN),
                    'agy': (('0x2', 3, 4), s.SECOND),
                    'claude': (('0x3', 5, 6), s.PARK['claude'])}
        self.live = self.old.copy()
        self.primary = 'codex'
        self.calls = 0

        def run(*cmd):
            if len(cmd) == 3:
                self.primary = cmd[-1]
            return self.primary

        for key, value in dict(PREF=self.pref, snapshot=self.live.copy,
                               run=run, move=self.move).items():
            patcher = patch.object(s, key, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def move(self, identity, slot):
        self.calls += 1
        agent = next(a for a, v in self.live.items() if v[0] == identity)
        self.live[agent] = (identity, slot)

    def test_all_orders(self):
        for a, b, c in itertools.permutations(s.AGENTS):
            self.assertEqual(s.reorder(a,b,c), 0)
            self.assertEqual([self.live[k][1] for k in (a,b,c)], [s.MAIN,s.SECOND,s.PARK[c]])
            self.assertEqual((self.primary,self.pref.read_text().strip()),(a,b))

    def test_stale_default(self):
        self.primary = 'claude'
        self.assertEqual(s.reorder('agy','codex','claude'),0)
        self.assertEqual(self.live['codex'][1],s.SECOND)

    def test_changed_identity(self):
        changed = dict(self.old, codex=(('0x1',1,99),s.MAIN))
        with patch.object(s,'snapshot',side_effect=[self.old,changed,changed]):
            self.assertEqual(s.reorder('agy','codex','claude'),3)
        self.assertEqual(self.calls,0)

    def test_failed_after_move(self):
        def fail(identity,slot):
            self.move(identity,slot)
            if self.calls == 2:
                raise RuntimeError('dispatch failed after move')
        with patch.object(s,'move',fail):
            self.assertEqual(s.reorder('agy','codex','claude'),1)
        self.assertEqual(self.live,self.old)

    def test_incomplete(self):
        def fail(identity,slot):
            if not self.calls:
                self.move(identity,slot)
            raise RuntimeError('dispatch failed')
        with patch.object(s,'move',fail):
            self.assertEqual(s.reorder('agy','codex','claude'),3)
        self.assertEqual(self.primary,'codex')

    def test_silent_failure(self):
        with patch.object(s,'move',return_value=None):
            self.assertEqual(s.reorder('agy','codex','claude'),1)
        self.assertEqual(self.live,self.old)

    def test_write_failure(self):
        with patch.object(s.os,'replace',side_effect=OSError('write failed')):
            self.assertEqual(s.reorder('agy','codex','claude'),1)
        self.assertEqual(self.live,self.old)
        self.assertEqual(self.primary,'codex')
        self.assertEqual(self.pref.read_text(),'agy\n')


if __name__ == '__main__':
    unittest.main()
