/*
 * gnuchanos-nameguard - keep GnuChanOS identity in os-release.
 * Build: cc -Wall -Wextra -O2 -o gnuchanos-nameguard gnuchanos-nameguard.c
 * Run:   sudo ./gnuchanos-nameguard &
 */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static const char *OS_RELEASE = "/usr/lib/os-release";
static const char *ETC_OS_RELEASE = "/etc/os-release";
static const char *WANT =
    "PRETTY_NAME=\"GnuChanOS GNU/Linux (Based on Debian 13)\"\n"
    "NAME=\"GnuChanOS\"\n"
    "VERSION=\"1.0\"\n"
    "VERSION_ID=\"1.0\"\n"
    "VERSION_CODENAME=trixie\n"
    "ID=gnuchanos\n"
    "ID_LIKE=\"debian\"\n"
    "HOME_URL=\"https://github.com/gnuchanos/GnuchanOS\"\n"
    "SUPPORT_URL=\"https://github.com/gnuchanos/GnuchanOS\"\n"
    "BUG_REPORT_URL=\"https://github.com/gnuchanos/GnuchanOS/issues\"\n"
    "DEBIAN_CODENAME=\"13\"\n";

static int needs_fix(void) {
    char buf[4096];
    int fd = open(OS_RELEASE, O_RDONLY);
    if (fd < 0) return 1;
    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);
    if (n <= 0) return 1;
    buf[n] = '\0';
    return strstr(buf, "ID=gnuchanos") == NULL;
}

static void fix(void) {
    char tmp[] = "/usr/lib/.os-release.tmp.XXXXXX";
    int fd = mkstemp(tmp);
    if (fd < 0) return;
    size_t len = strlen(WANT);
    if (write(fd, WANT, len) != (ssize_t)len) { close(fd); unlink(tmp); return; }
    fsync(fd);
    close(fd);
    chmod(tmp, 0644);
    rename(tmp, OS_RELEASE);
    unlink(ETC_OS_RELEASE);
    symlink("../usr/lib/os-release", ETC_OS_RELEASE);
}

int main(void) {
    for (;;) {
        if (needs_fix()) fix();
        sleep(60);
    }
}
