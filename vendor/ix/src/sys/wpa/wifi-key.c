/* ix Wi-Fi. Link with wpa_supplicant's PBKDF2 implementation.
 * Stdin is the only input for the passphrase. Stdout is a private config. */
#include "includes.h"
#include "common.h"
#include "crypto/sha1.h"
#include <termios.h>
#include <signal.h>
#include <sys/resource.h>

static volatile sig_atomic_t interrupted;

static void stop(int sig)
{
  interrupted = sig;
}

static int secret(char *buf, size_t n)
{
  struct termios old, quiet;
  struct sigaction sa = { .sa_handler = stop };
  int signals[] = { SIGINT, SIGTERM, SIGHUP, SIGQUIT, SIGTSTP };
  int tty = isatty(0);
  size_t i;
  char *ok;

  if (tty) {
    if (tcgetattr(0, &old)) return 1;
    quiet = old;
    quiet.c_lflag &= ~(ECHO | ECHONL);
    for (i = 0; i < sizeof(signals)/sizeof(*signals); i++)
      if (sigaction(signals[i], &sa, NULL)) return 1;
    if (tcsetattr(0, TCSAFLUSH, &quiet)) return 1;
    fputs("WPA2 passphrase: ", stderr);
    fflush(stderr);
  }
  ok = interrupted ? NULL : fgets(buf, n, stdin);
  if (tty) {
    if (tcsetattr(0, TCSAFLUSH, &old)) return 1;
    fputc('\n', stderr);
  }
  if (!ok || interrupted) return 1;
  buf[strcspn(buf, "\r\n")] = 0;
  if (strlen(buf) < 8 || strlen(buf) > 63 ||
      has_ctrl_char((u8 *)buf, strlen(buf))) {
    fputs("Expected 8 to 63 bytes with no control characters.\n", stderr);
    return 1;
  }
  return 0;
}

int main(int argc, char **argv)
{
  char pass[66];
  unsigned char key[32];
  size_t i, n;
  struct rlimit limit = { 0, 0 };

  if (argc != 3 || isatty(1)) return 1;
  setrlimit(RLIMIT_CORE, &limit);
  n = strlen(argv[1]);
  if (!n || n > 32) {
    fputs("SSID must contain 1 to 32 bytes.\n", stderr);
    return 1;
  }
  if (secret(pass, sizeof pass)) return 1;
  if (pbkdf2_sha1(pass, (u8 *)argv[1], n, 4096, key, sizeof key)) return 1;
  explicit_bzero(pass, sizeof pass);
  puts("network={");
  printf(" ssid=");
  for (i = 0; i < n; i++) printf("%02x", (unsigned char)argv[1][i]);
  if (!strcmp(argv[2], "hidden")) printf("\n scan_ssid=1");
  printf("\n proto=RSN\n key_mgmt=WPA-PSK\n pairwise=CCMP\n psk=");
  for (i = 0; i < sizeof key; i++) printf("%02x", key[i]);
  explicit_bzero(key, sizeof key);
  puts("\n}");
  return fflush(stdout) || ferror(stdout) || interrupted;
}
