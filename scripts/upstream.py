"""Prepare a private build directory from the original author's pinned source ZIP."""
from hashlib import sha256
from pathlib import Path
import subprocess
import sys
from zipfile import ZipFile

NAME = "PowerSankey-1.0.1-Source.zip"
URL = f"https://github.com/luyexuan0319/PowerSankey/releases/download/v1.0.1/{NAME}"
SHA256 = "4416f8d59517155e3ecd77205591f3c60385f7be438a4961846e16235bc36a33"
FILES = ("Sampler.h", "Sampler.m", "TelemetryMath.h", "PowerFlow.h",
         "PowerFlow.m", "Localization.h", "Localization.m")


def prepare(source):
    vendor = Path("build/vendor")
    vendor.mkdir(parents=True, exist_ok=True)
    if source == "--fetch":
        print(f"PowerSankey by @luyexuan0319\n{URL}", flush=True)
        archive = vendor / NAME
        subprocess.run(["curl", "--fail", "--location", "--silent", "--show-error",
                        "--proto", "=https", "--proto-redir", "=https", "--retry", "2",
                        "--connect-timeout", "15", "--max-time", "120",
                        "--output", str(archive), URL], check=True)
    else:
        archive = Path(source)
    if sha256(archive.read_bytes()).hexdigest() != SHA256:
        raise SystemExit(f"SHA-256 mismatch. Expected the official {NAME}.")
    sensors = vendor / "Sensors"
    sensors.mkdir(exist_ok=True)
    with ZipFile(archive) as package:
        for name in FILES:
            (sensors / name).write_bytes(package.read(f"PowerSankey/Sources/{name}"))
        notices = "THIRD-PARTY-NOTICES.txt"
        (vendor / notices).write_bytes(package.read(f"PowerSankey/{notices}"))
    print("Verified PowerSankey v1.0.1. Selected sensor files are in build/vendor/.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Specify --fetch or a local PowerSankey-1.0.1-Source.zip path.")
    prepare(sys.argv[1])
