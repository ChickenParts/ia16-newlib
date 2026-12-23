/*
 *	Common definitions for atexit-like routines
 */

enum __atexit_types
{
  __et_atexit,
  __et_onexit,
  __et_cxa
};

void __call_exitprocs (int, void *);
int __register_exitproc (int, void (*fn) (void), void *, void *);

#ifdef IA16_CLANG_DOS_EXIT_HOOKS
extern void (*__ia16_exitprocs_handler) (int, void *);
extern void (*__ia16_fini_handler) (void);
void __ia16_set_fini_handler (void (*fn) (void));
#endif

