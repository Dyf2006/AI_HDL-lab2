#!/usr/bin/env python3
"""Run the course CPU checker using Icarus with the original public inputs."""
import argparse
import importlib.util
import os
from pathlib import Path
import sys


def main():
    options = argparse.ArgumentParser()
    options.add_argument('lab2_1', type=Path)
    config, runner_args = options.parse_known_args()
    if any(argument.startswith('--simulator') for argument in runner_args):
        options.error('this adapter always uses Icarus')
    root = config.lab2_1.resolve()
    runner = root / 'run' / 'run_tests.py'
    sys.path.insert(0, str(runner.parent))
    spec = importlib.util.spec_from_file_location('lab2_runner', runner)
    course = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(course)
    run_command = course.run_command
    save_summary = course.save_summary
    iverilog = os.environ.get('IVERILOG', 'iverilog')
    vvp = os.environ.get('VVP', 'vvp')

    def compile_design(args, out, design):
        folder = out / 'compile'
        folder.mkdir()
        sources = ['sys_defs.vh', *map(str, design['rtl_files']),
                   'testbench/mem.v', 'testbench/testbench.sv']
        unit = folder / 'compile_unit.sv'
        unit.write_text(''.join(f'`include "{root / source}"\n' for source in sources))
        command = [iverilog, '-g2012', '-s', 'testbench', '-o', str(folder / 'simv')]
        if os.environ.get('IVERILOG_BASE'):
            command += ['-B', os.environ['IVERILOG_BASE']]
        command += [f'-I{root / directory}' for directory in design['include_dirs']]
        command.append(str(unit))
        if run_command(command, folder, folder / 'console.log', args.compile_timeout):
            raise ValueError(f'Icarus compilation failed. See {folder / "console.log"}')
        return folder

    def simulate(command, cwd, logfile, timeout):
        binary, _, _, *arguments = command
        return run_command([vvp, binary, *arguments], cwd, logfile, timeout)

    def label_summary(out, summary):
        summary['simulator'] = 'iverilog'
        save_summary(out, summary)

    course.compile_design = compile_design
    course.run_command = simulate
    course.save_summary = label_summary
    # The upstream runner's VCS launch branch provides the executable/plusarg
    # convention. Both the compiler and execution command are overridden above.
    sys.argv = [str(runner), *runner_args]
    return course.main()


if __name__ == '__main__':
    sys.exit(main())
