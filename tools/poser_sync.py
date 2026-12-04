#!/usr/bin/env python3
"""Copy Catatonia Weapon Poser and Weapon Animator saves into this checkout's SWEP sources."""

import argparse
import json
import math
import os
from pathlib import Path
import re
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
CLASS = re.compile(r"[a-z0-9_-]{1,80}\Z")
MAX_JSON = 32768
MAX_ATTACHMENT_POSES = 128
MAX_ANIMATION_JSON = 2 * 1024 * 1024
ANIMATION_SLOTS = ("reload", "reload_empty", "deploy", "inspect", "easter_egg_reload")
MAX_ANIMATION_FRAMES = 600
MAX_ANIMATION_KEYS = 251
MAX_ANIMATION_EVENTS = 8
ANIMATION_ANGLE_LIMIT = 1440
SOUND = re.compile(r"[A-Za-z0-9_. /-]{1,180}\Z")
BEGIN = b"-- BEGIN CATATONIA POSER"
END = b"-- END CATATONIA POSER"
BLOCK = re.compile(rb"^" + BEGIN + rb"\r?\n.*?^" + END + rb"(?=\r?$)", re.M | re.S)
FIELDS = (
    ("WorldPos", "Vector"), ("WorldAng", "Angle"),
    ("ZoomPos", "Vector"), ("ZoomAng", "Angle"),
    ("MagPos", "Vector"), ("MagAng", "Angle"),
    ("LHIKPos", "Vector"), ("LHIKAng", "Angle"),
    ("RHIKPos", "Vector"), ("RHIKAng", "Angle"),
)


def steam_save_dirs():
    if os.name == "nt":
        import winreg

        try:
            with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Valve\Steam") as steam_key:
                steam = Path(winreg.QueryValueEx(steam_key, "InstallPath")[0])
        except OSError:
            return []
    else:
        steam = Path.home() / ".steam" / "steam"
    libraries = {steam}
    library_file = steam / "steamapps" / "libraryfolders.vdf"
    if library_file.is_file():
        text = library_file.read_text(encoding="utf-8", errors="replace")
        libraries.update(Path(path.replace("\\\\", "\\")) for path in re.findall(r'"path"\s+"([^"\r\n]+)"', text))
    folders = (library / "steamapps/common/GarrysMod/garrysmod/data/catatonia_poser" for library in libraries)
    return [folder for folder in folders if folder.is_dir()]


def data_directory(explicit):
    if explicit:
        return explicit.resolve()
    if game := os.environ.get("GARRYSMOD_DIR"):
        return Path(game).resolve() / "data" / "catatonia_poser"
    for parent in ROOT.parents:
        if parent.name.lower() == "garrysmod":
            return parent / "data" / "catatonia_poser"
    installed = steam_save_dirs()
    if len(installed) == 1:
        return installed[0]
    raise ValueError("pass --data-dir PATH_TO/garrysmod/data/catatonia_poser or set GARRYSMOD_DIR")


def source_file(weapon_class):
    directories = [ROOT / "lua" / "weapons"]
    directories.extend(ROOT.glob("gamemodes/*/entities/weapons"))
    candidates = [
        path for directory in directories
        for path in (directory / f"{weapon_class}.lua", directory / weapon_class / "shared.lua")
        if path.is_file()
    ]
    if len(candidates) != 1:
        raise ValueError(f"expected one SWEP source in this checkout, found {len(candidates)}")
    source = candidates[0].resolve()
    if not source.is_relative_to(ROOT):
        raise ValueError("SWEP source resolves outside this checkout")
    return source


def indexed_array(components, count):
    keys = [str(i) for i in range(1, count + 1)]
    if isinstance(components, dict) and components.keys() == set(keys):
        return [components[key] for key in keys]
    return components


def checked_components(components, limit, count, field):
    components = indexed_array(components, count)
    if not isinstance(components, list) or len(components) != count or any(
        type(value) not in (int, float) or not -limit <= value <= limit or not math.isfinite(value)
        for value in components
    ):
        raise ValueError(f"invalid {field}")
    return components


def numeric_components(components, limit, count, field):
    return ", ".join(f"{value:.4f}" for value in checked_components(components, limit, count, field))


def lua_components(components, constructor, field):
    limit = 360 if constructor == "Angle" else 512
    arguments = numeric_components(components, limit, 3, field)
    return f"SWEP.{field} = {constructor}({arguments})"


def lua_finger_joints(values, side, field):
    if isinstance(values, (dict, list)) and len(values) == 5:
        curls = checked_components(values, 120, 5, field)
        sign = 1 if side == "right" else -1
        values = []
        for finger, curl in enumerate(curls):
            for weight in (0.44, 0.35, 0.21):
                bend = curl * sign * weight
                values.append([bend, 0] if finger == 0 else [0, bend])
    joints = indexed_array(values, 15)
    if not isinstance(joints, list) or len(joints) != 15:
        raise ValueError(f"invalid {field}")
    lines = [f"\t{field} = {{"]
    for joint in joints:
        angles = numeric_components(joint, 60, 2, field)
        lines.append(f"\t\t{{{angles}}},")
    return [*lines, "\t},"]


