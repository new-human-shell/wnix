// Create a Btrfs subvolume using the mounted parent directory.
#include <err.h>
#include <fcntl.h>
#include <linux/btrfs.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

int main(int argc, char **argv)
{
  struct btrfs_ioctl_vol_args args = {0};
  if (argc != 3)
    errx(1, "usage: subvolume PARENT NAME");
  const char *name = argv[2];
  if (!*name || strlen(name) >= sizeof args.name || strchr(name, '/') ||
      !strcmp(name, ".") || !strcmp(name, ".."))
    errx(1, "invalid subvolume name");
  strcpy(args.name, name);

  int parent = open(argv[1], O_RDONLY | O_CLOEXEC | O_DIRECTORY | O_NOFOLLOW);
  if (parent < 0)
    err(1, "%s", argv[1]);
  if (ioctl(parent, BTRFS_IOC_SUBVOL_CREATE, &args) < 0)
    err(1, "%s/%s", argv[1], name);
  close(parent);
  return 0;
}
