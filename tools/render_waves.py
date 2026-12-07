#!/usr/bin/env python3
"""Plot CPU redirect and convolution handshakes from public-test Icarus VCDs."""
import argparse
from bisect import bisect_right
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
from matplotlib import pyplot as plt


def read_vcd(path, scope, names):
    stack, ids = [], {}
    signals = {name: [] for name in names}
    timestamp = 0
    with path.open(encoding='ascii') as stream:
        for line in stream:
            line = line.strip()
            if line.startswith('$scope '):
                stack.append(line.split()[2])
            elif line.startswith('$upscope '):
                stack.pop()
            elif line.startswith('$var ') and '.'.join(stack) == scope:
                _, _, _, key, name, *_ = line.split()
                if name in signals:
                    ids.setdefault(key, []).append(name)
            elif line.startswith('#'):
                timestamp = int(line[1:])
            elif line.startswith('b'):
                value, key = line[1:].split()
                for name in ids.get(key, ()):
                    signals[name].append((timestamp, value))
            elif line and line[0] in '01xz':
                for name in ids.get(line[1:], ()):
                    signals[name].append((timestamp, line[0]))
    if not all(signals.values()):
        raise ValueError(f'Could not read all signals at {scope}')
    return signals


def value_at(signal, when):
    index = bisect_right(signal, when, key=lambda change: change[0]) - 1
    return signal[index][1] if index >= 0 else 'x'


def draw(ax, signals, names, center, scale, before, after, title):
    start, end = center - before*scale, center + after*scale
    for index, name in enumerate(reversed(names)):
        signal = signals[name]
        changes = [(start, value_at(signal, start))]
        changes += [(t, v) for t, v in signal if start < t < end]
        changes += [(end, value_at(signal, end))]
        times = [(t-center)/scale for t, _ in changes]
        if name == 'out_data':
            ax.hlines(index+0.35, times[0], times[-1], color='#12625c')
            for left, right, (_, bits) in zip(times, times[1:], changes):
                if right-left > 1 and set(bits) <= {'0', '1'}:
                    value = int(bits, 2)
                    if bits.zfill(32)[0] == '1':
                        value -= 2**32
                    ax.text((left+right)/2, index+0.44, str(value), ha='center', fontsize=8)
        else:
            levels = [index + {'0': 0.08, '1': 0.65}.get(v, 0.35) for _, v in changes]
            ax.step(times, levels, where='post', color='#12625c', lw=1.45)
    ax.set_ylim(-0.2, len(names))
    ax.set_xlim(-before, after)
    ax.set_yticks([i+0.35 for i in range(len(names))], reversed(names), fontsize=8)
    ax.axvline(0, color='#ac481d', ls='--', lw=1)
    ax.grid(axis='x', alpha=0.2)
    ax.set_xlabel('Time relative to marker (ns)')
    ax.set_title(title, loc='left', fontsize=11)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cpu_vcd', type=Path)
    parser.add_argument('conv_vcd', type=Path)
    parser.add_argument('figures', type=Path)
    args = parser.parse_args()
    args.figures.mkdir(parents=True, exist_ok=True)
    names = ['clock', 'redirect', 'if_id_valid_inst', 'id_ex_valid_inst',
             'ex_mem_valid_inst', 'mem_wb_valid_inst']
    cpu = read_vcd(args.cpu_vcd, 'testbench.pipeline_0', names)
    branch = next(t for t, v in cpu['redirect'] if v == '1')
    fig, ax = plt.subplots(figsize=(8.3, 2.8), layout='constrained')
    draw(ax, cpu, names, branch, 10, 5, 20, 'CPU | 05-loop | EX redirect asserted')
    fig.savefig(args.figures / 'cpu-redirect.png', dpi=155)
    plt.close(fig)

    names = ['clk', 'busy', 'out_ready', 'out_valid', 'out_data', 'done']
    conv = read_vcd(args.conv_vcd, 'conv_accel_tb.c03', names)
    first_stall = next(t for t, v in conv['out_valid']
                       if v == '1' and value_at(conv['out_ready'], t) == '0')
    final_transfer = next(t for t, v in conv['done'] if v == '1')
    fig, axes = plt.subplots(2, 1, figsize=(8.3, 4.7), layout='constrained')
    draw(axes[0], conv, names, first_stall, 1000, 10, 55, 'Conv | C03 | Valid while backpressured')
    draw(axes[1], conv, names, final_transfer, 1000, 15, 20, 'Conv | C03 | Final transfer and done')
    fig.savefig(args.figures / 'conv-handshake.png', dpi=155)
    plt.close(fig)


if __name__ == '__main__':
    main()
