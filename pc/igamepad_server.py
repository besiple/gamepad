#!/usr/bin/env python3
"""
iGamepad PC server.

Receives controller state from the iGamepad iOS app over UDP and feeds it into
Linux via /dev/uinput, so any game (SDL, Wine/Proton, native) sees a real pad.

Packets (little endian, 22 bytes):
    magic   "IGP1"
    seq     uint32
    buttons uint32   (bits: 0 A, 1 B, 2 X, 3 Y, 4 LB, 5 RB, 6 LT, 7 RT,
                      8 Back, 9 Start, 10 Guide, 11 L3, 12 R3,
                      13 D-Up, 14 D-Down, 15 D-Left, 16 D-Right)
    lx, ly, rx, ry  int16  (-32767..32767; x right positive, y down positive)
    lt, rt  uint8 (0..255)

Beacon (PC -> phone, UDP broadcast to 255.255.255.255:53536, every second):
    "IGP1 <ip> <port>"

Ack (PC -> phone, unicast reply to every input packet):
    "IGP2\n"
"""
import argparse
import fcntl
import os
import select
import signal
import socket
import struct
import sys
import time

# ---------------------------------------------------------------- uinput ----
EV_SYN, EV_KEY, EV_REL, EV_ABS = 0, 1, 2, 3
SYN_REPORT = 0
BUS_USB = 0x03

UI_DEV_CREATE = 0x5501
UI_DEV_DESTROY = 0x5502
UI_DEV_SETUP = 0x405C5503
UI_ABS_SETUP = 0x401C5504
UI_SET_EVBIT = 0x40045564
UI_SET_KEYBIT = 0x40045565
UI_SET_RELBIT = 0x40045566
UI_SET_ABSBIT = 0x40045567

# input-event-codes
BTN_SOUTH, BTN_EAST, BTN_NORTH, BTN_WEST = 0x130, 0x131, 0x133, 0x134
BTN_TL, BTN_TR, BTN_TL2, BTN_TR2 = 0x136, 0x137, 0x138, 0x139
BTN_SELECT, BTN_START, BTN_MODE = 0x13A, 0x13B, 0x13C
BTN_THUMBL, BTN_THUMBR = 0x13D, 0x13E
BTN_LEFT, BTN_RIGHT, BTN_MIDDLE = 0x110, 0x111, 0x112

ABS_X, ABS_Y, ABS_Z, ABS_RX, ABS_RY, ABS_RZ = 0, 1, 2, 3, 4, 5
ABS_HAT0X, ABS_HAT0Y = 0x10, 0x11
REL_X, REL_Y, REL_WHEEL = 0, 1, 8

KEY_ESC = 1
KEY_1, KEY_2, KEY_3 = 2, 3, 4
KEY_TAB, KEY_Q, KEY_E = 15, 16, 18
KEY_ENTER, KEY_LEFTCTRL = 28, 29
KEY_SPACE, KEY_F = 57, 33
KEY_UP, KEY_LEFT, KEY_RIGHT, KEY_DOWN = 103, 105, 106, 108


def _ev(etype, code, value):
    # struct input_event on 64-bit Linux: timeval(16) + type(2) + code(2) + value(4)
    return struct.pack("<qqHHi", 0, 0, etype, code, value)


