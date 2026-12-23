#include <stdlib.h>
#include <unistd.h>

static void emit(char c) {
  if (write(1, &c, 1) != 1)
    _exit(99);
}
static volatile int state;

#ifndef NO_REGISTRATION
static void late(void) { emit('L'); }
static void new_handler(void) { emit('C'); }
static void first(void) { emit('A'); }
static void second(void) {
  emit('B');
#ifdef RECURSIVE_EXIT
  exit(43);
#else
  if (atexit(new_handler)) _exit(98);
#endif
}
#endif

__attribute__((constructor)) static void init(void) {
  state = 1;
#ifdef EXIT_IN_CONSTRUCTOR
  emit('I');
  if (atexit(first)) _exit(97);
  exit(42);
#endif
}
__attribute__((destructor)) static void fini(void) {
  emit('D');
#if !defined(NO_REGISTRATION) && !defined(RECURSIVE_EXIT)
  if (atexit(late)) _exit(96);
#endif
}
int main(void) {
  if (state != 1) return 95;
  emit('M');
#ifndef NO_REGISTRATION
  if (atexit(first) || atexit(second)) return 94;
#endif
#ifdef DIRECT_EXIT
  _exit(42);
#elif defined(EXPLICIT_EXIT)
  exit(42);
#else
  return 42;
#endif
}
