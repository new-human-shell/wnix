#include <stdio.h>
#include <string.h>

int test(int n) {
    int x[n], y[n][n];
    int (*p)[n] = &x;
    int (*q)[n][n] = &y;
    if ((void *)x != (void *)&x || (void *)y != (void *)&y) return 1;
    if ((char *)(&x + 1) - (char *)x != sizeof x) return 2;
    if ((char *)(&y + 1) - (char *)y != sizeof y) return 3;
    if ((void *)&y[n-1] != (void *)y[n-1]) return 4;
    if ((void *)&*p != (void *)x || (void *)&*q != (void *)y) return 5;
    memset(&x, 0, sizeof x);
    x[n-1] = 78;
    memcpy(&y[0], &x, sizeof x);
    if ((*q)[0][n-1] != 78 || (*p)[0] != 0) return 6;
    return 0;
}

int main(void) {
    for (int n=2; n<80; n++)
        if (test(n)) return test(n);
    puts("VLA test passed");
    return 0;
}