def lua_hands(hands, pose):
    if hands is None:
        hands = {"lock": False, "referencePos": pose["WorldPos"], "referenceAng": pose["WorldAng"],
                 "rightElbow": 0, "leftElbow": 0, "rightFingers": [0] * 5, "leftFingers": [0] * 5}
    if not isinstance(hands, dict) or type(hands.get("lock")) is not bool:
        raise ValueError("invalid hand IK settings")
    lines = ["SWEP.PoserHands = {", f'\tlock = {str(hands["lock"]).lower()},']
    for field in ("leftIK", "lockWeapon"):
        if field in hands:
            if type(hands[field]) is not bool:
                raise ValueError(f"invalid {field} setting")
            lines.append(f"\t{field} = {str(hands[field]).lower()},")
    for field, limit in (("referencePos", 512), ("referenceAng", 360)):
        values = numeric_components(hands.get(field), limit, 3, field)
        lines.append(f"\t{field} = {{{values}}},")
    for side in ("right", "left"):
        elbow, fingers = side + "Elbow", side + "Fingers"
        roll = numeric_components([hands.get(elbow)], 180, 1, elbow)
        lines.append(f"\t{elbow} = {roll},")
        lines.extend(lua_finger_joints(hands.get(fingers), side, fingers))
    return [*lines, "}"]


def lua_attachment_poses(poses):
    if not isinstance(poses, dict) or len(poses) > MAX_ATTACHMENT_POSES:
        raise ValueError("invalid attachment poses")
    if not poses:
        return []
    lines = ["SWEP.PoserAttachmentPoses = {"]
    for attachment, offset in sorted(poses.items()):
        if not CLASS.fullmatch(attachment) or attachment == "empty" or not isinstance(offset, dict):
            raise ValueError(f"invalid attachment pose {attachment!r}")
        pos = numeric_components(offset.get("Pos"), 512, 3, f"{attachment}.Pos")
        ang = numeric_components(offset.get("Ang"), 360, 3, f"{attachment}.Ang")
        lines.extend((
            f'\t["{attachment}"] = {{',
            f"\t\tPos = Vector({pos}),",
            f"\t\tAng = Angle({ang}),",
            "\t},",
        ))
    return [*lines, "}"]


def lua_block(save, weapon_class):
    if not isinstance(save, dict) or type(save.get("version")) is not int or save["version"] != 1:
        raise ValueError("unsupported pose version")
    if save.get("class") != weapon_class or not isinstance(save.get("pose"), dict):
        raise ValueError("pose class and JSON filename must match")

    lines = [BEGIN.decode()]
    pose = save["pose"]
    for field, constructor in FIELDS:
        default = [0, 0, 0] if "hands" not in save and field.startswith("RHIK") else None
        lines.append(lua_components(pose.get(field, default), constructor, field))

    if "animationSource" in save:
        donor = save["animationSource"]
        if not isinstance(donor, str) or not CLASS.fullmatch(donor) or donor == weapon_class:
            raise ValueError("invalid animation source class")
        lines.append(f'SWEP.PoserAnimationSource = "{donor}"')
    reference = save.get("zoomReference", pose["ZoomPos"])
    lines.append(lua_components(reference, "Vector", "PoserZoomReference"))
    if "hands" in save and save["hands"] is None:
        raise ValueError("invalid hand IK settings")
    lines.extend(lua_hands(save.get("hands"), pose))
    lines.extend(lua_attachment_poses(save.get("attachmentPoses", {})))
    lines.append(END.decode())
    return "\n".join(lines).encode("ascii")


def array(value, limit, field):
    if isinstance(value, (list, dict)) and len(value) <= limit:
        result = indexed_array(value, len(value))
        if isinstance(result, list):
            return result
    raise ValueError(f"invalid {field}")


def animation_integer(value, minimum, maximum, field):
    if type(value) not in (int, float) or not minimum <= value <= maximum or value != int(value):
        raise ValueError(f"invalid {field}")
    return int(value)


