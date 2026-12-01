"""Watchdog tests for interrupted mobile connections in Play Mode."""
import asyncio
import sys
import time
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'windows-host'))
import host

class HeldInputWatchdogTests(unittest.IsolatedAsyncioTestCase):
    async def test_stale_held_inputs_are_released_without_freeing_key_reservation(self):
        receiver = host.ControllerServer('123456')
        client = host.Client(ws=None)
        client.authorized = True
        client.mappings['cross'] = 'SPACE'
        client.pressed.add('cross')
        receiver.owners['SPACE'] = (client, 'cross')
        client.last_message_at = time.monotonic() - 20
        with patch.object(host, 'inject') as inject:
            task = asyncio.create_task(receiver._held_input_watchdog(client))
            try:
                await asyncio.sleep(1.05)
            finally:
                task.cancel()
                await asyncio.gather(task, return_exceptions=True)
            inject.assert_called_once_with('SPACE', False)
            self.assertEqual(client.pressed, set())
            self.assertIn('SPACE', receiver.owners)

    async def test_recent_heartbeat_keeps_held_key_pressed(self):
        receiver = host.ControllerServer('123456')
        client = host.Client(ws=None)
        client.pressed.add('up')
        client.mappings['up'] = 'W'
        client.last_message_at = time.monotonic()
        with patch.object(host, 'inject') as inject:
            task = asyncio.create_task(receiver._held_input_watchdog(client))
            try:
                await asyncio.sleep(1.05)
            finally:
                task.cancel()
                await asyncio.gather(task, return_exceptions=True)
            inject.assert_not_called()
            self.assertIn('up', client.pressed)
