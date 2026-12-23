// iso [--keyboard] [linux initrd output.iso [loader-dir]]
// One image for BIOS and UEFI, on disk or CD.
#include <stdint.h>
#include "limine-bios-hdd.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum { sector=2048, pvd=16, little=19, big, root, catalog, config, loader };
typedef unsigned char byte;
static byte image[loader][sector], boot[65536], buf[65536];
#define ENTRY(tty) \
  "  protocol: linux\n  path: boot():/linux.bin\n" \
  "  module_path: boot():/initrd\n  textmode: yes\n" \
  "  cmdline: console=" tty " quiet mac80211_hwsim.radios=0\n"
static const char serial[] = "serial: yes\ntimeout: 0\n/ix\n" ENTRY("ttyS0");
static const char menu[] = "serial: yes\ntimeout: 4\n"
  "/ix (keyboard)\n" ENTRY("tty0")
  "/ix (serial)\n" ENTRY("ttyS0");
static const char *partial;
static FILE *out;

static void cleanup(void) { if (partial) remove(partial); }
static void fail(const char *s) { fprintf(stderr, "iso: %s\n", s); exit(1); }
static void writeout(const void *p, size_t n)
{
  if (fwrite(p, 1, n, out) != n) fail("write failed");
}

// Volume and directory fields are written in both byte orders.
static void le(byte *p, uint32_t v) {
  p[0] = v; p[1] = v>>8; p[2] = v>>16; p[3] = v>>24;
}
static void be(byte *p, uint32_t v) {
  p[0] = v>>24; p[1] = v>>16; p[2] = v>>8; p[3] = v;
}
static void both(byte *p, uint32_t v) { le(p, v); be(p+4, v); }
static void pair(byte *p, unsigned v) {
  p[0] = p[3] = v; p[1] = p[2] = v>>8;
}
static unsigned blocks(unsigned n) { return (n+sector-1)/sector; }

// A single fixed recording date makes equal inputs produce equal CDs.
static byte *record(byte *p, const char *name, unsigned lba, unsigned n)
{
  unsigned len = lba == root ? 1 : strlen(name);
  p[0] = 33 + (len | 1);
  both(p+2, lba); both(p+10, n);
  p[18] = 100; p[19] = p[20] = 1;  // 2000-01-01 UTC
  if (lba == root) p[25] = 2;
  pair(p+28, 1);
  p[32] = len; memcpy(p+33, name, len);
  return p+p[0];
}

// Inputs follow the fixed metadata in the order we open them.
struct file { FILE *in; unsigned start, size; };
static unsigned total = loader;
static struct file input(const char *dir, const char *name)
{
  char path[4096];
  if (snprintf(path, sizeof path, "%s%s%s", dir, *dir ? "/" : "", name)
      >= (int)sizeof path) fail("path too long");
  FILE *f = fopen(path, "rb");
  if (!f || fseek(f, 0, SEEK_END)) fail(path);
  long size = ftell(f);
  if (size <= 0 || size > 0x7fffffff) fail("invalid input size");
  rewind(f);
  struct file file = { f, total, size };
  total += blocks(size);
  return file;
}

static void append(struct file f)
{
  unsigned n = f.size, pad = blocks(n)*sector-n;
  while (n) {
    unsigned count = n < sizeof buf ? n : sizeof buf;
    if (fread(buf, 1, count, f.in) != count) fail("short read");
    writeout(buf, count);
    n -= count;
  }
  writeout(image[1], pad);
  fclose(f.in);
}

