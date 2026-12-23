#include <stdio.h>
int main(int argc, char **argv) {
  char a[argc+40];
  printf("a = %p, &a = %p\n", (void *)a, (void *)&a);
  return (void *)a != (void *)&a;
}
