"""Local-network keyboard receiver. Run on Windows with: python host.py."""
import asyncio
import ctypes
from ctypes import wintypes
import json
import platform
import secrets
import socket
import sys
import time
from dataclasses import dataclass, field

import websockets
from discovery import start_discovery

PORT = 8765
HELD_INPUT_TIMEOUT_SECONDS = 8.0

# Canonical keyboard IDs. SHIFT/CTRL/ALT refer to the LEFT physical key.
# IDs never alias another key: the host enforces exclusive ownership.
KEYS = {**{chr(n): n for n in range(65, 91)},
        **{str(n): 48 + n for n in range(10)},
        **{f'F{n}': 0x6F + n for n in range(1, 25)},
        **{f'NUM{n}': 0x60 + n for n in range(10)},
        'UP': 0x26, 'DOWN': 0x28, 'LEFT': 0x25, 'RIGHT': 0x27,
        'SPACE': 0x20, 'ENTER': 0x0D, 'ESC': 0x1B, 'TAB': 0x09,
        'SHIFT': 0xA0, 'RSHIFT': 0xA1,
        'CTRL': 0xA2, 'RCTRL': 0xA3,
        'ALT': 0xA4, 'RALT': 0xA5,
        'BACKSPACE': 0x08,
        'HOME': 0x24, 'END': 0x23, 'PAGEUP': 0x21,
        'PAGEDOWN': 0x22, 'INSERT': 0x2D, 'DELETE': 0x2E,
        'NUMENTER': 0x0D, 'NUMDECIMAL': 0x6E,
        'NUMADD': 0x6B, 'NUMSUBTRACT': 0x6D,
        'NUMMULTIPLY': 0x6A, 'NUMDIVIDE': 0x6F,
        'MINUS': 0xBD, 'EQUALS': 0xBB,
        'LBRACKET': 0xDB, 'RBRACKET': 0xDD,
        'SEMICOLON': 0xBA, 'APOSTROPHE': 0xDE,
        'COMMA': 0xBC, 'PERIOD': 0xBE,
        'SLASH': 0xBF, 'BACKSLASH': 0xDC, 'GRAVE': 0xC0,
        'CAPSLOCK': 0x14, 'NUMLOCK': 0x90, 'SCROLLLOCK': 0x91,
        'PRINTSCREEN': 0x2C, 'PAUSE': 0x13,
        'LWIN': 0x5B, 'RWIN': 0x5C, 'APPS': 0x5D}
# E0-prefixed scan codes, distinct from keys with the same base scancode.
EXTENDED = {'UP', 'DOWN', 'LEFT', 'RIGHT', 'RCTRL', 'RALT',
            'HOME', 'END', 'PAGEUP', 'PAGEDOWN', 'INSERT', 'DELETE',
            'NUMENTER', 'NUMDIVIDE', 'LWIN', 'RWIN', 'APPS', 'PRINTSCREEN'}

# Correct Windows INPUT ABI: the union must fit mouse, keyboard and hardware.
ULONG_PTR = ctypes.c_size_t
WIN_LONG = ctypes.c_int32
WIN_DWORD = ctypes.c_uint32
WIN_WORD = ctypes.c_uint16

class MOUSEINPUT(ctypes.Structure):
    _fields_ = [('dx', WIN_LONG), ('dy', WIN_LONG), ('mouseData', WIN_DWORD),
                ('dwFlags', WIN_DWORD), ('time', WIN_DWORD),
                ('dwExtraInfo', ULONG_PTR)]

class KEYBDINPUT(ctypes.Structure):
    _fields_ = [('wVk', WIN_WORD), ('wScan', WIN_WORD),
                ('dwFlags', WIN_DWORD), ('time', WIN_DWORD),
                ('dwExtraInfo', ULONG_PTR)]

class HARDWAREINPUT(ctypes.Structure):
    _fields_ = [('uMsg', WIN_DWORD), ('wParamL', WIN_WORD),
                ('wParamH', WIN_WORD)]

class INPUT_UNION(ctypes.Union):
    _fields_ = [('mi', MOUSEINPUT), ('ki', KEYBDINPUT),
                ('hi', HARDWAREINPUT)]

