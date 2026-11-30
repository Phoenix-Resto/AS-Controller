"""Minimal LAN host discovery for AS Gamepad; exposes no pairing secret."""
import asyncio
import json
import socket

DISCOVERY_PORT = 8766
PROBE = b'AS_GAMEPAD_DISCOVER_V1'


class DiscoveryProtocol(asyncio.DatagramProtocol):
    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, data, address):
        if data != PROBE:
            return
        payload = json.dumps({
            'type': 'as_gamepad_host', 'version': 1,
            'name': socket.gethostname(), 'port': 8765,
        }).encode('utf-8')
        self.transport.sendto(payload, address)


async def start_discovery():
    """Create a UDP discovery listener; caller must close transport."""
    loop = asyncio.get_running_loop()
    return await loop.create_datagram_endpoint(
        DiscoveryProtocol, local_addr=('0.0.0.0', DISCOVERY_PORT),
        allow_broadcast=True,
    )
