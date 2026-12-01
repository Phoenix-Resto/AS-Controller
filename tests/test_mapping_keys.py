"""Key vocabulary and uniqueness checks for mapping mode."""
import sys
from pathlib import Path
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'windows-host'))
import host


class MappingKeysTests(unittest.TestCase):
    def test_extended_keyboard_vocabulary(self):
        for key in ('F24', 'RSHIFT', 'RCTRL', 'RALT', 'NUMENTER',
                    'NUM0', 'NUM9', 'PAGEUP', 'BACKSLASH', 'CAPSLOCK'):
            with self.subTest(key=key):
                self.assertIn(key, host.KEYS)

    def test_left_and_right_modifiers_have_distinct_key_codes(self):
        for left, right in (('SHIFT', 'RSHIFT'),
                            ('CTRL', 'RCTRL'), ('ALT', 'RALT')):
            self.assertNotEqual(host.KEYS[left], host.KEYS[right])
        self.assertIn('RCTRL', host.EXTENDED)
        self.assertNotIn('CTRL', host.EXTENDED)
        self.assertIn('NUMENTER', host.EXTENDED)
        self.assertNotIn('ENTER', host.EXTENDED)

if __name__ == '__main__':
    unittest.main()
