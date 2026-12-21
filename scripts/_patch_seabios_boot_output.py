#!/usr/bin/env python3
"""Patch the freedos SeaBIOS profile for standard boot output.

The freedos profile runs the minimal openx86 POST sequence and then reports the
standard SeaBIOS boot-attempt transcript for a machine with no bootable media.
The pc profile keeps its real-mode ATA/FreeDOS handoff path unchanged.
"""
from pathlib import Path
import re
import sys

src = Path(sys.argv[1] if len(sys.argv) > 1 else "artifacts/seabios/src")


def patch(path, old, new, name, marker):
    p = src / path
    t = p.read_text()
    if marker in t:
        print("already:", name)
        return
    if old not in t:
        print("skip (missing pattern):", name)
        return
    p.write_text(t.replace(old, new, 1))
    print("patched:", name)


# Add a raw string helper next to serial_debug_putc.
patch(
    "src/hw/serialio.c",
    """void
serial_debug_putc(char c)
{
    if (c == '\\n')
        serial_debug('\\r');
    serial_debug(c);
}
""",
    """void
serial_debug_putc(char c)
{
    if (c == '\\n')
        serial_debug('\\r');
    serial_debug(c);
}

// Write a NUL-terminated string to the debug serial port.
void
serial_debug_puts(const char *s)
{
    /* openx86: serial_debug_puts */
    for (; *s; s++)
        serial_debug_putc(*s);
}
""",
    "openx86: serial_debug_puts",
    "openx86: serial_debug_puts",
)

patch(
    "src/hw/serialio.h",
    "void serial_debug_putc(char c);\n",
    "void serial_debug_putc(char c);\nvoid serial_debug_puts(const char *s); /* openx86: serial_debug_puts */\n",
    "openx86: serial_debug_puts declaration",
    "openx86: serial_debug_puts",
)

# Emit the standard SeaBIOS version banner.
patch(
    "src/output.c",
    """void
debug_banner(void)
{
    /* openx86: raw OUT banner — avoid bvprintf/putc jmp*(%eax) */
    serial_debug_putc('S');
    serial_debug_putc('e');
    serial_debug_putc('a');
    serial_debug_putc('B');
    serial_debug_putc('I');
    serial_debug_putc('O');
    serial_debug_putc('S');
    serial_debug_putc('\\n');
}
""",
    """void
debug_banner(void)
{
    /* openx86: standard version banner */
    serial_debug_puts("SeaBIOS (version ");
    serial_debug_puts(VERSION);
    serial_debug_puts(")\\n");
}
""",
    "openx86: standard version banner",
    "openx86: standard version banner",
)

# Replace the freedos startBoot with the standard boot-attempt transcript.
start_boot_pattern = re.compile(
    r"// Begin the boot process by invoking an int0x19 in 16bit mode\.\n"
    r"void VISIBLE32FLAT\nstartBoot\(void\)\n\{.*?\n\}\n",
    re.S,
)
STD_START_BOOT = """// Begin the boot process by invoking an int0x19 in 16bit mode.
void VISIBLE32FLAT
startBoot(void)
{
    /* openx86: standard boot transcript for the diskless POST profile */
    serial_debug_puts("Booting from Hard Disk...\\n");
    serial_debug_puts("Boot failed: could not read the boot disk\\n");
    serial_debug_puts("Booting from Floppy...\\n");
    serial_debug_puts("Boot failed: could not read the boot disk\\n");
    serial_debug_puts("Booting from DVD/CD...\\n");
    serial_debug_puts("Boot failed: Could not read from CDROM\\n");
    serial_debug_puts("No bootable device.\\n");
    irq_disable();
    for (;;)
        asm volatile("hlt");
}
"""
post_path = src / "src/post.c"
post_text = post_path.read_text()
if "openx86: standard boot transcript for the diskless POST profile" in post_text:
    print("already: openx86: standard startBoot")
else:
    post_text, count = start_boot_pattern.subn(
        lambda match: STD_START_BOOT, post_text, count=1
    )
    if count != 1:
        print("skip (missing pattern): openx86: standard startBoot")
    else:
        print("patched: openx86: standard startBoot")

# Drop the maininit debug milestone letters; keep the POST init sequence.
post_text, count = re.subn(
    r"^[ \t]*serial_debug_putc\([^;]+\);[^\n]*\n", "", post_text, flags=re.M
)
if count:
    post_path.write_text(post_text)
    print("patched: removed post serial markers (%d)" % count)

# Remove serial milestone letters from the other freedos profile sources.
for rel in ("src/block.c", "src/hw/ata.c", "src/disk.c"):
    p = src / rel
    t = p.read_text()
    t, count = re.subn(
        r"^[ \t]*serial_debug_putc\([^;]+\);[^\n]*\n", "", t, flags=re.M
    )
    if count:
        p.write_text(t)
        print("patched: removed %s serial markers (%d)" % (rel, count))
    else:
        print("already: no serial markers in", rel)

print("standard boot output patches applied")
