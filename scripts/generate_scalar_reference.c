// Generate reference results for the scalar arithmetic vectors on x86-64.
// Build with cc -O2 -mno-red-zone scripts/generate_scalar_reference.c -o /tmp/scalar-reference.
#include <stdint.h>
#include <stdio.h>

#define EXECUTE(INSTRUCTION, A, B) \
    __asm__ volatile ("btl $0, %[carry]\n\t" INSTRUCTION " " B ", " A \
                      "\n\tpushfq\n\tpopq %[flags]" \
                      : [a] "+a" (a), [flags] "=&r" (flags) \
                      : [b] "b" (b), [carry] "r" (carry) \
                      : "cc", "memory")

#define RUN_WIDTH(INSTRUCTION) \
    do { \
        if (width == 8) \
            EXECUTE(INSTRUCTION "b", "%b[a]", "%b[b]"); \
        else if (width == 16) \
            EXECUTE(INSTRUCTION "w", "%w[a]", "%w[b]"); \
        else \
            EXECUTE(INSTRUCTION "l", "%k[a]", "%k[b]"); \
    } while (0)

int main(void)
{
    static const char *names[] = {"add", "adc", "sub", "sbb", "cmp",
                                  "and", "or", "xor", "test"};
    static const unsigned widths[] = {8, 16, 32};
    for (unsigned op = 0; op < sizeof(names) / sizeof(names[0]); ++op) {
        for (unsigned w = 0; w < sizeof(widths) / sizeof(widths[0]); ++w) {
            unsigned width = widths[w];
            uint32_t mask = width == 32 ? UINT32_MAX : (1u << width) - 1u;
            uint32_t sign = 1u << (width - 1);
            uint32_t pairs[][3] = {{0, 0, 0}, {mask, 1, 0}, {mask >> 1, 1, 1},
                                   {sign, mask, 1}, {0x55 & mask, 0xaa & mask, 0}};
            for (unsigned n = 0; n < sizeof(pairs) / sizeof(pairs[0]); ++n) {
                uint32_t input_a = pairs[n][0], b = pairs[n][1], carry = pairs[n][2];
                uint32_t a = input_a;
                uint64_t flags;
                switch (op) {
                case 0: RUN_WIDTH("add"); break;
                case 1: RUN_WIDTH("adc"); break;
                case 2: RUN_WIDTH("sub"); break;
                case 3: RUN_WIDTH("sbb"); break;
                case 4: RUN_WIDTH("cmp"); break;
                case 5: RUN_WIDTH("and"); break;
                case 6: RUN_WIDTH("or"); break;
                case 7: RUN_WIDTH("xor"); break;
                default: RUN_WIDTH("test"); break;
                }
                printf("%s %u %08x %08x %u %08x %04x %04x\n",
                       names[op], width, input_a, b, carry, a & mask,
                       (unsigned)flags & 0x8d5u, op < 5 ? 0x8d5u : 0x8c5u);
            }
        }
    }
    return 0;
}