class INPUT(ctypes.Structure):
    _anonymous_ = ('u',)
    _fields_ = [('type', WIN_DWORD), ('u', INPUT_UNION)]

if platform.system() == 'Windows':
    SendInput = ctypes.windll.user32.SendInput
    SendInput.argtypes = (wintypes.UINT, ctypes.POINTER(INPUT), ctypes.c_int)
    SendInput.restype = wintypes.UINT
    MapVirtualKeyW = ctypes.windll.user32.MapVirtualKeyW
    MapVirtualKeyW.argtypes = (wintypes.UINT, wintypes.UINT)
    MapVirtualKeyW.restype = wintypes.UINT


def inject(key: str, down: bool) -> None:
    if platform.system() != 'Windows':
        raise RuntimeError('Keyboard injection requires Windows')
    scan = MapVirtualKeyW(KEYS[key], 0)
    if key == 'PAUSE':
        scan = 0x45  # Pause/Break has a special scan-code sequence.
    if not scan:
        raise RuntimeError(f'No scancode for {key}')
    flags = 0x0008 | (0x0001 if key in EXTENDED else 0) | (0 if down else 0x0002)
    event = INPUT(type=1, u=INPUT_UNION(ki=KEYBDINPUT(0, scan, flags, 0, 0)))
    if SendInput(1, ctypes.byref(event), ctypes.sizeof(INPUT)) != 1:
        raise ctypes.WinError()


@dataclass(eq=False)
class Client:
    ws: object
    name: str = 'Phone'
    mappings: dict[str, str] = field(default_factory=dict)
    pressed: set[str] = field(default_factory=set)
    authorized: bool = False
    last_message_at: float = field(default_factory=time.monotonic)


