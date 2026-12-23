/* Based on the EDGAR archive read probe from Arkalos #35. */
/* Linux probe for an exact regular-file input. Count bytes returned by libc read
 * and independently report how far the input descriptor advanced at close. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>

static unsigned long long bytes_read;

static int is_input(int fd, struct stat *input)
{
    const char *path = getenv("MEASURE_READ_PATH");
    struct stat actual;
    return path && stat(path, input) == 0 && fstat(fd, &actual) == 0
           && input->st_dev == actual.st_dev && input->st_ino == actual.st_ino;
}

ssize_t read(int fd, void *buffer, size_t count)
{
    ssize_t (*real_read)(int, void *, size_t) = dlsym(RTLD_NEXT, "read");
    ssize_t result = real_read(fd, buffer, count);
    int read_errno = errno;
    struct stat input;
    if (result > 0 && is_input(fd, &input))
        bytes_read += (unsigned long long)result;
    errno = read_errno;
    return result;
}

int close(int fd)
{
    int (*real_close)(int) = dlsym(RTLD_NEXT, "close");
    int caller_errno = errno;
    struct stat input;
    if (is_input(fd, &input)) {
        off_t offset = lseek(fd, 0, SEEK_CUR);
        if (offset >= 0)
            fprintf(stderr, "Unread source bytes at close: %lld\n",
                    (long long)(input.st_size - offset));
    }
    errno = caller_errno;
    return real_close(fd);
}

__attribute__((destructor)) static void report(void)
{
    if (bytes_read)
        fprintf(stderr, "Source read bytes: %llu\n", bytes_read);
}