class UInputDevice:
    def __init__(self, name, bustype, vendor, product, version,
                 keys=(), abs_axes=None, rel_axes=()):
        abs_axes = abs_axes or {}
        self.fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
        try:
            fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_KEY)
            if rel_axes:
                fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_REL)
            if abs_axes:
                fcntl.ioctl(self.fd, UI_SET_EVBIT, EV_ABS)
            for key in keys:
                fcntl.ioctl(self.fd, UI_SET_KEYBIT, key)
            for rel in rel_axes:
                fcntl.ioctl(self.fd, UI_SET_RELBIT, rel)
            for code, (mn, mx, fuzz, flat) in abs_axes.items():
                fcntl.ioctl(self.fd, UI_SET_ABSBIT, code)
                # struct uinput_abs_setup { u16 code; pad; input_absinfo (6 x s32) }
                info = struct.pack("<H2xiiiiii", code, 0, mn, mx, fuzz, flat, 0)
                fcntl.ioctl(self.fd, UI_ABS_SETUP, info)
            # struct uinput_setup { input_id(4 x u16); name[80]; u32 ff_effects_max }
            setup = struct.pack("<HHHH80sI", bustype, vendor, product, version,
                                name.encode("utf-8")[:79], 0)
            fcntl.ioctl(self.fd, UI_DEV_SETUP, setup)
            fcntl.ioctl(self.fd, UI_DEV_CREATE)
        except Exception:
            os.close(self.fd)
            raise
        self.name = name
        time.sleep(0.15)

    def emit(self, events):
        if not events:
            return
        buf = b"".join(_ev(t, c, v) for t, c, v in events) + _ev(EV_SYN, SYN_REPORT, 0)
        try:
            os.write(self.fd, buf)
        except BlockingIOError:
            pass

    def close(self):
        try:
            fcntl.ioctl(self.fd, UI_DEV_DESTROY)
        except Exception:
            pass
        try:
            os.close(self.fd)
        except Exception:
            pass


def find_event_node(name):
    """Return /dev/input/eventN for a device with the given name (or None)."""
    try:
        for node in sorted(os.listdir("/sys/class/input")):
            if not node.startswith("event"):
                continue
            try:
                with open(f"/sys/class/input/{node}/device/name") as f:
                    if f.read().strip() == name:
                        return f"/dev/input/{node}"
            except OSError:
                continue
    except OSError:
        pass
    return None


# ------------------------------------------------------------- gamepad ----
GAMEPAD_BUTTONS = {
    0: BTN_SOUTH,    # A
    1: BTN_EAST,     # B
    2: BTN_WEST,     # X
    3: BTN_NORTH,    # Y
    4: BTN_TL,       # LB
    5: BTN_TR,       # RB
    6: BTN_TL2,      # LT (digital)
    7: BTN_TR2,      # RT (digital)
    8: BTN_SELECT,   # Back
    9: BTN_START,    # Start
    10: BTN_MODE,    # Guide
    11: BTN_THUMBL,  # L3
    12: BTN_THUMBR,  # R3
}


class VirtualGamepad:
    """Xbox 360 compatible virtual pad (045e:028e) - SDL maps it out of the box."""

    NAME = "Microsoft X-Box 360 pad"

    def __init__(self):
        abs_axes = {
            ABS_X: (-32768, 32767, 16, 128),
            ABS_Y: (-32768, 32767, 16, 128),
            ABS_RX: (-32768, 32767, 16, 128),
            ABS_RY: (-32768, 32767, 16, 128),
            ABS_Z: (0, 255, 0, 0),
            ABS_RZ: (0, 255, 0, 0),
            ABS_HAT0X: (-1, 1, 0, 0),
            ABS_HAT0Y: (-1, 1, 0, 0),
        }
        self.dev = UInputDevice(self.NAME, BUS_USB, 0x045E, 0x028E, 0x0114,
                                keys=sorted(GAMEPAD_BUTTONS.values()), abs_axes=abs_axes)
        self.title = self.NAME
        self.event_name = self.NAME
        self.prev_buttons = 0
        self.prev_axes = {a: 0 for a in abs_axes}

    def apply(self, buttons, lx, ly, rx, ry, lt, rt):
        events = []

        diff = buttons ^ self.prev_buttons
        if diff:
            for bit, code in GAMEPAD_BUTTONS.items():
                if diff & (1 << bit):
                    events.append((EV_KEY, code, 1 if buttons & (1 << bit) else 0))
            self.prev_buttons = buttons

        def clamp(v, lo, hi):
            return lo if v < lo else hi if v > hi else v

        axes = {
            ABS_X: lx,
            ABS_Y: ly,
            ABS_RX: rx,
            ABS_RY: ry,
            ABS_Z: lt if lt else (255 if buttons & (1 << 6) else 0),
            ABS_RZ: rt if rt else (255 if buttons & (1 << 7) else 0),
            ABS_HAT0X: (1 if buttons & (1 << 16) else 0) - (1 if buttons & (1 << 15) else 0),
            ABS_HAT0Y: (1 if buttons & (1 << 14) else 0) - (1 if buttons & (1 << 13) else 0),
        }
        for code, val in axes.items():
            val = clamp(val, -32767, 32767)
            if self.prev_axes.get(code) != val:
                events.append((EV_ABS, code, val))
                self.prev_axes[code] = val

        self.dev.emit(events)

    def reset(self):
        self.apply(0, 0, 0, 0, 0, 0, 0)

    def close(self):
        self.dev.close()


