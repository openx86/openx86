// Generate packed BCD conversion reference vectors on an x86 host.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

static uint64_t state = UINT64_C(0x81b6e3c91d74a205);

static uint64_t next_random(void) {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

static void print_value(const unsigned char value[10]) {
    for (int k = 9; k >= 0; --k) printf("%02x", value[k]);
}

int main(int argc, char **argv) {
    unsigned samples = argc > 1 ? (unsigned)strtoul(argv[1], NULL, 0) : 256;
    const long double edges[] = {
        0.0L, -0.0L, 0.5L, -0.5L, 1.5L, -1.5L, 2.5L, -2.5L,
        999999999999999999.0L, -999999999999999999.0L,
        1000000000000000000.0L, -1000000000000000000.0L
    };
    for (unsigned i = 0; i < samples; ++i) {
        unsigned char bcd[10] = {0};
        uint64_t decimal = next_random() % UINT64_C(1000000000000000000);
        for (unsigned k = 0; k < 18; ++k) {
            bcd[k / 2] |= (unsigned char)((decimal % 10) << (4 * (k % 2)));
            decimal /= 10;
        }
        bcd[9] = (unsigned char)((next_random() & 1) << 7);
        unsigned char image[512] __attribute__((aligned(16)));
        __asm__ volatile("fninit; fbld %1; fxsave %0; fninit" : "=m"(image) : "m"(bcd) : "st");
        printf("0000%02x%02x", image[3], image[2] & 0x3f);
        print_value(bcd);
        print_value(image + 32);
        puts("");
        ext80 value;
        if (i < sizeof(edges) / sizeof(edges[0]))
            memcpy(&value, &edges[i], sizeof(value));
        else {
            value.significand = next_random() | (UINT64_C(1) << 63);
            value.sign_exponent = (uint16_t)((16383 + (int)(next_random() % 91) - 30) |
                                             ((next_random() & 1) << 15));
        }
        for (unsigned rc = 0; rc < 4; ++rc) {
            uint16_t control = (uint16_t)(0x037f | (rc << 10));
            unsigned char out[10];
            __asm__ volatile("fninit; fldcw %2; fldt %3; fbstp %0; fxsave %1; fninit"
                             : "=m"(out), "=m"(image) : "m"(control), "m"(value) : "st", "memory");
            printf("01%02x%02x%02x", rc, image[3] & 0x02, image[2] & 0x3f);
            print_value((const unsigned char *)&value);
            print_value(out);
            puts("");
        }
    }
    return 0;
}
