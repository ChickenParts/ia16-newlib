#include <stdlib.h>
#include <unistd.h>

extern int __cxa_atexit(void (*fn)(void *), void *arg, void *dso);
extern void __cxa_finalize(void *dso);
extern int on_exit(void (*fn)(int, void *), void *arg);

static char a = 'A', b = 'B', c = 'C';
static int dso_a, dso_b;

static void emit(void *arg) {
  if (write(1, arg, 1) != 1) _exit(99);
}
static void status_handler(int code, void *arg) {
  if (code != 42) _exit(98);
  emit(arg);
}
int main(void) {
  if (__cxa_atexit(emit, &a, &dso_a) || __cxa_atexit(emit, &b, &dso_b) ||
      on_exit(status_handler, &c)) return 97;
  __cxa_finalize(&dso_a);
  return 42;
}
