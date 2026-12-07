# AI_HDL Lab 2

北京大学《AI-Aided Digital System and Architecture Design》2026 秋季 Lab 2 实现。包含 Alpha 教学子集五级流水线 CPU、参数化二维卷积核、五种配置的公开测试证据与可复现的设计探索。

- [中文实验报告（PDF）](docs/Lab2_Report_teamxx.pdf) · [报告源文档](docs/REPORT.md)
- [实验打包（ZIP）](Lab2_Report_teamxx.zip)
- [交接与 xLab 复现步骤](HANDOFF.md)
- [功能测试、通用综合和环境检查](results/)

| 实验 | 配置 | xLab VCS 公开测试 | 性能 |
| --- | --- | --- | --- |
| CPU | 互锁 / MEM 前馈 | 各 56/56 | 平均 CPI 3.545845347 / 3.315439021 |
| 卷积 | 1 / 2 / 4 路 MAC | 各 10/10 | 三帧平均 1710 / 900 / 540 周期 |

仓库默认启用 CPU MEM 前馈和卷积两路 MAC。xLab VCS 五组全过，卷积三组完成 Genus/GPDK045 综合并通过 10 ns 时序。CPU 两组仅收到 VCS 汇总和 Genus 启动日志，面积与时序待查。提交前将组号占位符 teamxx 改为实际组号。

## 开始

从[课程页面](https://aiarchpku.com/2026Fall/project/la2.html)下载并解压官方 ZIP，再从仓库根目录执行：

```sh
python3 tools/overlay.py /path/to/unzipped/lab2 /path/to/lab2-forward-mac2
```

该命令生成独立工作目录。源码按课程相对路径保存在 lab2/，官方 Testbench、支持模块、程序和 golden 由原始 ZIP 提供。不同配置的工作目录、命令和结果归档方式见交接文档。
