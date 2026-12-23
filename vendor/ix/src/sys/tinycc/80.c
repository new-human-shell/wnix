#include <stdio.h>
#include <string.h>

int main(void)
{
  const char line[] =
    "# ------------------------------ Part 1: Setup -------------------------------\n";
  size_t width = strcspn(line, "\n");

  fputs(line, stdout);
  printf("%zu columns + LF + NUL = %zu bytes\n", width, sizeof line);
  return !(width == 78 && sizeof line == 80);
}
