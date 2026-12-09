"""Detect or load a Nexys4 DDR through the Windows FTDI D2XX driver."""
import argparse
import ctypes as ct
from pathlib import Path
import time


class Jtag:
    def __init__(self, serial):
        self.dll = ct.WinDLL("ftd2xx.dll")
        self.handle = ct.c_void_p()
        self.check(self.dll.FT_OpenEx(serial.encode("ascii"), 1, ct.byref(self.handle)), "open channel A")
        try:
            self.call("FT_SetTimeouts", 3000, 10000)
            self.call("FT_SetLatencyTimer", 2)
            self.call("FT_SetUSBParameters", 65536, 65536)
            self.call("FT_SetBitMode", 0, 0)
            self.call("FT_Purge", 3)
            self.call("FT_SetBitMode", 0, 2)
            time.sleep(0.05)
            self.call("FT_Purge", 3)
            self.write(b"\xaa\x87")
            if self.read(2) != b"\xfa\xaa":
                raise RuntimeError("FTDI MPSSE did not synchronize")
            # 6 MHz TCK, Digilent channel-A JTAG buffer enabled.
            self.write(bytes.fromhex("8a 97 8d 86 04 00 80 e8 eb 82 00 60 85"))
        except BaseException:
            self.dll.FT_Close(self.handle)
            raise

    @staticmethod
    def check(status, operation):
        if status:
            raise RuntimeError(f"{operation}: D2XX status {status}")

    def call(self, name, *args):
        self.check(getattr(self.dll, name)(self.handle, *args), name)

    def write(self, data):
        actual = ct.c_ulong()
        self.call("FT_Write", data, len(data), ct.byref(actual))
        if actual.value != len(data):
            raise RuntimeError("short FTDI write")

    def read(self, size):
        data = ct.create_string_buffer(size)
        actual = ct.c_ulong()
        self.call("FT_Read", data, size, ct.byref(actual))
        if actual.value != size:
            raise RuntimeError(f"short FTDI read ({actual.value}/{size})")
        return data.raw

    def close(self):
        try:
            self.call("FT_SetBitMode", 0, 0)
        finally:
            self.call("FT_Close")

    def tms(self, count, sequence):
        self.write(bytes((0x4B, count-1, sequence)))

    def reset(self):
        self.tms(6, 0x1F)  # Five high clocks, then Run-Test/Idle.

    def instruction(self, value):
        self.write(bytes((
            0x4B, 3, 0x03,  # Idle -> Shift-IR.
            0x3B, 4, value & 31,
            0x6B, 0, 1 | ((value & 32) << 2),
            0x4B, 1, 1,     # Exit1-IR -> Idle.
            0x87,
        )))
        low, high = self.read(2)
        return (low >> 3) | ((high >> 7) << 5)

    def identify(self):
        self.reset()
        self.instruction(0x09)
        self.write(bytes.fromhex("4b 02 01 39 03 00 00 00 00 00 4b 02 03 87"))
        return int.from_bytes(self.read(4), "little")

    def program(self, payload):
        self.instruction(0x0B)
        for _ in range(50):
            if self.instruction(0x3F) & 0x10:
                break
            time.sleep(0.01)
        else:
            raise RuntimeError("FPGA INIT stayed low after JPROGRAM")
        self.write(bytes.fromhex("8f 97 3a"))  # 120,000 clocks in Idle.
        self.instruction(0x05)
        self.tms(3, 1)  # Idle -> Shift-DR.
        for start in range(0, len(payload)-1, 32768):
            chunk = payload[start:min(start+32768, len(payload)-1)]
            # Configuration words shift MSB first.
            self.write(b"\x11" + (len(chunk)-1).to_bytes(2, "little") + chunk)
        self.write(bytes((0x13, 6, payload[-1], 0x4B, 0, 1 | ((payload[-1] & 1) << 7))))
        self.tms(2, 1)
        self.instruction(0x0C)
        self.write(bytes.fromhex("8f f9 00"))  # 2,000 startup clocks.
        self.reset()
        capture = self.instruction(0x3F)
        print(f"IR capture=0x{capture:02x}, INIT={(capture >> 4) & 1}, DONE={(capture >> 5) & 1}")
        if capture & 0x33 != 0x31:
            raise RuntimeError("Configuration did not reach INIT and DONE")


def bit_payload(path):
    data = path.read_bytes()
    pos = 2 + int.from_bytes(data[:2], "big")
    if data[pos:pos+2] != b"\x00\x01":
        raise ValueError("Invalid .bit header")
    pos += 2
    fields = {}
    for field in b"abcd":
        if data[pos] != field:
            raise ValueError("Invalid .bit metadata")
        length = int.from_bytes(data[pos+1:pos+3], "big")
        fields[field] = data[pos+3:pos+3+length].rstrip(b"\0")
        pos += 3+length
    if data[pos] != ord("e") or b"7a100t" not in fields[ord("b")].lower():
        raise ValueError("Expected an Artix-7 XC7A100T .bit file")
    length = int.from_bytes(data[pos+1:pos+5], "big")
    payload = data[pos+5:]
    if length != len(payload) or b"\xaa\x99\x55\x66" not in payload[:256]:
        raise ValueError("Invalid .bit configuration payload")
    return payload


def list_jtag_devices():
    dll = ct.WinDLL("ftd2xx.dll")
    count = ct.c_ulong()
    Jtag.check(dll.FT_CreateDeviceInfoList(ct.byref(count)), "list FTDI devices")
    for index in range(count.value):
        flags, device_type, device_id, location = (ct.c_ulong() for _ in range(4))
        serial = ct.create_string_buffer(16)
        description = ct.create_string_buffer(64)
        handle = ct.c_void_p()
        Jtag.check(
            dll.FT_GetDeviceInfoDetail(
                index, ct.byref(flags), ct.byref(device_type), ct.byref(device_id),
                ct.byref(location), serial, description, ct.byref(handle),
            ),
            "read FTDI device info",
        )
        if serial.value.endswith(b"A"):
            print(f"{serial.value.decode('ascii')}\t{description.value.decode('ascii', errors='replace')}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--list", action="store_true", help="List FTDI channel-A serial numbers")
    mode.add_argument("--serial", help="FTDI serial including the channel-A suffix")
    parser.add_argument("bitstream", type=Path, nargs="?", help="Optional .bit file to load into SRAM")
    args = parser.parse_args()
    if args.list:
        if args.bitstream:
            parser.error("--list does not take a bitstream")
        list_jtag_devices()
        return
    if not args.serial.endswith("A"):
        parser.error("select JTAG channel A")
    payload = bit_payload(args.bitstream) if args.bitstream else None
    jtag = Jtag(args.serial)
    try:
        identity = jtag.identify()
        print(f"JTAG IDCODE=0x{identity:08x}")
        if identity & 0x0FFFFFFF != 0x03631093:
            raise RuntimeError("Expected an XC7A100T device")
        if payload:
            jtag.program(payload)
    finally:
        jtag.close()


if __name__ == "__main__":
    main()
