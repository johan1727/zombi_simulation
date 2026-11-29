"""Build a disposable Roblox Studio fixture and optionally run four local clients."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent


def named_child(parent, name):
    return next(item for item in parent.findall("Item")
                if item.findtext("Properties/string[@name='Name']") == name)


def add_script(parent, name, class_name, filename):
    item = ET.SubElement(parent, "Item", {"class": class_name, "referent": name})
    props = ET.SubElement(item, "Properties")
    ET.SubElement(props, "string", {"name": "Name"}).text = name
    ET.SubElement(props, "string", {"name": "Source"}).text = (HERE / filename).read_text()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--full", action="store_true", help="Use the normal round and extraction durations")
    parser.add_argument("--prepare-only", action="store_true")
    parser.add_argument("--rojo", default=str(ROOT.parent / "tools/rojo-7.7.1/rojo"))
    parser.add_argument("--studio", default="/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio")
    args = parser.parse_args()
    work = Path(tempfile.mkdtemp(prefix="pandemia-playtest-"))
    place = work / "PANDEMIA-PRUEBA-LOCAL.rbxlx"
    subprocess.run([args.rojo, "build", "-o", str(place)], cwd=ROOT, check=True)
    tree = ET.parse(place)
    root = tree.getroot()
    add_script(named_child(root, "ServerScriptService"), "BehaviorPlaytestServer", "Script", "metrics.server.luau")
    starter = named_child(named_child(root, "StarterPlayer"), "StarterPlayerScripts")
    add_script(starter, "BehaviorPlaytestClient", "LocalScript", "players.client.luau")
    config = named_child(named_child(named_child(root, "ReplicatedStorage"), "Shared"), "Config")
    source = config.find("Properties/string[@name='Source']")
    durations = {"PracticeSeconds = 20,": "PracticeSeconds = 240,",
                 "StreetView = true,": "StreetView = false,"}
    if not args.full:
        durations.update({"RoundSeconds = 5 * 60,": "RoundSeconds = 75,",
                          "EvacuationWindowSeconds = 90,": "EvacuationWindowSeconds = 35,"})
    for old, new in durations.items():
        if source.text.count(old) != 1:
            raise ValueError(f"Update the fixture for the new config value: {old}")
        source.text = source.text.replace(old, new)
    tree.write(place, encoding="utf-8")
    print(place, flush=True)
    if not args.prepare_only:
        log = work / "studio.log"
        with (work / "studio-stdout.log").open("wb") as output:
            subprocess.run([args.studio, "--background", "--task", "RunScript", "--localPlaceFile",
                            str(place), "--runScriptFile", str(HERE / "launch.luau"),
                            "--outputFile", str(log), "--quitAfterExecution"], stdout=output,
                           stderr=subprocess.STDOUT, timeout=700, check=True)
        result = [line for line in log.read_text().splitlines() if line.startswith("PANDEMIA PLAYTEST RESULT ")]
        if not result or not result[-1].startswith("PANDEMIA PLAYTEST RESULT PASS"):
            raise SystemExit(f"Playtest did not pass. See {work}")
        print(result[-1])


if __name__ == "__main__":
    main()
