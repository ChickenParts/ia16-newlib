/* Clang DOS exit hooks.  Keep the zero-initialized pointers independent of
   the stdio and atexit implementation object files.  */

#include <sys/reent.h>
#include "../../stdlib/atexit.h"

void (*__stdio_exit_handler) (void);
void (*__ia16_exitprocs_handler) (int, void *);
static void (*fini_handler) (void);

void
__ia16_set_fini_handler (void (*fn) (void))
{
  fini_handler = fn;
}

/* The CRT finalizer is logically the first atexit registration. Both exit
   and __cxa_finalize(NULL) drain it once, after user registrations. */
void
__ia16_run_fini (int code)
{
  void (*fini) (void) = fini_handler;
  if (fini != NULL)
    {
      fini_handler = NULL;
      fini ();
      /* The finalizer may itself register more exit handlers. */
      if (__ia16_exitprocs_handler != NULL)
        (*__ia16_exitprocs_handler) (code, NULL);
    }
}
