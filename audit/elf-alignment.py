import io, struct, zipfile, sys, collections


def audit(apk):
    with zipfile.ZipFile(apk) as z:
        for abi, machine in [("arm64-v8a", 183), ("x86_64", 62)]:
            with zipfile.ZipFile(
                io.BytesIO(z.read("assets/runtime/" + abi + ".zip"))
            ) as runtime:
                align = collections.defaultdict(list)
                for archive in (z, runtime):
                    for name in archive.namelist():
                        if not name.endswith(".so") or (
                            archive is z and not name.startswith("lib/" + abi + "/")
                        ):
                            continue
                        data = archive.read(name)
                        assert data[:6] == b"\x7fELF\x02\x01", name
                        assert struct.unpack_from("<H", data, 18)[0] == machine, name
                        off = struct.unpack_from("<Q", data, 32)[0]
                        size, count = struct.unpack_from("<HH", data, 54)
                        headers = [
                            struct.unpack_from("<IIQQQQQQ", data, off + size * i)
                            for i in range(count)
                        ]
                        loads = [p for p in headers if p[0] == 1]
                        align[min(p[7] for p in loads)].append(name)
                for alignment, libs in sorted(align.items()):
                    print(
                        abi,
                        "ELF64 count",
                        len(libs),
                        "min PT_LOAD alignment",
                        alignment,
                    )
                    print("   " + " ".join(libs))


audit(sys.argv[1])