# -------------------------------------------------------- mouse/keyboard ----
class VirtualMouseKeyboard:
    """Fallback mode: left stick = mouse, A = click, dpad = arrows, X/Y = Q/E."""

    def __init__(self):
        self.mouse = UInputDevice("iGamepad Mouse", BUS_USB, 0x1234, 0x0002, 1,
                                  keys=[BTN_LEFT, BTN_RIGHT, BTN_MIDDLE],
                                  rel_axes=[REL_X, REL_Y, REL_WHEEL])
        self.keyboard = UInputDevice("iGamepad Keyboard", BUS_USB, 0x1234, 0x0001, 1,
                                     keys=[KEY_ESC, KEY_1, KEY_2, KEY_3, KEY_TAB, KEY_Q,
                                           KEY_E, KEY_ENTER, KEY_LEFTCTRL, KEY_SPACE,
                                           KEY_UP, KEY_LEFT, KEY_RIGHT, KEY_DOWN])
        self.title = "iGamepad Mouse + iGamepad Keyboard"
        self.event_name = "iGamepad Mouse"
        self.mouse_buttons = {0: BTN_LEFT, 1: BTN_RIGHT}
        self.keys = {
            2: KEY_Q, 3: KEY_E, 4: KEY_TAB, 6: KEY_SPACE, 7: KEY_ENTER,
            8: KEY_ESC, 9: KEY_ESC, 10: KEY_1, 11: KEY_2,
            13: KEY_UP, 14: KEY_DOWN, 15: KEY_LEFT, 16: KEY_RIGHT,
        }
        self.prev_buttons = 0

    def apply(self, buttons, lx, ly, rx, ry, lt, rt):
        events = []
        mx = int(lx / 32767.0 * 20)
        my = int(ly / 32767.0 * 20)
        if mx or my:
            events.append((EV_REL, REL_X, mx))
            events.append((EV_REL, REL_Y, my))
        self.mouse.emit(events)

        diff = buttons ^ self.prev_buttons
        if diff:
            mevents, kevents = [], []
            for bit in range(32):
                if not diff & (1 << bit):
                    continue
                val = 1 if buttons & (1 << bit) else 0
                if bit in self.mouse_buttons:
                    mevents.append((EV_KEY, self.mouse_buttons[bit], val))
                if bit in self.keys:
                    kevents.append((EV_KEY, self.keys[bit], val))
            self.mouse.emit(mevents)
            self.keyboard.emit(kevents)
            self.prev_buttons = buttons

    def reset(self):
        self.apply(0, 0, 0, 0, 0, 0, 0)

    def close(self):
        self.mouse.close()
        self.keyboard.close()


# ----------------------------------------------------------------- net ----
PACKET = struct.Struct("<4sIIhhhhBB")
MAGIC = b"IGP1"


