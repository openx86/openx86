// Generate native x87 store-conversion results and exception flags.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

static uint64_t state = UINT64_C(0x53b17f49a83cd205);

static uint64_t random_bits(void) {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

int main(int argc, char **argv) {
    static const ext80 edges[] = {
        {0, 0}, {0, 0x8000}, {UINT64_C(0x8000000000000000), 0x3fff},
        {UINT64_C(0xc000000000000000), 0x3fff}, {UINT64_C(0x8000000000000000), 0xbfff},
        {UINT64_C(0x8000000000000000), 0x7fff}, {UINT64_C(0x8000000000000000), 0xffff},
        {UINT64_C(0xc000000000000123), 0x7fff}, {UINT64_C(0x8000000000000123), 0x7fff},
        {1, 0}, {UINT64_C(0x7fffffffffffffff), 0}, {UINT64_C(0x8000000000000000), 1},
        {UINT64_C(0x8000000000000000), 0x3f81}, {UINT64_C(0x8000000000000000), 0x407f},
        {UINT64_C(0x8000000000000000), 0x43ff}, {UINT64_C(0x8000000000000000), 0x403e},
        {UINT64_C(0xffffffffffffffff), 0x403d}, {UINT64_C(0xffffffffffffffff), 0x7ffe}
    };
    unsigned count = argc > 1 ? (unsigned)strtoul(argv[1], NULL, 0) : 64;
    for (unsigned i = 0; i < count; ++i) {
        ext80 value;
        if (i < sizeof(edges) / sizeof(edges[0])) value = edges[i];
        else {
            value.significand = random_bits() | (UINT64_C(1) << 63);
            int ranges[] = {-1075, -1023, -150, -127, -1, 0, 15, 31, 63, 127, 1023};
            int exponent = ranges[i % (sizeof(ranges) / sizeof(ranges[0]))] + (int)(random_bits() % 5) - 2;
            value.sign_exponent = (uint16_t)((16383 + exponent) | ((random_bits() & 1) << 15));
        }
        for (unsigned rc = 0; rc < 4; ++rc) for (unsigned op = 0; op < 5; ++op) {
            uint16_t control = (uint16_t)(0x037f | (rc << 10)), status;
            uint64_t result = 0;
            __asm__ volatile("fninit; fldcw %0; fldt %1; fnclex" : : "m"(control), "m"(value) : "st");
            switch (op) {
                case 0: __asm__ volatile("fstps %0" : "+m"(result) : : "st"); break;
                case 1: __asm__ volatile("fstpl %0" : "+m"(result) : : "st"); break;
                case 2: __asm__ volatile("fistps %0" : "+m"(result) : : "st"); break;
                case 3: __asm__ volatile("fistpl %0" : "+m"(result) : : "st"); break;
                default: __asm__ volatile("fistpq %0" : "+m"(result) : : "st"); break;
            }
            __asm__ volatile("fnstsw %0; fninit" : "=m"(status));
            printf("%02x%02x%04x%04x%016llx%016llx\n", op, rc, status & 0x23f,
                   value.sign_exponent, (unsigned long long)value.significand,
                   (unsigned long long)result);
        }
    }
    return 0;
}
