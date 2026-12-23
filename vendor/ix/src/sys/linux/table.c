#include <stdio.h>

extern const unsigned char _ctype[256];

int main(void)
{
    return fwrite(_ctype, 1, sizeof _ctype, stdout) != sizeof _ctype;
}
