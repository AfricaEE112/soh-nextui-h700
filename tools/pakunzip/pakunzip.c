/* pakunzip: tiny unzip for the pak (the stock OS may not ship one).
   usage: pakunzip <archive.zip> <dest dir> */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <zip.h>

static int mkdirs(char *path) {
    for (char *p = path + 1; *p; p++) {
        if (*p == '/') {
            *p = 0;
            if (mkdir(path, 0755) != 0 && errno != EEXIST) return -1;
            *p = '/';
        }
    }
    return 0;
}

int main(int argc, char **argv) {
    if (argc != 3) { fprintf(stderr, "usage: %s archive.zip destdir\n", argv[0]); return 2; }
    int err = 0;
    zip_t *z = zip_open(argv[1], ZIP_RDONLY, &err);
    if (!z) { fprintf(stderr, "cannot open %s (%d)\n", argv[1], err); return 1; }
    zip_int64_t n = zip_get_num_entries(z, 0);
    static char buf[1 << 16];
    for (zip_int64_t i = 0; i < n; i++) {
        const char *name = zip_get_name(z, i, 0);
        if (!name || strstr(name, "..") || name[0] == '/') continue;
        char out[4096];
        snprintf(out, sizeof(out), "%s/%s", argv[2], name);
        mkdirs(out);
        size_t len = strlen(out);
        if (len && out[len - 1] == '/') { mkdir(out, 0755); continue; }
        zip_file_t *f = zip_fopen_index(z, i, 0);
        if (!f) { fprintf(stderr, "cannot read %s\n", name); zip_close(z); return 1; }
        FILE *o = fopen(out, "wb");
        if (!o) { fprintf(stderr, "cannot write %s\n", out); zip_fclose(f); zip_close(z); return 1; }
        zip_int64_t r;
        while ((r = zip_fread(f, buf, sizeof(buf))) > 0) fwrite(buf, 1, (size_t)r, o);
        fclose(o);
        zip_fclose(f);
    }
    zip_close(z);
    printf("extracted %lld entries\n", (long long)n);
    return 0;
}