int main(int argc, char **argv)
{
  const char *cfg = serial;
  if (argc > 1 && !strcmp(argv[1], "--keyboard")) {
    cfg = menu; argc--; argv++;
  }
  if (argc != 1 && argc != 4 && argc != 5)
    fail("usage: iso [--keyboard] [linux initrd output.iso [loader-dir]]");
  char path[4096];
  const char *dir = "/lib";
  ssize_t len = readlink("/proc/self/exe", path, sizeof path - 32);
  if (len > 0 && len < sizeof path - 32) {
    path[len] = 0;
    strcpy(strrchr(path, '/') + 1, "../lib");
    if (!access(path, R_OK)) dir = path;
  }
  if (argc == 5) dir = argv[4];
  const char *dest = argc == 1 ? "ix.iso" : argv[3];
  memcpy(image[config], cfg, strlen(cfg));
  struct file bios = input(dir, "limine-bios-cd.bin");
  struct file sys = input(dir, "limine-bios.sys");
  struct file kernel = input("", argc == 1 ? "/boot/linux" : argv[1]);
  struct file ram = input("", argc == 1 ? "/boot/initrd" : argv[2]);
  // Keep the BIOS loader's read-ahead on the disc, even at the end of initrd.
  struct file efi = input(dir, "limine-uefi-cd.bin");
  struct file license = input(dir, argc == 5 ? "LICENSE" : "../src/LICENSE.limine");

  // Sectors 16 through 18 hold the primary, boot and end descriptors.
  byte *p = image[pvd];
  for (int i=pvd; i<pvd+3; i++) memcpy(image[i]+1, "CD001\1", 6);
  p[0] = 1;
  memset(p+8, ' ', 64); memcpy(p+8, "LINUX", 5); memcpy(p+40, "IX", 2);
  both(p+80, total); pair(p+120, 1); pair(p+124, 1); pair(p+128, sector);
  both(p+132, 10); le(p+140, little); be(p+148, big);
  record(p+156, "", root, sector);
  memset(p+190, ' ', 623);
  for (int i=813; i<881; i+=17) memset(p+i, '0', 16);
  p[881] = 1;
  memcpy(image[17]+7, "EL TORITO SPECIFICATION", 23);
  le(image[17]+71, catalog); image[18][0] = 255;

  // Two path tables, followed by the sole directory in name order.
  image[little][0] = image[big][0] = 1;
  le(image[little]+2, root); be(image[big]+2, root);
  image[little][6] = image[big][7] = 1;
  p = record(image[root], "", root, sector);
  p = record(p, "\1", root, sector);
  p = record(p, "BOOT.CAT;1", catalog, sector);
  p = record(p, "EFI.IMG;1", efi.start, efi.size);
  p = record(p, "INITRD;1", ram.start, ram.size);
  p = record(p, "LICENSE.TXT;1", license.start, license.size);
  p = record(p, "LIMINE.CONF;1", config, strlen(cfg));
  p = record(p, "LIMINE-BIOS.SYS;1", sys.start, sys.size);
  p = record(p, "LINUX.BIN;1", kernel.start, kernel.size);
  record(p, "LOADER.BIN;1", bios.start, bios.size);

  // Validation entry (16-bit sum zero) and initial entry, no emulation.
  p = image[catalog];
  p[0] = 1; p[28] = 0xaa; p[29] = 0x55; p[30] = 0x55; p[31] = 0xaa;
  p[32] = 0x88; p[38] = 4; le(p+40, bios.start);

  // Last section, one EFI entry. Count 512-byte sectors within the image.
  if (efi.size % 512 || efi.size/512 > 65535) fail("invalid EFI image");
  p[64] = 0x91; p[65] = 0xef; p[66] = 1;
  p[96] = 0x88; le(p+102, efi.size/512); le(p+104, efi.start);

  // The ISO system area fits Limine's disk loader. Its sole MBR partition
  // points into the same FAT image that the EFI catalog entry names.
  const byte *hdd = binary_limine_hdd_bin_data;
  size_t n = sizeof binary_limine_hdd_bin_data - 512;
  if (n > pvd*sector - 4096) fail("disk loader too large");
  p = image[0];
  memcpy(p, hdd, 440);
  memcpy((byte *)image + 4096, hdd+512, n);
  le(p+0x1a4, 4096);
  le(p+0x1a8, 0);
  p[446] = 0x80; p[450] = 0xef;
  le(p+454, efi.start*4); le(p+458, efi.size/512);
  p[510] = 0x55; p[511] = 0xaa;

  // The BIOS boot information table covers the bytes from offset 64 on.
  if (bios.size < 64 || bios.size > sizeof boot ||
      fread(boot, 1, bios.size, bios.in) != bios.size)
    fail("invalid limine-bios-cd.bin");
  fclose(bios.in);
  uint32_t sum = 0;
  for (unsigned i=64; i<bios.size; i++) sum += (uint32_t)boot[i] << (8*(i%4));
  memset(boot+8, 0, 56);
  le(boot+8, pvd); le(boot+12, bios.start);
  le(boot+16, bios.size); le(boot+20, sum);

  atexit(cleanup);
  out = fopen(dest, "wbx");
  if (!out) fail("cannot create output (already exists?)");
  partial = dest;
  writeout(image, sizeof image);
  writeout(boot, blocks(bios.size)*sector);
  append(sys); append(kernel); append(ram); append(efi); append(license);
  if (fclose(out)) fail("write failed");
  partial = NULL;
  printf("%s  %u KiB\n", dest, total*2);
  return 0;
}
