#include <ia16intrin.h>
extern unsigned char __stack_end[] __attribute__((aligned(2)));
extern unsigned char __sdata[] __attribute__((aligned(2)));
static const char message[] = "RAW MZ\r\n";
[[noreturn, clang::ia16_raw_entry(__stack_end, __sdata, __sdata,
    IA16_ENTRY_CLEAR_DF, IA16_ENTRY_ENABLE_IF_AFTER_SETUP, IA16_ENTRY_NO_CAPTURE)]]
void _start(void) {
  ia16_regs_t regs = {0};
  regs.ax = 0x4000; regs.bx = 1; regs.cx = sizeof(message) - 1;
  regs.dx = (unsigned)message; regs.ds = __builtin_ia16_segment((unsigned long)(const char __far *)message);
  __ia16_intcall(0x21, &regs);
  regs.ax = (regs.flags & 1) || regs.ax != sizeof(message) - 1 ? 0x4c01 : 0x4c2a;
  __ia16_intcall(0x21, &regs);
  __builtin_unreachable();
}
