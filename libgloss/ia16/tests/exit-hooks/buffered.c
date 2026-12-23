#include <stdio.h>
#include <unistd.h>
static char buffer[64];
int main(void) {
  if (setvbuf(stdout, buffer, _IOFBF, sizeof(buffer))) return 91;
  if (fputs("BUFFERED", stdout) == EOF) return 92;
#ifdef DIRECT_EXIT
  _exit(42);
#endif
  return 42;
}
