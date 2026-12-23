/* Clang DOS exit hooks.  Keep the zero-initialized pointers independent of
   the stdio and atexit implementation object files.  */

#include <sys/reent.h>
#include "../../stdlib/atexit.h"

void (*__stdio_exit_handler) (void);
void (*__ia16_exitprocs_handler) (int, void *);
void (*__ia16_fini_handler) (void);

void
__ia16_set_fini_handler (void (*fn) (void))
{
  __ia16_fini_handler = fn;
}
