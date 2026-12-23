// Write a hybrid image to a blank, unmounted disk. Never choose the disk.
#include <err.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <unistd.h>
#ifndef BLKSSZGET
#define BLKSSZGET _IO(0x12,104)
#endif

static unsigned char buf[65536], empty[512];

int main(int argc, char **argv)
{
  if (argc != 3) errx(1, "usage: burn ix.iso /dev/DISK");
  int image = open(argv[1], O_RDONLY);
  struct stat st;
  if (image < 0 || fstat(image, &st)) err(1, "%s", argv[1]);
  off_t size = st.st_size;
  if (!S_ISREG(st.st_mode) || size < 65536 || size%2048 ||
      pread(image, buf, sizeof buf, 0) != sizeof buf ||
      buf[510] != 0x55 || buf[511] != 0xaa || memcmp(buf+32769, "CD001", 5))
    errx(1, "expected a hybrid ISO");

  int disk = open(argv[2], O_RDWR|O_EXCL|O_NOFOLLOW|O_NONBLOCK);
  if (disk < 0 || fstat(disk, &st)) err(1, "%s", argv[2]);
  if (!S_ISBLK(st.st_mode)) errx(1, "expected a block device");
  int sector;
  if (ioctl(disk, BLKSSZGET, &sector) || sector != 512)
    errx(1, "expected a disk with 512-byte sectors");
  char path[128];
  snprintf(path, sizeof path, "/sys/dev/block/%u:%u/partition",
           major(st.st_rdev), minor(st.st_rdev));
  if (!access(path, F_OK)) errx(1, "expected a whole disk");
  off_t end = lseek(disk, 0, SEEK_END);
  if (end < size) errx(1, "disk too small");
  if (pread(disk, buf, 512, 0) != 512 || memcmp(buf, empty, 512) ||
      pread(disk, buf, 512, end-512) != 512 || memcmp(buf, empty, 512))
    errx(1, "expected zeroes at both ends of a blank disk");

  char reply[256];
  printf("All data on %s will be lost. Type its full path to proceed: ", argv[2]);
  fflush(stdout);
  if (!fgets(reply, sizeof reply, stdin)) return 1;
  reply[strcspn(reply, "\n")] = 0;
  if (strcmp(reply, argv[2])) errx(1, "cancelled");

  for (off_t pos=0; pos<size; ) {
    ssize_t n = read(image, buf, sizeof buf);
    if (n <= 0 || n > size-pos) errx(1, "image read failed");
    if (pwrite(disk, buf, n, pos) != n) err(1, "disk write");
    pos += n;
  }
  if (fsync(disk) || close(disk)) err(1, "flush");
  puts("Done.");
}
