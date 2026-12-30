// tree-sitter prints its graphs and logs through stdio, which would import a file system.
#pragma once
#include_next <stdio.h>
#undef fprintf
#undef fputs
#undef fputc
#undef fclose
#undef fdopen
#undef printf
#define fprintf(...) ((void)0)
#define printf(...) ((void)0)
#define fputs(...) ((void)0)
#define fputc(...) ((void)0)
#define fclose(...) ((void)0)
#define fdopen(...) NULL
