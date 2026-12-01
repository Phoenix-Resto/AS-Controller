import asyncio
import json
import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'windows-host'))
import host

class Socket:
    def __init__(self, messages):
        self.messages = messages
        self.sent = []
    async def send(self, data):
        self.sent.append(json.loads(data))
    def __aiter__(self):
        async def messages():
            for item in self.messages:
                yield json.dumps(item)
            await asyncio.sleep(.08)
        return messages()

class ProfileTests(unittest.IsolatedAsyncioTestCase):
    async def test_profile_rejects_global_duplicate_atomically(self):
        server = host.ControllerServer('123456')
        a = Socket([{'type':'hello','pin':'123456','name':'A'},
            {'type':'assign','control':'up','key':'W'}])
        b = Socket([{'type':'hello','pin':'123456','name':'B'},
            {'type':'replace_mappings','mappings':{'x':'W', 'y':'A'}}])
        first = asyncio.create_task(server.handler(a))
        await asyncio.sleep(.01)
        second = asyncio.create_task(server.handler(b))
        await asyncio.gather(first,second)
        self.assertTrue(any('Profile rejected' in e.get('message','') for e in b.sent))
        self.assertFalse(any(e.get('type') == 'profile_applied' for e in b.sent))

    async def test_profile_rejects_internal_duplicates(self):
        server = host.ControllerServer('123456')
        a = Socket([{'type':'hello','pin':'123456'},
            {'type':'replace_mappings','mappings':{'x':'A','y':'A'}}])
        await server.handler(a)
        self.assertTrue(any('Duplicate PC key' in e.get('message','') for e in a.sent))

    async def test_profile_can_replace_its_own_keys(self):
        server = host.ControllerServer('123456')
        a = Socket([{'type':'hello','pin':'123456'},
            {'type':'assign','control':'x','key':'W'},
            {'type':'replace_mappings','mappings':{'y':'W','z':'D'}}])
        await server.handler(a)
        self.assertTrue(any(e.get('type') == 'profile_applied' for e in a.sent))

if __name__ == '__main__':
    unittest.main()
