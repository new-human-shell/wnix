/* GNU packed enum layout, using both accepted attribute positions. */
#define PACK __attribute__((__packed__))
enum PACK byte { A = 0, B = 255 };
enum half { C = 256, D = 65535 } PACK;
enum PACK word { E = 65536, F = 0xffffffffu };
enum sbyte { G = -128, H = 127 } PACK;
enum PACK shalf { I = -32768, J = 32767 };
enum sword { K = -2147483647-1, L = 2147483647 } PACK;
enum PACK up { M = -1, N = 128 };
enum PACK down { O = -129, P = 1 };
enum PACK up2 { Q = -1, R = 32768 };
enum PACK down2 { S = -32769, T = 0 };
enum PACK big { U = 0x100000000LL };
enum normal { V = 1 };
enum _cache_table_type { CACHE_L1_INST = 1, CACHE_L1_DATA, CACHE_L2, CACHE_L3 } PACK;
#define CHECK(tag, n) \
    _Static_assert(sizeof(enum tag) == (n), "size " #tag); \
    _Static_assert(_Alignof(enum tag) == (n), "alignment " #tag)
CHECK(byte, 1);
CHECK(half, 2);
CHECK(word, 4);
CHECK(sbyte, 1);
CHECK(shalf, 2);
CHECK(sword, 4);
CHECK(up, 2);
CHECK(down, 2);
CHECK(up2, 4);
CHECK(down2, 4);
CHECK(big, 8);
CHECK(normal, 4);
CHECK(_cache_table_type, 1);
_Static_assert(sizeof(B) == sizeof(int), "enumerator promotion");
struct mixed { enum byte a; enum sbyte b; enum shalf c; enum word d; };
_Static_assert(sizeof(struct mixed) == 8, "struct layout");
int main(void)
{
    volatile struct mixed v = { B, G, I, F };
    volatile enum half h = D;
    volatile enum sword s = K;
    if (v.a != 255 || v.b >= 0 || v.b != -128 || v.c != -32768) return 1;
    if (h != 65535 || !(v.d > 0) || v.d != 0xffffffffu || s >= 0) return 2;
    return 0;
}
