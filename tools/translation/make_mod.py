#!/usr/bin/env python3
"""Turn a ROM translation patch (.bps) into a Ship of Harkinian mod (.o2r).

  make_mod.py <original.z64> <translation.bps> <out.o2r> --torch <soh-torch> --yml <Shipwright/soh/assets/yml>

How it works: the patch is applied to your own ROM, both ROMs are extracted with Ship of
Harkinian's extractor (soh-torch, built by tools/build.sh into work/build-host), and every
resource that differs is written into the mod. Translation patches usually move edited files
to the end of the ROM, so the extractor's ROM addresses are remapped first (remap.py).

The mod contains the translators' work: keep it for yourself, don't redistribute it.
"""
import argparse
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bps  # noqa: E402


def sha1(path):
    return hashlib.sha1(open(path, "rb").read()).hexdigest()


def config_block(config_text, rom_hash):
    i = config_text.find(rom_hash + ":")
    if i < 0:
        return None
    j = config_text.find("\n\n", i)
    return config_text[i : j if j > 0 else len(config_text)]


def extract(torch, yml, rom, dest, version):
    os.makedirs(dest, exist_ok=True)
    subprocess.run([torch, "--src", yml, "--dest", dest, "--version", version, rom], check=True,
                   stdout=subprocess.DEVNULL)
    return os.path.join(dest, "oot.o2r")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("rom")
    ap.add_argument("patch")
    ap.add_argument("out")
    ap.add_argument("--torch", required=True)
    ap.add_argument("--yml", required=True)
    ap.add_argument("--version", default="9.3.1")
    a = ap.parse_args()

    tmp = tempfile.mkdtemp(prefix="sohmod-")
    try:
        patched = os.path.join(tmp, "patched.z64")
        open(patched, "wb").write(bps.apply(a.patch, a.rom))
        h_orig, h_new = sha1(a.rom), sha1(patched)

        yml = os.path.join(tmp, "yml")
        shutil.copytree(a.yml, yml)
        cfg_path = os.path.join(yml, "config.yml")
        cfg = open(cfg_path).read()
        block = config_block(cfg, h_orig)
        if block is None:
            sys.exit("your ROM is not a version Ship of Harkinian supports (sha1 %s)" % h_orig)
        base = next(l.split(":", 1)[1].strip() for l in block.splitlines() if l.strip().startswith("path:"))
        # a remapped copy of the descriptions for the patched ROM's layout
        shutil.copytree(os.path.join(yml, base), os.path.join(yml, base + "-patched"))
        patched_dir = os.path.join(yml, base + "-patched")
        subprocess.run([sys.executable, os.path.join(HERE, "remap.py"), a.rom, patched, patched_dir], check=True)
        # cross-file references name the version folder
        for root, _, files in os.walk(patched_dir):
            for fn in files:
                if fn.endswith(".yml"):
                    p = os.path.join(root, fn)
                    t = open(p).read()
                    if base + "/" in t:
                        open(p, "w").write(t.replace(base + "/", base + "-patched/"))
        new_block = block.replace(h_orig, h_new, 1).replace("path: " + base, "path: " + base + "-patched", 1)
        new_block = new_block.replace("name: ", "name: Patched - ", 1)
        open(cfg_path, "w").write(cfg + "\n" + new_block + "\n")

        o_orig = extract(a.torch, yml, a.rom, os.path.join(tmp, "orig"), a.version)
        o_new = extract(a.torch, yml, patched, os.path.join(tmp, "new"), a.version)
        za, zb = zipfile.ZipFile(o_orig), zipfile.ZipFile(o_new)
        names = sorted(set(za.namelist()) & set(zb.namelist()))
        changed = [n for n in names if not n.startswith("version") and za.read(n) != zb.read(n)]
        with zipfile.ZipFile(a.out, "w", zipfile.ZIP_DEFLATED) as z:
            for n in changed:
                z.writestr(n, zb.read(n))
        print("wrote %s with %d changed resources" % (a.out, len(changed)))
    finally:
        if not os.environ.get("KEEP_TMP"): shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
