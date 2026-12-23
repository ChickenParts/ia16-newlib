/*
 * Implementation if __cxa_finalize.
 */


#include <stdlib.h>
#include <reent.h>
#include "atexit.h"

/*
 * Call registered exit handlers.  If D is null then all handlers are called,
 * otherwise only the handlers from that DSO are called.
 */

void 
__cxa_finalize (void * d)
{
  __call_exitprocs (0, d);
#ifdef IA16_CLANG_DOS_EXIT_HOOKS
  if (d == NULL)
    __ia16_run_fini (0);
#endif
}
