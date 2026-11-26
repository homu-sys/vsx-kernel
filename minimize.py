#!/usr/bin/env python3
from pathlib import Path
import re
import sys

ASSIGNMENT = re.compile(r"^(CONFIG_[A-Z0-9_]+)=(.*)$")
DISABLED = re.compile(r"^# (CONFIG_[A-Z0-9_]+) is not set$")

root = Path(__file__).resolve().parent
base_path = root / "base.config"
fragment_path = root / "vsx.cfg"
output_path = root / "config"

values = {}
order = []
for line in base_path.read_text().splitlines():
    match = ASSIGNMENT.match(line)
    if match:
        name, value = match.groups()
        values[name] = value
        if name not in order:
            order.append(name)
        continue
    match = DISABLED.match(line)
    if match:
        name = match.group(1)
        values[name] = None
        if name not in order:
            order.append(name)

for raw_line in fragment_path.read_text().splitlines():
    line = raw_line.strip()
    if not line or line.startswith("#"):
        continue
    if line == "modules-off":
        operation = "modules-off"
        argument = ""
        separator = " "
    elif line.startswith(("/", "!")):
        operation = line[0]
        argument = line[1:]
        separator = " "
    else:
        operation, separator, argument = line.partition(" ")
        if not separator:
            sys.exit(f"invalid fragment line: {raw_line}")
    if operation == "modules-off":
        for name, value in list(values.items()):
            if value == "m":
                values[name] = None
    elif operation in ("y", "m", "n"):
        name = argument.strip()
        values[name] = {"y": "y", "m": "m", "n": None}[operation]
        if name not in order:
            order.append(name)
    elif operation == "str":
        name, separator, value = argument.partition(" ")
        if not separator:
            sys.exit(f"invalid string line: {raw_line}")
        values[name] = value
        if name not in order:
            order.append(name)
    elif operation == "/":
        pattern = re.compile(argument)
        for name in list(values):
            if pattern.match(name):
                values[name] = None
    elif operation == "!":
        pattern = re.compile(argument)
        for name in list(values):
            if pattern.match(name) and values[name] is None:
                values[name] = "m"
    else:
        sys.exit(f"unknown operation: {operation}")

lines = []
for name in order:
    value = values.get(name)
    if value is None:
        lines.append(f"# {name} is not set")
    elif value.isdigit() or value in ("y", "m") or value.startswith(('"', "0x")):
        lines.append(f"{name}={value}")
    else:
        lines.append(f'{name}="{value}"')
output_path.write_text("\n".join(lines) + "\n")
