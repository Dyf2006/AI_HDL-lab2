# Lab 2 交接

## 当前状态

- **实现与公开功能验证已完成。** Icarus 11.0 对 CPU 的互锁与 MEM 前馈配置各通过 56/56；卷积 1、2、4 路配置各通过 10/10。配置及完整证据在 [results](results/)。
- **课程口径结果待测。** xLab 上还需跑 VCS 或 Xcelium，再用 Genus + GPDK045 获得五个配置的标准单元面积和最差 slack。当前仓库的 Yosys 单元数是结构代理指标。
- **提交前还需填写实际组号。** PDF 和 ZIP 使用 teamxx 占位。教学网由组长提交。

## 1. 准备官方实验包

下载 [lab2.zip](https://aiarchpku.com/2026Fall/project/lab2.zip)，解压后应出现同时含 lab2_1 与 lab2_2 的 lab2 目录。此次下载文件的 SHA-256 为：

```text
40c4c174861cb47d7198601c918dc75669138e6dc93ac85a6f907c6f27735cc4
```

使用 Python 3.9 或更新版本。将仓库和解压文件放在 xLab 可读写路径，进入仓库根目录。以下命令各创建一个新工作树，官方目录保持原样；每棵工作树可保存相同源文件的完整验证和综合输出。

```bash
REPO="$PWD"
OFFICIAL=/absolute/path/to/unzipped/lab2
RUNS=/absolute/path/to/worktrees
mkdir -p "$RUNS"
python3 tools/overlay.py "$OFFICIAL" "$RUNS/default" --cpu forward --lanes 2
python3 tools/overlay.py "$OFFICIAL" "$RUNS/interlock" --cpu interlock --lanes 2
python3 tools/overlay.py "$OFFICIAL" "$RUNS/lanes1" --cpu forward --lanes 1
python3 tools/overlay.py "$OFFICIAL" "$RUNS/lanes4" --cpu forward --lanes 4
```

CPU 架构参数在 verilog/pipeline.v，卷积并行度在 src/conv_accel.v。脚本修改副本中的参数默认值，仿真和综合读取同一文件。官方包中的 sys_defs.vh、支持 RTL 与 Testbench 必须留在工作树中。

## 2. 在 xLab 运行课程工具链

需要可用许可证的 Cadence Genus，以及 VCS 或 Xcelium。库文件为课程指定的 GPDK045 typical.lib 和 gsclib045.lef。默认路径在两个实验目录的 dse/dse.py 中。如果 xLab 安装路径有差异，查明真实路径后用官方入口的 --liberty / --lef 参数指定同一教学库。

```bash
source /etc/profile.d/eda.sh
command -v vcs genus
ARCHIVE="$RUNS/xlab-results"
bash "$REPO/tools/xlab_measure.sh" "$RUNS/default"   "$ARCHIVE" cpu  cpu-forward     vcs
bash "$REPO/tools/xlab_measure.sh" "$RUNS/interlock" "$ARCHIVE" cpu  cpu-interlock   vcs
bash "$REPO/tools/xlab_measure.sh" "$RUNS/lanes1"    "$ARCHIVE" conv conv-lanes1     vcs
bash "$REPO/tools/xlab_measure.sh" "$RUNS/default"   "$ARCHIVE" conv conv-lanes2     vcs
bash "$REPO/tools/xlab_measure.sh" "$RUNS/lanes4"    "$ARCHIVE" conv conv-lanes4     vcs
```

使用 Xcelium 时检查 xrun 并把每行最后的 vcs 改为 xrun。若需手工复现，在 CPU 工作树的 lab2_1 运行 make test，再把刚生成的仿真 summary.json 通过 SIM_SUMMARY 传给 make dse。卷积在 lab2_2 先跑 make vcs，保存全量 sim.log，再跑 make dse。切换配置时始终重新做全量测试，卷积的 --param 仅影响综合。

## 3. 补充结果和打包

1. CPU 归档校验两份仿真各 56/56 和平均 CPI，检查每组综合的 rtl_fingerprint、validation_fingerprint、comparison_fingerprint 及 eligible 字段。两种不同源码的 RTL 指纹应不同，统一验证环境和比较条件的对应指纹应一致。
2. 卷积每组确认 10/10，保存 C09 第 1 帧及 C10 第 1、2 帧的周期、平均值和同配置综合记录。核对实际参数、10 ns 时钟和 timing_met。
3. 把 Genus Cell Area、slack 和时序通过状态补入 [报告](docs/REPORT.md)。只用功能全过且时序达标的点求面积与性能的 Pareto 前沿。保留完整仿真汇总、综合 summary.json、summary.csv 和 run_manifest.json。
4. 重新导出 PDF 并核对中文、表格和两张波形。按实际组号重命名为 Lab2_Report_teamxx.pdf 和 Lab2_Report_teamxx.zip。ZIP 只含相对路径下的实现、清单、报告和选定日志，不含官方测试资产、PDK、VCD 原始文件或整个 build。

## 本地复现

安装 Icarus Verilog 和 Yosys。在仓库根目录运行以下命令，将 default 替换为相应配置可重跑其他点。CPU adapter 复用课程检查逻辑，summary 中 simulator 标成 iverilog，输出仍位于课程 runner 内部的 build/sim/vcs 路径。

```bash
python3 tools/sim_cpu_icarus.py "$RUNS/default/lab2_1" --name forward
bash tools/sim_conv_icarus.sh "$RUNS/default/lab2_2"
bash tools/synth_generic.sh "$RUNS/default/lab2_1" cpu
bash tools/synth_generic.sh "$RUNS/default/lab2_2" conv
```

CPU 指定 --case 05-loop --waves 可生成 pipeline.vcd。卷积脚本追加 +case=C03 +vcd +vcdfile=/absolute/path/conv_accel.vcd 可生成独立波形。运行 python3 tools/render_waves.py CPU.vcd CONV.vcd docs/figures 可重绘，依赖 Matplotlib。PDF 生成命令见 docs/BUILD_PDF.md。
