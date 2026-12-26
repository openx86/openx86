// Print the native x87 constant results for each rounding mode.
#include <stdint.h>
#include <stdio.h>

int main(void) {
    for (unsigned rc = 0; rc < 4; ++rc) {
        uint16_t control = (uint16_t)(0x037f | (rc << 10));
        for (unsigned index = 0; index < 7; ++index) {
            unsigned char value[10];
            uint16_t status;
            __asm__ volatile("fninit; fldcw %0" : : "m"(control));
            switch (index) {
                case 0: __asm__ volatile("fld1"); break;
                case 1: __asm__ volatile("fldl2t"); break;
                case 2: __asm__ volatile("fldl2e"); break;
                case 3: __asm__ volatile("fldpi"); break;
                case 4: __asm__ volatile("fldlg2"); break;
                case 5: __asm__ volatile("fldln2"); break;
                default: __asm__ volatile("fldz"); break;
            }
            __asm__ volatile("fnstsw %0; fstpt %1; fninit" : "=m"(status), "=m"(value));
            printf("%u %u ", rc, index);
            for (int byte = 9; byte >= 0; --byte) printf("%02x", value[byte]);
            printf(" %04x\n", status);
        }
    }
    return 0;
}
