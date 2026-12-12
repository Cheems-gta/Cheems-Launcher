import zipfile, sys, struct, hashlib, re

# Count actual DEX class definitions. Strings in notices or layout data are not classes.
for f in sys.argv[1:]:
    digest = hashlib.sha256()
    with open(f, "rb") as apk:
        for block in iter(lambda: apk.read(1024 * 1024), b""):
            digest.update(block)
    print(f.split("/")[-1], digest.hexdigest())
    with zipfile.ZipFile(f) as z:
        classes = set()
        for d in z.namelist():
            if not re.fullmatch(r"classes\d*\.dex", d):
                continue
            buf = z.read(d)

            assert buf.startswith(b"dex\n") and len(buf) >= 112

            def num(p):
                return struct.unpack_from("<I", buf, p)[0]

            strs, types, defs = num(60), num(68), num(100)
            for n in range(num(96)):
                i = num(strs + 4 * num(types + 4 * num(defs + n * 32)))
                while buf[i] & 128:
                    i += 1
                classes.add(
                    buf[i + 1 : buf.index(b"\0", i + 1)].decode("utf8", "replace")
                )
        print("class_defs", len(classes))
        for k in [
            "com/tungsten/fcl",
            "com/mio/",
            "org/jackhuang/hmcl/",
            "win/cheems/independent/",
        ]:
            print(k, sum(c.startswith("L" + k) for c in classes))
        print("Old app_runtime", sum("app_runtime/" in n for n in z.namelist()))
        print(
            "Cheems ABI archives",
            [
                n
                for n in z.namelist()
                if n.startswith("assets/runtime/") and n.endswith(".zip")
            ],
        )