class ControllerServer:
    def __init__(self, pin: str):
        self.pin = pin
        self.clients: set[Client] = set()
        # Strict global uniqueness: key -> (client, control ID)
        self.owners: dict[str, tuple[Client, str]] = {}

    async def send(self, client, event, **kwargs):
        await client.ws.send(json.dumps({'type': event, **kwargs}))

    async def snapshot(self):
        assignments = [
            {'key': key, 'device': owner.name, 'control': control}
            for key, (owner, control) in sorted(self.owners.items())
        ]
        for client in list(self.clients):
            if client.authorized:
                try:
                    await self.send(client, 'state', assignments=assignments,
                                    mappings=client.mappings)
                except websockets.exceptions.ConnectionClosed:
                    pass

    def release(self, client: Client, control: str):
        if control not in client.pressed:
            return
        client.pressed.remove(control)
        key = client.mappings.get(control)
        if key:
            try:
                inject(key, False)
            except OSError as exc:
                print('Key release error:', exc)

    async def _held_input_watchdog(self, client: Client):
        """Release held keys when an unresponsive phone stops sending heartbeats.

        Reservation ownership remains until the connection is closed, so a
        reconnecting phone cannot accidentally allow another to reuse a key.
        """
        while True:
            await asyncio.sleep(1)
            if client.pressed and time.monotonic() - client.last_message_at > HELD_INPUT_TIMEOUT_SECONDS:
                for control in list(client.pressed):
                    self.release(client, control)

    async def handler(self, ws):
        client = Client(ws)
        watchdog = asyncio.create_task(self._held_input_watchdog(client))
        try:
            async for raw in ws:
                try:
                    payload = json.loads(raw)
                    if not isinstance(payload, dict):
                        continue
                    kind = payload.get('type')
                    if not client.authorized:
                        if kind != 'hello' or str(payload.get('pin', '')) != self.pin:
                            await self.send(client, 'error', message='Incorrect pairing PIN')
                            await ws.close(code=1008, reason='Unauthorized')
                            break
                        name = payload.get('name', 'Phone')
                        client.name = str(name)[:32] if name else 'Phone'
                        client.authorized = True
                        self.clients.add(client)
                        await self.send(client, 'welcome', keys=list(KEYS))
                        await self.snapshot()
                        print('Connected:', client.name)
                        continue
                    client.last_message_at = time.monotonic()
                    control = payload.get('control')
                    if kind == 'heartbeat':
                        continue
                    if kind == 'replace_mappings':
                        # Atomic profile activation: reject *all* changes on
                        # any conflict with another phone or within the profile.
                        proposed = payload.get('mappings')
                        if not isinstance(proposed, dict) or len(proposed) > 512:
                            await self.send(client, 'error', message='Invalid profile mappings')
                            continue
                        if any(not isinstance(control_id, str) or
                               not 1 <= len(control_id) <= 64 or
                               not isinstance(key, str) or key not in KEYS
                               for control_id, key in proposed.items()):
                            await self.send(client, 'error', message='Unsupported profile key')
                            continue
                        if len(set(proposed.values())) != len(proposed):
                            await self.send(client, 'error', message='Duplicate PC key in profile')
                            continue
                        conflicts = [key for key in proposed.values()
                                     if key in self.owners and self.owners[key][0] is not client]
                        if conflicts:
                            await self.send(client, 'error', message=f'Profile rejected: {conflicts[0]} is reserved')
                            continue
                        for held in list(client.pressed):
                            self.release(client, held)
                        for old_key in list(client.mappings.values()):
                            self.owners.pop(old_key, None)
                        client.mappings = dict(proposed)
                        for control_id, key in client.mappings.items():
                            self.owners[key] = (client, control_id)
                        await self.snapshot()
                        await self.send(client, 'profile_applied')
                        continue
                    if kind == 'assign':
                        key = str(payload.get('key', '')).upper()
                        if not isinstance(control, str) or not (1 <= len(control) <= 64):
                            await self.send(client, 'error', message='Invalid control identifier')
                            continue
                        if key and key not in KEYS:
                            await self.send(client, 'error', message='Unsupported key')
                            continue
                        existing = self.owners.get(key) if key else None
                        if existing and existing != (client, control):
                            await self.send(client, 'error', message=f'{key} is already assigned to {existing[0].name} / {existing[1]}')
                            continue
                        self.release(client, control)
                        old = client.mappings.pop(control, None)
                        if old:
                            self.owners.pop(old, None)
                        if key:
                            client.mappings[control] = key
                            self.owners[key] = (client, control)
                        await self.snapshot()
                    elif kind in ('down', 'up'):
                        if not isinstance(control, str) or control not in client.mappings:
                            continue
                        if kind == 'down' and control not in client.pressed:
                            try:
                                inject(client.mappings[control], True)
                                client.pressed.add(control)
                            except OSError as exc:
                                await self.send(client, 'error', message=f'Input failed: {exc}')
                        elif kind == 'up':
                            self.release(client, control)
                    elif kind == 'release_all':
                        for held in list(client.pressed):
                            self.release(client, held)
                except (ValueError, TypeError) as exc:
                    await self.send(client, 'error', message=f'Bad message: {exc}')
        except websockets.exceptions.ConnectionClosed:
            pass
        finally:
            watchdog.cancel()
            await asyncio.gather(watchdog, return_exceptions=True)
            for held in list(client.pressed):
                self.release(client, held)
            for key in list(client.mappings.values()):
                self.owners.pop(key, None)
            self.clients.discard(client)
            await self.snapshot()
            if client.authorized:
                print('Disconnected:', client.name)


def get_lan_ip():
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(('192.0.2.1', 80))  # no packet is sent
        return sock.getsockname()[0]
    except OSError:
        return 'YOUR_PC_IP'
    finally:
        sock.close()


async def main():
    if platform.system() != 'Windows':
        sys.exit('The receiver must be run on Windows.')
    pin = f'{secrets.randbelow(1_000_000):06d}'
    server = ControllerServer(pin)
    print('Gamepad Windows Host | press Ctrl+C to stop')
    print(f'Address: ws://{get_lan_ip()}:{PORT}')
    print(f'Pairing PIN: {pin} (changes every restart)')
    print('Only connect phones you trust on your local Wi-Fi.')
    transport, _ = await start_discovery()
    print('Discovery: UDP port 8766 (private LAN only)')
    try:
        async with websockets.serve(server.handler, '0.0.0.0', PORT, max_size=8192):
            await asyncio.Future()
    finally:
        transport.close()


if __name__ == '__main__':
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        print('\nStopped')
