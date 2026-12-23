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
#ifdef FINALIZE_ALL
  if (code != 0) _exit(98);
#else
  if (code != 42) _exit(98);
#endif
  emit(arg);
}
#ifdef FINALIZE_ALL
static char d = 'D';
__attribute__((destructor)) static void fini(void) { emit(&d); }
#endif
int main(void) {
  if (__cxa_atexit(emit, &a, &dso_a) || __cxa_atexit(emit, &b, &dso_b) ||
      on_exit(status_handler, &c)) return 97;
#ifdef FINALIZE_ALL
  __cxa_finalize(NULL);
#else
  __cxa_finalize(&dso_a);
#endif
  return 42;
}
