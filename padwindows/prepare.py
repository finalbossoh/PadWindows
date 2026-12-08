import argparse
import subprocess
from pathlib import Path


HERE = Path(__file__).resolve().parent
DESTINATION = HERE.parent / "build" / "PadWindows" / "UTM"
REVISION = "305fd07781231754c32eac367fa83ea759ce374a"
REPOSITORY = "https://github.com/utmapp/UTM.git"


def prepare(destination):
    if not destination.exists():
        destination.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            ["git", "-c", "core.longpaths=true", "clone", "-c", "core.autocrlf=false", "--depth", "1",
             "--branch", "v5.0.9", REPOSITORY, str(destination)],
            check=True,
        )
    revision = subprocess.check_output(
        ["git", "-C", str(destination), "rev-parse", "HEAD"], text=True
    ).strip()
    if revision != REVISION:
        raise ValueError(f"The source checkout must be at UTM revision {REVISION}.")
    git = ["git", "-C", str(destination), "apply"]

    base_patch = str(HERE / "WindowsOnIPad.patch")
    memory_patch = str(HERE / "DiskBackedMemory.patch")
    for patch in (memory_patch, base_patch):
        if subprocess.run([*git, "--reverse", "--check", patch], capture_output=True).returncode == 0:
            pending = [] if patch == memory_patch else [memory_patch]
            break
    else:
        pending = [base_patch, memory_patch]
    for patch in pending:
        subprocess.run([*git, "--check", patch], check=True)
        subprocess.run([*git, patch], check=True)
    print(destination / "UTM.xcodeproj")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Prepare the PadWindows Xcode project.")
    parser.add_argument("--destination", type=Path, default=DESTINATION)
    args = parser.parse_args()
    try:
        prepare(args.destination.resolve())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"error: {error}\n")
