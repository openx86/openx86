// Generate FSQRT and FRNDINT reference vectors on an x86 host.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

static uint64_t state = UINT64_C(0x8c39a567e21d04bf);

static uint64_t next_random(void) {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

static ext80 operand(unsigned index) {
    static const ext80 edges[] = {
        {0, 0}, {0, 0x8000},
        {UINT64_C(0x8000000000000000), 0x3fff},
        {UINT64_C(0x8000000000000000), 0xbfff},
        {UINT64_C(0x8000000000000000), 0x4000},
        {UINT64_C(0x8000000000000000), 0x7fff},
        {UINT64_C(0x8000000000000000), 0xffff},
        {UINT64_C(0xc000000000000123), 0x7fff},
        {UINT64_C(0x8000000000000123), 0xffff},
        {1, 0}, {UINT64_C(0x7fffffffffffffff), 0x8000},
        {UINT64_C(0x8000000000000000), 0},
        {UINT64_C(0x4000000000000000), 0x3fff},
        {UINT64_C(0x8000000000000000), 0x3ffe},
        {UINT64_C(0xc000000000000000), 0x3fff},
        {UINT64_C(0xc000000000000000), 0xbfff},
        {UINT64_C(0xffffffffffffffff), 0x403d},
        {UINT64_C(0x8000000000000001), 0x403e},
        {UINT64_C(0x8000000000000000), 1},
        {UINT64_C(0xffffffffffffffff), 0x7ffe}
    };
    if (index < sizeof(edges) / sizeof(edges[0]))
        return edges[index];
    ext80 value;
    value.significand = next_random() | (UINT64_C(1) << 63);
    value.sign_exponent = (uint16_t)((16383 + (int)(next_random() % 145) - 80) |
                                    ((next_random() & 1) << 15));
    return value;
}

static ext80 calculate(ext80 input, unsigned op, uint16_t control, uint16_t *status) {
    unsigned char image[512] __attribute__((aligned(16)));
    ext80 result;
    __asm__ volatile("fninit; fldcw %0; fldt %1" : : "m"(control), "m"(input) : "st");
    if (op == 0)
        __asm__ volatile("fsqrt" : : : "st");
    else
        __asm__ volatile("frndint" : : : "st");
    __asm__ volatile("fxsave %0; fninit" : "=m"(image) : : "st");
    memcpy(status, image + 2, sizeof(*status));
    memcpy(&result, image + 32, sizeof(result));
    return result;
}

int main(int argc, char **argv) {
    unsigned samples = argc > 1 ? (unsigned)strtoul(argv[1], NULL, 0) : 128;
    const unsigned precision[] = {0, 2, 3};
    for (unsigned i = 0; i < samples; ++i) {
        ext80 input = operand(i);
        for (unsigned p = 0; p < 3; ++p) {
            for (unsigned rc = 0; rc < 4; ++rc) {
                for (unsigned op = 0; op < 2; ++op) {
                    uint16_t status;
                    uint16_t control = (uint16_t)(0x007f | (precision[p] << 8) | (rc << 10));
                    ext80 result = calculate(input, op, control, &status);
                    printf("%02x%02x%04x%04x%016llx%04x%016llx\n", op, (precision[p] << 2) | rc,
                           status & 0x23f, input.sign_exponent, (unsigned long long)input.significand,
                           result.sign_exponent, (unsigned long long)result.significand);
                }
            }
        }
    }
    return 0;
}
