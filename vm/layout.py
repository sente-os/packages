# The new disk a system is installed on, from its release image:
# python3 vm/layout.py IMAGE DISK. DISK is 12 GiB: a volume for the system,
# marked for vm/install.sh to find, and the image's EFI partition, which
# starts it.
import struct
import sys

SECTOR = 512
SIZE = 12 << 30
START = 8192
BFS, EFI = 0xEB, 0xEF


def partitions(mbr):
    for i in range(4):
        entry = mbr[446 + 16 * i : 462 + 16 * i]
        kind = entry[4]
        start, count = struct.unpack("<II", entry[8:16])
        if kind:
            yield kind, start, count


def entry(boot, kind, start, count):
    return struct.pack("<B3sB3sII", boot, b"\xfe\xff\xff", kind, b"\xfe\xff\xff", start, count)


image_path, disk_path = sys.argv[1:]
with open(image_path, "rb") as image:
    efi = [(start, count) for kind, start, count in partitions(image.read(SECTOR)) if kind == EFI]
    if len(efi) != 1:
        sys.exit(f"{image_path}: not one EFI partition, but {len(efi)}")
    efi_start, efi_count = efi[0]
    image.seek(efi_start * SECTOR)
    efi_data = image.read(efi_count * SECTOR)

sectors = SIZE // SECTOR
volume = sectors - START - efi_count
mbr = bytearray(SECTOR)
mbr[446:462] = entry(0x80, BFS, START, volume)
mbr[462:478] = entry(0, EFI, START + volume, efi_count)
mbr[510:512] = b"\x55\xaa"
with open(disk_path, "wb") as disk:
    disk.truncate(SIZE)
    disk.write(mbr)
    disk.seek(START * SECTOR)
    disk.write(b"SENTE-NEW-VOLUME")
    disk.seek((START + volume) * SECTOR)
    disk.write(efi_data)