def local_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))
        return s.getsockname()[0]
    except OSError:
        try:
            return socket.gethostbyname(socket.gethostname())
        except OSError:
            return "127.0.0.1"
    finally:
        s.close()


def parse_packet(data):
    if len(data) != PACKET.size:
        return None
    magic, _seq, buttons, lx, ly, rx, ry, lt, rt = PACKET.unpack(data)
    if magic != MAGIC:
        return None
    return buttons, lx, ly, rx, ry, lt, rt


def main():
    ap = argparse.ArgumentParser(description="iGamepad PC server")
    ap.add_argument("--mode", choices=("gamepad", "mouse"), default="gamepad")
    ap.add_argument("--port", type=int, default=53534, help="UDP input port")
    ap.add_argument("--beacon-port", type=int, default=53536, help="UDP beacon port")
    ap.add_argument("--beacon", dest="beacon", action="store_true", default=True)
    ap.add_argument("--no-beacon", dest="beacon", action="store_false")
    ap.add_argument("--watchdog", type=float, default=5.0,
                    help="release all inputs after N seconds without packets (0 = off)")
    ap.add_argument("--verbose", "-v", action="store_true")
    args = ap.parse_args()
    try:
        sys.stdout.reconfigure(line_buffering=True)
    except Exception:
        pass

    pad = VirtualGamepad() if args.mode == "gamepad" else VirtualMouseKeyboard()
    try:
        node = find_event_node(pad.event_name)
    except Exception:
        node = None

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    sock.bind(("0.0.0.0", args.port))
    sock.setblocking(False)

    beacon_sock = None
    if args.beacon:
        beacon_sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        beacon_sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
        beacon_sock.bind(("0.0.0.0", 0))

    ip = local_ip()
    print(f"iGamepad server ready ({args.mode})")
    print(f"  device:  {pad.title}" + (f" -> {node}" if node else ""))
    print(f"  listen:  UDP 0.0.0.0:{args.port}")
    if args.beacon:
        print(f"  beacon:  UDP broadcast {ip}:{args.beacon_port} every 1s")
    print("Press Ctrl+C to stop.")

    running = True

    def stop(*_):
        nonlocal running
        running = False

    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)

    last_packet = time.monotonic()
    last_beacon = 0.0
    state_active = False

    try:
        while running:
            now = time.monotonic()
            if beacon_sock is not None and now - last_beacon >= 1.0:
                msg = f"IGP1 {ip} {args.port}\n".encode()
                try:
                    beacon_sock.sendto(msg, ("255.255.255.255", args.beacon_port))
                    # also try subnet-directed broadcasts (some Wi-Fi APs drop 255.255.255.255)
                    if ip.startswith("192.168.") or ip.startswith("10."):
                        a, b, c, _ = ip.split(".")
                        beacon_sock.sendto(msg, (f"{a}.{b}.{c}.255", args.beacon_port))
                except OSError:
                    pass
                last_beacon = now

            timeout = 0.05
            r, _, _ = select.select([sock], [], [], timeout)
            if r:
                try:
                    data, addr = sock.recvfrom(256)
                except OSError:
                    data = b""
                    addr = None
                parsed = parse_packet(data) if data else None
                if parsed is not None:
                    pad.apply(*parsed)
                    try:
                        sock.sendto(b"IGP2\n", addr)
                    except OSError:
                        pass
                    last_packet = time.monotonic()
                    buttons, lx, ly, rx, ry, lt, rt = parsed
                    state_active = buttons != 0 or (lx, ly, rx, ry, lt, rt) != (0,) * 6
                    if args.verbose:
                        print(f"{addr[0]}: {parsed}")

            if args.watchdog > 0 and state_active and time.monotonic() - last_packet > args.watchdog:
                pad.reset()
                state_active = False
                if args.verbose:
                    print("watchdog: inputs released")
    finally:
        pad.close()
        sock.close()
        if beacon_sock is not None:
            beacon_sock.close()


if __name__ == "__main__":
    main()
