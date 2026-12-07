# 验证证据与探索数据

- CPU 的 summary.json 和 cases.csv 来自课程 runner；case-console.log 汇集 56 个仿真进程的输出，full-suite.log 记录官方检查器逐例的结论。Icarus adapter 保留了官方测试平台、镜像、预期结果、比较规则和周期统计。summary 中的历史绝对路径在其他机器上应使用复跑生成的新路径。
- 卷积的 sim.log 和 compile.log 来自 Icarus 11.0 的原始全量运行，rtl.sha256 记录测试所用的配置源文件。Icarus 展开 C01 的实例时对其他 case 分支中的 image[6] 报静态越界警告，10 个公开场景仍全过。官方 Testbench 保持原样。
- generic-stat.log 为 Yosys 0.23、synth -flatten -noabc 后的 CHECK 与 stat 摘录。CPU 使用官方综合顶层 core_area，卷积使用默认 benchmark 规模。该数据单位为通用逻辑单元个数。
- comparison.csv 汇总两项性能和通用单元数。课程面积、slack 和 timing_met 留空，状态统一为 pending_xlab。xlab-environment-check.log 保存了环境探测和官方入口的报错。
- lab2-cpu-wave-final.log 和 lab2-conv-wave-final.log 为生成报告波形的单例日志。