def animation_hands(hands, pose):
    if hands is None:
        return {
            "lock": False, "referencePos": pose["WorldPos"], "referenceAng": pose["WorldAng"],
            "rightElbow": 0, "leftElbow": 0, "rightFingers": [[0, 0] for _ in range(15)],
            "leftFingers": [[0, 0] for _ in range(15)],
        }
    if not isinstance(hands, dict) or type(hands.get("lock")) is not bool:
        raise ValueError("invalid animation hand IK settings")
    result = {
        "lock": hands["lock"],
        "referencePos": checked_components(hands.get("referencePos"), 512, 3, "referencePos"),
        "referenceAng": checked_components(hands.get("referenceAng"), ANIMATION_ANGLE_LIMIT, 3, "referenceAng"),
    }
    for field in ("leftIK", "lockWeapon"):
        if field in hands:
            if type(hands[field]) is not bool:
                raise ValueError(f"invalid {field} setting")
            result[field] = hands[field]
    for side in ("right", "left"):
        elbow, fingers = side + "Elbow", side + "Fingers"
        result[elbow] = checked_components([hands.get(elbow)], 180, 1, elbow)[0]
        joints = array(hands.get(fingers), 15, fingers)
        if len(joints) != 15:
            raise ValueError(f"invalid {fingers}")
        result[fingers] = [checked_components(joint, 60, 2, fingers) for joint in joints]
        name = side + "FingerPose"
        if name in hands:
            joints = array(hands[name], 15, name)
            if len(joints) != 15:
                raise ValueError(f"invalid {name}")
            result[name] = []
            for joint in joints:
                values = array(joint, 6, name)
                result[name].append(
                    checked_components(values[:3], 64, 3, name)
                    + checked_components(values[3:], 360, 3, name)
                )
    return result


def animation_offsets(offsets):
    if offsets == []:
        offsets = {}
    if not isinstance(offsets, dict) or len(offsets) > MAX_ATTACHMENT_POSES:
        raise ValueError("invalid animation attachment poses")
    result = {}
    for name, offset in sorted(offsets.items()):
        if not CLASS.fullmatch(name) or name == "empty" or not isinstance(offset, dict):
            raise ValueError(f"invalid animation attachment {name!r}")
        result[name] = {
            "Pos": checked_components(offset.get("Pos"), 512, 3, f"{name}.Pos"),
            "Ang": checked_components(offset.get("Ang"), ANIMATION_ANGLE_LIMIT, 3, f"{name}.Ang"),
        }
    return result


def animation_events(events):
    result = []
    for event in array(events, MAX_ANIMATION_EVENTS, "animation events"):
        if not isinstance(event, dict):
            raise ValueError("invalid animation event")
        kind = event.get("kind")
        if kind in ("mag_out", "mag_in"):
            result.append({"kind": kind})
            continue
        path = event.get("sound")
        if (kind != "sound" or not isinstance(path, str) or not SOUND.fullmatch(path)
                or path.startswith("/") or ".." in path or "//" in path
                or not path.lower().endswith((".wav", ".mp3", ".ogg"))):
            raise ValueError("invalid animation sound event")
        result.append({"kind": kind, "sound": path})
    return result


def validate_animation(save, weapon_class, slot):
    if (not isinstance(save, dict) or type(save.get("version")) is not int or save["version"] != 1
            or save.get("class") != weapon_class or save.get("slot") != slot or slot not in ANIMATION_SLOTS):
        raise ValueError("animation class and slot must match the JSON path")
    duration = animation_integer(save.get("durationFrames"), 1, MAX_ANIMATION_FRAMES, "clip duration")
    clip = {"version": 1, "class": weapon_class, "slot": slot, "durationFrames": duration}
    if "muteOriginalSounds" in save:
        if type(save["muteOriginalSounds"]) is not bool:
            raise ValueError("invalid original sound mute setting")
        clip["muteOriginalSounds"] = save["muteOriginalSounds"]
    if slot == "easter_egg_reload":
        chance = checked_components([save.get("chance")], 100, 1, "easter egg chance")[0]
        if chance < 0:
            raise ValueError("invalid easter egg chance")
        clip["chance"] = chance
    keys, previous = [], -1
    for key in array(save.get("keys"), MAX_ANIMATION_KEYS, "animation keys"):
        if not isinstance(key, dict) or not isinstance(key.get("pose"), dict):
            raise ValueError("invalid animation key")
        frame = animation_integer(key.get("frame"), previous + 1, duration, "key frame")
        previous = frame
        pose = {
            name: checked_components(
                key["pose"].get(name), ANIMATION_ANGLE_LIMIT if constructor == "Angle" else 512, 3, name
            ) for name, constructor in FIELDS
        }
        keys.append({
            "frame": frame, "pose": pose, "hands": animation_hands(key.get("hands"), pose),
            "attachmentPoses": animation_offsets(key.get("attachmentPoses", {})),
            "events": animation_events(key.get("events")),
        })
    clip["keys"] = keys
    return clip


