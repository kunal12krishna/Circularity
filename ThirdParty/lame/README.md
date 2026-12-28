# LAME 4.1

The MP3 encoder, unmodified, from <https://lame.sourceforge.io/>
(`lame-4.1.tar.gz`, SHA-256 `9e429838b6f7d222c1c8b13aba22adf51a3dbb5e85ef835a1a9dc3d17967bb11`).
Licence: GNU LGPL, version 2 or later (`COPYING`).

Only the encoder library is here: `include/lame.h` and `libmp3lame/`. Left out: the
command-line program, the decoder (`mpglib_interface.c` too) and the AVX-512 file. Two files are ours:

- `config.h`, in place of the one `./configure` writes, so one build covers arm64 and x86_64
- `include/module.modulemap`, so Swift can `import CLame`

It's built as its own static library, the `CLame` target in `project.yml`. To use a
changed or newer LAME, replace these files and build the app again (`docs/DEVELOPMENT.md`).
