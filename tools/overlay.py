#!/usr/bin/env python3
"""Make an independent Lab 2 working tree from the official package."""
import argparse
from pathlib import Path
import re
import shutil


def overlay_file(source, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, destination)


def configure(path, parameter, value):
    content = path.read_text(encoding='utf-8')
    content, matches = re.subn(rf'(parameter integer {parameter} = )\d+',
                               rf'\g<1>{value}', content)
    if matches != 1:
        raise RuntimeError(f'Expected exactly one default for {parameter} in {path}')
    path.write_text(content, encoding='utf-8')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('official_lab2', type=Path)
    parser.add_argument('destination', type=Path)
    parser.add_argument('--cpu', choices=('forward', 'interlock'), default='forward')
    parser.add_argument('--lanes', type=int, choices=(1, 2, 4), default=2)
    args = parser.parse_args()
    official = args.official_lab2.resolve()
    destination = args.destination.resolve()
    repo = Path(__file__).resolve().parents[1]
    if not all((official / part / 'Makefile').is_file() for part in ('lab2_1', 'lab2_2')):
        parser.error('official_lab2 must contain both original experiment folders')
    inside_official = destination == official or official in destination.parents
    if destination.exists() or inside_official:
        parser.error('destination must be a new directory outside the official tree')
    shutil.copytree(official, destination, ignore=shutil.ignore_patterns('build', '__pycache__'))
    for path in (repo / 'lab2').rglob('*'):
        if path.is_file():
            overlay_file(path, destination / path.relative_to(repo / 'lab2'))
    configure(destination / 'lab2_1/verilog/pipeline.v', 'FORWARD_MEM', int(args.cpu == 'forward'))
    configure(destination / 'lab2_2/src/conv_accel.v', 'MAC_LANES', args.lanes)


if __name__ == '__main__':
    main()