def animation_lua(value, depth=0):
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=True)
    if isinstance(value, (int, float)):
        return f"{value:.4f}".rstrip("0").rstrip(".")
    if not value:
        return "{}"
    if isinstance(value, list) and all(type(item) in (int, float) for item in value):
        return "{" + ", ".join(animation_lua(item) for item in value) + "}"
    if isinstance(value, list):
        entries = [animation_lua(item, depth + 1) for item in value]
    else:
        entries = [f"[{json.dumps(name)}] = {animation_lua(item, depth + 1)}" for name, item in value.items()]
    indent = "\t" * depth
    return "{\n" + "".join(f"{indent}\t{entry},\n" for entry in entries) + indent + "}"


def animation_block(save, weapon_class, slot):
    clip = validate_animation(save, weapon_class, slot)
    marker = f"CATATONIA ANIMATOR {slot.upper()}"
    begin, end = f"-- BEGIN {marker}".encode(), f"-- END {marker}".encode()
    block = (
        f"{begin.decode()}\n"
        "SWEP.PoserAnimations = SWEP.PoserAnimations or {}\n"
        f'SWEP.PoserAnimations["{slot}"] = {animation_lua(clip)}\n'
        f"{end.decode()}"
    )
    return begin, end, block.encode("ascii")


def replace_block(original, block, begin, end):
    newline = b"\r\n" if b"\r\n" in original else b"\n"
    block = block.replace(b"\n", newline)
    marker_counts = original.count(begin), original.count(end)
    if marker_counts == (0, 0):
        gap = newline if original.endswith(b"\n") else newline * 2
        return original + gap + block + newline
    pattern = BLOCK if begin == BEGIN else re.compile(
        rb"^" + re.escape(begin) + rb"\r?\n.*?^" + re.escape(end) + rb"(?=\r?$)", re.M | re.S
    )
    if marker_counts == (1, 1) and pattern.search(original):
        return pattern.sub(lambda _: block, original)
    raise ValueError(f"unmatched or repeated markers for {begin.decode()}")


def apply_blocks(source, blocks):
    original = source.read_bytes()
    updated = original
    for begin, end, block in blocks:
        updated = replace_block(updated, block, begin, end)
    if updated == original:
        return False

    temp = None
    try:
        with tempfile.NamedTemporaryFile(dir=source.parent, suffix=".tmp", delete=False) as handle:
            temp = Path(handle.name)
            handle.write(updated)
        os.chmod(temp, source.stat().st_mode)
        os.replace(temp, source)
    finally:
        if temp is not None:
            temp.unlink(missing_ok=True)
    return True


def apply_block(source, block):
    return apply_blocks(source, [(BEGIN, END, block)])


def read_save(path, maximum):
    if path.stat().st_size > maximum:
        raise ValueError("save exceeds the permitted file size")
    return json.loads(path.read_text(encoding="utf-8-sig"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", type=Path, help="path to garrysmod/data/catatonia_poser")
    parser.add_argument("--class", dest="weapon_class", help="sync only this SWEP class")
    parser.add_argument("--slot", choices=ANIMATION_SLOTS, help="sync only this animation slot")
    args = parser.parse_args()
    if args.weapon_class and not CLASS.fullmatch(args.weapon_class):
        parser.error("invalid SWEP class")
    try:
        directory = data_directory(args.data_dir)
        if not directory.is_dir():
            raise ValueError(f"pose directory does not exist: {directory}")
        saves = {}
        if not args.slot:
            for path in directory.glob("*.json"):
                if not args.weapon_class or path.stem == args.weapon_class:
                    saves.setdefault(path.stem, []).append((path, None))
        animation_dir = directory / "animations"
        for path in sorted(animation_dir.glob("*/*.json")):
            weapon_class, slot = path.parent.name, path.stem
            # The server may leave a recovery file beside the canonical slot.
            if slot not in ANIMATION_SLOTS:
                continue
            if (not args.weapon_class or weapon_class == args.weapon_class) and (not args.slot or slot == args.slot):
                saves.setdefault(weapon_class, []).append((path, slot))
        if not saves:
            raise ValueError(f"no matching pose or animation saves found in {directory}")
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")

    failed = False
    for weapon_class, files in sorted(saves.items()):
        try:
            if not CLASS.fullmatch(weapon_class):
                raise ValueError("invalid SWEP class")
            source = source_file(weapon_class)
            blocks = []
            for path, slot in files:
                try:
                    if slot:
                        blocks.append(animation_block(read_save(path, MAX_ANIMATION_JSON), weapon_class, slot))
                    else:
                        blocks.append((BEGIN, END, lua_block(read_save(path, MAX_JSON), weapon_class)))
                except (OSError, ValueError) as error:
                    raise ValueError(f"{path.name}: {error}") from error
            status = "updated" if apply_blocks(source, blocks) else "already current"
            print(f"{status}: {source.relative_to(ROOT)}")
        except (OSError, ValueError) as error:
            failed = True
            print(f"{weapon_class}: {error}", file=sys.stderr)
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
