#include <unistd.h>

#ifndef TASK_ID
#define TASK_ID 0
#endif
#define STRINGIFY_INNER(x) #x
#define STRINGIFY(x) STRINGIFY_INNER(x)

static const char message[] = "musl task " STRINGIFY(TASK_ID) "\n";

int main(void) {
    for (volatile unsigned long i = 0; i < 20000000; ++i) {
        if ((i & 0x3ffff) == 0) {
            (void)write(1, message, sizeof(message) - 1);
        }
    }
    return 0;
}
